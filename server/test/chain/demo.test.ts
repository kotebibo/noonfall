// The demo scripts' logic (T-021, server/scripts/demo/): the stock's bookkeeping, the in-memory
// program kept between runs, and the whole flow on the fake chain through the real server:
// wallets funded, characters rolled, revealed and classed over the C5 routes, levelled, a
// fallen bot replaced, a pool with rival parties seated, settled and reset. The one stand-in is
// the player: instead of Godot bots playing through the relay, it hands the hooks what the
// verifier would (begin_descent before the run, the re-run's C11 result after it).

import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { randomBytes } from "node:crypto";
import { Keypair, PublicKey } from "@solana/web3.js";
import { FakeChain } from "../../src/chain/fake.ts";
import { beginDescent, onRunVerified, roomPool } from "../../src/chain/hooks.ts";
import { decodeInstruction } from "../../src/chain/instructions.ts";
import { characterAddress, configAddress, levelForXp, walletRecordAddress } from "../../src/chain/layout.ts";
import type { Member, Player, PlayResult, Seat } from "../../scripts/demo/godot.ts";
import {
  CAVES,
  closeLine,
  creditedToPool,
  fundStock,
  memberOf,
  openPool,
  openRoom,
  pickParties,
  playParties,
  resetDemo,
  seatParties,
  settlePool,
  stakeParty,
  statuses,
  topUpStock,
  type Demo,
} from "../../scripts/demo/flow.ts";
import { Stock, assess, characterName, chunk, planStock, type StockBot } from "../../scripts/demo/stock.ts";
import { openFake, startServer, type Api } from "../../scripts/demo/world.ts";

const bot = (name: string): StockBot => ({ name, wallet: Keypair.generate().publicKey.toBase58(), class: "vanguard" });
const alive = (level: number, rated = 9) => ({ asset: "A", state: "alive", level, xp: 3, essences: [{ rated }] });

test("stock: each bot is sorted by what its wallet's character needs", () => {
  const b = bot("bot01");
  assert.equal(assess(b, null, null).need, "roll", "never rolled, or dead");
  assert.equal(assess(b, "A", { asset: "A", state: "rolled", level: 1 }).need, "reveal");
  assert.equal(assess(b, "A", { asset: "A", state: "dealt", level: 1 }).need, "class");
  assert.equal(assess(b, "A", { asset: "A", state: "descent", level: 2 }).need, "locked");
  assert.equal(assess(b, "A", alive(1)).need, "level", "band I starts at level 2");
  assert.equal(assess(b, "A", alive(2)).need, "ready");
  assert.equal(assess(b, "A", alive(3)).need, "ready", "band I ends at level 3");
  assert.equal(assess(b, "A", alive(4)).need, "retire");
  assert.equal(assess(b, "A", alive(2, 6)).need, "retire", "an essence rated 6 is above band I's best grade 7");
  assert.equal(assess(b, "A", alive(4), 2).need, "ready", "band II takes level 4");
});

test("stock: the plan counts what is ready, what to prepare and how many wallets to add", () => {
  const rows = [
    assess(bot("bot01"), "A", alive(2)),
    assess(bot("bot02"), null, null),
    assess(bot("bot03"), "A", alive(1)),
    assess(bot("bot04"), "A", alive(5)),
  ];
  const plan = planStock(rows, 6);
  assert.deepEqual([plan.ready.length, plan.prepare.length, plan.level.length, plan.retire.length], [1, 1, 1, 1]);
  assert.equal(plan.add, 3, "six wanted, three still serving (a retired wallet does not count)");
  assert.equal(planStock(rows, 2).add, 0);
  assert.deepEqual(chunk([1, 2, 3, 4, 5, 6, 7], 3), [[1, 2, 3], [4, 5, 6], [7]]);
  const ready = ["bot05", "bot02", "bot09", "bot01"].map((n) => assess(bot(n), "A", alive(2)));
  assert.deepEqual(pickParties(ready, 2, 2).map((p) => p.map((s) => s.bot.name)), [["bot01", "bot02"], ["bot05", "bot09"]], "name order");
  assert.throws(() => pickParties(ready, 3, 2), /need 6 ready characters and the stock has 4: run server\/scripts\/demo-bots.ts/);
});

