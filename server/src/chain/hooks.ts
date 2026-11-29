// The seam between the net lane and the chain lane inside the server (contract C5, owned by
// chain). index.ts and the net lane's descent adapter (server/src/net/descent.ts) call the
// functions exported here; everything behind them lives in server/src/chain/.
//
//   handlePoolRequest(req, res, url)        /api/pools, /api/pools/:id, POST /api/pools/:id/enter
//   handleCharacterRequest(req, res, url)   /api/session, /api/wallets/*, /api/characters/*, /api/guest/fund
//   sessionWallet(req)                      the wallet of a valid session
//   roomPool(code)                          the pool a room's party entered (CR-004)
//   checkCharacter(wallet, asset, band?)    the view of a playable character, or a refusal
//   beginDescent(lock)                      begin_descent for the party; the sheets after it
//   onRunVerified(run)                      post_clear when it ranks, then record_descent
//   onRunVoid(run)                          abandon_descent for every locked character
//   commitBell(bellId, commitment)          commit_bell before the Bell rings (C6 M2, T-067)
//   revealBell(bellId, seed)                reveal_bell from the ring of the next Bell (T-067)
//   buyItemTx(buyer, asset)                 buy_item for a SOL or USDC listing, the buyer signs (P7)
//   reapSeasonBells()                       close_bell for every reapable Bell at a season's end (P7)
//
// The chain is reached through a ChainAdapter (adapter.ts). In production it is built from the
// environment (env.ts); with no NOONFALL_RPC_URL every chain call refuses with 503 and the
// server still runs practice rooms. Tests install a FakeChain with `useChain`.

import { readFileSync } from "node:fs";
import type { IncomingMessage, ServerResponse } from "node:http";
import { join } from "node:path";
import { PublicKey } from "@solana/web3.js";
import { config } from "../config.ts";
import type { Sheet } from "../net/sheets.ts";
import { Web3Adapter, type ChainAdapter } from "./adapter.ts";
import { BellService, reapBells, type ReapResult } from "./bells.ts";
import type { RailName } from "./layout.ts";
import { ChainRefusal, CharacterService, type CharacterServiceOptions, type DescentLock, type RunForChain, type VoidRunForChain } from "./characters.ts";
import { MarketService } from "./market.ts";
import { chainEnv, idlProgramId } from "./env.ts";
import { FakeChain } from "./fake.ts";
import { PoolService, type PoolServiceOptions } from "./pools.ts";
import { PoolSeries } from "./series.ts";
import { GuestPurse, routeCharacters, sendJson } from "./routes.ts";
import { Sessions } from "./sessions.ts";

export type { DescentLock, RunForChain, VoidRunForChain } from "./characters.ts";
/** What the verifier hands over for a verified or rejected run (net's VerifiedRun). */
export type VerifiedRun = RunForChain;

const sessions = new Sessions();
const guest = new GuestPurse();
let service: CharacterService | undefined;
let poolService: PoolService | undefined;
let bellService: BellService | undefined;
let marketService: MarketService | undefined;
let booted = false;
let bootError: string | undefined;

function boot(): void {
  if (booted) return;
  booted = true;
  // NOONFALL_CHAIN=fake (T-192, after lead/m1-local-e2e): the program's in-memory stand-in in this
  // process, its slots and clock moving like a validator's, for local play and as the hosted
  // fallback when devnet misbehaves. Nothing is on chain and a restart forgets every character.
  if (process.env.NOONFALL_CHAIN === "fake") {
    if (process.env.NOONFALL_RPC_URL) {
      bootError = "NOONFALL_CHAIN=fake and NOONFALL_RPC_URL are both set; choose one";
      console.error(`chain: not configured: ${bootError}`);
      return;
    }
    const programId = process.env.NOONFALL_PROGRAM_ID ? new PublicKey(process.env.NOONFALL_PROGRAM_ID) : idlProgramId();
    const fake = new FakeChain({ programId, now: Math.floor(Date.now() / 1000) });
    setInterval(() => {
      fake.advanceSlots(1);
      const now = Math.floor(Date.now() / 1000);
      if (now > fake.clock) fake.advanceClock(now - fake.clock);
    }, 400).unref();
    service = new CharacterService(fake, { log: (m) => console.log(`chain: ${m}`) });
    marketService = new MarketService(service);
    poolService = new PoolService(service, { log: (m) => console.log(`pools: ${m}`) });
    bellService = new BellService(fake);
    service.startCrank(2_000);
    poolService.startSettlement();
    console.log(`chain: the in-memory program (NOONFALL_CHAIN=fake), program ${programId.toBase58()}; local play only, nothing is on chain`);
    return;
  }
  try {
    const env = chainEnv();
    if (!env) return;
    service = new CharacterService(new Web3Adapter({ rpcUrl: env.rpcUrl, programId: env.programId, authority: env.authority, cluster: env.cluster }));
    marketService = new MarketService(service);
    poolService = new PoolService(service);
    bellService = new BellService(service.adapter);
    if (env.crank) service.startCrank();
    if (env.crank) poolService.startSettlement();
    if (env.crank && process.env.NOONFALL_POOL_SERIES === "1") {
      // T-174: the launch schedule of Rift Passes, devnet only; the crank settles what it opens.
      const series = new PoolSeries(poolService);
      const round = () => void series.tick().catch((err) => console.error(`series: ${(err as Error).message}`));
      round();
      setInterval(round, 300_000).unref();
    }
    console.log(`chain: ${env.cluster} at ${env.rpcUrl}, program ${env.programId.toBase58()}, authority ${env.authority.publicKey.toBase58()}`);
  } catch (err) {
    bootError = (err as Error).message;
    console.error(`chain: not configured: ${bootError}`);
  }
}

