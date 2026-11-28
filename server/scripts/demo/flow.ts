// What the demo scripts do (T-021), over the server's own routes, as a player's browser would:
// fund the bot wallets, take each bot's character from the roll to level 2 through a recorded
// Lantern Caves descent, open a band I pool and seat rival parties in it, and reset everything
// for the next rehearsal. Nothing here writes a character or a result itself: rolls, classes and
// stakes are transactions the bot's wallet signs, and levels come only from runs the relay
// played, the headless re-run judged and record_descent wrote.

import { readFileSync } from "node:fs";
import { join } from "node:path";
import { PublicKey } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { CLEAR_WINDOW_SECONDS, type PoolAccount, type SettleResult } from "../../src/chain/pools.ts";
import { decodeAccount, memberAddress, runIdOf, STATE } from "../../src/chain/layout.ts";
import type { Member, Player, PlayResult } from "./godot.ts";
import { Stock, assess, characterName, chunk, pickParties, planStock, type BotStatus, type StockBot, type StockPlan } from "./stock.ts";
import { signAndSend, sleep, sol, type DemoChain, type DemoServer } from "./world.ts";

export interface Demo {
  chain: DemoChain;
  server: DemoServer;
  stock: Stock;
  player: Player;
  log: (line: string) => void;
}

/** The Lantern Caves (C7 rift 2): band I's floor, where a level-1 character earns its first kills. */
export const CAVES = 2;
/** The Rimehollow (rift 1), band I's sealed rift: the pool's rift. */
export const RIMEHOLLOW = 1;

// ---------------------------------------------------------------- reading the stock

export async function statusOf(demo: Demo, bot: StockBot, band = 1): Promise<BotStatus> {
  const api = demo.server.api;
  const wallet = await api.must("GET", `/api/wallets/${bot.wallet}`);
  const living = (wallet.living as string | null) ?? null;
  const view = living ? await api.must("GET", `/api/characters/${living}`) : null;
  return assess(bot, living, view, band);
}

export async function statuses(demo: Demo, band = 1): Promise<BotStatus[]> {
  const out: BotStatus[] = [];
  for (const bot of demo.stock.active()) out.push(await statusOf(demo, bot, band));
  return out;
}

export function table(rows: BotStatus[]): string {
  return rows
    .map((s) => `  ${s.bot.name.padEnd(6)} ${s.bot.wallet.slice(0, 8)}  ${(s.view ? `${s.view.state} ${s.bot.class}` : "-").padEnd(16)} ${s.need.padEnd(7)} ${s.why}`)
    .join("\n");
}

export function memberOf(demo: Demo, s: BotStatus): Member {
  if (!s.asset) throw new Error(`${s.bot.name} has no living character`);
  return { name: s.bot.name, wallet: s.bot.wallet, walletFile: demo.stock.walletFile(s.bot), asset: s.asset };
}

// ---------------------------------------------------------------- funding

export interface FundOptions {
  /** A wallet below this is topped up... */
  min: bigint;
  /** ...to this. */
  to: bigint;
}

/** A level-2 bot pays a stake (0.05 SOL in the demo pool) plus the party and membership rent. */
export const DEFAULT_FUND: FundOptions = { min: 200_000_000n, to: 500_000_000n };

export async function fundStock(demo: Demo, options: FundOptions = DEFAULT_FUND, bots = demo.stock.active()): Promise<{ name: string; before: bigint; after: bigint }[]> {
  const out: { name: string; before: bigint; after: bigint }[] = [];
  for (const bot of bots) {
    const key = new PublicKey(bot.wallet);
    const before = await demo.chain.balance(key);
    if (before < options.min) await demo.chain.fund(key, options.to - before);
    const after = await demo.chain.balance(key);
    out.push({ name: bot.name, before, after });
    if (after !== before) demo.log(`fund   ${bot.name} ${bot.wallet.slice(0, 8)}: ${sol(before)} -> ${sol(after)} SOL`);
  }
  demo.chain.save();
  return out;
}

// ---------------------------------------------------------------- a character, from the roll to its class

