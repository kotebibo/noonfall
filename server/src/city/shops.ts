// Dunmarrow I (contract C15, T-089): the city state and the loadout, the stalls and smithies, the
// Assay House (buying, selling, appraisal, search and its stock), the price table, and at the
// verdict the goods a living delver carries out back into its pack.
//
// Purchases are at list and destroyed (`goods`); the Assay House pays assay (`assay`): half list,
// a material its grade's shard, a riftkey twice its warden's grade's shard, a relic its `assay`.
// The house resells goods only: an item asset it buys is burnt (the owner signs `burn_item`) and
// the credit lands when the burn is seen (onItemEvent).

import type { IncomingMessage } from "node:http";
import { assayPrice, entry, goodsOnSale, isEquipment, isStack, listPrice, patternsOf, relicTier, soldBy, durabilityOf } from "./catalog.ts";
import type { City, DelverOut, Reply, SettleRun } from "./city.ts";
import { refuse } from "./errors.ts";
import { need } from "./hooks.ts";
import { int, str } from "./http.ts";
import { applyLoadout, carryRefusal, kitPieces } from "./loadout.ts";
import { CANON, modified, priceAt, servicesAt, SERVICES, upcoming } from "./prices.ts";
import { rowView, type RegistryRow } from "./registry.ts";
import { addStack, canonical, countOf, isStackHeld, slotsUsed, takeKey, takeStack, type CityRow, type Held } from "./state.ts";

/** The Assay House's stock (`GET /api/city/assay`), cheapest first. */
function assayStock(city: City): { ref?: string; id: string; count: number; price: number; piece?: Record<string, unknown> }[] {
  const rows = city.db.prepare("SELECT key, id, ref, count FROM assay_stock WHERE count > 0 ORDER BY id, key").all() as { key: string; id: string; ref: string | null; count: number }[];
  return rows.filter((r) => entry(r.id)?.kind !== "offering")
    .map((r) => {
      const piece = r.ref ? city.registry.get(r.ref) : undefined;
      const price = listPrice(piece ? { id: piece.id, pattern: piece.pattern ?? undefined, tier: piece.tier } : { id: r.id });
      return r.ref && piece ? { ref: r.ref, id: r.id, count: r.count, price, piece: city.pieceView(piece) } : { id: r.id, count: r.count, price };
    })
    .sort((a, b) => a.price - b.price || a.id.localeCompare(b.id));
}

function stockAdd(city: City, id: string, count: number, ref?: string): void {
  const key = ref ?? id;
  city.db.prepare("INSERT INTO assay_stock (key, id, ref, count) VALUES (?, ?, ?, ?) ON CONFLICT (key) DO UPDATE SET count = count + excluded.count").run(key, id, ref ?? null, count);
}

function stockTake(city: City, key: string, count: number): boolean {
  const row = city.db.prepare("SELECT count FROM assay_stock WHERE key = ?").get(key) as { count: number } | undefined;
  if (!row || row.count < count) return false;
  city.db.prepare("UPDATE assay_stock SET count = count - ? WHERE key = ?").run(count, key);
  return true;
}

/** Puts goods into the pack or the vault, checking the carry limits or the slots. */
export function stow(row: CityRow, goods: Held[], to: "pack" | "vault"): void {
  if (to === "pack") {
    let pack = row.pack;
    for (const g of goods) pack = isStackHeld(g) ? addStack(pack, g.id, g.count) : canonical([...pack, g]);
    const over = carryRefusal(pack);
    if (over) throw refuse.carry(over.limit, over.id);
    row.pack = pack;
  } else {
    let vault = row.vault;
    for (const g of goods) vault = isStackHeld(g) ? addStack(vault, g.id, g.count) : canonical([...vault, g]);
    if (slotsUsed(vault) > row.vaultSlots) throw refuse.vaultFull(row.vaultSlots);
    row.vault = vault;
  }
}

