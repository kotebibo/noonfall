// The content data (contract C7) the chain side reads: the program stores numbers, the sheet and
// the views use ids, so every lookup here goes both ways. It reads the same game/data files the
// simulation reads.

import { readFileSync } from "node:fs";
import { join } from "node:path";
import { config } from "../config.ts";

type Row = Record<string, unknown>;

export interface Named {
  id: string;
  number: number;
  name: string;
}

export interface Race extends Named {
  /** The roll weight; the six sum to 100. */
  weight: number;
  floors: Record<string, number>;
  ceilings: Record<string, number>;
}

export interface ClassDef extends Named {
  start: { id: string; count: number }[];
}

export interface Stat {
  index: number;
  code: string;
  bp: number;
  cap: number;
  /** The deal's every-race floor (stats.json `floor`), 0 where there is none. */
  floor: number;
}

export interface Essence extends Named {
  grade: number;
  kind: "normal" | "warden" | "lord";
}

export interface Rift extends Named {
  kind: "training" | "floor" | "sealed";
  floor: number;
  band: number;
}

export interface Catalogue {
  stats: Stat[];
  statByCode: Map<string, Stat>;
  races: Map<number, Race>;
  raceById: Map<string, Race>;
  classes: Map<number, ClassDef>;
  classById: Map<string, ClassDef>;
  essences: Map<number, Essence>;
  essenceById: Map<string, Essence>;
  monsters: Map<number, Named>;
  monsterById: Map<string, Named>;
  rifts: Map<number, Rift>;
}

function load(dir: string, name: string): Record<string, Row> {
  return JSON.parse(readFileSync(join(dir, `${name}.json`), "utf8")) as Record<string, Row>;
}

function keyed<T extends Named>(table: Record<string, Row>, make: (id: string, row: Row) => T): [Map<number, T>, Map<string, T>] {
  const byNumber = new Map<number, T>();
  const byId = new Map<string, T>();
  for (const [id, row] of Object.entries(table)) {
    const item = make(id, row);
    if (byNumber.has(item.number)) throw new Error(`content: number ${item.number} is used twice (${id})`);
    byNumber.set(item.number, item);
    byId.set(id, item);
  }
  return [byNumber, byId];
}

const ints = (value: unknown): Record<string, number> =>
  Object.fromEntries(Object.entries((value ?? {}) as Record<string, unknown>).map(([k, v]) => [k, Number(v)]));

/** Reads the catalogue from a game/data directory. */
export function readCatalogue(dataDir: string): Catalogue {
  const stats = ((load(dataDir, "stats") as unknown as { stats: Row[] }).stats).map((row) => ({
    index: Number(row.index),
    code: String(row.code),
    bp: Number(row.bp),
    cap: Number(row.cap),
    floor: Number(row.floor ?? 0),
  }));
  stats.sort((a, b) => a.index - b.index);
  stats.forEach((stat, i) => {
    if (stat.index !== i) throw new Error(`content: stats.json skips index ${i}`);
  });
  const [races, raceById] = keyed(load(dataDir, "races"), (id, row) => ({
    id, number: Number(row.number), name: String(row.name), weight: Number(row.weight ?? 0), floors: ints(row.floors), ceilings: ints(row.ceilings),
  }));
  const [classes, classById] = keyed(load(dataDir, "classes"), (id, row) => ({
    id, number: Number(row.number), name: String(row.name),
    start: ((row.start ?? []) as Row[]).map((item) => ({ id: String(item.id), count: Number(item.count) })),
  }));
  const [essences, essenceById] = keyed(load(dataDir, "essences"), (id, row) => ({
    id, number: Number(row.number), name: String(row.name), grade: Number(row.grade), kind: String(row.kind ?? "normal") as Essence["kind"],
  }));
  const [monsters, monsterById] = keyed(load(dataDir, "monsters"), (id, row) => ({ id, number: Number(row.number), name: String(row.name) }));
  const [rifts] = keyed(load(dataDir, "rifts"), (id, row) => ({
    id, number: Number(row.number), name: String(row.name), kind: String(row.kind) as Rift["kind"], floor: Number(row.floor ?? 0), band: Number(row.band ?? 0),
  }));
  return { stats, statByCode: new Map(stats.map((s) => [s.code, s])), races, raceById, classes, classById, essences, essenceById, monsters, monsterById, rifts };
}

let cached: Catalogue | undefined;

/** The catalogue of the game directory the server runs with. */
export function catalogue(): Catalogue {
  cached ??= readCatalogue(join(config.gameDir, "data"));
  return cached;
}

/**
 * The rated grade the authority writes (C10): a normal essence rates its printed grade, a
 * warden essence two grades better but never better than 1, a floor-lord essence 1.
 */
export function ratedGrade(kind: Essence["kind"], grade: number): number {
  if (kind === "warden") return Math.max(1, grade - 2);
  if (kind === "lord") return 1;
  return grade;
}

/** The name an essence shows by in the metadata ("Goblin Essence" shows as "Goblin"). */
export function essenceShortName(essence: Essence): string {
  return essence.name.replace(/\s+Essence$/i, "");
}