/** The character service, or a 503 refusal when no chain is configured. */
export function chain(): CharacterService {
  boot();
  if (!service) throw new ChainRefusal(503, `character service unavailable: ${bootError ?? "no chain is configured (set NOONFALL_RPC_URL)"}`);
  return service;
}

/** The pool service, or a 503 refusal when no chain is configured. */
export function pools(): PoolService {
  chain();
  return poolService!;
}

/**
 * Installs a chain (tests install a FakeChain; scripts may install their own adapter). Returns
 * the character service. `undefined` removes it, so every chain call refuses again.
 */
export function useChain(adapter: ChainAdapter | undefined, options: CharacterServiceOptions & { pools?: PoolServiceOptions } = {}): CharacterService | undefined {
  booted = true;
  bootError = undefined;
  service?.stopCrank();
  poolService?.stopSettlement();
  service = adapter ? new CharacterService(adapter, options) : undefined;
  marketService = service ? new MarketService(service) : undefined;
  poolService = service ? new PoolService(service, { log: options.log, ...options.pools }) : undefined;
  bellService = adapter ? new BellService(adapter, { log: options.log }) : undefined;
  return service;
}

/** The Bell service (T-067), or a 503 refusal when no chain is configured. */
export function bells(): BellService {
  chain();
  return bellService!;
}

/** The session store (tests reach it to open sessions without a wallet). */
export function sessionStore(): Sessions {
  return sessions;
}

// ---------------------------------------------------------------- HTTP

/**
 * Handles requests under /api/pools. Returns true when the request was answered. With no chain
 * configured the list is empty and everything else refuses with 503.
 */
export async function handlePoolRequest(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
  if (!service) boot();
  if (!poolService) {
    if (req.method === "GET" && url.pathname === "/api/pools") return sendJson(res, 200, []);
    if (!url.pathname.startsWith("/api/pools/")) return false;
    return sendJson(res, 503, { error: `pool service unavailable: ${bootError ?? "no chain is configured (set NOONFALL_RPC_URL)"}` });
  }
  return poolService.handle(req, res, url);
}

/** Answers /api/session, /api/wallets/* and /api/characters/* (and /api/guest/fund). */
export async function handleCharacterRequest(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
  return routeCharacters(req, res, url, { sessions, service: chain, guest });
}

// ---------------------------------------------------------------- the seam the net lane calls

/** The wallet of the request's session (`authorization: Bearer <session>`), or undefined. */
export function sessionWallet(req: IncomingMessage): string | undefined {
  return sessions.walletOf(req);
}

/** The pool a room's party entered, for the band check at admission and the lock (CR-004). */
export function roomPool(code: string): { poolId: string; band: number; partyId: string } | undefined {
  if (!service) boot();
  return poolService?.roomPool(code);
}

/** The C5 view if `wallet` owns a playable character (in `band` when given); a refusal otherwise. */
export async function checkCharacter(wallet: string, asset: string, band?: number) {
  return chain().checkCharacter(wallet, asset, band) as Promise<{ asset: string; owner: string; state: "alive"; level: number; sheet: Sheet } & Record<string, unknown>>;
}

/** Locks every character with begin_descent before `start`; the sheets read after the lock. */
export async function beginDescent(lock: DescentLock): Promise<Sheet[]> {
  return chain().beginDescent(lock);
}

/** For a verified or rejected run: post_clear when it ranks, then record_descent per delver. */
export async function onRunVerified(run: RunForChain, actions?: Record<string, unknown[]>): Promise<string[]> {
  if (run.practice) return [];
  const svc = chain();
  return svc.onRunVerified({ ...run, actions: actions ?? run.actions }, () => svc.clearInstruction(run));
}

/** For a void run: abandon_descent for every character the run still holds. */
export async function onRunVoid(run: VoidRunForChain): Promise<string[]> {
  if (run.practice) return [];
  return chain().onRunVoid(run);
}

