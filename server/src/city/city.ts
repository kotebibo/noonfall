// Dunmarrow's server side (contracts C14 to C19): the city that a character lives in between
// Bells. Every city action is one server transaction outside the simulation, written through the
// ledger (C14); none happens during a descent and none changes a result. This module holds the
// services together and answers the city's routes, which index.ts hands it (C5 as amended for M3).

import { MINT_NEEDS } from "./items.ts";
import type { IncomingMessage, ServerResponse } from "node:http";
import { transaction, type Database } from "../db/db.ts";
import type { Sheet } from "../net/sheets.ts";
import { audit, type SheetItem } from "./audit.ts";
import { data } from "./catalog.ts";
import { CityError, refuse } from "./errors.ts";
import { cityHooks, type CityCharacter } from "./hooks.ts";
import { actor, replayed, reply, replyError, remember, type ActOptions, type Actor } from "./http.ts";
import { Ledger, shardsView, WEEK_BELLS } from "./ledger.ts";
import { sheetItems } from "./loadout.ts";
import { LEVER_ORDER, LEVERS_PULLED, modified, priceAt } from "./prices.ts";
import { Registry, rowView } from "./registry.ts";
import { CityStore, keyOf, type CityRow } from "./state.ts";
import type { Bank } from "./bank.ts";
import type { Items } from "./items.ts";
import type { Tithes } from "./tithe.ts";
import type { Market } from "./market.ts";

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

/** What settleRun receives from the verifier: a judged run that is not practice (C15 "at the verdict"). */
export interface SettleRun {
  runId: string;
  status: "verified" | "rejected";
  bell: number;
  rift: number;
  poolId?: string;
  players: { slot: number; character: string; wallet: string }[];
  sheets: Sheet[];
  delvers?: unknown[];
  items?: unknown[];
  /** The log's input hash (C3), for the world's first lord kills (C5 M4). */
  inputHash?: string;
  /** The result's floor lords (C1 M4): `[{lord, riseTick, killTick, writ, tolls}]`. */
  lords?: unknown[];
}

/** One delver's C11 entry as the city reads it. */
export interface DelverOut {
  slot: number;
  asset: string;
  alive: boolean;
  shards?: number;
  goods?: { id: string; count: number }[];
  death?: { tick: number; cause: string } | null;
}

/** The item actions settleRun hands to onRunVerified, by character asset (C11, C16; T-093). */
export type ItemActions = Record<string, unknown[]>;

/** One step of the settlement, run in order inside the settlement's transaction. */
export type Settler = (run: SettleRun, delvers: DelverOut[], actions: ItemActions) => void;

/** A part of the city state another service adds (heir, finds, inheritance, the Tithe). */
export type StatePart = (row: CityRow) => Record<string, unknown>;

export class City {
  db: Database;
  ledger: Ledger;
  store: CityStore;
  registry: Registry;
  wall: () => number;
  readBody: (req: IncomingMessage) => Promise<Record<string, unknown>>;
  /** Route handlers, tried in order; each answers undefined for a path that is not its own. */
  #handlers: Handler[] = [];
  /** Requests under way, by key: a duplicate sent before the first finishes waits for its answer. */
  #inflight = new Map<string, Promise<Reply>>();
  #settlers: Settler[] = [];
  #parts: StatePart[] = [];
  /** The bank (T-090), once installed. */
  bank?: Bank;
  /** The registry's service (T-093), once installed. */
  items?: Items;
  /** The Tithe desk (T-092), once installed. */
  tithes?: Tithes;
  /** The market (T-094), once installed. */
  market?: Market;
  /** The market's share of the chain's item events (C17), once installed. */
  onItemEvent?: (e: { kind: string; asset: string; [k: string]: unknown }) => void;
  #after: (() => Promise<void>)[] = [];
  /** A kind's last 20 sales and the board's lowest asks, for the Assay House's search (C15, C17); the market sets it. */
  searchOf: (id: string) => { sales: unknown[]; asks: unknown[] } = () => ({ sales: [], asks: [] });

