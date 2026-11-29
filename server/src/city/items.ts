// The item registry's service (contract C16's off-chain half, C11 as amended for M3; T-093):
// every piece and object of a judged run becomes a registry row or a change to one, and each
// delver's `ItemOut` actions for its record_descent (C6):
//
//   a find, holder >= 0, an asset by C16       minted to the holder's wallet in its record (1), or owed (2)
//   a find, holder >= 0, a good (tier 1)       a good in the holder's pack
//   carried in, its carrier alive, holder >= 0 kept with its new wear: an asset thawed (3); burnt (5) at its final break
//   carried in by a delver who died, taken     held at the Guild for the finder's choice (4)
//   carried in by a delver who died in a sealed rift   held at the Guild for its heir, redeemed at 20% (4)
//   holder -1                                  lost: an asset burnt (5), a good destroyed
//
// Then the owed finds of each holder's wallet its purse can now pay (6), at most eight mints a
// record. An asset's address is the chain's: a new find's row waits under a provisional key
// until ItemMinted or ItemOwed names it (onItemEvent).

import { data, durabilityOf, entry, gear, isEquipment, kindOf, relicTier } from "./catalog.ts";
import type { City, DelverOut, ItemActions, SettleRun } from "./city.ts";
import { refuse } from "./errors.ts";
import { cityHooks } from "./hooks.ts";
import { riftByNumber } from "../net/content.ts";
import type { RegistryRow } from "./registry.ts";
import { canonical, keyOf, takeKey, type CityRow } from "./state.ts";

/** C6 ItemOut actions. */
export const MINT = 1;
export const OWE = 2;
export const THAW = 3;
export const GUILD = 4;
export const BURN = 5;
export const MINT_OWED = 6;
/** At most eight mints in a record (C6 MAX_ITEMS). */
export const MAX_ITEMS = 8;

/** C10's colour enumeration, for a filled phial's ItemRef pattern. */
export const COLOURS = ["empty", "red", "orange", "gold", "yellow", "green", "blue", "navy", "violet", "white", "grey", "brown", "black", "rainbow"] as const;

/** What a mint costs a purse, and what it must keep (C16): 7,736,160 lamports at today's rent for one mint. */
export const MINT_NEEDS = 7_736_160;
export const PURSE_MIN = 890_880;

export interface ItemRef {
  kind: number;
  number: number;
  pattern: number;
  tier: number;
}

export interface ItemOut {
  action: number;
  item: ItemRef;
  descents: number;
  place: number;
  name: string;
}

/** One C11 M3 `items` entry. */
export interface ItemEntry {
  id: string;
  /** C11 M4: a regalia or lordstone found in a writless kill, taken by the Guild at the gate. */
  seized?: boolean;
  pattern?: string;
  tier?: number;
  asset: string | null;
  from: number;
  index: number;
  holder: number;
  taken: number;
  wear?: number;
  wearSpent?: number;
  essence?: string;
  colour?: string;
  rift?: string;
}

const ZERO_REF: ItemRef = { kind: 0, number: 0, pattern: 0, tier: 0 };
const ROMAN = ["", "I", "II", "III", "IV", "V"];

const dataTable = data;

/** Kinds that are item assets whatever their tier (C16, C16 M4). */
const ASSET_KINDS = new Set(["relic", "riftkey", "phial", "regalia", "lordstone"]);

/** The registry's kind of an item: equipment, relic, riftkey, phial, regalia or lordstone. */
export function registryKind(id: string): string {
  const kind = kindOf(id);
  if (kind && ASSET_KINDS.has(kind)) return kind;
  return "equipment";
}

/** True for what becomes an item asset (C16): equipment of tiers 2 to 5, relics, riftkeys, filled phials, regalia and lordstones. */
export function isAssetKind(e: { id: string; tier?: number; essence?: string; colour?: string }): boolean {
  const kind = kindOf(e.id);
  if (kind === "phial") return !!e.essence && !!e.colour;
  if (kind && ASSET_KINDS.has(kind)) return true;
  return isEquipment(e.id) && (e.tier ?? 1) >= 2 && (e.tier ?? 1) <= 5;
}