/** Rolls, has the server reveal, and chooses the bot's class: what the character screen does. */
export async function prepare(demo: Demo, s: BotStatus): Promise<BotStatus> {
  const api = demo.server.api;
  const kp = demo.stock.keypair(s.bot);
  let asset = s.asset;
  if (s.need === "roll") {
    const roll = await api.must("POST", "/api/characters/roll", { wallet: s.bot.wallet });
    await signAndSend(demo.chain, roll.transaction, kp);
    asset = roll.asset as string;
    demo.log(`roll   ${s.bot.name}: ${asset}`);
  }
  if (!asset) throw new Error(`${s.bot.name}: nothing to prepare`);
  let view = await api.must("GET", `/api/characters/${asset}`);
  if (view.state === "rolled") {
    const deadline = Date.now() + 30_000;
    await api.must("POST", `/api/characters/${asset}/reveal`, {});
    for (view = await api.must("GET", `/api/characters/${asset}`); view.state === "rolled" && Date.now() < deadline; ) {
      await sleep(500);
      await api.call("POST", `/api/characters/${asset}/reveal`, {});
      view = await api.must("GET", `/api/characters/${asset}`);
    }
    if (view.state === "rolled") throw new Error(`${s.bot.name}: ${asset} was not revealed within 30 s`);
    demo.log(`reveal ${s.bot.name}: a ${view.race}, ${view.zone} zone`);
  }
  if (view.state === "dealt") {
    const name = characterName(s.bot, Number(view.index));
    const tx = await api.must("POST", `/api/characters/${asset}/class`, { class: s.bot.class, name, look: Number(view.index) % 4 });
    await signAndSend(demo.chain, tx.transaction, kp);
    demo.log(`class  ${s.bot.name}: ${name}, ${s.bot.class}`);
  }
  demo.chain.save();
  return statusOf(demo, s.bot);
}

// ---------------------------------------------------------------- rooms

/** A room the script opened for a party's first member (a party seated without playing). */
export interface OpenedRoom {
  code: string;
  token: string;
}

/** The party's first member signs in and opens a descent room, as the lobby screen does. */
export async function openRoom(demo: Demo, host: Member, rift: number): Promise<OpenedRoom> {
  const api = demo.server.api;
  const bot = demo.stock.bots.find((b) => b.wallet === host.wallet)!;
  const session = await api.signIn(demo.stock.keypair(bot));
  const opened = await api.must("POST", "/api/rooms", { rift, character: host.asset, practice: false }, session);
  return { code: opened.code as string, token: opened.token as string };
}

/**
 * Plays parties, each in a room of its own, at most `parallel` at a time. `seat` runs for each
 * party once its room is open and before the others join (a pool party stakes there).
 */
export async function playParties(demo: Demo, parties: Member[][], rift: number, options: { parallel?: number; seat?: (party: Member[], code: string) => Promise<void> } = {}): Promise<PlayResult[]> {
  const results: PlayResult[] = new Array(parties.length);
  let next = 0;
  const lane = async () => {
    while (next < parties.length) {
      const i = next++;
      const party = parties[i];
      demo.log(`play   rift ${rift}: ${party.map((m) => m.name).join(", ")}`);
      const seat = options.seat;
      try {
        results[i] = await demo.player.play(demo.server.api, party, rift, seat && ((code) => seat(party, code)));
      } catch (err) {
        results[i] = { code: null, runId: null, status: "not started", exits: [], reason: (err as Error).message };
      }
      const r = results[i];
      demo.log(`done   room ${r.code ?? "-"} (${party.map((m) => m.name).join(", ")}): ${r.status}${r.outcome ? `, ${r.outcome} at tick ${r.ticks}` : ""}${r.chainStatus ? `, chain ${r.chainStatus}` : ""}${r.reason ? ` (${r.reason})` : ""}`);
      demo.chain.save();
    }
  };
  await Promise.all(Array.from({ length: Math.max(1, Math.min(options.parallel ?? 4, parties.length)) }, lane));
  return results;
}

// ---------------------------------------------------------------- the stock

export interface StockOptions {
  /** Ready characters to keep (12 by the task: four parties of three). */
  target: number;
  band?: number;
  /** Members of each levelling party in the caves. */
  partySize?: number;
  /** Levelling rounds before giving up on the rest (a bot that dies is rolled again next round). */
  rounds?: number;
  /** Rooms played at once. */
  parallel?: number;
  fund?: FundOptions;
}

/**
 * Keeps `target` living characters in the band: new wallets for a short or retired stock, a
 * fresh roll for every wallet whose character died, and Lantern Caves descents for those still
 * at level 1, round after round until the target is met or the rounds run out.
 */