/** Takes `count` of a stack the character may part with: the vault first, then the pack, never the bound kit. */
export function takeOwnStack(row: CityRow, id: string, count: number): void {
  const fromVault = Math.min(countOf(row.vault, id), count);
  const fromPack = count - fromVault;
  const spare = countOf(row.pack, id) - (row.bound[id] ?? 0);
  if (fromPack > spare) {
    if (countOf(row.pack, id) + countOf(row.vault, id) >= count) throw refuse.bound();
    throw refuse.unknown(`the character holds only ${countOf(row.pack, id) + countOf(row.vault, id)} ${id}`);
  }
  row.vault = takeStack(row.vault, id, fromVault) ?? row.vault;
  row.pack = takeStack(row.pack, id, fromPack) ?? row.pack;
  for (const b of ["1", "2"]) if (row.buttons[b] === id && countOf(row.pack, id) === 0) delete row.buttons[b];
}

/** A piece the character holds (pack or vault, or worn), taken out of wherever it is. */
export function takeOwnPiece(city: City, row: CityRow, ref: string): RegistryRow {
  const r = city.registry.get(ref);
  if (!r || r.asset || r.character !== row.asset) throw refuse.unknown(`the character holds no piece ${ref}`);
  if (row.heirloom === ref) throw refuse.held("the piece is sealed as the heirloom");
  const pack = takeKey(row.pack, ref);
  const vault = takeKey(row.vault, ref);
  if (pack) row.pack = pack;
  else if (vault) row.vault = vault;
  else {
    const slot = Object.keys(row.worn).find((s) => "ref" in row.worn[s] && (row.worn[s] as { ref: string }).ref === ref);
    if (!slot) throw refuse.unknown(`the character holds no piece ${ref}`);
    delete row.worn[slot];
  }
  return r;
}

/** An item asset of the character's wallet that is free (C16), for a sale, a salvage or a listing. */
export function freeAsset(city: City, row: CityRow, asset: string): RegistryRow {
  const r = city.registry.get(asset);
  if (!r || !r.asset || r.wallet !== row.wallet) throw refuse.unknown(`the wallet holds no item ${asset}`);
  if (r.state !== "free") throw refuse.held(`the item is ${r.state}`);
  if (r.heirloom || row.heirloom === asset) throw refuse.held("the item is sealed as the heirloom");
  return r;
}

/** Drops an asset from the row's worn slots and pack (it left the wallet or burnt). */
export function forgetAsset(row: CityRow, asset: string): void {
  row.pack = takeKey(row.pack, asset) ?? row.pack;
  for (const slot of Object.keys(row.worn)) if ("asset" in row.worn[slot] && (row.worn[slot] as { asset: string }).asset === asset) delete row.worn[slot];
}

export function installShops(city: City): void {
  city.route(async (req, url, parts) => routes(city, req, url, parts));
  city.settler((run, delvers) => settleGoods(city, run, delvers));
}

