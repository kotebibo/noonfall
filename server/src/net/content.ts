// The parts of the content data (contract C7) the server needs: which rifts exist, and the
// floors' close ticks and rift chances for the Bell (C12).
// It reads the same files the simulation reads, so the two can never list different ids.

import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { config } from "../config.ts";

type Table = Record<string, Record<string, unknown>>;

const cache = new Map<string, Table>();

function table(name: string): Table {
  let loaded = cache.get(name);
  if (!loaded) {
    loaded = JSON.parse(readFileSync(join(config.gameDir, "data", `${name}.json`), "utf8")) as Table;
    cache.set(name, loaded);
  }
  return loaded;
}

/** A content file a later sim task adds ({} until it exists): lords.json arrives with T-121. */
function optional(name: string): Table {
  const path = join(config.gameDir, "data", `${name}.json`);
  if (!cache.has(name) && !existsSync(path)) return {};
  return table(name);
}

/** Forgets the files read, so a test can point config.gameDir at a fixture. */
export function clearContent(): void {
  cache.clear();
}

/** The numeric rift ids a run may be started in (the `.nfl` header's rift id). */
export function riftNumbers(): number[] {
  return Object.values(table("rifts")).map((rift) => Number(rift.number));
}

/** Kind, time limit (in ticks) and sealed-rift spoils window for a rift (contract C7). */
export interface RiftInfo {
  number: number;
  kind: "training" | "floor" | "sealed";
  timeLimit: number;
  band: number;
}

/** The rift by its numeric id, or undefined. A sealed rift gives the relay a spoils window to tail. */
export function riftByNumber(number: number): RiftInfo | undefined {
  for (const rift of Object.values(table("rifts"))) {
    if (Number(rift.number) === number) {
      return { number, kind: String(rift.kind ?? "training") as RiftInfo["kind"], timeLimit: Number(rift.time_limit), band: Number(rift.band ?? 0) };
    }
  }
  return undefined;
}

/** One rift as the Bell record reads it (C7 as amended for M2, C12's opening). */
export interface RiftEntry {
  id: string;
  number: number;
  kind: string;
  /** The floor it opens on by quake (0 for none). */
  floor: number;
  /** Its weight in the opening draw; 0 or absent for a rift that never opens by quake. */
  weight: number;
  offering: boolean;
  mapped: boolean;
}

/** Every rift of rifts.json, in ascending number. */
export function rifts(): RiftEntry[] {
  return Object.entries(table("rifts"))
    .map(([id, rift]) => ({ id, number: Number(rift.number), kind: String(rift.kind ?? ""), floor: Number(rift.floor ?? 0), weight: Number(rift.weight ?? 0), offering: Number(rift.offering ?? 0) === 1, mapped: Object.hasOwn(rift, "map") }))
    .sort((a, b) => a.number - b.number);
}

/** A floor of floors.json (C7 as amended for M2) as the relay and the Bell record read it. */
export interface FloorInfo {
  id: string;
  number: number;
  name: string;
  /** The Bell tick at which the floor closes (C12). */
  closeTick: number;
  /** True for floors 1 to 5 and the Undercroft, rebuilt every Bell. */
  rebuilt: boolean;
  /** In 100: the chance that a rift opens on it in a Bell. */
  riftChance: number;
  /** The floor its portal leads to, 0 for none. */
  next: number;
  portalOpen: boolean;
}

/** Every floor of floors.json, in ascending number. */
export function floors(): FloorInfo[] {
  return Object.entries(table("floors"))
    .map(([id, f]) => ({
      id,
      number: Number(f.number),
      name: String(f.name ?? id),
      closeTick: Number(f.close_tick),
      rebuilt: Number(f.rebuilt ?? 0) === 1,
      riftChance: Number(f.rift_chance ?? 0),
      next: Number(f.next ?? 0),
      portalOpen: Number(f.portal_open ?? 0) === 1,
    }))
    .sort((a, b) => a.number - b.number);
}

/** The floor by its number, or undefined. */
export function floorByNumber(number: number): FloorInfo | undefined {
  return floors().find((f) => f.number === number);
}

/**
 * The floors below `n` a party can reach in one Bell (C12 as amended for M3): floors.json `next`
 * while each floor's portal is open. The same walk as the sim's `Sim.floors_below`.
 */
export function floorsBelow(n: number): number[] {
  const out: number[] = [];
  let f = floorByNumber(n);
  while (f && f.portalOpen && f.next > 0) {
    const next = floorByNumber(f.next);
    if (!next || out.includes(next.number)) break;
    out.push(next.number);
    f = next;
  }
  return out;
}

/** True when a rift lists its relics (rifts.json `relics`, C7 M3, T-085): its warden's relic is picked by stamp. */
export function riftRelics(number: number): boolean {
  for (const rift of Object.values(table("rifts"))) {
    if (Number(rift.number) === number) return Array.isArray(rift.relics) && rift.relics.length > 0;
  }
  return false;
}

/** A floor lord of lords.json (C7 M4) as the server reads it: the schedule, the writ and the trophies. */
export interface LordInfo {
  id: string;
  /** 1 to 255: the lord_wake stamp's lord, the regalia's ItemRef number and LordFirst's seed. */
  number: number;
  name: string;
  floor: number;
  grade: number;
  /** Awake in Bell b when b mod interval = phase. */
  interval: number;
  phase: number;
  /** The default writ price (2 x its grade's shard). */
  writ: number;
  monster: string;
  /** The regalia's id, name and life, when the entry has one. */
  regalia?: { id: string; name: string; life: number };
}

/** Every lord of lords.json, in ascending number; [] until the file exists (sim T-121, T-122). */
export function lords(): LordInfo[] {
  return Object.entries(optional("lords"))
    .map(([id, l]) => {
      const r = l.regalia as Record<string, unknown> | undefined;
      return {
        id,
        number: Number(l.number),
        name: String(l.name ?? id),
        floor: Number(l.floor ?? 0),
        grade: Number(l.grade ?? 0),
        interval: Number(l.interval ?? 0),
        phase: Number(l.phase ?? 0),
        writ: Number(l.writ ?? 0),
        monster: String(l.monster ?? id),
        ...(r && typeof r.id === "string" ? { regalia: { id: r.id, name: String(r.name ?? r.id), life: Number(r.life ?? 0) } } : {}),
      };
    })
    .filter((l) => Number.isInteger(l.number) && l.number >= 1 && l.number <= 255 && l.interval > 0)
    .sort((a, b) => a.number - b.number);
}

/** The lord by id, or undefined. */
export function lordById(id: string): LordInfo | undefined {
  return lords().find((l) => l.id === id);
}

/** The war camp of a floor (floors.json `camp`, C7 M4, T-120): its relics list, or undefined when the floor has none. */
export function campRelics(floor: number): string[] | undefined {
  for (const f of Object.values(table("floors"))) {
    if (Number(f.number) !== floor) continue;
    const camp = f.camp as Record<string, unknown> | undefined;
    if (!camp) return undefined;
    return Array.isArray(camp.relics) ? (camp.relics as unknown[]).map((r) => String((r as { relic?: unknown })?.relic ?? r)) : [];
  }
  return undefined;
}