/**
 * The floor a lordstone belongs to, and that floor's name: items.json `floor`, else the floor of
 * the lords.json lord whose `lordstone` names it (every M4 lord's stone is Floor 1's `lordstone`).
 */
function lordstoneFloor(id: string): { number: number; name: string } | undefined {
  let floor = Number(entry(id)?.floor ?? 0);
  if (!floor) {
    const lord = Object.values(dataTable("lords")).find((l) => (l.lordstone as { id?: unknown } | undefined)?.id === id);
    floor = Number((lord?.lordstone as { floor?: unknown } | undefined)?.floor ?? lord?.floor ?? 0);
  }
  if (!floor) return undefined;
  const f = Object.values(dataTable("floors")).find((x) => Number(x.number) === floor);
  return { number: floor, name: String(f?.name ?? `Floor ${floor}`) };
}

/** The ItemRef of a find (C16's identity table), or undefined when its content is missing. */
export function itemRef(e: { id: string; pattern?: string | null; tier?: number; essence?: string; colour?: string; rift?: string }): ItemRef | undefined {
  const ent = entry(e.id);
  if (!ent) return undefined;
  const kind = registryKind(e.id);
  if (kind === "relic") return { kind: 2, number: Number(ent.number), pattern: 0, tier: relicTier(e.id) };
  // C16 M4: a regalia is its lord's number, a lordstone its floor's.
  if (kind === "regalia") return Number(ent.number) > 0 ? { kind: 5, number: Number(ent.number), pattern: 0, tier: 0 } : undefined;
  if (kind === "lordstone") {
    const floor = lordstoneFloor(e.id);
    return floor ? { kind: 6, number: floor.number, pattern: 0, tier: 0 } : undefined;
  }
  if (kind === "riftkey") {
    const rift = e.rift ? dataTable("rifts")[e.rift] : undefined;
    return rift ? { kind: 3, number: Number(rift.number), pattern: 0, tier: 0 } : undefined;
  }
  if (kind === "phial") {
    const essence = e.essence ? dataTable("essences")[e.essence] : undefined;
    const colour = COLOURS.indexOf((e.colour ?? "") as (typeof COLOURS)[number]);
    return essence && colour > 0 ? { kind: 4, number: Number(essence.number), pattern: colour, tier: 0 } : undefined;
  }
  const patterns = ent.patterns as Record<string, { number?: number }> | undefined;
  const pattern = e.pattern && patterns?.[e.pattern] ? Number(patterns[e.pattern].number) : 0;
  return pattern ? { kind: 1, number: Number(ent.number), pattern, tier: e.tier ?? 1 } : undefined;
}

/** The asset's name (C16), at most 32 bytes: "Mail body II", "№9311 Rimeseal Ring", "Phial of Goblin (green)", "Riftkey of the Rimehollow". */
export function itemName(e: { id: string; pattern?: string | null; tier?: number; essence?: string; colour?: string; rift?: string }): string {
  const ent = entry(e.id);
  const kind = registryKind(e.id);
  let name: string;
  if (kind === "relic") name = `№${ent?.number} ${ent?.name ?? e.id}`;
  else if (kind === "regalia") name = `${String(ent?.name ?? e.id)}, regalia of ${String(ent?.lordName ?? ent?.lord ?? "")}`;
  else if (kind === "lordstone") name = `Lordstone of ${(lordstoneFloor(e.id)?.name ?? "").replace(/^The /, "the ")}`;
  else if (kind === "riftkey") name = `Riftkey of ${String(dataTable("rifts")[e.rift ?? ""]?.name ?? e.rift).replace(/^The /, "the ")}`;
  else if (kind === "phial") name = `Phial of ${String(dataTable("essences")[e.essence ?? ""]?.name ?? e.essence).replace(/ Essence$/, "")} (${e.colour})`;
  else {
    const pattern = e.pattern ? e.pattern[0].toUpperCase() + e.pattern.slice(1).replaceAll("_", " ") : "";
    name = `${pattern} ${String(ent?.name ?? e.id).toLowerCase()} ${ROMAN[e.tier ?? 1] ?? e.tier}`.trim();
  }
  let result = "";
  for (const character of name) {
    if (Buffer.byteLength(result + character, "utf8") > 32) break;
    result += character;
  }
  return result;
}