async function routes(city: City, req: IncomingMessage, _url: URL, parts: string[]): Promise<Reply | undefined> {
  const [, resource, id, action] = parts;
  const bell = city.bell();
  if (req.method === "GET" && resource === "city" && id === "prices" && parts.length === 3) {
    const all = servicesAt(bell);
    const services = Object.fromEntries(Object.entries(all).filter(([n]) => SERVICES.has(n)));
    return { status: 200, body: { goods: goodsOnSale(), services: { ...services, tether: CANON.tether, deletion: CANON.deletion }, levers: { assay_rate: all.assay_rate, repair_share: all.repair_share }, next: upcoming(bell) } };
  }
  if (req.method === "GET" && resource === "city" && id === "assay" && parts.length === 3) {
    return { status: 200, body: assayStock(city) };
  }
  if (resource !== "characters" || parts.length !== 4) return undefined;
  const asset = id;
  if (req.method === "GET" && action === "city") {
    const row = await city.row(asset);
    if (!row) throw refuse.unknown("no such character, or no class chosen yet");
    return { status: 200, body: city.stateOf(asset) };
  }
  if (req.method === "PUT" && action === "loadout") {
    const { a, body } = await city.actor(req, asset, { noRequest: true });
    return city.act(a, (row) => {
      const free = new Set(city.registry.where("wallet", row.wallet, ["free"]).filter((r) => r.asset).map((r) => r.key));
      const next = applyLoadout(row, body, city.registry, free);
      // Pieces worn or carried go into the Hollow with it; the rest are banked.
      for (const h of next.vault) if ("ref" in h) city.registry.update(h.ref, { state: "vault", character: row.asset }, "loadout");
      for (const h of next.pack) if ("ref" in h) city.registry.update(h.ref, { state: "pack", character: row.asset }, "loadout");
      for (const w of Object.values(next.worn)) if ("ref" in w) city.registry.update(w.ref, { state: "pack", character: row.asset }, "loadout");
      Object.assign(row, next);
      city.store.save(row);
    });
  }
  if (req.method !== "POST") return undefined;
  if (action === "buy") {
    const { a, body } = await city.actor(req, asset);
    return city.act(a, (row) => buy(city, row, body, a.key));
  }
  if (action === "sell") {
    const { a, body } = await city.actor(req, asset);
    if (typeof body.asset === "string") return sellAsset(city, a.key, a.character.asset, body.asset);
    return city.act(a, (row) => sell(city, row, body, a.key));
  }
  if (action === "appraise") {
    const { a, body } = await city.actor(req, asset);
    return city.act(a, (row) => {
      const key = typeof body.asset === "string" ? body.asset : str(body.ref, "ref or asset");
      const r = city.registry.get(key);
      const mine = r && (r.asset ? r.wallet === row.wallet : r.character === row.asset);
      if (!r || !mine || r.state === "burnt" || r.state === "lost") throw refuse.unknown(`the character holds no item ${key}`);
      const price = modified(priceAt("appraisal", city.bell()), row.race, "appraisal");
      city.ledger.write({ asset: row.asset, delta: -price, name: "appraisal", key: a.key, ref: key });
      const done = city.registry.update(key, { appraised: true }, "appraised", a.key);
      return { item: rowView(done) };
    });
  }
  if (action === "search") {
    const { a, body } = await city.actor(req, asset);
    return city.act(a, (row) => {
      const kind = str(body.id, "id");
      if (!entry(kind)) throw refuse.unknown(`no such kind ${kind}`);
      const price = modified(priceAt("search", city.bell()), row.race, "search");
      city.ledger.write({ asset: row.asset, delta: -price, name: "search", key: a.key, ref: kind });
      return { search: { id: kind, ...city.searchOf(kind) } };
    });
  }
  return undefined;
}

