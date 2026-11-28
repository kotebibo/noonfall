// Net-side adapter to the chain seam. The chain lane owns server/src/chain/hooks.ts and the
// shape of its exports; net never edits that file. This adapter translates between the two:
//   - it defines the interface the net lane calls (ChainSeam below),
//   - it provides a fail-closed default seam, and
//   - it reads every chain export the net lane needs *only when it exists*, so a redesign that
//     adds hooks to chain/hooks.ts lights up here without an edit in net code.
//
// Tests inject their own seam (setChainSeam) and the Baseline sheets they want behind it; the
// production path never silently falls back to a fixture or a placeholder write.

import type { IncomingMessage, ServerResponse } from "node:http";
import * as chainHooks from "../chain/hooks.ts";
import type { Sheet } from "./sheets.ts";

/** What the verifier reports when it cannot replay the log (a void run). Net-side shape. */
export interface VoidRun {
  runId: string;
  room: string;
  practice: boolean;
  poolId?: string;
  /** The rift of a rift run; 0 for a Bell descent. */
  rift: number;
  /** The Bell of a Bell descent (C5 as amended for M2); 0 or absent for a rift run. */
  bell?: number;
  /** The entry floor of a Bell descent; absent for a rift run. */
  floor?: number;
  players: { slot: number; character: string; wallet: string }[];
  reason: string;
}

/** What the verifier reports for a verified or rejected run. Net-side shape. */
export interface VerifiedRun {
  runId: string;
  room: string;
  /** True for a run that ranks in a pool; a rejected run does not. */
  ranks: boolean;
  practice: boolean;
  poolId?: string;
  /** The rift of a rift run; 0 for a Bell descent. */
  rift: number;
  /** The Bell entered (C5 as amended for M2): 0 for a rift run. */
  bell: number;
  /** The Bell tick at which the relay sent `start`; 0 for a rift run. */
  bellOffset: number;
  /** The deepest floor reached (the result's `floor`), or 0 for a rift run. */
  floor: number;
  players: { slot: number; name: string; character: string; wallet: string }[];
  sheets: Sheet[];
  outcome: string;
  ticks: number;
  /** The tick the warden fell, 0 if it did not (contract C1). */
  clearTick: number;
  deaths: number;
  inputHash: string;
  stateHash: string;
  seed: string;
  delvers?: unknown[];
  items?: unknown[];
  /** Each delver's item actions from the city's settlement (C5 M3, C11, C16), by character asset; absent when none. */
  actions?: Record<string, unknown[]>;
}

/** Legacy alias kept so existing test helpers still compile. */
export type VerifiedRunNet = VerifiedRun;

/** The view checkCharacter returns when the character is playable. Subset of C5's character view. */
export interface CharacterView {
  asset: string;
  owner: string;
  state: "rolled" | "dealt" | "alive" | "descent" | "dead";
  level: number;
  sheet: Sheet;
}

/** The lock the relay places on every character before it sends `start` (contract C5). */
export interface DescentLock {
  runId: string;
  /** A rift run's rift; absent for a Bell descent, which passes `bell` and `floor` (C5 as amended for M2). */
  rift?: number;
  bell?: number;
  floor?: number;
  poolId?: string;
  practice: boolean;
  characters: string[];
}

/** A refusal with its HTTP status. */
export class ChainError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

/**
 * The shape the net lane calls. Each method is async so a seam can reach the program. A
 * default seam below fails closed for anything the chain lane has not wired up yet.
 */