export async function releaseItem(asset: string, toWallet: string): Promise<string> {
  return chain().releaseItem(asset, toWallet);
}

export async function burnItem(asset: string, returnTo: string): Promise<string> {
  return chain().burnItem(asset, returnTo);
}

export async function ownerBurnTx(owner: string, asset: string, why: "salvage" | "assay"): Promise<string> {
  return chain().ownerBurnTx(owner, asset, why);
}

/**
 * `commit_bell` for Bell `bellId` (C6 M2, C12): `commitment` is SHA-256(bell seed), 32 bytes.
 * Net's seed scheduler calls it no later than the ring of the Bell before. Resolves with the
 * signature, also for a Bell already holding this commitment; refuses once the Bell has rung.
 */
export async function commitBell(bellId: number, commitment: Uint8Array): Promise<string> {
  return bells().commit(bellId, commitment);
}

/**
 * `reveal_bell` for Bell `bellId` (C6 M2, C12): `seed` is the bell seed, 32 bytes, from
 * `bellId × 1,800 + 1,800`. Resolves with the signature, also for a Bell already revealed.
 */
export async function revealBell(bellId: number, seed: Uint8Array): Promise<string> {
  return bells().reveal(bellId, seed);
}

/** C5 M4 (T-171): record_lord_first for the world's first writ kill of a lord; a retry reads as done. */
export async function recordLordFirst(lord: number, bell: number, inputHash: string, characters: string[]): Promise<string> {
  return chain().recordLordFirst(lord, bell, inputHash, characters);
}

/** `GET /api/lords/:id/first` (C5 M4): the LordFirst record by lords.json id, or 404. */
export async function handleLordRequest(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
  const parts = url.pathname.split("/").filter(Boolean);
  if (req.method !== "GET" || parts.length !== 4 || parts[1] !== "lords" || parts[3] !== "first") return false;
  const lords = JSON.parse(readFileSync(join(config.gameDir, "data", "lords.json"), "utf8")) as Record<string, { number?: number }>;
  const number = lords[parts[2]]?.number ?? (/^\d+$/.test(parts[2]) ? Number(parts[2]) : undefined);
  if (number === undefined) return sendJson(res, 404, { error: "no such lord" });
  try {
    const record = await chain().lordFirst(number);
    return record ? sendJson(res, 200, record) : sendJson(res, 404, { error: "no world-first kill of this lord yet" });
  } catch (err) {
    const status = (err as { status?: unknown }).status;
    return sendJson(res, typeof status === "number" ? status : 500, { error: (err as Error).message });
  }
}

/** C20 (T-167): the Last Gift desk's transaction, signed by the authority, for the owner to sign. */
export async function lastGiftTx(owner: string, asset: string, slot: number): Promise<string> {
  return chain().lastGiftTx(owner, asset, slot);
}

/** C20 (T-163): a race hall's paid step, after the ledger's debit; idempotent by `key`. */
export async function writeBloodline(asset: string, op: number, arg: number, key: string): Promise<string> {
  return chain().writeBloodline(asset, op, arg, key);
}

export async function deleteEssence(asset: string, slot: number, key: string): Promise<string> {
  return chain().deleteEssence(asset, slot, key);
}

export async function cureCurses(asset: string, stacks: number, key: string): Promise<string> {
  return chain().cureCurses(asset, stacks, key);
}

export async function recordTithe(asset: string, year: number, amount: number, deferred: boolean): Promise<string> {
  return chain().recordTithe(asset, year, amount, deferred);
}

export async function condemn(asset: string): Promise<string> {
  return chain().condemn(asset);
}

// A configured server starts its reveal sweep with the process.
if (process.env.NOONFALL_RPC_URL || process.env.NOONFALL_CHAIN === "fake") boot();

export async function listItemTx(owner: string, asset: string, character: string, price: number, listingId: string, rail: RailName = "shards"): Promise<string> {
  chain();
  return marketService!.listItemTx(owner, asset, character, price, listingId, rail);
}
/** P7: the buyer's buy_item for a SOL or USDC listing, for the buyer's wallet to sign. */
export async function buyItemTx(buyerWallet: string, asset: string): Promise<{ transaction: string; rail: RailName; price: string; fee: string }> {
  chain();
  return marketService!.buyItemTx(buyerWallet, asset);
}
/** P7: the season's Bell reaping, close_bell for every reapable Bell (idempotent). */
export async function reapSeasonBells(): Promise<ReapResult> {
  return reapBells(bells(), await chain().features());
}
export async function settleSale(asset: string, buyerWallet: string, listingId: string): Promise<string> {
  chain();
  return marketService!.settleSale(asset, buyerWallet, listingId);
}
export async function delist(asset: string): Promise<string> {
  chain();
  return marketService!.delist(asset);
}
export async function itemState(asset: string): Promise<{ owner: string; listed: boolean } | null> {
  chain();
  return marketService!.itemState(asset);
}