/** `POST buy` (C15): at list from a stall or a smithy, or from the Assay House's stock; sink `goods`. */
function buy(city: City, row: CityRow, body: Record<string, unknown>, key: string): Record<string, unknown> {
  const to = body.to === undefined ? "pack" : body.to;
  if (to !== "pack" && to !== "vault") throw refuse.bad('to is "pack" or "vault"');
  if (body.from === "assay") {
    if (typeof body.ref === "string") {
      const r = city.registry.get(body.ref);
      if (!r || !stockTake(city, body.ref, 1)) throw refuse.unknown(`the Assay House has no ${body.ref}`);
      const price = listPrice({ id: r.id, pattern: r.pattern ?? undefined, tier: r.tier });
      city.ledger.write({ asset: row.asset, delta: -price, name: "goods", key, ref: body.ref });
      stow(row, [{ ref: body.ref }], to);
      city.registry.update(body.ref, { state: to, character: row.asset }, "bought", key);
    } else {
      const id = str(body.id, "id");
      const count = int(body.count ?? 1, "count", 1, 999);
      if (entry(id)?.kind === "offering") throw refuse.notSold("the Assay House does not sell offerings");
      if (!isStack(id) || !stockTake(city, id, count)) throw refuse.unknown(`the Assay House has not ${count} ${id}`);
      city.ledger.write({ asset: row.asset, delta: -listPrice({ id }) * count, name: "goods", key, ref: id });
      stow(row, [{ id, count }], to);
    }
    city.store.save(row);
    return {};
  }
  const id = str(body.id, "id");
  const where = soldBy(id);
  if (!entry(id) || !where) throw refuse.notSold(`the city does not sell ${id}`);
  if (isEquipment(id)) {
    // A smithy's tier-1 or tier-2 piece: a good, never an asset (C16's first choice).
    const tier = int(body.tier ?? 1, "tier", 1, 5);
    const pattern = str(body.pattern, "pattern");
    if (tier > 2 || where !== "smithy" || !patternsOf(id).includes(pattern)) throw refuse.notSold(`the smithies do not make ${id} ${pattern} of tier ${tier}`);
    if (body.count !== undefined && body.count !== 1) throw refuse.bad("a piece is bought one at a time");
    const price = listPrice({ id, pattern, tier });
    if (price <= 0) throw refuse.notSold(`${id} has no list price yet`);
    city.ledger.write({ asset: row.asset, delta: -price, name: "goods", key, ref: id });
    const durability = durabilityOf({ id, pattern, tier });
    const piece = city.registry.add({ asset: false, kind: "equipment", id, pattern, tier, number: Number(entry(id)?.number ?? 0), wear: durability, durability, state: to, character: row.asset, wallet: row.wallet, extra: {}, origin: { made: "smithy", bell: city.bell() } }, "bought", key);
    stow(row, [{ ref: piece.key }], to);
    city.store.save(row);
    return { ref: piece.key };
  }
  if (!isStack(id) || where !== "stall") throw refuse.notSold(`the stalls do not sell ${id}`);
  const count = int(body.count ?? 1, "count", 1, 999);
  const price = listPrice({ id });
  if (price <= 0) throw refuse.notSold(`${id} has no list price`);
  city.ledger.write({ asset: row.asset, delta: -price * count, name: "goods", key, ref: id });
  stow(row, [{ id, count }], to);
  city.store.save(row);
  return {};
}

/** Why the Assay House will not buy an item, or null. */
function unsellable(r: { id: string; asset?: boolean; kind?: string }): string | null {
  const e = entry(r.id);
  if (!e) return "it is not known";
  if (e.kind === "relic" && relicTier(r.id) === 1) return "a one-digit relic is never bought (the Blind Auction, later)";
  if (r.kind === "phial") return "a filled phial is never bought";
  return null;
}

/** `POST sell` of goods (C15): a stack or a good piece, paid at assay; faucet `assay`. */
function sell(city: City, row: CityRow, body: Record<string, unknown>, key: string): Record<string, unknown> {
  const bell = city.bell();
  if (typeof body.ref === "string") {
    const r = takeOwnPiece(city, row, body.ref);
    const why = unsellable(r);
    if (why) throw refuse.notSold(why);
    const price = assayPrice({ id: r.id, pattern: r.pattern ?? undefined, tier: r.tier }, bell);
    if (price <= 0) throw refuse.notSold(`the Assay House does not buy ${r.id}`);
    city.ledger.write({ asset: row.asset, delta: price, name: "assay", key, ref: body.ref });
    city.registry.update(body.ref, { state: "assay", character: null }, "sold to the Assay House", key);
    stockAdd(city, r.id, 1, body.ref);
    city.store.save(row);
    return { paid: price };
  }
  const id = str(body.id, "id");
  if (kitPieces(row.class).has(id)) throw refuse.bound();
  const count = int(body.count ?? 1, "count", 1, 999);
  if (!isStack(id)) throw refuse.notSold(`${id} is not a good the Assay House buys by count`);
  const why = unsellable({ id });
  if (why) throw refuse.notSold(why);
  const price = assayPrice({ id }, bell);
  if (price <= 0) throw refuse.notSold(`the Assay House does not buy ${id}`);
  takeOwnStack(row, id, count);
  city.ledger.write({ asset: row.asset, delta: price * count, name: "assay", key, ref: id });
  stockAdd(city, id, count);
  city.store.save(row);
  return { paid: price * count };
}