export interface ChainSeam {
  /** The wallet of a valid session, or undefined when the request has none. */
  sessionWallet(req: IncomingMessage): string | undefined;
  /** The view if `wallet` owns `asset` and it is playable in `band`; throws ChainError otherwise. */
  checkCharacter(wallet: string, asset: string, band?: number): Promise<CharacterView>;
  /** Before `start`: locks every character with begin_descent. Returns the sheets in slot order. */
  beginDescent(lock: DescentLock): Promise<Sheet[]>;
  /**
   * For a verified or rejected run. Returns the transaction signatures sent (empty when none).
   * `actions` are each delver's item actions from settleRun (C5 M3); the chain writes them in
   * its record_descent (T-096).
   */
  onRunVerified(run: VerifiedRun, actions?: Record<string, unknown[]>): Promise<string[]>;
  /** For a void run. Returns the transaction signatures sent (empty when none). */
  onRunVoid(run: VoidRun): Promise<string[]>;
  /** The pool a room's party staked in, or undefined outside a pool (CR-004). Optional for test seams. */
  roomPool?(code: string): { poolId: string; band: number; partyId: string } | undefined;
  /** commit_bell for a Bell's commitment (32 bytes), no later than the ring of the Bell before (C5 as amended for M2, T-067). */
  commitBell?(bellId: number, commitment: Uint8Array): Promise<string>;
  /** reveal_bell with the Bell's seed (32 bytes), at its reveal time (T-067). */
  revealBell?(bellId: number, seed: Uint8Array): Promise<string>;
}

// These exports arrive with T-035. Keep admission closed while the chain module
// only supplies the original pool API.
type ChainRouter = (req: IncomingMessage, res: ServerResponse, url: URL) => Promise<boolean>;
const hooks = chainHooks as unknown as Partial<ChainSeam> & {
  handleCharacterRequest?: ChainRouter;
  /** Local play on the in-memory chain (NOONFALL_CHAIN=fake); absent before T-035 merges. */
  handleDevRequest?: ChainRouter;
};

export async function routeCharacterRequest(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
  if (!hooks.handleCharacterRequest) throw new ChainError(503, "character service unavailable");
  return hooks.handleCharacterRequest(req, res, url);
}

/** /api/dev/*: answered only by a chain module that has the local-play routes; otherwise a 404. */
/**
 * The chain's lord routes (C5 M4 `GET /api/lords/:id/first`, T-134), when chain/hooks.ts
 * exports `handleLordRequest`; until then 503, not yet available.
 */
export async function routeLordRequest(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
  const handle = (chainHooks as unknown as { handleLordRequest?: (req: IncomingMessage, res: ServerResponse, url: URL) => Promise<boolean> }).handleLordRequest;
  if (!handle) throw new ChainError(503, "not yet available: the lord records arrive with the chain's T-134");
  return handle(req, res, url);
}

export async function routeDevRequest(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
  return hooks.handleDevRequest ? hooks.handleDevRequest(req, res, url) : false;
}

function requireHook<K extends keyof ChainSeam>(name: K): ChainSeam[K] {
  const hook = hooks[name];
  if (!hook) throw new ChainError(503, "character service unavailable");
  return hook;
}

export const defaultSeam: ChainSeam = {
  sessionWallet: (req) => hooks.sessionWallet?.(req),
  checkCharacter: (wallet, asset, band) => requireHook("checkCharacter")(wallet, asset, band),
  beginDescent(lock) {
    requireHook("onRunVoid");
    requireHook("onRunVerified");
    return requireHook("beginDescent")(lock);
  },
  onRunVerified(run, actions) {
    requireHook("onRunVoid");
    return requireHook("onRunVerified")(run, actions ?? run.actions ?? {});
  },
  onRunVoid: (run) => requireHook("onRunVoid")(run),
  roomPool: (code) => hooks.roomPool?.(code),
};

// The Bell hooks (T-067) light up when chain/hooks.ts exports them; until then the scheduler
// publishes commitments and seeds over HTTP only.
if (hooks.commitBell) defaultSeam.commitBell = (bellId, commitment) => hooks.commitBell!(bellId, commitment);
if (hooks.revealBell) defaultSeam.revealBell = (bellId, seed) => hooks.revealBell!(bellId, seed);

let current: ChainSeam = defaultSeam;

/** The seam in use. */
export function seam(): ChainSeam {
  return current;
}

/** Replaces the seam. Tests use this to inject fixtures (Baseline sheets); the chain lane will too. */
export function setChainSeam(next: ChainSeam): void {
  current = next;
}

/** Restores the default seam. Tests call this in teardown. */
export function resetChainSeam(): void {
  current = defaultSeam;
}