test("stock: wallets are keypair files the bot client can read, and names follow the wallet", () => {
  const dir = mkdtempSync(join(tmpdir(), "noonfall-stock-"));
  try {
    const stock = Stock.load(dir);
    const [a, b, c, d] = [stock.add(), stock.add(), stock.add(), stock.add()];
    assert.deepEqual([a.name, b.name, d.name], ["bot01", "bot02", "bot04"]);
    assert.deepEqual([a.class, b.class, c.class, d.class], ["vanguard", "striker", "ranger", "vanguard"], "the M1 classes in turn");
    const bytes = JSON.parse(readFileSync(stock.walletFile(a), "utf8")) as number[];
    assert.equal(bytes.length, 64);
    assert.equal(stock.keypair(a).publicKey.toBase58(), a.wallet);
    a.retired = "level 4";
    stock.save();
    const again = Stock.load(dir);
    assert.deepEqual(again.active().map((x) => x.name), ["bot02", "bot03", "bot04"]);
    assert.equal(again.add().name, "bot05", "numbers never come round again");
    assert.deepEqual([characterName(a, 0), characterName(a, 1), characterName(b, 3)], ["Aldric", "Aldric II", "Brenna IV"]);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("the in-memory program outlives its process: exportState and fromState keep every account", async () => {
  const fake = new FakeChain();
  const kp = Keypair.generate();
  fake.airdrop(kp.publicKey, 123n);
  fake.advanceSlots(7);
  fake.advanceClock(99);
  const copy = FakeChain.fromState(JSON.parse(JSON.stringify(fake.exportState())), { programId: fake.programId });
  assert.equal(copy.slot, fake.slot);
  assert.equal(copy.clock, fake.clock);
  assert.ok(copy.authority.equals(fake.authority));
  assert.equal(await copy.balance(kp.publicKey), 123n);
  assert.deepEqual(copy.read("Config", configAddress(fake.programId)), fake.read("Config", configAddress(fake.programId)));
});

// ---------------------------------------------------------------- the flow on the fake chain

/** What the relay and the verifier hand the hooks, without Godot: the lock, then the re-run's result. */
class StubPlayer implements Player {
  rooms: { code: string; rift: number; names: string[]; poolId?: string }[] = [];
  /** Wallets whose next run kills their character. */
  kill = new Set<string>();
  /** Clear ticks by the wallet of the party's first member, for pool parties that clear. */
  clears = new Map<string, number>();
  demo!: Demo;

  async play(api: Api, party: Member[], rift: number, seat?: Seat): Promise<PlayResult> {
    // The first member's bot opens the room (bot_client.gd --create), then the party is seated.
    const room = await openRoom(this.demo, party[0], rift);
    if (seat) await seat(room.code);
    const poolId = roomPool(room.code)?.poolId;
    this.rooms.push({ code: room.code, rift, names: party.map((m) => m.name), poolId });
    const runId = randomBytes(8).toString("hex");
    const characters = party.map((m) => m.asset);
    await beginDescent({ runId, rift, poolId, characters });
    const views = await Promise.all(characters.map((a) => api.must("GET", `/api/characters/${a}`)));
    const clearTick = this.clears.get(party[0].wallet) ?? 0;
    const delvers = party.map((m, slot) => {
      const gained = rift === CAVES && views[slot].level === 1 ? 3 : 0;
      const dies = this.kill.delete(m.wallet);
      return {
        slot, asset: m.asset, xpGained: gained, xp: views[slot].xp + gained, level: levelForXp(views[slot].xp + gained),
        firstKills: gained ? ["goblin", "goblin_slinger", "razorhound"] : [], essences: [], alive: !dies, death: dies ? { tick: 900, cause: "razorhound" } : null,
      };
    });
    await onRunVerified({
      runId, ranks: true, practice: false, poolId, rift, players: party.map((m, slot) => ({ slot, character: m.asset, wallet: m.wallet })),
      outcome: clearTick ? "clear" : "timeout", ticks: clearTick ? clearTick + 900 : 18_000, clearTick, deaths: 0,
      inputHash: randomBytes(32).toString("hex"), stateHash: randomBytes(32).toString("hex"), delvers,
    });
    return { code: room.code, runId, status: "verified", outcome: clearTick ? "clear" : "timeout", ticks: clearTick, chainStatus: "written", exits: party.map(() => 0) };
  }
}

let dir: string;
let demo: Demo;
let player: StubPlayer;
let closeAll: () => Promise<void>;

before(async () => {
  dir = mkdtempSync(join(tmpdir(), "noonfall-demo-"));
  const chain = openFake(dir, { tickMs: 40 });
  const server = await startServer(chain, { dir });
  player = new StubPlayer();
  const lines: string[] = [];
  demo = { chain, server, stock: Stock.load(dir), player, log: (l) => lines.push(l) };
  player.demo = demo;
  closeAll = async () => {
    await server.close();
    chain.close();
  };
});

after(async () => {
  await closeAll();
  rmSync(dir, { recursive: true, force: true });
});

test("demo-bots: a stock of level-2 characters from nothing, through the routes a player uses", async () => {
  const plan = await topUpStock(demo, { target: 4, partySize: 2 });
  assert.equal(plan.ready.length, 4);
  const rows = await statuses(demo);
  assert.deepEqual(rows.map((s) => [s.bot.name, s.need, s.view?.level, s.view?.state]), [
    ["bot01", "ready", 2, "alive"], ["bot02", "ready", 2, "alive"], ["bot03", "ready", 2, "alive"], ["bot04", "ready", 2, "alive"],
  ]);
  assert.deepEqual(player.rooms.map((r) => [r.rift, r.names]), [[CAVES, ["bot01", "bot02"]], [CAVES, ["bot03", "bot04"]]], "levelled in the caves, in parties of two");
  const view = await demo.server.api.must("GET", `/api/characters/${rows[0].asset}`);
  assert.equal(view.name, "Aldric");
  assert.equal(view.class, "vanguard");
  assert.deepEqual(view.firstKills, ["goblin", "goblin_slinger", "razorhound"]);
  for (const r of await fundStock(demo)) assert.ok(r.after >= 200_000_000n, `${r.name} is funded`);
  // The in-memory program is on disk for the next script.
  const saved = FakeChain.fromState(JSON.parse(readFileSync(join(dir, "fake-chain.json"), "utf8")), { programId: demo.chain.adapter.programId });
  assert.ok(saved.read("Character", characterAddress(demo.chain.adapter.programId, new PublicKey(rows[3].asset!))));
  // Running it again with the stock full plays nothing.
  const played = player.rooms.length;
  await topUpStock(demo, { target: 4, partySize: 2 });
  assert.equal(player.rooms.length, played);
});

test("demo-bots: a bot that falls is rolled again and levelled on the next stock run", async () => {
  const rows = await statuses(demo);
  const victim = rows[1];
  player.kill.add(victim.bot.wallet);
  await playParties(demo, [[memberOf(demo, victim)]], CAVES);
  const dead = await demo.server.api.must("GET", `/api/characters/${victim.asset}`);
  assert.equal(dead.state, "dead");
  assert.equal((await statuses(demo))[1].need, "roll");
  const plan = await topUpStock(demo, { target: 4, partySize: 2 });
  assert.equal(plan.ready.length, 4);
  const now = (await statuses(demo))[1];
  assert.notEqual(now.asset, victim.asset, "a new character");
  assert.equal((await demo.server.api.must("GET", `/api/characters/${now.asset}`)).name, "Brenna II");
  const record = (demo.chain.fake!).read("WalletRecord", walletRecordAddress(demo.chain.adapter.programId, new PublicKey(victim.bot.wallet)))!;
  assert.deepEqual([record.characters, record.deaths], [2, 1]);
});

test("demo-parties: a pool with four rival parties, staked, played, settled and paid exactly", async () => {
  const ready = planStock(await statuses(demo), 0).ready;
  const parties = pickParties(ready, 4, 1).map((p) => p.map((s) => memberOf(demo, s)));
  const pool = await openPool(demo, { partySize: 1, entryLamports: 50_000_000n, closesIn: 1035 });
  player.clears.set(parties[2][0].wallet, 5_400);
  player.clears.set(parties[0][0].wallet, 6_000);
  const results = await playParties(demo, parties, 1, { parallel: 4, seat: (party, code) => stakeParty(demo, pool.poolId, party, code) });
  assert.ok(results.every((r) => r.status === "verified"));
  const detail = await demo.server.api.must("GET", `/api/pools/${pool.poolId}`);
  assert.equal(detail.standings.length, 4);
  assert.deepEqual(detail.standings.map((p: any) => p.room).sort(), results.map((r) => r.code).sort(), "each party's room is known (CR-004)");
  assert.deepEqual(player.rooms.slice(-4).map((r) => r.poolId), [pool.poolId, pool.poolId, pool.poolId, pool.poolId], "every room plays the pool");
  assert.ok(await creditedToPool(demo, pool.poolId, parties[0][0]), "the descent was bound to the pool and credited");
  const settled = await settlePool(demo, pool.poolId, { warp: true });
  assert.equal(settled.state, "closed");
  assert.equal(settled.refund, false);
  assert.equal(settled.paid[0].wallet, parties[2][0].wallet, "first place first: the faster clear");
  const line = closeLine(await demo.server.pools.pool(BigInt(pool.poolId)))!;
  assert.deepEqual([line.stakes, line.rake, line.exact, line.refund], [200_000_000n, 20_000_000n, true, false]);
  assert.equal((await settlePool(demo, pool.poolId)).paid.length, 0, "a second settlement pays nobody");
});

test("demo-reset: unlocks a stuck character, settles an open pool, forgets its rooms; a second reset does nothing", async () => {
  const rows = planStock(await statuses(demo), 0).ready;
  const pool = await openPool(demo, { partySize: 1, entryLamports: 10_000_000n, closesIn: 600 });
  const [{ room }] = await seatParties(demo, pool.poolId, [[memberOf(demo, rows[0])]], 1);
  assert.equal(roomPool(room.code)?.poolId, pool.poolId);
  // A run that never came back: the relay locked the party and the process died.
  await beginDescent({ runId: randomBytes(8).toString("hex"), rift: CAVES, characters: [rows[1].asset!] });
  assert.equal((await statuses(demo))[1].need, "locked");
  const report = await resetDemo(demo, { warp: true });
  assert.deepEqual(report.unlocked, [rows[1].bot.name]);
  assert.deepEqual(report.settled.map((s) => [s.poolId, s.state, s.refund]), [[pool.poolId, "closed", true]], "one party of a minimum of four: refunded");
  assert.ok(report.forgotten >= 1);
  assert.equal(roomPool(room.code), undefined, "a new room with the same code is not taken for the settled pool's party");
  assert.equal((await statuses(demo))[1].need, "ready");
  const again = await resetDemo(demo, { warp: true });
  assert.deepEqual([again.unlocked.length, again.settled.length, again.open.length, again.forgotten], [0, 0, 0, 0]);
});

test("demo-reset: a recovery queue that releases the same lock does not interrupt the reset", async () => {
  const [row] = planStock(await statuses(demo), 0).ready;
  await beginDescent({ runId: randomBytes(8).toString("hex"), rift: CAVES, characters: [row.asset!] });
  const adapter = demo.chain.adapter;
  const send = adapter.send.bind(adapter);
  let raced = false;
  adapter.send = async (instructions, options) => {
    if (!raced && decodeInstruction(instructions[0].data)?.def.name === "abandon_descent") {
      raced = true;
      await send(instructions, options);
    }
    return send(instructions, options);
  };
  try {
    const report = await resetDemo(demo, { warp: true });
    assert.equal(raced, true);
    assert.deepEqual(report.unlocked, []);
    assert.equal((await demo.server.svc.view(row.asset!)).state, "alive");
  } finally {
    adapter.send = send;
  }
});
