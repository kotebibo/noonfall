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
//
// The chain is reached through a ChainAdapter (adapter.ts). In production it is built from the
// environment (env.ts); with no NOONFALL_RPC_URL every chain call refuses with 503 and the
// server still runs practice rooms. Tests install a FakeChain with `useChain`. For local play
// without a validator, NOONFALL_CHAIN=fake runs the same FakeChain in the server process, with
// the /api/dev/ routes of dev.ts for wallets and scripts (never on a configured cluster).

import type { IncomingMessage, ServerResponse } from "node:http";
import type { Sheet } from "../net/sheets.ts";
import { Web3Adapter, type ChainAdapter } from "./adapter.ts";
import { DevChain } from "./dev.ts";
import { FakeChain, type FakeState } from "./fake.ts";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { config } from "../config.ts";
import { ChainRefusal, CharacterService, type CharacterServiceOptions, type DescentLock, type RunForChain, type VoidRunForChain } from "./characters.ts";
import { chainEnv, idlProgramId } from "./env.ts";
import { PoolService, type PoolServiceOptions } from "./pools.ts";
import { GuestPurse, routeCharacters, sendJson } from "./routes.ts";
import { Sessions } from "./sessions.ts";

export type { DescentLock, RunForChain, VoidRunForChain } from "./characters.ts";
/** What the verifier hands over for a verified or rejected run (net's VerifiedRun). */
export type VerifiedRun = RunForChain;

const sessions = new Sessions();
const guest = new GuestPurse();
let service: CharacterService | undefined;
let poolService: PoolService | undefined;
let booted = false;
let bootError: string | undefined;
let dev: DevChain | undefined;

function boot(): void {
  if (booted) return;
  booted = true;
  try {
    if (process.env.NOONFALL_CHAIN === "fake") return bootFake();
    const env = chainEnv();
    if (!env) return;
    service = new CharacterService(new Web3Adapter({ rpcUrl: env.rpcUrl, programId: env.programId, authority: env.authority, cluster: env.cluster }));
    poolService = new PoolService(service);
    if (env.crank) service.startCrank();
    if (env.crank) poolService.startSettlement();
    console.log(`chain: ${env.cluster} at ${env.rpcUrl}, program ${env.programId.toBase58()}, authority ${env.authority.publicKey.toBase58()}`);
  } catch (err) {
    bootError = (err as Error).message;
    console.error(`chain: not configured: ${bootError}`);
  }
}

/** NOONFALL_CHAIN=fake: the program's in-memory stand-in, its slots moving like a validator's. */
function bootFake(): void {
  if (process.env.NOONFALL_RPC_URL) throw new Error("NOONFALL_CHAIN=fake and NOONFALL_RPC_URL are both set; choose one");
  const stateFile = join(config.dataDir, "chain", "fake-chain.json");
  const kept = existsSync(stateFile) ? (JSON.parse(readFileSync(stateFile, "utf8")) as FakeState) : undefined;
  const fake = kept ? FakeChain.fromState(kept, { programId: idlProgramId() }) : new FakeChain({ programId: idlProgramId() });
  service = new CharacterService(fake, { log: (m) => console.log(`chain: ${m}`) });
  poolService = new PoolService(service, { log: (m) => console.log(`pools: ${m}`) });
  dev = new DevChain(fake, () => poolService!, stateFile);
  service.startCrank();
  poolService.startSettlement();
  console.log(`chain: the in-memory program (NOONFALL_CHAIN=fake), program ${fake.programId.toBase58()}, authority ${fake.authority.toBase58()}; local play only, ${kept ? `${kept.accounts.length} accounts kept from ${stateFile}` : `kept in ${stateFile}`}`);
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
  poolService = service ? new PoolService(service, { log: options.log, ...options.pools }) : undefined;
  return service;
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

/** Answers /api/dev/* when the server runs the in-memory chain (NOONFALL_CHAIN=fake); false otherwise. */
export async function handleDevRequest(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
  if (!service) boot();
  if (!dev) return false;
  try {
    return await dev.handle(req, res, url);
  } catch (err) {
    const status = (err as { status?: unknown }).status;
    return sendJson(res, typeof status === "number" ? status : 500, { error: (err as Error).message });
  }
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
export async function onRunVerified(run: RunForChain): Promise<string[]> {
  if (run.practice) return [];
  const svc = chain();
  return svc.onRunVerified(run, () => svc.clearInstruction(run));
}

/** For a void run: abandon_descent for every character the run still holds. */
export async function onRunVoid(run: VoidRunForChain): Promise<string[]> {
  if (run.practice) return [];
  return chain().onRunVoid(run);
}

// A configured server starts its reveal sweep with the process.
if (process.env.NOONFALL_RPC_URL || process.env.NOONFALL_CHAIN === "fake") boot();
