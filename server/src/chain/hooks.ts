// The seam between the net lane and the chain lane inside the server (contract C5, owned by
// chain). index.ts and the net lane's descent adapter (server/src/net/descent.ts) call the
// functions exported here; everything behind them lives in server/src/chain/.
//
//   handlePoolRequest(req, res, url)        /api/pools
//   handleCharacterRequest(req, res, url)   /api/session, /api/wallets/*, /api/characters/*
//   sessionWallet(req)                      the wallet of a valid session
//   checkCharacter(wallet, asset, band?)    the view of a playable character, or a refusal
//   beginDescent(lock)                      begin_descent for the party; the sheets after it
//   onRunVerified(run)                      post_clear when it ranks, then record_descent
//   onRunVoid(run)                          abandon_descent for every locked character
//
// The chain is reached through a ChainAdapter (adapter.ts). In production it is built from the
// environment (env.ts); with no NOONFALL_RPC_URL every chain call refuses with 503 and the
// server still runs practice rooms. Tests install a FakeChain with `useChain`.

import type { IncomingMessage, ServerResponse } from "node:http";
import type { Sheet } from "../net/sheets.ts";
import { Web3Adapter, type ChainAdapter } from "./adapter.ts";
import { ChainRefusal, CharacterService, type CharacterServiceOptions, type DescentLock, type RunForChain, type VoidRunForChain } from "./characters.ts";
import { chainEnv } from "./env.ts";
import { findPool, listPools, poolDetail, poolSummary } from "./pools.ts";
import { GuestPurse, routeCharacters, sendJson } from "./routes.ts";
import { Sessions } from "./sessions.ts";

export type { DescentLock, RunForChain, VoidRunForChain } from "./characters.ts";
/** What the verifier hands over for a verified or rejected run (net's VerifiedRun). */
export type VerifiedRun = RunForChain;

const sessions = new Sessions();
const guest = new GuestPurse();
let service: CharacterService | undefined;
let booted = false;
let bootError: string | undefined;

function boot(): void {
  if (booted) return;
  booted = true;
  try {
    const env = chainEnv();
    if (!env) return;
    service = new CharacterService(new Web3Adapter({ rpcUrl: env.rpcUrl, programId: env.programId, authority: env.authority, cluster: env.cluster }));
    if (env.crank) service.startCrank();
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

/**
 * Installs a chain (tests install a FakeChain; scripts may install their own adapter). Returns
 * the service. `undefined` removes it, so every chain call refuses again.
 */
export function useChain(adapter: ChainAdapter | undefined, options: CharacterServiceOptions = {}): CharacterService | undefined {
  booted = true;
  bootError = undefined;
  service?.stopCrank();
  service = adapter ? new CharacterService(adapter, options) : undefined;
  return service;
}

/** The session store (tests reach it to open sessions without a wallet). */
export function sessionStore(): Sessions {
  return sessions;
}

// ---------------------------------------------------------------- HTTP

/**
 * Handles requests under /api/pools. Returns true when the request was answered.
 * Answers GET /api/pools (the list) and GET /api/pools/:id.
 */
export async function handlePoolRequest(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
  if (req.method !== "GET") return false;
  if (url.pathname === "/api/pools") return sendJson(res, 200, listPools().map((pool) => poolSummary(pool)));
  const id = /^\/api\/pools\/(\d+)$/.exec(url.pathname)?.[1];
  if (id === undefined) return false;
  const pool = findPool(id);
  return pool ? sendJson(res, 200, poolDetail(pool)) : sendJson(res, 404, { error: "no such pool" });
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
if (process.env.NOONFALL_RPC_URL) boot();
