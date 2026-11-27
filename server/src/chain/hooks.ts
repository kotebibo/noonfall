// The seam between the net lane and the chain lane inside the server (owned by chain).
// index.ts and the verifier call these two functions; the chain lane fills them in.
// Keeping the seam in one small file means neither lane has to edit code of the other.
//
// For now the pools live in memory (pools.ts) and nothing is sent to the chain: the two GET
// routes report what is known, and a verified clear is counted in its pool's standings.
// Entering a pool (POST /api/pools/:id/enter) needs a transaction, which the server co-signs
// (the program refuses an entry or a join without the authority's signature); it is not answered yet.

import type { IncomingMessage, ServerResponse } from "node:http";
import { findPool, listPools, poolDetail, poolSummary, recordClear } from "./pools.ts";

/** What the verifier knows about a finished, verified run. */
export interface VerifiedRun {
  runId: string;
  room: string;
  poolId?: string;
  players: { slot: number; name: string; kit: string; wallet?: string }[];
  outcome: string;
  ticks: number;
  deaths: number;
  inputHash: string;
  stateHash: string;
  seed: string;
}

function sendJson(res: ServerResponse, status: number, body: unknown): true {
  res.writeHead(status, { "content-type": "application/json" });
  res.end(JSON.stringify(body));
  return true;
}

/**
 * Handles requests under /api/pools. Returns true when the request was answered.
 * Answers GET /api/pools (the list, empty until a pool is opened) and GET /api/pools/:id.
 */
export async function handlePoolRequest(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
  if (req.method !== "GET") return false;
  if (url.pathname === "/api/pools") return sendJson(res, 200, listPools().map((pool) => poolSummary(pool)));
  const id = /^\/api\/pools\/(\d+)$/.exec(url.pathname)?.[1];
  if (id === undefined) return false;
  const pool = findPool(id);
  return pool ? sendJson(res, 200, poolDetail(pool)) : sendJson(res, 404, { error: "no such pool" });
}

/**
 * Called once for every run the headless re-run verified. Returns a transaction signature if one
 * was sent. None is sent yet: a clear that belongs to a pool is counted in the in-memory standings.
 */
export async function onRunVerified(run: VerifiedRun): Promise<string | undefined> {
  if (run.poolId === undefined || run.outcome !== "clear") return undefined;
  const wallets = run.players.flatMap((player) => (player.wallet ? [player.wallet] : []));
  recordClear(run.poolId, run.room, { ticks: run.ticks, deaths: run.deaths, inputHash: run.inputHash, stateHash: run.stateHash, wallets });
  return undefined;
}