export async function topUpStock(demo: Demo, options: StockOptions): Promise<StockPlan> {
  const band = options.band ?? 1;
  const size = options.partySize ?? 3;
  let plan = planStock(await statuses(demo, band), options.target);
  for (let round = 1; round <= (options.rounds ?? 3); round++) {
    for (const s of plan.retire) {
      s.bot.retired = s.why;
      demo.log(`retire ${s.bot.name}: ${s.why}`);
    }
    const added = Array.from({ length: plan.add }, () => demo.stock.add());
    for (const bot of added) demo.log(`add    ${bot.name} ${bot.wallet} (${bot.class})`);
    demo.stock.save();
    await fundStock(demo, options.fund ?? DEFAULT_FUND);
    let all = await statuses(demo, band);
    plan = planStock(all, options.target);
    if (plan.ready.length >= options.target) break;
    for (const s of plan.prepare) await prepare(demo, s);
    all = await statuses(demo, band);
    plan = planStock(all, options.target);
    const short = options.target - plan.ready.length;
    if (short <= 0) break;
    // Level only as many as the stock is short, in whole parties: a party of three survives the caves far more often.
    const climbers = plan.level.slice(0, Math.min(plan.level.length, Math.ceil(short / size) * size));
    if (climbers.length === 0) {
      demo.log(`round ${round}: nothing left to level (${plan.locked.length} locked in a descent: run demo-reset)`);
      break;
    }
    demo.log(`round ${round}: ${plan.ready.length}/${options.target} ready; ${climbers.length} descend into the Lantern Caves`);
    await playParties(demo, chunk(climbers.map((s) => memberOf(demo, s)), size), CAVES, { parallel: options.parallel });
    plan = planStock(await statuses(demo, band), options.target);
  }
  demo.stock.save();
  demo.chain.save();
  return plan;
}

// ---------------------------------------------------------------- the pool and its rival parties

export interface PoolOptions {
  rift?: number;
  band?: number;
  partySize: number;
  entryLamports: bigint;
  closesIn: number;
  rakeBps?: number;
  minParties?: number;
}

export async function openPool(demo: Demo, options: PoolOptions): Promise<{ poolId: string; closesTs: number; signature: string }> {
  const closesTs = (await demo.chain.adapter.now()) + options.closesIn;
  const created = await demo.server.pools.create({
    rift: options.rift ?? RIMEHOLLOW, band: options.band ?? 1, partySize: options.partySize, entryLamports: options.entryLamports, closesTs,
    rakeBps: options.rakeBps ?? 1_000, minParties: options.minParties,
  });
  demo.chain.save();
  demo.log(`pool   ${created.poolId} opened in ${created.signature}: rift ${options.rift ?? RIMEHOLLOW}, band ${options.band ?? 1}, parties of ${options.partySize}, ${sol(options.entryLamports)} SOL a member, entries close at ${new Date(closesTs * 1000).toISOString()}`);
  return { poolId: created.poolId, closesTs, signature: created.signature };
}

/** Stakes every member of a party for its room: POST /api/pools/:id/enter, the member's wallet signs, the authority has co-signed. */
export async function stakeParty(demo: Demo, poolId: string, party: Member[], code: string): Promise<void> {
  const api = demo.server.api;
  for (const m of party) {
    const bot = demo.stock.bots.find((b) => b.wallet === m.wallet)!;
    const entry = await api.must("POST", `/api/pools/${poolId}/enter`, { room: code, wallet: m.wallet, character: m.asset });
    const signature = await signAndSend(demo.chain, entry.transaction, demo.stock.keypair(bot));
    demo.log(`stake  ${m.name} in room ${code}: ${entry.kind === "enter" ? "enter_party" : "join_party"}, party ${entry.partyId} (${signature.slice(0, 16)}...)`);
  }
  demo.chain.save();
}

/** Seats parties without playing them: a room each, opened by the first member, and the stakes. */
export async function seatParties(demo: Demo, poolId: string, parties: Member[][], rift: number): Promise<{ room: OpenedRoom; party: Member[] }[]> {
  const seated: { room: OpenedRoom; party: Member[] }[] = [];
  for (const party of parties) {
    const room = await openRoom(demo, party[0], rift);
    await stakeParty(demo, poolId, party, room.code);
    seated.push({ room, party });
  }
  return seated;
}

/**
 * Whether a pool run was credited to its pool: begin_descent bound the lock to the member's
 * Membership and record_descent counted it. False when the relay locked the party outside the
 * pool (the relay on main does not yet pass roomPool's pool id to beginDescent: CR-004's net side).
 */
export async function creditedToPool(demo: Demo, poolId: string, member: Member): Promise<boolean> {
  const { adapter } = demo.chain;
  const pool = (await demo.server.pools.pool(BigInt(poolId)))!;
  const data = await adapter.getAccount(memberAddress(adapter.programId, pool.address, new PublicKey(member.wallet)));
  return !!data && decodeAccount("Membership", data).recorded_pool_descents > 0;
}

/** The standings and payouts as GET /api/pools/:id answers them. */
export async function poolDetail(demo: Demo, poolId: string): Promise<any> {
  return demo.server.api.must("GET", `/api/pools/${poolId}`);
}

/**
 * Settles a pool: waits until entries have closed and the 600 s posting window is over (`warp`
 * moves the in-memory program's clock there at once; `force` settles as soon as entries close),
 * then pays every member in the program's order and closes the pool.
 */
