// Dunmarrow's server side (contracts C14 to C19): the city that a character lives in between
// Bells. Every city action is one server transaction outside the simulation, written through the
// ledger (C14); none happens during a descent and none changes a result. This module holds the
// services together and answers the city's routes, which index.ts hands it (C5 as amended for M3).

import type { IncomingMessage, ServerResponse } from "node:http";
import type { Database } from "../db/db.ts";
import { CityError } from "./errors.ts";
import { replayed, reply, replyError, remember } from "./http.ts";
import { Ledger, shardsView, WEEK_BELLS } from "./ledger.ts";
import { LEVER_ORDER, LEVERS_PULLED } from "./prices.ts";

export interface CityOptions {
  db: Database;
  ledger: Ledger;
  /** Unix milliseconds. */
  wall?: () => number;
  /** index.ts's JSON body reader, with its size limit. */
  readBody: (req: IncomingMessage) => Promise<Record<string, unknown>>;
}

/** One route's answer. */
export interface Reply {
  status: number;
  body: unknown;
}

export type Handler = (req: IncomingMessage, url: URL, parts: string[]) => Promise<Reply | undefined>;

export class City {
  db: Database;
  ledger: Ledger;
  wall: () => number;
  readBody: (req: IncomingMessage) => Promise<Record<string, unknown>>;
  /** Route handlers, tried in order; each answers undefined for a path that is not its own. */
  #handlers: Handler[] = [];
  /** Requests under way, by key: a duplicate sent before the first finishes waits for its answer. */
  #inflight = new Map<string, Promise<Reply>>();

  constructor(options: CityOptions) {
    this.db = options.db;
    this.ledger = options.ledger;
    this.wall = options.wall ?? Date.now;
    this.readBody = options.readBody;
    this.route(async (req, url, parts) => this.#ledgerRoutes(req, url, parts));
  }

  /** The current Bell. */
  bell(): number {
    return this.ledger.bell();
  }

  /** Adds a route handler (each service registers its own). */
  route(handler: Handler): void {
    this.#handlers.push(handler);
  }

  /** Answers a city path; false when no service owns it. */
  async handle(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
    const parts = url.pathname.split("/").filter(Boolean);
    try {
      for (const handler of this.#handlers) {
        const answer = await handler(req, url, parts);
        if (answer) {
          reply(res, answer.status, answer.body);
          return true;
        }
      }
      return false;
    } catch (err) {
      if (err instanceof CityError) {
        replyError(res, err);
        return true;
      }
      const status = (err as { status?: unknown }).status;
      if (typeof status === "number") {
        reply(res, status, { error: (err as { code?: string }).code ?? "refused", message: (err as Error).message });
        return true;
      }
      throw err;
    }
  }

  /**
   * Runs a client action once per request key (C14 rule 1): a replay returns the first answer, a
   * duplicate arriving while the first is under way waits for it, and only a success is kept.
   * `fn` writes its entries and tables itself, in its own transactions, and returns the answer;
   * the answer is recorded with `remember` once it is final.
   */
  async once(key: string, fn: () => Promise<Reply> | Reply): Promise<Reply> {
    const done = replayed(this.db, key);
    if (done) return done;
    const running = this.#inflight.get(key);
    if (running) return running;
    const job = (async () => {
      const answer = await fn();
      if (answer.status < 300) remember(this.db, key, answer.status, answer.body, this.wall());
      return answer;
    })();
    if (key) this.#inflight.set(key, job);
    try {
      return await job;
    } finally {
      this.#inflight.delete(key);
    }
  }

  /** The week a Bell belongs to (C14). */
  static weekOf(bell: number): number {
    return Math.floor(bell / WEEK_BELLS);
  }

  async #ledgerRoutes(req: IncomingMessage, url: URL, parts: string[]): Promise<Reply | undefined> {
    const [, resource, id, action] = parts;
    // The balance and its entries (C5 M2, C14), paged with ?before=<id>&limit=50.
    if (req.method === "GET" && resource === "characters" && action === "shards" && parts.length === 4) {
      const before = Number(url.searchParams.get("before") ?? NaN);
      const limit = Number(url.searchParams.get("limit") ?? NaN);
      return { status: 200, body: shardsView(this.ledger, id, { before: Number.isSafeInteger(before) ? before : undefined, limit: Number.isSafeInteger(limit) ? limit : undefined }) };
    }
    // The weekly report (C14): a week by number, or the last closed week.
    if (req.method === "GET" && resource === "economy" && id === "week" && parts.length <= 4) {
      const current = City.weekOf(this.bell());
      const week = parts.length === 3 ? current - 1 : /^\d{1,9}$/.test(action) ? Number(action) : NaN;
      if (!Number.isSafeInteger(week) || week < 0) throw new CityError(400, "bad_request", "a week is a whole number");
      if (week > current) throw new CityError(404, "unknown", "that week has not begun");
      return { status: 200, body: { ...this.ledger.weekReport(week, { order: LEVER_ORDER, pulled: LEVERS_PULLED }), closed: week < current } };
    }
    return undefined;
  }
}
