// The market (contract C17, T-094; P7's wallet rail, T-146): player trade in Dunmarrow. On the
// shard rail the program, not trust, moves an item asset (list_item, settle_sale, delist through
// Config's delegates) and the ledger moves the shards. On the wallet rail (P7, owner decision 12)
// an item asset is listed for SOL or USDC and bought by the buyer's own buy_item: no ledger entry,
// the fee is 5% to the treasury, and the asset is railBought for good (its later shard sale or
// assay credits marked shards, which never pay the Tithe). Goods trade for shards only.
//
//   the fee     price × rate ÷ 100, rounded down and at least 1: rate 5, or 10 for a Dragonkin
//               seller; paid by the seller from the proceeds and destroyed (`market_fee`)
//   the gate    binds sellers: the wallet has held a character for 14 days, its characters have
//               entered 24 Bells between them, and it opened at most 10 listings in the last 336 Bells
//   a goods sale    one ledger transaction: buyer −price, seller +price and −fee, the goods into
//                   the buyer's pack (or vault)
//   an asset sale   (1) the buyer's −price leg, held by the listing (settling); (2) settleSale
//                   through the chain; (3) once it confirms, the seller's +price and −fee; refused
//                   because the seller delisted first, the buyer's reversal; (4) after a crash, a
//                   settling listing is resolved from the chain (itemState)

import { randomBytes } from "node:crypto";
import type { IncomingMessage } from "node:http";
import { entry, isStack, kindOf, relicTier } from "./catalog.ts";
import type { City, Reply } from "./city.ts";
import { CityError, refuse } from "./errors.ts";
import { cityHooks, need } from "./hooks.ts";
import { int, remember, replayed, requestId, sessionWalletOf, str } from "./http.ts";
import { WEEK_BELLS } from "./ledger.ts";
import { CANON } from "./prices.ts";
import { rowView } from "./registry.ts";
import { freeAsset, takeOwnStack } from "./shops.ts";
import { addStack, slotsUsed, type CityRow } from "./state.ts";
import { carryRefusal } from "./loadout.ts";

/** A listing lasts a week (C17). */
export const LISTING_BELLS = WEEK_BELLS;
/** A stack listing holds at most 20 (C17). */
export const MAX_STACK = 20;
/** The trade gate (C17). */
export const GATE = { days: 14, bells: 24, listings: 10 } as const;

/** A listing's rail (P7): shards, or lamports, or USDC base units. */
export type Rail = "shards" | "sol" | "usdc";
const RAILS: readonly Rail[] = ["shards", "sol", "usdc"];
/** P7's wallet-rail limits and fee. */
export const WALLET_RAIL = { feePct: 5, minLamports: 1_000_000, usdcCent: 10_000 } as const;

export interface Listing {
  listing: string;
  rail: Rail;
  seller: string;
  seller_wallet: string;
  kind: "asset" | "goods";
  item: string | null;
  id: string;
  count: number;
  tier: number;
  price: number;
  fee: number;
  state: "pending" | "open" | "settling" | "sold" | "closed";
  buyer: string | null;
  buyer_wallet: string | null;
  listed_bell: number;
  expires_bell: number;
  made: number;
  settled: number | null;
  tx: string | null;
}

/** The fee of a sale at `price` (C17). */
export function feeOf(price: number, race: string | null | undefined): number {
  const rate = race === "dragonkin" ? CANON.marketFeeDragonkin : CANON.marketFee;
  return Math.max(1, Math.floor((price * rate) / 100));
}

/** Goods that may be listed: a consumable or a material (C17). */
function listableStack(id: string): boolean {
  const kind = kindOf(id);
  return isStack(id) && (kind === "consumable" || kind === "draught" || kind === "material" || kind === "tool" || kind === "scroll" || kind === "offering");
}

export class Market {
  #city: City;

  constructor(city: City) {
    this.#city = city;
  }

