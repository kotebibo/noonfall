// The content the city reads (contract C7 as amended for M3): list prices, carry limits, what a
// stall or smithy sells, assay values, durability, the bound kit, races and essences. It reads
// the same files the simulation reads, so the two can never price or name a thing differently.
// Files a later sim task adds (relics.json and grades.json with T-085; equipment entries and
// bands.json `gear` with T-084) are read when they exist, and what needs them refuses until then.

import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { config } from "../config.ts";
import { priceAt } from "./prices.ts";

type Entry = Record<string, unknown>;
type Table = Record<string, Entry>;

const cache = new Map<string, Table>();

function table(name: string): Table {
  let loaded = cache.get(name);
  if (!loaded) {
    const path = join(config.gameDir, "data", `${name}.json`);
    loaded = existsSync(path) ? (JSON.parse(readFileSync(path, "utf8")) as Table) : {};
    cache.set(name, loaded);
  }
  return loaded;
}

/** A content file by name, as the city reads it ({} when absent). */
export function data(name: string): Table {
  return table(name);
}

/** Forgets the files read, so a test can point config.gameDir somewhere else. */
export function clearCatalog(): void {
  cache.clear();
}

const num = (v: unknown, fallback = 0) => (typeof v === "number" && Number.isFinite(v) ? v : fallback);

/** An items.json or relics.json entry, or a lord's regalia (ids are unique across the three, C7 M4). */
export function entry(id: string): Entry | undefined {
  // A relic moves from items.json to relics.json with T-085; relics.json wins while both hold it.
  if (Object.hasOwn(table("relics"), id)) return { ...table("relics")[id], kind: "relic" };
  if (Object.hasOwn(table("items"), id)) return table("items")[id];
  const regalia = regaliaOf(id);
  if (regalia) return regalia;
  return undefined;
}

/**
 * A floor lord's regalia (lords.json `regalia`, C7 M4) as an entry: kind `regalia`, its lord's
 * number and name. Never sold by the city and not bought by the Assay House (price 0).
 */
export function regaliaOf(id: string): Entry | undefined {
  for (const [lord, l] of Object.entries(table("lords"))) {
    const r = l.regalia as Entry | undefined;
    if (r && (r.id === id || (r.id === undefined && lord === id))) return { ...r, kind: "regalia", lord, lordName: String(l.name ?? lord), number: num(l.number), price: 0 };
  }
  return undefined;
}

export function kindOf(id: string): string | undefined {
  const e = entry(id);
  return e ? String(e.kind ?? "") : undefined;
}

/** Stack kinds: counted goods (C16: consumables, tools, materials, scrolls, empty phials). */
const STACK_KINDS = new Set(["consumable", "draught", "tool", "material", "scroll", "phial", "offering"]);

/** True for an id that is held as a stack (`{id, count}`). */
export function isStack(id: string): boolean {
  return STACK_KINDS.has(kindOf(id) ?? "");
}

/** True for an entry that is a piece of equipment with patterns (T-084). */
export function isEquipment(id: string): boolean {
  const e = entry(id);
  return !!e && typeof e.patterns === "object" && e.patterns !== null;
}

/** The slot an equipment entry fills (`weapon`, `offhand`, `body`, `head`, `hands`, `feet`, `trinket`). */
export function slotOf(id: string): string | undefined {
  const e = entry(id);
  if (!e) return undefined;
  if (typeof e.slot === "string") return e.slot;
  if (e.kind === "weapon") return "weapon";
  if (id === "plain_clothes" || e.kind === "armour") return "body";
  return undefined;
}

/** The C9 slots a piece may be worn in, in sheet order. */
export const WORN_SLOTS = ["weapon", "offhand", "body", "head", "hands", "feet", "trinket1", "trinket2"] as const;

export function slotFits(slot: string, id: string): boolean {
  const s = slotOf(id);
  if (!s) return false;
  return s === "trinket" ? slot === "trinket1" || slot === "trinket2" : s === slot;
}

/** The units of a piece (weapon 2, offhand 2, body 3, the others 1; C7 M3). */
export function unitsOf(id: string): number {
  const e = entry(id);
  const units = num(e?.units, 0);
  if (units > 0) return units;
  const slot = slotOf(id);
  return slot === "weapon" || slot === "offhand" ? 2 : slot === "body" ? 3 : 1;
}

/** bands.json `gear` for tier t (C7 M3), or undefined before T-084. */
export function gear(tier: number): { base: number; unitPrice: number; durability: number; materialGrade: number } | undefined {
  const g = table("bands")[String(tier)]?.gear as Entry | undefined;
  if (!g) return undefined;
  return { base: num(g.base), unitPrice: num(g.unit_price), durability: num(g.durability), materialGrade: num(g.material) };
}

/** grades.json: a grade's noonshard value (C7 M3), or undefined before T-085. */
export function gradeShard(grade: number): number | undefined {
  const g = table("grades")[String(grade)];
  return g ? num(g.shard) : undefined;
}

/** What the city sells it from: "stall", "smithy", or undefined. */
export function soldBy(id: string): "stall" | "smithy" | undefined {
  const sold = entry(id)?.sold;
  return sold === "stall" || sold === "smithy" ? sold : undefined;
}

/** A good as the city prices it: a stack id, or a piece (id, pattern, tier). */
export interface GoodSpec {
  id: string;
  pattern?: string;
  tier?: number;
  /** A riftkey's rift; a filled phial's essence. */
  rift?: string;
}