export async function settlePool(demo: Demo, poolId: string, options: { warp?: boolean; force?: boolean; pollMs?: number } = {}): Promise<SettleResult> {
  for (;;) {
    const pool = await demo.server.pools.pool(BigInt(poolId));
    // A refunded pool's account is closed at its close in the treasury build (CR-006).
    if (!pool || pool.closed) return demo.server.pools.settle(poolId);
    const now = await demo.chain.adapter.now();
    const due = Number(pool.closes_ts) + (options.force ? 0 : CLEAR_WINDOW_SECONDS);
    if (now < due && options.warp) {
      demo.chain.warp(due - now);
      demo.log(`clock  the in-memory program's clock moves on ${due - now} s, past ${options.force ? "the close" : "the posting window"}`);
    } else if (now < due) {
      await sleep(Math.min(options.pollMs ?? 5_000, (due - now) * 1000));
      continue;
    }
    const result = await demo.server.pools.settle(poolId, { force: options.force });
    demo.chain.save();
    if (result.state === "closed") return result;
    await sleep(options.pollMs ?? 5_000);
  }
}

/** The pool's money after its close: paid + rake must equal the stakes (C6). */
export function closeLine(pool: PoolAccount | null): { stakes: bigint; paid: bigint; rake: bigint; exact: boolean; refund: boolean } | null {
  if (!pool) return null;
  const refund = pool.full_parties < pool.min_parties || pool.clears_posted === 0 || !!pool.way_out;
  const rake = refund ? 0n : (BigInt(pool.full_parties) * BigInt(pool.party_size) * pool.entry_lamports * BigInt(pool.rake_bps)) / 10_000n;
  return { stakes: pool.total_lamports, paid: pool.paid_lamports, rake, exact: pool.paid_lamports + rake === pool.total_lamports, refund };
}

// ---------------------------------------------------------------- reset

export interface ResetReport {
  unlocked: string[];
  settled: SettleResult[];
  open: string[];
  forgotten: number;
}

/** The pools this demo directory opened: the ones whose seeds it keeps. */
export function demoPoolIds(dir: string): string[] {
  try {
    const saved = JSON.parse(readFileSync(join(dir, "pools.json"), "utf8")) as { seeds?: Record<string, string> };
    return Object.keys(saved.seeds ?? {}).sort((a, b) => Number(BigInt(a) - BigInt(b)));
  } catch {
    return [];
  }
}

/**
 * Leaves the demo ready for the next rehearsal: every stock character still locked in a descent
 * is abandoned (nothing gained, nothing lost, as for a void run), every pool the demo opened is
 * settled once its entries have closed (`warp` moves the in-memory clock there; `force` skips the
 * posting window), the room map forgets closed pools, and the wallets are topped up.
 */
export async function resetDemo(demo: Demo, options: { warp?: boolean; force?: boolean; fund?: FundOptions } = {}): Promise<ResetReport> {
  const report: ResetReport = { unlocked: [], settled: [], open: [], forgotten: 0 };
  for (const s of await statuses(demo)) {
    if (s.need !== "locked" || !s.asset) continue;
    const account = await demo.server.svc.account(new PublicKey(s.asset));
    if (!account || account.state !== STATE.descent) continue;
    const runId = runIdOf(account.descent_id);
    const signatures = await demo.server.svc.onRunVoid({ runId, practice: false, players: [{ slot: 0, character: s.asset }], reason: "demo reset" }).catch((error) => {
      // The recovered chain queue may already have released this character.
      if (isProgramError(error, "NotInDescent")) return [];
      throw error;
    });
    if (signatures.length === 0) continue;
    report.unlocked.push(s.bot.name);
    demo.log(`unlock ${s.bot.name}: abandoned descent ${runId}`);
  }
  for (const poolId of demoPoolIds(demo.stock.dir)) {
    const pool = await demo.server.pools.pool(BigInt(poolId));
    if (!pool || pool.closed) continue;
    const now = await demo.chain.adapter.now();
    if (now < Number(pool.closes_ts) && !options.warp) {
      report.open.push(poolId);
      demo.log(`pool   ${poolId} takes entries until ${new Date(Number(pool.closes_ts) * 1000).toISOString()}; run again after it, or pass --warp on the in-memory program`);
      continue;
    }
    const settled = await settlePool(demo, poolId, { warp: options.warp, force: options.force });
    report.settled.push(settled);
    demo.log(`settle ${poolId}: ${settled.paid.length} payouts${settled.refund ? " (refunded)" : ""}, ${settled.signatures.length} transactions`);
  }
  report.forgotten = await demo.server.pools.forgetClosedRooms();
  await fundStock(demo, options.fund ?? DEFAULT_FUND);
  demo.chain.save();
  return report;
}

export { pickParties };