  get(listing: string): Listing | undefined {
    return this.#city.db.prepare("SELECT * FROM market_listings WHERE listing = ?").get(listing) as unknown as Listing | undefined;
  }

  #set(listing: string, fields: Partial<Listing>): void {
    const keys = Object.keys(fields);
    if (!keys.length) return;
    this.#city.db.prepare(`UPDATE market_listings SET ${keys.map((k) => `${k} = ?`).join(", ")} WHERE listing = ?`).run(...keys.map((k) => (fields as Record<string, never>)[k]), listing);
  }

  /** A listing as the board shows it (C17 `GET /api/market`). */
  view(l: Listing): Record<string, unknown> {
    const r = l.item ? this.#city.registry.get(l.item) : undefined;
    const item = l.kind === "asset" ? (r ? { asset: l.item, ...rowView(r) } : { asset: l.item, id: l.id }) : { id: l.id, count: l.count };
    return { listing: l.listing, seller: l.seller, item, rail: l.rail ?? "shards", price: l.price, fee: l.fee, listedBell: l.listed_bell, expiresBell: l.expires_bell, state: l.state };
  }

  /** The open listings, cheapest first, then oldest, 50 at a time after a cursor. */
  board(filter: { id?: string; kind?: string; tier?: number; after?: string; rail?: string }): { listings: unknown[]; next: string | null } {
    // One rail at a time, since prices are in its unit (P7); the shard rail by default, as C17.
    const rail = filter.rail ?? "shards";
    if (!RAILS.includes(rail as Rail)) throw refuse.bad("rail is shards, sol or usdc");
    let rows = this.#city.db.prepare("SELECT * FROM market_listings WHERE state = 'open' AND rail = ? ORDER BY price, made, listing").all(rail) as unknown as Listing[];
    if (filter.id) rows = rows.filter((l) => l.id === filter.id);
    if (filter.kind) rows = rows.filter((l) => (l.kind === "asset" ? (this.#city.registry.get(l.item ?? "")?.kind ?? kindOf(l.id)) : kindOf(l.id)) === filter.kind);
    if (filter.tier !== undefined) rows = rows.filter((l) => l.tier === filter.tier);
    if (filter.after) {
      const at = rows.findIndex((l) => l.listing === filter.after);
      rows = at >= 0 ? rows.slice(at + 1) : rows;
    }
    const page = rows.slice(0, 50);
    return { listings: page.map((l) => this.view(l)), next: rows.length > 50 ? page[page.length - 1].listing : null };
  }

  /** The trade gate of a seller's wallet (C17), and whether it is open. */
  async gate(wallet: string): Promise<{ ageDays: number; bells: number; listingsThisWeek: number; open: boolean; fails: string | null }> {
    const city = this.#city;
    const hooks = cityHooks();
    const characters = (await hooks.wallet?.(wallet).catch(() => undefined))?.characters ?? city.store.ofWallet(wallet).map((r) => r.asset);
    let bells = 0;
    let first = Infinity;
    for (const asset of characters) {
      const view = await hooks.character(asset).catch(() => null);
      const row = city.store.get(asset);
      bells += Math.max(view?.bellsEntered ?? 0, row?.bells ?? 0);
      const since = view?.rolledTs ?? row?.made;
      if (since) first = Math.min(first, since);
    }
    const seen = city.db.prepare("SELECT first_seen FROM accounts WHERE wallet = ?").get(wallet) as { first_seen: string } | undefined;
    if (first === Infinity && seen) first = Math.floor(Date.parse(seen.first_seen) / 1000);
    const now = Math.floor(city.wall() / 1000);
    const ageDays = first === Infinity ? 0 : Math.max(0, Math.floor((now - first) / 86_400));
    const listingsThisWeek = Number((city.db.prepare("SELECT COUNT(*) AS n FROM market_listings WHERE seller_wallet = ? AND listed_bell > ?").get(wallet, city.bell() - WEEK_BELLS) as { n: number }).n);
    const fails = ageDays < GATE.days ? "age" : bells < GATE.bells ? "bells" : listingsThisWeek >= GATE.listings ? "listings" : null;
    return { ageDays, bells, listingsThisWeek, open: fails === null, fails };
  }

  #new(row: CityRow, fields: { kind: "asset" | "goods"; item: string | null; id: string; count: number; tier: number; price: number; state: Listing["state"]; rail?: Rail }): Listing {
    const city = this.#city;
    const listing = randomBytes(8).toString("hex");
    const bell = city.bell();
    const rail = fields.rail ?? "shards";
    // P7: on SOL and USDC the fee is 5% for every seller, to the treasury; on shards C17's.
    const fee = rail === "shards" ? feeOf(fields.price, row.race) : Math.max(1, Math.floor((fields.price * WALLET_RAIL.feePct) / 100));
    city.db
      .prepare("INSERT INTO market_listings (listing, seller, seller_wallet, kind, item, id, count, tier, price, fee, state, listed_bell, expires_bell, made, rail) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)")
      .run(listing, row.asset, row.wallet, fields.kind, fields.item, fields.id, fields.count, fields.tier, fields.price, fee, fields.state, bell, bell + LISTING_BELLS, Math.floor(city.wall() / 1000), rail);
    return this.get(listing)!;
  }

  /** Goods back to the seller's vault, past its slots if need be (C17 "Ends"). */
  #returnGoods(l: Listing): void {
    const row = this.#city.store.get(l.seller);
    if (!row) return;
    row.vault = addStack(row.vault, l.id, l.count);
    this.#city.store.save(row);
  }

  /** `POST /api/characters/:asset/market` (C17). */
  async list(req: IncomingMessage, asset: string): Promise<Reply> {
    const city = this.#city;
    const { a, body } = await city.actor(req, asset);
    const price = int(body.price, "price", 1);
    const rail = (body.rail ?? "shards") as Rail;
    if (!RAILS.includes(rail)) throw refuse.bad("rail is shards, sol or usdc");
    if (rail !== "shards" && typeof body.asset !== "string") throw new CityError(409, "rail", "goods are listed for shards only (P7)");
    if (rail === "sol" && price < WALLET_RAIL.minLamports) throw new CityError(409, "price", `a SOL listing is at least ${WALLET_RAIL.minLamports} lamports`);
    if (rail === "usdc" && (price < WALLET_RAIL.usdcCent || price % WALLET_RAIL.usdcCent !== 0)) throw new CityError(409, "price", `a USDC listing is a whole number of cents (${WALLET_RAIL.usdcCent} base units), at least one`);
    const done = replayed(city.db, a.key);
    if (done) return done;
    const gate = await this.gate(a.wallet);
    if (!gate.open) throw new CityError(409, "gate", `the trade gate is closed: ${gate.fails}`, { condition: gate.fails, ageDays: gate.ageDays, bells: gate.bells, listingsThisWeek: gate.listingsThisWeek });
    if (typeof body.asset === "string") {
      const item = body.asset;
      return city.once(a.key, async () => {
        const row = city.store.ensure(a.character);
        const r = freeAsset(city, row, item);
        if (r.kind === "relic" && relicTier(r.id) === 1) throw refuse.notSold("a one-digit relic is never listed (the Blind Auction, later)");
        if (r.state === "owed") throw refuse.held("an owed find cannot be listed");
        const l = city.ledger.atomic(() => this.#new(row, { kind: "asset", item, id: r.id, count: 1, tier: r.tier, price, state: "pending", rail }));
        try {
          const transaction = rail === "shards" ? await need("listItemTx")(row.wallet, item, row.asset, price, l.listing) : await need("listItemTx")(row.wallet, item, row.asset, price, l.listing, rail);
          return { status: 200, body: { ...city.stateOf(asset), listing: l.listing, transaction } };
        } catch (err) {
          this.#set(l.listing, { state: "closed" });
          throw err instanceof CityError ? err : refuse.chain(`list_item could not be built: ${(err as Error).message}`);
        }
      });
    }
    return city.act(a, (row) => {
      const id = str(body.id, "id");
      const count = int(body.count ?? 1, "count", 1);
      if (count > MAX_STACK) throw new CityError(409, "stack", `a listing holds at most ${MAX_STACK}`, { limit: MAX_STACK });
      if (typeof body.ref === "string") throw refuse.notSold("a good piece is sold to the Assay House, not listed");
      if (!entry(id) || !listableStack(id)) throw refuse.notSold(`${id} is not listed on the market`);
      takeOwnStack(row, id, count);
      city.store.save(row);
      const l = this.#new(row, { kind: "goods", item: null, id, count, tier: 0, price, state: "open" });
      return { listing: l.listing };
    });
  }

  /**
   * P7: a SOL or USDC listing is bought by the buyer's wallet: `{"wallet", "request"}` answers 200
   * `{"transaction"}`, buy_item for that wallet to sign (with any missing token account created at
   * its cost). Nothing is written here: the listing reads sold once ItemBought is seen.
   */
  async #buyOnRail(l: Listing, wallet: string, body: Record<string, unknown>): Promise<Reply> {
    const city = this.#city;
    if (typeof body.wallet === "string" && body.wallet !== wallet) throw refuse.notOwner();
    const request = requestId(body);
    const key = `rail:${wallet}:${request}`;
    const done = replayed(city.db, key);
    if (done) return done;
    if (l.state !== "open") throw new CityError(409, "closed", `the listing is ${l.state}`);
    if (l.seller_wallet === wallet) throw new CityError(409, "own_listing", "a wallet does not buy its own listing");
    const built = await need("buyItemTx")(wallet, l.item!);
    const reply = { status: 200, body: { listing: l.listing, rail: l.rail, price: l.price, fee: l.fee, transaction: built.transaction } };
    remember(city.db, key, 200, reply.body, city.wall());
    return reply;
  }

  /** `POST /api/market/:listing/buy` (C17; P7 for SOL and USDC listings). */
  async buy(req: IncomingMessage, listing: string): Promise<Reply> {
    const city = this.#city;
    const wallet = sessionWalletOf(req);
    const body = await city.readBody(req);
    const onRail = this.get(listing);
    if (onRail && (onRail.rail ?? "shards") !== "shards") return this.#buyOnRail(onRail, wallet, body);
    const request = requestId(body);
    const buyer = str(body.character, "character");
    const character = await cityHooks().character(buyer);
    if (!character) throw refuse.unknown("no such character");
    if (character.owner !== wallet) throw refuse.notOwner();
    if (character.state === "dead") throw refuse.dead();
    if (character.state === "descent") throw refuse.inDescent();
    const key = `req:${buyer}:${request}`;
    const done = replayed(city.db, key);
    if (done) return done;
    const answer = city.ledger.atomic((): Reply => {
      const l = this.get(listing);
      if (!l) throw refuse.unknown("no such listing");
      if (l.state !== "open") throw new CityError(409, "closed", `the listing is ${l.state}`);
      if (l.seller_wallet === wallet) throw new CityError(409, "own_listing", "a wallet does not buy its own listing");
      const row = city.store.ensure(character);
      const balance = city.ledger.balance(buyer).balance;
      if (balance < l.price) throw refuse.short(l.price, balance);
      // The buyer's leg (C17 step 1): for an asset it is held by the listing until the chain settles.
      city.ledger.write({ asset: buyer, delta: -l.price, name: "sale", key: `sale:${l.listing}:buyer`, ref: l.listing });
      if (l.kind === "asset") {
        this.#set(l.listing, { state: "settling", buyer, buyer_wallet: wallet });
        const reply = { status: 202, body: { state: "settling", listing: l.listing } };
        remember(city.db, key, 202, reply.body, city.wall());
        return reply;
      }
      // Goods: the whole sale in this transaction, the goods into the pack, else the vault.
      this.#complete(l, buyer, wallet, null);
      const pack = addStack(row.pack, l.id, l.count);
      if (!carryRefusal(pack)) row.pack = pack;
      else {
        const vault = addStack(row.vault, l.id, l.count);
        if (slotsUsed(vault) > row.vaultSlots) throw refuse.carry(0, l.id);
        row.vault = vault;
      }
      city.store.save(row);
      const reply = { status: 200, body: { ...city.stateOf(buyer), listing: l.listing, state: "sold" } };
      remember(city.db, key, 200, reply.body, city.wall());
      return reply;
    });
    if (answer.status === 202) void this.settle(listing);
    return answer;
  }

  /** The seller's +price and −fee (C17 step 3), the listing sold, the sale in the history. */
  #complete(l: Listing, buyer: string, buyerWallet: string, tx: string | null): void {
    const city = this.#city;
    const debit = city.ledger.entry(`sale:${l.listing}:buyer`)!;
    // P7: an asset ever bought on the wallet rail credits its seller marked shards only (C14).
    const railBought = !!l.item && city.registry.get(l.item)?.extra.railBought === true;
    city.ledger.write({ asset: l.seller, delta: l.price, name: "sale", key: `sale:${l.listing}:seller`, ref: l.listing, marked: railBought ? l.price : debit.earned - debit.delta });
    city.ledger.write({ asset: l.seller, delta: -l.fee, name: "market_fee", key: `sale:${l.listing}:fee`, ref: l.listing });
    this.#set(l.listing, { state: "sold", buyer, buyer_wallet: buyerWallet, settled: Math.floor(city.wall() / 1000), tx });
    city.db.prepare("INSERT INTO market_sales (listing, id, count, price, bell, ts) VALUES (?, ?, ?, ?, ?, ?)").run(l.listing, l.id, l.count, l.price, city.bell(), Math.floor(city.wall() / 1000));
    if (l.item) {
      const r = city.registry.get(l.item);
      if (r) city.registry.update(l.item, { state: "free", wallet: buyerWallet, character: buyer }, "sold", l.listing, tx ?? undefined);
      const seller = city.store.get(l.seller);
      if (seller) {
        seller.pack = seller.pack.filter((h) => !("asset" in h && h.asset === l.item));
        city.store.save(seller);
      }
    }
  }

  /** The buyer's reversal (C17 step 3, refused): the listing closed. */
  #reverseSale(l: Listing): void {
    const city = this.#city;
    city.ledger.atomic(() => {
      const debit = city.ledger.entry(`sale:${l.listing}:buyer`);
      if (debit) city.ledger.reverse(debit.id);
      this.#set(l.listing, { state: "closed" });
    });
  }

  /**
   * Settles an asset sale through the chain (C17 steps 2 to 4). Read first from the chain when it
   * can be (itemState): sold already, completed; delisted with the seller still the owner,
   * reversed; still listed, settleSale is sent (again).
   */
  async settle(listing: string): Promise<void> {
    const city = this.#city;
    const l = this.get(listing);
    if (!l || l.state !== "settling" || !l.item || !l.buyer || !l.buyer_wallet) return;
    const state = await cityHooks().itemState?.(l.item).catch(() => undefined);
    if (state && !state.listed) {
      if (state.owner === l.buyer_wallet) city.ledger.atomic(() => this.#complete(l, l.buyer!, l.buyer_wallet!, null));
      else this.#reverseSale(l);
      return;
    }
    try {
      const tx = await need("settleSale")(l.item, l.buyer_wallet, l.listing);
      city.ledger.atomic(() => {
        const now = this.get(listing);
        if (now?.state === "settling") this.#complete(now, now.buyer!, now.buyer_wallet!, tx);
      });
    } catch (err) {
      const after = await cityHooks().itemState?.(l.item).catch(() => undefined);
      if (after && !after.listed) {
        if (after.owner === l.buyer_wallet) city.ledger.atomic(() => this.#complete(l, l.buyer!, l.buyer_wallet!, null));
        else this.#reverseSale(l);
        return;
      }
      console.error(`market: settle_sale of ${listing} failed, kept settling for the next sweep:`, (err as Error).message);
    }
  }

  /** `DELETE /api/market/:listing` (C17): the seller withdraws; goods to its vault, an asset delisted by the authority. */
  async withdraw(req: IncomingMessage, listing: string): Promise<Reply> {
    const city = this.#city;
    const wallet = sessionWalletOf(req);
    const body = await city.readBody(req);
    const request = requestId(body);
    const l = this.get(listing);
    if (!l) throw refuse.unknown("no such listing");
    if (l.seller_wallet !== wallet) throw refuse.notOwner();
    const key = `req:${l.seller}:${request}`;
    const done = replayed(city.db, key);
    if (done) return done;
    if (l.state !== "open" && l.state !== "pending") throw new CityError(409, "closed", `the listing is ${l.state}`);
    if (l.kind === "goods") {
      return city.ledger.atomic(() => {
        this.#set(listing, { state: "closed" });
        this.#returnGoods(l);
        const reply = { status: 200, body: { ...city.stateOf(l.seller), listing, state: "closed" } };
        remember(city.db, key, 200, reply.body, city.wall());
        return reply;
      });
    }
    return city.once(key, async () => {
      const tx = l.state === "pending" ? null : await need("delist")(l.item!);
      city.ledger.atomic(() => {
        this.#set(listing, { state: "closed", tx });
        if (l.item && city.registry.get(l.item)?.state === "listed") city.registry.update(l.item, { state: "free" }, "delisted", listing, tx ?? undefined);
      });
      return { status: 200, body: { ...city.stateOf(l.seller), listing, state: "closed", tx } };
    });
  }

  /** `GET /api/characters/:asset/market`: its listings, its sales and the gate. */
  async mine(asset: string): Promise<Reply> {
    const city = this.#city;
    const row = await city.row(asset);
    if (!row) throw refuse.unknown("no such character");
    const rows = city.db.prepare("SELECT * FROM market_listings WHERE seller = ? ORDER BY made DESC, listing").all(asset) as unknown as Listing[];
    const gate = await this.gate(row.wallet);
    return {
      status: 200,
      body: {
        listings: rows.filter((l) => l.state === "open" || l.state === "pending" || l.state === "settling").map((l) => this.view(l)),
        sales: rows.filter((l) => l.state === "sold").map((l) => ({ ...this.view(l), net: l.price - l.fee })),
        gate: { ageDays: gate.ageDays, bells: gate.bells, listingsThisWeek: gate.listingsThisWeek, open: gate.open },
      },
    };
  }

  /** The chain's listing events (C17): a signed list_item opens its listing; an owner's own delist closes it; a sale completes it. */
  event(e: { kind: string; asset: string; listing_id?: unknown; buyer?: unknown; signature?: unknown }): void {
    const city = this.#city;
    const byAsset = city.db.prepare("SELECT * FROM market_listings WHERE item = ? AND state IN ('pending', 'open', 'settling') ORDER BY made DESC LIMIT 1").get(e.asset) as unknown as Listing | undefined;
    if (!byAsset) return;
    if (e.kind === "ItemListed" && byAsset.state === "pending") this.#set(byAsset.listing, { state: "open" });
    else if (e.kind === "ItemDelisted" && byAsset.state !== "settling") this.#set(byAsset.listing, { state: "closed" });
    else if (e.kind === "ItemDelisted" && byAsset.state === "settling") this.#reverseSale(byAsset);
    else if (e.kind === "ItemSold" && byAsset.state === "settling") this.#complete(byAsset, byAsset.buyer!, byAsset.buyer_wallet!, typeof e.signature === "string" ? e.signature : null);
    else if (e.kind === "ItemBought" && byAsset.rail !== "shards") {
      // P7: a wallet-rail sale; no shards move. The seller's pack lets the asset go.
      this.#set(byAsset.listing, { state: "sold", buyer_wallet: String(e.buyer ?? ""), settled: Math.floor(city.wall() / 1000), tx: typeof e.signature === "string" ? e.signature : null });
      const seller = city.store.get(byAsset.seller);
      if (seller) {
        seller.pack = seller.pack.filter((h) => !("asset" in h && h.asset === byAsset.item));
        city.store.save(seller);
      }
    }
  }

  /** A seller's death closes its listings before its estate (C17, C19 step 1): goods home to its vault, assets delisted. */
  closeAll(seller: string): void {
    const rows = this.#city.db.prepare("SELECT * FROM market_listings WHERE seller = ? AND state IN ('pending', 'open')").all(seller) as unknown as Listing[];
    for (const l of rows) {
      this.#set(l.listing, { state: "closed" });
      if (l.kind === "goods") this.#returnGoods(l);
      else if (l.state === "open" && l.item) this.#city.after(() => this.#delist(l.item!));
    }
  }

  async #delist(item: string): Promise<void> {
    const delist = cityHooks().delist;
    if (!delist) return;
    try {
      await delist(item);
    } catch (err) {
      console.error(`market: delist of ${item} failed:`, (err as Error).message);
    }
  }

  /** The sweep (C17 "Ends", step 4): expired listings closed, settling ones resolved from the chain. */
  async sweep(): Promise<void> {
    const city = this.#city;
    const expired = city.db.prepare("SELECT * FROM market_listings WHERE state IN ('open', 'pending') AND expires_bell <= ?").all(city.bell()) as unknown as Listing[];
    for (const l of expired) {
      city.ledger.atomic(() => {
        this.#set(l.listing, { state: "closed" });
        if (l.kind === "goods") this.#returnGoods(l);
      });
      if (l.kind === "asset" && l.state === "open" && l.item) await this.#delist(l.item);
    }
    const settling = city.db.prepare("SELECT listing FROM market_listings WHERE state = 'settling'").all() as { listing: string }[];
    for (const s of settling) await this.settle(s.listing);
  }

  /** A kind's last 20 sales and the board's five lowest asks (the Assay House's search, C15). */
  searchOf(id: string): { sales: unknown[]; asks: unknown[] } {
    const sales = this.#city.db.prepare("SELECT listing, count, price, bell, ts FROM market_sales WHERE id = ? ORDER BY n DESC LIMIT 20").all(id);
    const asks = this.board({ id }).listings.slice(0, 5);
    return { sales, asks };
  }
}

export function installMarket(city: City): Market {
  const market = new Market(city);
  city.market = market;
  city.searchOf = (id) => market.searchOf(id);
  city.onItemEvent = (e) => market.event(e);
  if (city.bank) city.bank.estates.closeListings = (asset) => market.closeAll(asset);
  city.route(async (req, url, parts) => {
    const [, resource, id, action] = parts;
    if (resource === "market") {
      if (req.method === "GET" && parts.length === 2) {
        const tier = url.searchParams.get("tier");
        return { status: 200, body: market.board({ id: url.searchParams.get("id") ?? undefined, kind: url.searchParams.get("kind") ?? undefined, tier: tier === null ? undefined : Number(tier), after: url.searchParams.get("after") ?? undefined, rail: url.searchParams.get("rail") ?? undefined }) };
      }
      if (req.method === "POST" && action === "buy" && parts.length === 4) return market.buy(req, id);
      if (req.method === "DELETE" && parts.length === 3) return market.withdraw(req, id);
      return undefined;
    }
    if (resource === "characters" && action === "market" && parts.length === 4) {
      if (req.method === "GET") return market.mine(id);
      if (req.method === "POST") return market.list(req, id);
    }
    return undefined;
  });
  return market;
}
