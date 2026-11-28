// The HTTP side of the city (contract C5 as amended for M3): which paths index.ts hands to the
// city, the reply helpers, and the common rules of every POST (C15): the session of the wallet
// that owns the character, a living character not in a descent unless the route says otherwise,
// and `"request": "<uuid v4>"`, its ledger key. A replayed request returns its first answer and
// writes nothing (C14 rule 1).

import type { IncomingMessage, ServerResponse } from "node:http";
import type { Database } from "../db/db.ts";
import { CityError, refuse } from "./errors.ts";
import { cityHooks, type CityCharacter } from "./hooks.ts";

/** The sub-paths of /api/characters/:asset/ the city answers (C5 M3); the rest go to the chain. */
export const CHARACTER_PATHS = new Set(["shards", "city", "loadout", "buy", "sell", "appraise", "search", "repair", "salvage", "vault", "heirloom", "inheritance", "finds", "temple", "race", "guild", "tithe", "market"]);

/** True for a path index.ts hands to the city. `parts` are the path's segments after the host. */
export function isCityPath(parts: string[]): boolean {
  const [api, resource, id, action] = parts;
  if (api !== "api") return false;
  if (resource === "city" || resource === "market" || resource === "economy") return true;
  if (resource === "rooms" && (action === "tether" || action === "writ") && parts.length === 4) return true;
  // The Guild's lord schedule (C15 M4); /api/lords/:id/first is the chain's (C5 M4).
  if (resource === "lords" && parts.length === 2) return true;
  if (resource === "characters" && id && action) {
    const sub = action.split("?")[0];
    return CHARACTER_PATHS.has(sub) || sub.startsWith("inheritance") || sub.startsWith("tithe") || sub.startsWith("market");
  }
  return false;
}

export function reply(res: ServerResponse, status: number, body: unknown): void {
  res.writeHead(status, { "content-type": "application/json", "cache-control": "no-store", "x-content-type-options": "nosniff" });
  res.end(JSON.stringify(body));
}

export function replyError(res: ServerResponse, err: CityError): void {
  reply(res, err.status, err.body());
}

const UUID_V4 = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

/** The body's request uuid (C15), lower-cased; 400 without one. */
export function requestId(body: Record<string, unknown>): string {
  const request = body.request;
  if (typeof request !== "string" || !UUID_V4.test(request)) throw refuse.bad('the body needs "request": a uuid v4');
  return request.toLowerCase();
}

export interface Actor {
  wallet: string;
  character: CityCharacter;
  /** The request's ledger key, req:<asset>:<request> (C14). */
  key: string;
  request: string;
}

export interface ActOptions {
  /** The route works on a character in a descent (C14 rule 6 lets settlement credit it, not a service debit it). */
  inDescent?: boolean;
  /** The route works on a dead character (an heir's redemption reads the dead one, not this). */
  dead?: boolean;
  /** The route takes no request id (a free, naturally idempotent action such as PUT loadout). */
  noRequest?: boolean;
}

/** The wallet behind the request's session, or 401. */
export function sessionWalletOf(req: IncomingMessage): string {
  const wallet = cityHooks().sessionWallet(req);
  if (!wallet) throw refuse.session();
  return wallet;
}

/** The character, owned by the session's wallet, in a state the route allows. */
export async function actor(req: IncomingMessage, asset: string, body: Record<string, unknown>, options: ActOptions = {}): Promise<Actor> {
  const wallet = sessionWalletOf(req);
  const request = options.noRequest ? "" : requestId(body);
  const character = await cityHooks().character(asset);
  if (!character) throw refuse.unknown("no such character");
  if (character.owner !== wallet) throw refuse.notOwner();
  if (character.state === "dead" && !options.dead) throw refuse.dead();
  if (character.state === "descent" && !options.inDescent) throw refuse.inDescent();
  if ((character.state === "rolled" || character.state === "dealt") && !options.dead) throw new CityError(409, "not_ready", "the character has not chosen its class");
  return { wallet, character, request, key: request ? `req:${asset}:${request}` : "" };
}

/** The first answer of a request already done, or undefined. */
export function replayed(db: Database, key: string): { status: number; body: unknown } | undefined {
  if (!key) return undefined;
  const row = db.prepare("SELECT status, response FROM city_requests WHERE key = ?").get(key) as { status: number; response: string } | undefined;
  return row ? { status: row.status, body: JSON.parse(row.response) } : undefined;
}

/** Records a request's answer, inside the transaction of its writes. */
export function remember(db: Database, key: string, status: number, body: unknown, nowMs: number): void {
  if (!key) return;
  db.prepare("INSERT OR IGNORE INTO city_requests (key, status, response, ts) VALUES (?, ?, ?, ?)").run(key, status, JSON.stringify(body), Math.floor(nowMs / 1000));
}

/** A whole number in [min, max], or 400. */
export function int(value: unknown, name: string, min = 1, max = Number.MAX_SAFE_INTEGER): number {
  if (typeof value !== "number" || !Number.isSafeInteger(value) || value < min || value > max) throw refuse.bad(`${name} is a whole number from ${min} to ${max}`);
  return value;
}

export function str(value: unknown, name: string): string {
  if (typeof value !== "string" || !value) throw refuse.bad(`${name} is required`);
  return value;
}
