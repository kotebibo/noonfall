// The parts of the content data (contract C7) the server needs: which rifts exist, and the
// floors' close ticks and rift chances for the Bell (C12).
// It reads the same files the simulation reads, so the two can never list different ids.

import { readFileSync } from "node:fs";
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

/** The numeric rift ids a run may be started in (the `.nfl` header's rift id). */
export function riftNumbers(): number[] {
  return Object.values(table("rifts")).map((rift) => Number(rift.number));
}

/** Kind, time limit (in ticks) and sealed-rift spoils window for a rift (contract C7). */
export interface RiftInfo {
  number: number;
  kind: "training" | "floor" | "sealed";
  timeLimit: number;
}

/** The rift by its numeric id, or undefined. A sealed rift gives the relay a spoils window to tail. */
export function riftByNumber(number: number): RiftInfo | undefined {
  for (const rift of Object.values(table("rifts"))) {
    if (Number(rift.number) === number) {
      return { number, kind: String(rift.kind ?? "training") as RiftInfo["kind"], timeLimit: Number(rift.time_limit) };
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
}

/** Every rift of rifts.json, in ascending number. */
export function rifts(): RiftEntry[] {
  return Object.entries(table("rifts"))
    .map(([id, rift]) => ({ id, number: Number(rift.number), kind: String(rift.kind ?? ""), floor: Number(rift.floor ?? 0), weight: Number(rift.weight ?? 0) }))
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