/** The list price of one unit (C15 "where prices live"); 0 when the city never sells it. */
export function listPrice(good: GoodSpec): number {
  const e = entry(good.id);
  if (!e) return 0;
  if (isEquipment(good.id)) {
    const g = gear(good.tier ?? 1);
    return g ? unitsOf(good.id) * g.unitPrice : 0;
  }
  if (e.kind === "material") {
    const shard = gradeShard(num(e.grade));
    return num(e.price) || (shard ? 2 * shard : 0);
  }
  return num(e.price);
}

/** The rift a riftkey opens, and its warden's grade, for its assay. */
function wardenGrade(rift: string | undefined): number | undefined {
  if (!rift) return undefined;
  const r = table("rifts")[rift];
  const warden = typeof r?.warden === "string" ? r.warden : undefined;
  const m = warden ? table("monsters")[warden] : undefined;
  return m ? num(m.grade) : undefined;
}

/**
 * What the Assay House pays for one unit (C15 `sell`): half list (lever 1, `assay_rate`); a
 * material its grade's shard; a riftkey twice its warden's grade's shard; a relic its `assay`.
 * 0 for what it does not buy.
 */
export function assayPrice(good: GoodSpec, bell: number): number {
  const e = entry(good.id);
  if (!e) return 0;
  if (e.kind === "relic") return num(e.assay);
  if (e.kind === "offering") return gradeShard(num(e.grade, 8)) ?? 100;
  if (e.kind === "material") return gradeShard(num(e.grade)) ?? Math.floor(listPrice(good) / 2);
  if (e.kind === "riftkey") {
    const grade = wardenGrade(good.rift);
    const shard = grade ? gradeShard(grade) : undefined;
    return shard ? 2 * shard : 0;
  }
  return Math.floor((listPrice(good) * priceAt("assay_rate", bell)) / 100);
}

/** The carry limit of an id (0 = weight only) and its shared limit, if any (C7 M3). */
export function carryOf(id: string): { carry: number; limit?: { name: string; max: number } } {
  const e = entry(id);
  const carry = num(e?.carry);
  const name = typeof e?.limit === "string" ? e.limit : undefined;
  if (!name) return { carry };
  // A shared limit's maximum is its members' carry (the six draughts share "draught", 6).
  const max = Math.max(0, ...Object.values(table("items")).filter((x) => x.limit === name).map((x) => num(x.carry)));
  return { carry, limit: { name, max } };
}

/** The durability of a piece of tier t, or a relic's life or uses (C16). */
export function durabilityOf(good: GoodSpec): number {
  const e = entry(good.id);
  if (!e) return 0;
  if (e.kind === "relic") return num(e.life) || num(e.uses);
  // A regalia wears like a relic, by its life (C16 M4); a lordstone never wears.
  if (e.kind === "regalia") return num(e.life);
  if (isEquipment(good.id)) return gear(good.tier ?? 1)?.durability ?? 0;
  return 0;
}

/** True for an active relic or a consumable, which may sit on a button (C9 M3). */
export function buttonable(id: string): boolean {
  const e = entry(id);
  if (!e) return false;
  if (e.kind === "consumable" || e.kind === "draught") return true;
  return e.kind === "relic" && num(e.cooldown) > 0 && (num(e.uses) > 0 || e.active === 1);
}

/** The class's bound kit (classes.json `start`, C7 M3): the weapon and clothes worn, the torch and rations in the pack. */
export function classStart(cls: string | null | undefined): { id: string; count: number }[] {
  const c = cls ? table("classes")[cls] : undefined;
  return Array.isArray(c?.start) ? (c!.start as { id: string; count: number }[]).map((s) => ({ id: String(s.id), count: num(s.count, 1) })) : [];
}

export function classWeapon(cls: string | null | undefined): string | undefined {
  const c = cls ? table("classes")[cls] : undefined;
  return typeof c?.weapon === "string" ? c.weapon : undefined;
}

/** Every id the stalls and smithies sell, with its list price (C15 `GET /api/city/prices`). */
export function goodsOnSale(): Record<string, { price: number; where: "stall" | "smithy"; tiers?: Record<string, number> }> {
  const out: Record<string, { price: number; where: "stall" | "smithy"; tiers?: Record<string, number> }> = {};
  for (const id of Object.keys(table("items")).sort()) {
    const where = soldBy(id);
    if (!where) continue;
    if (where === "smithy" && isEquipment(id)) {
      const tiers: Record<string, number> = {};
      for (const t of [1, 2]) {
        const p = listPrice({ id, tier: t });
        if (p > 0) tiers[String(t)] = p;
      }
      out[id] = { price: tiers["1"] ?? 0, where, tiers };
    } else {
      out[id] = { price: listPrice({ id }), where };
    }
  }
  return out;
}

/** An essence's printed grade and kind (`normal`, `warden`, `floor_lord`) from essences.json. */
export function essenceInfo(id: string): { grade: number; kind: string; name: string } | undefined {
  const e = table("essences")[id];
  return e ? { grade: num(e.grade), kind: String(e.kind ?? "normal"), name: String(e.name ?? id) } : undefined;
}

/** The patterns an equipment entry has. */
export function patternsOf(id: string): string[] {
  const p = entry(id)?.patterns;
  return p && typeof p === "object" ? Object.keys(p as object) : [];
}

/** A rift's `issue` (C7 M3): the consumables every member of its pool attempt carries. */
export function riftIssue(rift: string | number): { id: string; count: number }[] {
  const r = typeof rift === "number" ? Object.values(table("rifts")).find((x) => num(x.number) === rift) : table("rifts")[rift];
  return Array.isArray(r?.issue) ? (r!.issue as { id: string; count: number }[]).map((s) => ({ id: String(s.id), count: num(s.count, 1) })) : [];
}

/** A relic's tier by digits (4, 3, 2 or 1). */
export function relicTier(id: string): number {
  const e = entry(id);
  return e?.kind === "relic" ? num(e.tier) : 0;
}
