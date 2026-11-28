// The forge and the Assay House's mending (contract C15, T-093): repairs between Bells, at most
// three in a piece's life, and salvage into materials. Wear lives in the registry (C16), so a
// repair writes no chain; a salvage of an asset is a burn the owner signs.
//
//   a repair   missing × list ÷ (2 × maximum), rounded up, × the modifier (sink `repair`); the
//              share is lever 2 of Sinks and Faucets (`repair_share`, 50%)
//   a mend     a relic, at the Assay House, with its assay in place of list (sink `mend`)
//   a salvage  one material of the tier's grade per two units of its slot, at least one, into the pack

import type { IncomingMessage } from "node:http";
import { assayPrice, entry, isEquipment, listPrice, unitsOf } from "./catalog.ts";
import type { City, Reply } from "./city.ts";
import { refuse } from "./errors.ts";
import { need } from "./hooks.ts";
import { Items, materialFor } from "./items.ts";
import { modified } from "./prices.ts";
import { rowView, type RegistryRow } from "./registry.ts";
import { freeAsset, stow, takeOwnPiece } from "./shops.ts";
import type { CityRow } from "./state.ts";

/** At most three repairs in a piece's life (Wear and Repair). */
export const MAX_REPAIRS = 3;

/** The price of putting a piece back to its maximum (before the modifier). */
export function repairCost(r: RegistryRow, repairShare: number, bell: number): { price: number; name: "repair" | "mend" } {
  const missing = Math.max(0, r.durability - r.wear);
  const relic = entry(r.id)?.kind === "relic";
  const list = relic ? assayPrice({ id: r.id }, bell) : listPrice({ id: r.id, pattern: r.pattern ?? undefined, tier: r.tier });
  const price = r.durability > 0 ? Math.ceil((missing * list * repairShare) / (100 * r.durability)) : 0;
  return { price, name: relic ? "mend" : "repair" };
}

/** A piece or asset the character holds and may have mended: its own good, or a free asset of its wallet. */
function heldItem(city: City, row: CityRow, body: Record<string, unknown>): RegistryRow {
  if (typeof body.asset === "string") return freeAsset(city, row, body.asset);
  if (typeof body.ref !== "string") throw refuse.bad("ref or asset is required");
  const r = city.registry.get(body.ref);
  if (!r || r.asset || r.character !== row.asset || !["pack", "vault"].includes(r.state)) throw refuse.unknown(`the character holds no piece ${body.ref}`);
  return r;
}

export function installItems(city: City): Items {
  const items = new Items(city);
  city.items = items;
  city.settler((run, delvers, actions) => items.settle(run, delvers, actions, false));
  city.route(async (req, _url, parts) => routes(city, req, parts));
  return items;
}

async function routes(city: City, req: IncomingMessage, parts: string[]): Promise<Reply | undefined> {
  const [, resource, asset, action] = parts;
  if (resource !== "characters" || parts.length !== 4 || req.method !== "POST") return undefined;
  if (action === "repair") {
    const { a, body } = await city.actor(req, asset);
    return city.act(a, (row) => {
      const r = heldItem(city, row, body);
      if (r.durability <= 0) throw refuse.notSold(`${r.id} does not wear`);
      if (r.repairs >= MAX_REPAIRS) throw refuse.notSold(`${r.key} has had its ${MAX_REPAIRS} repairs`);
      if (r.wear >= r.durability) throw refuse.notSold(`${r.key} is not worn`);
      const { price, name } = repairCost(r, city.price("repair_share"), city.bell());
      const cost = modified(price, row.race, name);
      if (cost > 0) city.ledger.write({ asset: row.asset, delta: -cost, name, key: a.key, ref: r.key });
      const done = city.registry.update(r.key, { wear: r.durability, repairs: r.repairs + 1 }, name === "mend" ? "mended" : "repaired", a.key);
      return { item: rowView(done), paid: cost };
    });
  }
  if (action === "salvage") {
    const { a, body } = await city.actor(req, asset);
    if (typeof body.asset === "string") {
      const item = body.asset;
      return city.once(a.key, async () => {
        const row = city.store.get(asset);
        if (!row) throw refuse.unknown("no such character");
        const r = freeAsset(city, row, item);
        const goods = salvageOf(r);
        const transaction = await need("ownerBurnTx")(row.wallet, item, "salvage");
        city.db
          .prepare("INSERT INTO pending_burns (item, character, wallet, why, amount, goods, key, made) VALUES (?, ?, ?, 'salvage', 0, ?, ?, ?) ON CONFLICT (item) DO UPDATE SET character = excluded.character, why = excluded.why, amount = 0, goods = excluded.goods, key = excluded.key, made = excluded.made")
          .run(item, asset, row.wallet, JSON.stringify(goods), a.key, Math.floor(city.wall() / 1000));
        return { status: 200, body: { ...city.stateOf(asset), transaction, yields: goods } };
      });
    }
    return city.act(a, (row) => {
      const ref = typeof body.ref === "string" ? body.ref : undefined;
      if (!ref) throw refuse.bad("ref or asset is required");
      const r = takeOwnPiece(city, row, ref);
      const goods = salvageOf(r);
      city.registry.update(ref, { state: "lost", character: null }, "salvaged", a.key);
      stow(row, goods, "pack");
      city.store.save(row);
      return { yields: goods };
    });
  }
  return undefined;
}

/** One material of the tier's grade per two units of its slot, at least one (C15). */
function salvageOf(r: RegistryRow): { id: string; count: number }[] {
  if (!isEquipment(r.id)) throw refuse.notSold(`${r.id} is not salvaged`);
  const material = materialFor(r.tier);
  if (!material) throw refuse.notSold(`no material of tier ${r.tier} yet`);
  return [{ id: material, count: Math.max(1, Math.floor(unitsOf(r.id) / 2)) }];
}