  constructor(options: CityOptions) {
    this.db = options.db;
    this.ledger = options.ledger;
    this.wall = options.wall ?? Date.now;
    this.readBody = options.readBody;
    this.store = new CityStore(this.db, this.wall);
    this.registry = new Registry(this.db, this.wall);
    this.route(async (req, url, parts) => this.#ledgerRoutes(req, url, parts));
    this.settler((run, delvers) => this.#settleShards(run, delvers));
  }

  /** The current Bell. */
  bell(): number {
    return this.ledger.bell();
  }

  /** A service price or lever in force now (prices.ts). */
  price(name: string): number {
    return priceAt(name, this.bell());
  }

  /** Adds a route handler (each service registers its own). */
  route(handler: Handler): void {
    this.#handlers.push(handler);
  }

  /** Adds a step to the settlement at the verdict (in the order of C15: drop, board, goods, items, the Tithe, deaths). */
  settler(step: Settler): void {
    this.#settlers.push(step);
  }

  /** Work to start once the settlement in progress has committed (chain calls such as forfeit burns). */
  after(fn: () => Promise<void>): void {
    this.#after.push(fn);
  }

  #runAfter(): void {
    const jobs = this.#after.splice(0);
    for (const job of jobs) void job().catch((err) => console.error("city: after-settlement work failed:", err));
  }

  /** The city's chain work that waits for the chain (record_tithe, condemnations, forfeit burns), retried on each sweep. */
  async sweep(): Promise<void> {
    await this.tithes?.flush();
    await this.tithes?.condemnDue();
    await this.bank?.burnForfeits();
    await this.market?.sweep();
    await this.lordFirsts?.();
  }

  /** Sends the world's first lord kills still waiting for the chain (T-127), once installed. */
  lordFirsts?: () => Promise<void>;

  /** Adds a part to the city state. */
  part(fn: StatePart): void {
    this.#parts.push(fn);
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

  /** The character's row, made on first sight from its C5 view; undefined before its class. */
  async row(asset: string): Promise<CityRow | undefined> {
    const existing = this.store.get(asset);
    if (existing) return existing;
    const character = await cityHooks().character(asset);
    if (!character || !character.class) return undefined;
    return transaction(this.db, () => this.store.ensure(character));
  }

  /** The common checks of a POST (C15), with the body read. */
  async actor(req: IncomingMessage, asset: string, options: ActOptions = {}): Promise<{ a: Actor; body: Record<string, unknown> }> {
    const body = await this.readBody(req);
    const a = await actor(req, asset, body, options);
    return { a, body };
  }

  /**
   * Runs a client action once per request key, atomically: the replay check, the action's
   * entries and tables, and the remembered answer commit together (C14 rules 1 and 2). A refusal
   * thrown inside writes nothing. The answer is the city state plus what `fn` returns.
   */
  act(a: Actor, fn: (row: CityRow) => Record<string, unknown> | void): Reply {
    return transaction(this.db, () => {
      const done = replayed(this.db, a.key);
      if (done) return done;
      const row = this.store.ensure(a.character);
      if (row.dead) throw refuse.dead();
      const extra = fn(row) ?? {};
      const body = { ...this.stateOf(a.character.asset), ...extra };
      remember(this.db, a.key, 200, body, this.wall());
      return { status: 200, body };
    });
  }

  /**
   * Runs an action that also writes the chain once per request key (C14 rule 5): `fn` debits
   * first and calls the chain, reversing its debit on a definitive failure. A replay returns the
   * first answer; a duplicate arriving while the first is under way waits for it.
   */
  async once(key: string, fn: () => Promise<Reply>): Promise<Reply> {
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

  pieceView(r: Parameters<typeof rowView>[0]): Record<string, unknown> {
    const v = rowView(r);
    return {
      id: v.id,
      ...(v.pattern ? { pattern: v.pattern } : {}),
      tier: v.tier,
      wear: v.wear,
      durability: v.durability,
      repairs: v.repairs,
      ...(r.asset ? { state: v.state } : {}),
      heirloom: v.heirloom,
      appraised: v.appraised,
    };
  }

  /** The city state of C15 (`GET /api/characters/:asset/city`). */
  stateOf(asset: string): Record<string, unknown> {
    const row = this.store.get(asset);
    if (!row) throw refuse.unknown("the city has not seen this character");
    const { balance, earned, marked } = this.ledger.balance(asset);
    const pieces: Record<string, unknown> = {};
    const note = (key: string | undefined) => {
      if (!key || pieces[key]) return;
      const r = this.registry.get(key);
      if (!r) return;
      pieces[key] = this.pieceView(r);
    };
    for (const w of Object.values(row.worn)) note("id" in w ? undefined : "ref" in w ? w.ref : w.asset);
    for (const h of [...row.pack, ...row.vault]) note(keyOf(h));
    const state: Record<string, unknown> = {
      asset,
      balance,
      earned,
      marked,
      bound: row.bound,
      worn: row.worn,
      pack: row.pack,
      buttons: row.buttons,
      vault: { slots: row.vaultSlots, goods: row.vault },
      pieces,
      heir: row.heir,
      heirloom: row.heirloom,
      finds: [],
      inheritance: [],
      tithe: {},
      board: modified(priceAt("board", this.bell()), row.race, "board"),
    };
    for (const part of this.#parts) Object.assign(state, part(row));
    for (const find of state.finds as { item: string }[]) note(find.item);
    return state;
  }

  /** `loadoutOf` (C5 M3): the C9 items of the next descent and the item assets to freeze, in sheet order. */
  async loadoutOf(asset: string, options: { pool?: string | number } = {}): Promise<{ items: SheetItem[]; assets: string[] }> {
    const row = await this.row(asset);
    if (!row) throw refuse.unknown("no such character");
    const loadout = sheetItems(row, this.registry, options);
    if (options.pool !== undefined) {
      const rifts = data("rifts");
      const rift = typeof options.pool === "number"
        ? Object.values(rifts).find((entry) => entry.number === options.pool)
        : rifts[options.pool];
      if (rift && typeof rift.band === "number" && rift.band > 0) {
        const code = audit(loadout.items, rift.band);
        if (code) throw refuse.audit(code);
      }
    }
    return loadout;
  }

  /**
   * The city's settlement of a judged run (C15 "at the verdict"), after the verdict and before
   * onRunVerified: the ledger's drop, each living delver's board and goods, then each later step.
   * Once per run: a verdict judged again settles nothing more and returns the same actions.
   */
  async settleRun(run: SettleRun): Promise<ItemActions> {
    // The purses of the holders' wallets are read first (an async chain read); the settlement
    // itself is one transaction.
    if (this.items && !this.db.prepare("SELECT 1 FROM city_settled WHERE run_id = ?").get(run.runId)) await this.items.readPurses(run);
    const actions = this.#settle(run);
    this.#runAfter();
    return actions;
  }

  #settle(run: SettleRun): ItemActions {
    return transaction(this.db, () => {
      const done = this.db.prepare("SELECT actions FROM city_settled WHERE run_id = ?").get(run.runId) as { actions: string } | undefined;
      if (done) return JSON.parse(done.actions) as ItemActions;
      const delvers = (run.delvers ?? []).map((d) => d as DelverOut).filter((d) => typeof d?.asset === "string");
      const actions: ItemActions = {};
      for (const step of this.#settlers) step(run, delvers, actions);
      this.db.prepare("INSERT INTO city_settled (run_id, actions, ts) VALUES (?, ?, ?)").run(run.runId, JSON.stringify(actions), Math.floor(this.wall() / 1000));
      return actions;
    });
  }

  /** The city row of a delver at settlement, made from its sheet when the city never saw it. */
  settlementRow(run: SettleRun, d: DelverOut): CityRow {
    const existing = this.store.get(d.asset);
    if (existing) return existing;
    const player = run.players.find((p) => p.slot === d.slot);
    const sheet = run.sheets[d.slot] as { race?: string; class?: string } | undefined;
    const character: CityCharacter = { asset: d.asset, owner: player?.wallet ?? "", state: "alive", race: sheet?.race ?? null, class: sheet?.class ?? null };
    return this.store.ensure(character);
  }

  /** Drop and board (C14 rule 4, C15): a living delver's carried shards are banked, then it pays its board for the Bell. */
  #settleShards(run: SettleRun, delvers: DelverOut[]): void {
    this.ledger.creditDrops(run.runId, delvers);
    if (!run.bell) return;
    // A Bell descent is a Bell entered (C10 bells_entered, C18's calendar): record_descent counts it too.
    for (const d of delvers) {
      const row = this.settlementRow(run, d);
      row.bells += 1;
      this.store.save(row);
    }
    for (const d of delvers) {
      if (d.alive !== true) continue;
      const sheet = run.sheets[d.slot] as { race?: string } | undefined;
      const board = modified(priceAt("board", run.bell), sheet?.race ?? this.store.get(d.asset)?.race ?? null, "board");
      this.ledger.write({ asset: d.asset, delta: -board, name: "board", key: `board:${run.runId}:${d.asset}`, ref: run.runId });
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

let current: City | undefined;

/** The active registry, if the city is running. */
export function activeRegistry(): Registry | undefined {
  return current?.registry;
}

/** The city the server runs (set by createApp); the chain's calls below reach it. */
export function setCity(city: City | undefined): void {
  current = city;
}

function city(): City {
  if (!current) throw new CityError(503, "unavailable", "the city is not running");
  return current;
}

/** C5 M3 seam, called by the chain's sheetOf and beginDescent (T-096). */
export function loadoutOf(asset: string, options: { pool?: string | number } = {}): Promise<{ items: SheetItem[]; assets: string[] }> {
  return city().loadoutOf(asset, options);
}

/** C5 M3 seam, called by the chain's item view (T-100): the registry row (C16), or null. */
export function registryRow(asset: string): ReturnType<typeof rowView> | null {
  const row = city().registry.get(asset);
  return row ? rowView(row) : null;
}

/**
 * C5 M3 seam, called by the chain's wallet view (T-177): the item assets a wallet owns (not burnt,
 * not owed), and its owed finds with what minting each needs; empty when no city runs.
 */
export function walletItems(wallet: string): { items: ReturnType<typeof rowView>[]; owed: { address: string; id: string; tier: number; needed: number }[] } {
  if (!current) return { items: [], owed: [] };
  const rows = current.registry.where("wallet", wallet).filter((r) => r.asset);
  return {
    items: rows.filter((r) => r.state !== "owed" && r.state !== "burnt").map((r) => rowView(r)),
    owed: rows.filter((r) => r.state === "owed").map((r) => ({ address: r.key, id: r.id, tier: r.tier, needed: MINT_NEEDS })),
  };
}

/** C5 M3 seam, called by the indexer (T-069, T-098) for a death written without a run: a condemnation or a surrender. */
export async function onCharacterDied(asset: string, cause: string, signature: string): Promise<void> {
  const c = city();
  if (!c.bank) throw new CityError(503, "unavailable", "the bank is not running");
  let row = c.store.get(asset);
  if (!row) {
    const view = await cityHooks().character(asset);
    if (!view) throw refuse.unknown("no such character");
    row = transaction(c.db, () => c.store.ensure({ ...view, state: "alive" }));
  }
  const view = await cityHooks().character(asset).catch(() => null);
  c.bank.estates.death(asset, cause, { inCity: true, signature, row, name: view?.name });
}

/** C5 M3 seam, called by the indexer (T-095, T-097): ItemMinted, ItemOwed, ItemListed, ItemSold, ItemBought (P7), ItemDelisted, ItemReleased and ItemBurnt. */
export function onItemEvent(event: { kind: string; asset: string; [k: string]: unknown }): void {
  const c = city();
  if (!c.items) throw new CityError(503, "unavailable", "the registry is not running");
  c.items.event(event);
}

/** Forgets the city if it is this one (an app that closes). */
export function unsetCity(c: City): void {
  if (current === c) current = undefined;
}