/**
 * `POST sell` of an item asset (C15): the house never resells an item, so it burns it. The owner
 * signs `burn_item` (C16, why 3); the credit lands when the burn is seen (onItemEvent ItemBurnt).
 */
async function sellAsset(city: City, key: string, character: string, asset: string): Promise<Reply> {
  return city.once(key, async () => {
    const row = city.store.get(character);
    if (!row) throw refuse.unknown("no such character");
    const r = freeAsset(city, row, asset);
    const why = unsellable(r);
    if (why) throw refuse.notSold(why);
    const price = assayPrice({ id: r.id, pattern: r.pattern ?? undefined, tier: r.tier, rift: typeof r.extra.rift === "string" ? r.extra.rift : undefined }, city.bell());
    if (price <= 0) throw refuse.notSold(`the Assay House does not buy ${r.id}`);
    const transaction = await need("ownerBurnTx")(row.wallet, asset, "assay");
    city.db
      .prepare("INSERT INTO pending_burns (item, character, wallet, why, amount, goods, key, made) VALUES (?, ?, ?, 'assay', ?, '[]', ?, ?) ON CONFLICT (item) DO UPDATE SET character = excluded.character, amount = excluded.amount, key = excluded.key, why = excluded.why, goods = excluded.goods, made = excluded.made")
      .run(asset, character, row.wallet, price, key, Math.floor(city.wall() / 1000));
    return { status: 200, body: { ...city.stateOf(character), transaction, pays: price } };
  });
}

/**
 * At the verdict (C15): a living delver's carried-out goods (C11 `goods`) replace the stacks
 * its pack carried in, over its carry limits into the vault; the dead lose the stacks they
 * carried. The bound start shrinks with what was spent. A pool attempt carried its rift's issue,
 * not the pack, so the pack stays as it was. A result without `goods` (a simulation before
 * T-086) leaves the pack as it was.
 */
function settleGoods(city: City, run: SettleRun, delvers: DelverOut[]): void {
  if (run.poolId) return;
  for (const d of delvers) {
    const row = city.settlementRow(run, d);
    const stacksOut = Array.isArray(d.goods) ? d.goods.filter((g) => typeof g?.id === "string" && Number.isSafeInteger(g.count) && g.count > 0) : undefined;
    if (d.alive !== true) {
      row.pack = row.pack.filter((h) => !isStackHeld(h));
      row.bound = {};
      row.buttons = {};
    } else if (stacksOut) {
      let pack: Held[] = row.pack.filter((h) => !isStackHeld(h));
      let overflow: Held[] = [];
      for (const g of stacksOut) {
        const tryPack = addStack(pack, g.id, g.count);
        if (carryRefusal(tryPack)) overflow = addStack(overflow, g.id, g.count);
        else pack = tryPack;
      }
      row.pack = pack;
      for (const g of overflow) if (isStackHeld(g)) row.vault = addStack(row.vault, g.id, g.count);
      for (const [id, n] of Object.entries(row.bound)) {
        const left = Math.min(n, countOf(row.pack, id));
        if (left > 0) row.bound[id] = left;
        else delete row.bound[id];
      }
      // A button whose stack is spent is cleared; one on an active relic stays with the relic.
      for (const b of ["1", "2"]) {
        const id = row.buttons[b];
        if (id && isStack(id) && countOf(row.pack, id) === 0) delete row.buttons[b];
      }
    }
    city.store.save(row);
  }
}