export class Items {
  #city: City;
  /** Purse balances read before a settlement (purseLamports is async; the settlement is one transaction). */
  purses = new Map<string, number>();

  constructor(city: City) {
    this.#city = city;
  }

  /** The keys of the carrier's pieces in its sheet order: matched by id, pattern, tier and wear, or by asset. */
  #carriedKeys(row: CityRow, sheetItems: { id: string; pattern?: string; tier?: number; wear?: number; asset?: string }[]): (string | undefined)[] {
    const city = this.#city;
    const pool: RegistryRow[] = [];
    for (const w of Object.values(row.worn)) if ("ref" in w) pool.push(city.registry.get(w.ref)!);
    for (const h of row.pack) if ("ref" in h) pool.push(city.registry.get(h.ref)!);
    const taken = new Set<string>();
    return sheetItems.map((s) => {
      if (s.asset) return s.asset;
      const found = pool.find((r) => r && !taken.has(r.key) && r.id === s.id && (r.pattern ?? undefined) === s.pattern && r.tier === (s.tier ?? r.tier) && (s.wear === undefined || r.wear === s.wear));
      if (!found) return undefined;
      taken.add(found.key);
      return found.key;
    });
  }

  /** The settlement's item step (C11 M3's table). Writes rows and returns each delver's actions. */
  settle(run: SettleRun, delvers: DelverOut[], actions: ItemActions, held: boolean): void {
    const city = this.#city;
    // A result before C11 M3 lists only the slice's relic, without `from`: nothing to settle but owed mints.
    const all = (run.items ?? []) as ItemEntry[];
    const entries = all.some((e) => typeof e?.from === "number") ? all : [];
    const sealedRift = !run.bell && riftByNumber(run.rift)?.kind === "sealed";
    const bySlot = new Map(delvers.map((d) => [d.slot, d]));
    const rows = new Map<number, CityRow>();
    const rowOf = (slot: number) => {
      if (!rows.has(slot)) rows.set(slot, city.settlementRow(run, bySlot.get(slot) ?? ({ slot, asset: run.players[slot]?.character, alive: false } as DelverOut)));
      return rows.get(slot)!;
    };
    const keysOf = new Map<number, (string | undefined)[]>();
    const keyFor = (slot: number, index: number): string | undefined => {
      if (!keysOf.has(slot)) {
        const sheet = run.sheets[slot] as { items?: { id: string; pattern?: string; tier?: number; wear?: number; asset?: string }[] } | undefined;
        keysOf.set(slot, this.#carriedKeys(rowOf(slot), sheet?.items ?? []));
      }
      return keysOf.get(slot)![index];
    };
    const carried: { slot: number; index: number; action: ItemOut }[] = [];
    const finds = new Map<string, ItemOut[]>();
    for (const it of entries) {
      if (it.from >= 0) {
        const key = it.asset ?? keyFor(it.from, it.index);
        if (!key) continue;
        const r = city.registry.get(key);
        const carrier = bySlot.get(it.from);
        const carrierRow = rowOf(it.from);
        if (r && typeof it.wear === "number") city.registry.update(key, { wear: it.wear }, "run", run.runId);
        const isAsset = !!it.asset;
        const out = (action: number) => (isAsset ? carried.push({ slot: it.from, index: it.index, action: { action, item: ZERO_REF, descents: 0, place: 0, name: "" } }) : undefined);
        const remove = () => {
          carrierRow.pack = takeKey(carrierRow.pack, key) ?? carrierRow.pack;
          for (const slot of Object.keys(carrierRow.worn)) if (keyOf(carrierRow.worn[slot] as never) === key) delete carrierRow.worn[slot];
          if (carrierRow.heirloom === key && carrier?.alive === true) carrierRow.heirloom = null;
        };
        if (carrier?.alive === true && it.holder >= 0) {
          const broke = r && typeof it.wear === "number" && it.wear <= 0 && r.repairs >= 3;
          if (broke) {
            out(BURN);
            remove();
            if (r) city.registry.update(key, { state: isAsset ? "burnt" : "lost", character: null }, "final break", run.runId);
          } else {
            out(THAW);
            if (r) city.registry.update(key, { state: isAsset ? "free" : "pack" }, "carried out", run.runId);
          }
        } else if (carrier?.alive !== true && (sealedRift || (it.taken >= 0 && it.holder >= 0))) {
          out(GUILD);
          remove();
          const finder = sealedRift ? undefined : run.players[it.holder];
          city.bank?.hold({ dead: carrierRow.asset, finder: finder?.character, finderWallet: finder?.wallet, item: key, isAsset, sealed: sealedRift, heirloom: r?.heirloom === true || carrierRow.heirloom === key, runId: run.runId });
        } else {
          out(BURN);
          remove();
          if (r) city.registry.update(key, { state: isAsset ? "burnt" : "lost", character: null }, "lost in the Hollow", run.runId);
        }
        continue;
      }
      // A find.
      if (it.holder < 0) continue;
      if (it.seized === true) {
        // C15 M4: a seized trophy writes a registry row `seized` and nothing else: no action, no mint, no ledger.
        const holderAsset = run.players[it.holder]?.character ?? null;
        const ref = itemRef(it);
        city.registry.add({ key: `seized:${run.runId}:${it.index}:${it.holder}`, asset: true, kind: registryKind(it.id), id: it.id, pattern: null, tier: 0, number: ref?.number ?? 0, wear: durabilityOf({ id: it.id }), durability: durabilityOf({ id: it.id }), state: "seized", character: holderAsset, wallet: run.players[it.holder]?.wallet ?? null, extra: {}, origin: { character: holderAsset, runId: run.runId, bell: run.bell } }, "seized at the gate", run.runId);
        continue;
      }
      const holder = bySlot.get(it.holder);
      if (holder?.alive !== true) continue;
      const holderRow = rowOf(it.holder);
      const wear = typeof it.wear === "number" ? it.wear : durabilityOf({ id: it.id, pattern: it.pattern, tier: it.tier });
      const durability = durabilityOf({ id: it.id, pattern: it.pattern, tier: it.tier });
      const extra: Record<string, unknown> = {};
      if (it.essence) extra.essence = it.essence;
      if (it.colour) extra.colour = it.colour;
      if (it.rift) extra.rift = it.rift;
      const origin = { character: holderRow.asset, runId: run.runId, bell: run.bell };
      if (!isAssetKind(it)) {
        // A tier-1 piece: a good in the holder's pack.
        const piece = city.registry.add({ asset: false, kind: registryKind(it.id), id: it.id, pattern: it.pattern ?? null, tier: it.tier ?? 1, number: Number(entry(it.id)?.number ?? 0), wear, durability, state: "pack", character: holderRow.asset, wallet: holderRow.wallet, extra, origin }, "found", run.runId);
        holderRow.pack = canonical([...holderRow.pack, { ref: piece.key }]);
        continue;
      }
      const ref = itemRef(it);
      if (!ref) continue;
      const list = finds.get(holderRow.asset) ?? [];
      const place = list.length;
      const action: ItemOut = { action: held ? OWE : MINT, item: ref, descents: 0, place: 0, name: itemName(it) };
      list.push(action);
      finds.set(holderRow.asset, list);
      city.registry.add({ key: `find:${run.runId}:${holderRow.asset}:${place}`, asset: true, kind: registryKind(it.id), id: it.id, pattern: it.pattern ?? null, tier: ref.kind === 2 ? ref.tier : it.tier ?? 0, number: ref.number, wear, durability, state: "pending", character: holderRow.asset, wallet: holderRow.wallet, extra, origin: { ...origin, place } }, "found", run.runId);
    }
    for (const row of rows.values()) city.store.save(row);
    // Each delver's record: its carried assets first, in begin_descent's (sheet) order; then its finds, then owed mints.
    for (const d of delvers) {
      const mine = carried.filter((c) => c.slot === d.slot).sort((a, b) => a.index - b.index).map((c) => c.action);
      const found = finds.get(d.asset) ?? [];
      const list: ItemOut[] = [...mine];
      let mints = 0;
      for (const f of found) {
        if (mints < MAX_ITEMS) {
          list.push(f);
          mints += 1;
        }
        // A find beyond eight mints is owed with no entry, at the places after the record's last entry.
      }
      if (d.alive === true && !held) {
        const wallet = rowOf(d.slot).wallet;
        let can = Math.max(0, Math.floor(((this.purses.get(wallet) ?? 0) - PURSE_MIN) / (MINT_NEEDS - PURSE_MIN)) - found.length);
        for (const owed of city.registry.where("wallet", wallet, ["owed"])) {
          if (mints >= MAX_ITEMS || can <= 0) break;
          const ref = itemRef({ id: owed.id, pattern: owed.pattern, tier: owed.tier, essence: owed.extra.essence as string, colour: owed.extra.colour as string, rift: owed.extra.rift as string });
          if (!ref) continue;
          list.push({ action: MINT_OWED, item: ref, descents: Number(owed.origin.descent ?? 0), place: Number(owed.origin.place ?? 0), name: itemName({ ...owed, essence: owed.extra.essence as string, colour: owed.extra.colour as string, rift: owed.extra.rift as string }) });
          mints += 1;
          can -= 1;
        }
      }
      if (list.length) actions[d.asset] = list;
    }
  }

  /** The wallets whose purses a settlement reads (holders with owed finds), read before its transaction. */
  async readPurses(run: SettleRun): Promise<void> {
    this.purses.clear();
    const hook = cityHooks().purseLamports;
    if (!hook) return;
    for (const p of run.players) {
      if (this.purses.has(p.wallet)) continue;
      if (!this.#city.registry.where("wallet", p.wallet, ["owed"]).length && !(run.items ?? []).length) continue;
      try {
        this.purses.set(p.wallet, await hook(p.wallet));
      } catch {
        this.purses.set(p.wallet, 0);
      }
    }
  }

  /**
   * The chain's item events into the registry (C5 M3 `onItemEvent`, from the indexer): a find's
   * address and its mint or owe, a release, a burn (and what an Assay House sale or a salvage
   * pays), and the market's listings (C17).
   */
  event(e: { kind: string; asset: string; character?: string; descents?: number; place?: number; to?: string; owner?: string; why?: number; signature?: string; [k: string]: unknown }): void {
    const city = this.#city;
    city.ledger.atomic(() => {
      if (e.kind === "ItemMinted" || e.kind === "ItemOwed") {
        const state = e.kind === "ItemMinted" ? "free" : "owed";
        let row = city.registry.get(e.asset);
        if (!row && e.character !== undefined && e.place !== undefined) {
          const pending = city.db.prepare("SELECT key FROM registry WHERE state = 'pending' AND character = ? AND key LIKE 'find:%' AND key LIKE ? ORDER BY key DESC LIMIT 1").get(e.character, `%:${e.place}`) as { key: string } | undefined;
          if (pending) {
            city.registry.rekey(pending.key, e.asset);
            row = city.registry.get(e.asset);
          }
        }
        if (!row) return;
        city.registry.update(e.asset, { state, ...(e.owner ? { wallet: e.owner } : {}) }, e.kind === "ItemMinted" ? "minted" : "owed", "", e.signature);
        if (e.descents !== undefined) city.registry.setOrigin(e.asset, { descent: e.descents, place: e.place });
        return;
      }
      const row = city.registry.get(e.asset);
      if (!row) return;
      if (e.kind === "ItemReleased") city.registry.update(e.asset, { state: "free", wallet: e.to ?? row.wallet }, "released", "", e.signature);
      else if (e.kind === "ItemBurnt") {
        city.registry.update(e.asset, { state: "burnt" }, "burnt", "", e.signature);
        const pending = city.db.prepare("SELECT * FROM pending_burns WHERE item = ?").get(e.asset) as { character: string; why: string; amount: number; goods: string; key: string } | undefined;
        if (pending) {
          const holder = city.store.get(pending.character);
          // P7: an asset ever bought on the wallet rail is assayed for marked shards only (C14).
          const marked = row.extra.railBought === true ? pending.amount : 0;
          if (pending.amount > 0) city.ledger.write({ asset: pending.character, delta: pending.amount, name: "assay", key: pending.key, ref: e.asset, marked });
          if (holder) {
            for (const g of JSON.parse(pending.goods) as { id: string; count: number }[]) holder.pack = canonical([...holder.pack, g]);
            holder.pack = takeKey(holder.pack, e.asset) ?? holder.pack;
            for (const slot of Object.keys(holder.worn)) if (keyOf(holder.worn[slot] as never) === e.asset) delete holder.worn[slot];
            city.store.save(holder);
          }
          city.db.prepare("DELETE FROM pending_burns WHERE item = ?").run(e.asset);
        }
      } else if (e.kind === "ItemListed") city.registry.update(e.asset, { state: "listed" }, "listed", String(e.listing_id ?? ""), e.signature);
      else if (e.kind === "ItemDelisted") city.registry.update(e.asset, { state: "free" }, "delisted", "", e.signature);
      else if (e.kind === "ItemSold") city.registry.update(e.asset, { state: "free", wallet: String(e.buyer ?? row.wallet) }, "sold", String(e.listing_id ?? ""), e.signature);
      else if (e.kind === "ItemBought") {
        // P7: a SOL or USDC sale; the asset is railBought for good, so its later sale or assay credits marked shards (C14).
        city.registry.update(e.asset, { state: "free", wallet: String(e.buyer ?? row.wallet) }, "bought", String(e.listing_id ?? ""), e.signature);
        city.registry.markExtra(e.asset, { railBought: true });
      }
      city.onItemEvent?.(e);
    });
  }

  /** The relay's relic_pick mask for a rift (C13 M3): bit i when the i-th relic of its list is capped. Four-digit relics never are. */
  relicMask(rift: number): number {
    const r = Object.values(dataTable("rifts")).find((x) => Number(x.number) === rift);
    const list = Array.isArray(r?.relics) ? (r!.relics as { relic: string }[]) : [];
    return this.maskOf(list.map((x) => x.relic));
  }

  /** The same mask over a list of relic ids, in list order (a war camp's `relics`, C13 M4). */
  maskOf(relics: string[]): number {
    let mask = 0;
    relics.forEach((relic, i) => {
      // Caps for three-digit and better relics arrive with their supply rules (M4 and later).
      if (relicTier(relic) < 4 && this.mintedThisWeek(relic) > 0) mask |= 1 << i;
    });
    return mask;
  }

  /** Mints of a relic in the current week (336 Bells), from the registry (C16 relic supply). */
  mintedThisWeek(relic: string): number {
    const city = this.#city;
    const week = Math.floor(city.bell() / 336);
    const rows = city.db.prepare("SELECT origin FROM registry WHERE id = ? AND asset = 1 AND state != 'pending'").all(relic) as { origin: string }[];
    return rows.filter((r) => Math.floor(Number(JSON.parse(r.origin).bell ?? 0) / 336) === week).length;
  }
}

/** A refusal for an item the character does not hold. */
export function noItem(key: string) {
  return refuse.unknown(`the character holds no item ${key}`);
}

/** The material a piece of tier t salvages into: items.json's material of the tier's grade (bands.json gear). */
export function materialFor(tier: number): string | undefined {
  const grade = gear(tier)?.materialGrade;
  if (!grade) return undefined;
  const items = dataTable("items");
  return Object.keys(items).find((id) => items[id].kind === "material" && Number(items[id].grade) === grade);
}
