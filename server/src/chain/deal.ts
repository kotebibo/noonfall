// The deal of a new character (contract C10, the Character Creation note), ported from the
// note to TypeScript independently of the Rust in programs/noonfall/src/deal.rs. The program
// deals on chain; this port exists so that the test vectors (server/test/chain/vectors/deal.json,
// made by server/scripts/deal-vectors.ts) come from a second implementation, and so the server
// can re-deal any character from its public creation seed.
//
// Streams: for each of "race", "deal" and "zone", d = SHA-256(creation seed ‖ the stream name in
// ASCII); the initial state is bytes 0 to 7 of d and the stream selector bytes 8 to 15, both u64
// little-endian, fed to the reference PCG32 initialisation (Rng.seeded in game/sim/rng.gd).
// rand(n) is the next 32-bit output modulo n.
//
// The numbers come from game/data/stats.json and races.json (C7). The draw tables, the element
// and zone orders and the chip numbers come from stats.json "deal" when it has one, and otherwise
// from the note, below.

import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const MASK64 = (1n << 64n) - 1n;
const MULT = 6364136223846793005n;

/** PCG32 (PCG-XSH-RR, 64-bit state, 32-bit output). */
export class Pcg32 {
  state = 0n;
  inc = 1n;

  /** The reference seeding, pcg32_srandom(initState, initSeq). */
  static seeded(initState: bigint, initSeq: bigint): Pcg32 {
    const rng = new Pcg32();
    rng.state = 0n;
    rng.inc = ((initSeq << 1n) | 1n) & MASK64;
    rng.next();
    rng.state = (rng.state + initState) & MASK64;
    rng.next();
    return rng;
  }

  /** One stream of a deal: SHA-256(creation seed ‖ name). */
  static stream(creationSeed: Uint8Array, name: string): Pcg32 {
    const d = createHash("sha256").update(creationSeed).update(Buffer.from(name, "ascii")).digest();
    return Pcg32.seeded(d.readBigUInt64LE(0), d.readBigUInt64LE(8));
  }

  next(): number {
    const old = this.state;
    this.state = (old * MULT + this.inc) & MASK64;
    const xorshifted = Number((((old >> 18n) ^ old) >> 27n) & 0xffffffffn);
    const rot = Number(old >> 59n);
    return ((xorshifted >>> rot) | (xorshifted << ((32 - rot) & 31))) >>> 0;
  }

  below(n: number): number {
    return this.next() % n;
  }
}

/** The creation seed of C10: SHA-256("noonfall-create" ‖ asset ‖ slot hash). */
export function creationSeed(asset: Uint8Array, slotHash: Uint8Array): Buffer {
  return createHash("sha256").update(Buffer.from("noonfall-create", "ascii")).update(asset).update(slotHash).digest();
}

export interface StatRow { index: number; code: string; group: string; bp: number; cap: number; floor?: number }
export interface RaceRow {
  number: number;
  name: string;
  weight: number;
  groups: Record<string, number>;
  favoured: string[];
  floors?: Record<string, number>;
  ceilings?: Record<string, number>;
}
export interface DealConf {
  chips: number;
  chip_bp: number;
  edge_max: number;
  elements: string[];
  zones: string[];
  groups: string[];
  tables: Record<string, [string, number][]>;
}
export interface Tables {
  stats: StatRow[];
  races: [string, RaceRow][];
  deal: DealConf;
}

/** The deal's own numbers as the Character Creation note prints them. */
export const NOTE_DEAL: DealConf = {
  chips: 90,
  chip_bp: 10,
  edge_max: 19,
  elements: ["fire", "cold", "lightning", "earth", "poison", "holy", "dark"],
  zones: ["north", "east", "south", "west"],
  groups: ["body", "mind", "spirit"],
  tables: {
    body: [["STR", 16], ["AGI", 14], ["BON", 14], ["PR", 6], ["END", 10], ["REG", 4], ["WGT", 8], ["FLX", 6], ["VIS", 6], ["CUT", 10], ["PAIN", 6]],
    mind: [["COG", 18], ["MEN", 14], ["FSP", 12], ["SIX", 14], ["LCK", 14], ["CTL", 12], ["ADP", 16]],
    spirit: [["SOUL", 14], ["SRG", 6], ["MR", 10], ["SEN", 24], ["RES", 24], ["MSN", 10], ["RST", 12]],
  },
};

/** The note's every-race floor, for a stats.json written before it had a "floor" column. */
const NOTE_FLOOR: Record<string, number> = { STR: 10, AGI: 4, BON: 10, END: 10, VIS: 2 };

export const GAME_DATA = fileURLToPath(new URL("../../../game/data/", import.meta.url));

/** Reads the tables from game/data (or another folder with the same files). */
export function loadTables(dir: string = GAME_DATA): Tables {
  const statsFile = JSON.parse(readFileSync(`${dir}/stats.json`, "utf8")) as { stats: StatRow[]; deal?: DealConf };
  const racesFile = JSON.parse(readFileSync(`${dir}/races.json`, "utf8")) as Record<string, RaceRow>;
  const stats = [...statsFile.stats].sort((a, b) => a.index - b.index);
  const races = Object.entries(racesFile).sort((a, b) => a[1].number - b[1].number);
  return { stats, races, deal: statsFile.deal ?? NOTE_DEAL };
}

/** A dealt character in content ids, as the sim port reports it. */
export interface Deal {
  race: string;
  /** Sub-stat points above 0, by code. */
  stats: Record<string, number>;
  attuned: string;
  warded: string;
  zone: string;
  talents: string[];
}

/** The same character in the account's numbers (C10). */
export interface DealNumbers {
  race: number;
  attuned: number;
  warded: number;
  zone: number;
  /** All 37 sub-stats in index order. */
  stats: number[];
}

/** C10 M4's deal v2 constants: the clan packets (clans 1 to 4), the Called share, its pact seed and the heart reserve. */
export const CLAN_PACKETS: readonly [string, number][] = [["VIS", 4], ["BON", 2], ["SIX", 4], ["END", 4]];
export const CALLED_BELOW = 40;
export const CALLED_CHIPS = 4;
export const HEART_CHIPS = 9;
/** A Beastfolk's pact type, from its third bloodline draw (C20): 1 summon, 2 empower, 3 sense. */
export const PACT_TYPES = ["", "summon", "empower", "sense"] as const;

/** What the deal v2 adds (C10 M4, P5): 0 and false for every race but Beastfolk and Dragonkin. */
export interface DealV2Extra {
  deal: 1 | 2;
  /** 1 Ember Lynx, 2 Tar Bear, 3 Snow Hare, 4 Slate Wolf; 0 for another race. */
  clan: number;
  called: boolean;
  /** The third bloodline draw's type, 1 to 3 (PACT_TYPES), for a Beastfolk; 0 otherwise. */
  pact: number;
  /** The heart reserve's chips held back for a Dragonkin (9), else 0. */
  heartChips: number;
}

/** The deal v2 (C10 M4): v1 draw for draw for Humans, Barbarians, Dwarves and Elves; a Beastfolk's clan, Called and pact type from the `bloodline` stream; the clan packet on top of the floors; 4 fewer chips for a Called Beastfolk, 9 for a Dragonkin. */
export function dealCharacterV2(seed: Uint8Array, t: Tables): Deal & DealV2Extra {
  return dealCharacter(seed, t, true) as Deal & DealV2Extra;
}

export function dealCharacter(seed: Uint8Array, t: Tables, v2 = false): Deal | (Deal & DealV2Extra) {
  const raceRng = Pcg32.stream(seed, "race");
  const dealRng = Pcg32.stream(seed, "deal");
  const zoneRng = Pcg32.stream(seed, "zone");
  const conf = t.deal;
  const bp = new Map(t.stats.map((s) => [s.code, s.bp]));
  const cap = new Map(t.stats.map((s) => [s.code, s.cap]));
  const points = new Map(t.stats.map((s) => [s.code, 0]));

  // 1. Race.
  const raceDraw = raceRng.below(100);
  let pick = t.races.length - 1;
  for (let i = 0, sum = 0; i < t.races.length; i++) {
    sum += t.races[i][1].weight;
    if (raceDraw < sum) {
      pick = i;
      break;
    }
  }
  const [raceId, race] = t.races[pick];

  // v2 (C10 M4) step 2: a Beastfolk's clan and Called, then its pact type, on the bloodline stream.
  const extra: DealV2Extra = { deal: v2 ? 2 : 1, clan: 0, called: false, pact: 0, heartChips: 0 };
  if (v2 && raceId === "beastfolk") {
    const bloodline = Pcg32.stream(seed, "bloodline");
    extra.clan = Math.floor(bloodline.below(100) / 25) + 1;
    extra.called = bloodline.below(100) < CALLED_BELOW;
    const type = bloodline.below(100);
    extra.pact = type <= 33 ? 1 : type <= 66 ? 2 : 3;
  }
  if (v2 && raceId === "dragonkin") extra.heartChips = HEART_CHIPS;

  // 2. Floors, paid from the 90 chips.
  let chips = conf.chips;
  for (const s of t.stats) {
    const p = Math.max(s.floor ?? NOTE_FLOOR[s.code] ?? 0, race.floors?.[s.code] ?? 0);
    points.set(s.code, p);
    chips -= Math.floor((p * s.bp) / conf.chip_bp);
  }
  // v2 step 3: the clan packet on top of the floors, from the same chips (worth its 20 bp).
  if (extra.clan > 0) {
    const [code, add] = CLAN_PACKETS[extra.clan - 1];
    points.set(code, points.get(code)! + add);
    chips -= Math.floor((add * bp.get(code)!) / conf.chip_bp);
  }

  // 3. Marks.
  const attuned = conf.elements[dealRng.below(conf.elements.length)];
  const warded = conf.elements[dealRng.below(conf.elements.length)];

  const drawOne = (talents: string[]): string => {
    const g = dealRng.below(100);
    let group = conf.groups[conf.groups.length - 1];
    for (let i = 0, sum = 0; i < conf.groups.length; i++) {
      sum += race.groups[conf.groups[i]] ?? 0;
      if (g < sum) {
        group = conf.groups[i];
        break;
      }
    }
    const rows = conf.tables[group].map(([raw, weight]): [string, number] => {
      const code = raw === "SEN" ? `SEN_${attuned.toUpperCase()}` : raw === "RES" ? `RES_${warded.toUpperCase()}` : raw;
      const favoured = race.favoured.includes(code) || race.favoured.includes(raw);
      return [code, talents.includes(code) ? weight * 3 : favoured ? weight * 2 : weight];
    });
    const total = rows.reduce((sum, [, w]) => sum + w, 0);
    const r = dealRng.below(total);
    for (let i = 0, sum = 0; i < rows.length; i++) {
      sum += rows[i][1];
      if (r < sum) return rows[i][0];
    }
    return rows[rows.length - 1][0];
  };

  // 4. Talents: two different draws.
  const talents: string[] = [];
  while (talents.length < 2) {
    const code = drawOne([]);
    if (!talents.includes(code)) talents.push(code);
  }

  // v2 step 5: the pact seed (4) of a Called Beastfolk and a Dragonkin's heart reserve (9) are held back.
  if (extra.called) chips -= CALLED_CHIPS;
  chips -= extra.heartChips;

  // 5. The rest of the chips; a void lot is skipped and the next drawn.
  const edgeIf = (code: string, value: number): number => {
    const v = (c: string) => (c === code ? value : points.get(c)!);
    return v("STR") + Math.max(v("CUT"), v("WGT"));
  };
  for (let voids = 0; chips > 0 && voids < 100_000; ) {
    const code = drawOne(talents);
    const b = bp.get(code)!;
    const cost = Math.max(1, Math.floor(b / conf.chip_bp));
    const gain = Math.max(1, Math.floor(conf.chip_bp / b));
    const after = points.get(code)! + gain;
    if (cost > chips || after > cap.get(code)! || edgeIf(code, after) > conf.edge_max) {
      voids++;
      continue;
    }
    voids = 0;
    points.set(code, after);
    chips -= cost;
  }

  // 6. Zone.
  const zone = conf.zones[zoneRng.below(conf.zones.length)];

  const stats: Record<string, number> = {};
  for (const s of t.stats) if (points.get(s.code)! > 0) stats[s.code] = points.get(s.code)!;
  const dealt = { race: raceId, stats, attuned, warded, zone, talents };
  return v2 ? { ...dealt, ...extra } : dealt;
}

/** A deal in the account's numbers: race number, element and zone indices, 37 sub-stats. */
export function dealNumbers(deal: Deal, t: Tables): DealNumbers {
  return {
    race: t.races.find(([id]) => id === deal.race)![1].number,
    attuned: t.deal.elements.indexOf(deal.attuned),
    warded: t.deal.elements.indexOf(deal.warded),
    zone: t.deal.zones.indexOf(deal.zone),
    stats: t.stats.map((s) => deal.stats[s.code] ?? 0),
  };
}

// ------------------------------------------------------------------------------------------------
// Base58, for the asset addresses in the vectors (no dependency needed).

const B58 = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz";

export function base58Encode(bytes: Uint8Array): string {
  let n = 0n;
  for (const b of bytes) n = (n << 8n) | BigInt(b);
  let out = "";
  while (n > 0n) {
    out = B58[Number(n % 58n)] + out;
    n /= 58n;
  }
  for (const b of bytes) {
    if (b !== 0) break;
    out = "1" + out;
  }
  return out;
}

export function base58Decode(text: string): Buffer {
  let n = 0n;
  for (const ch of text) {
    const v = B58.indexOf(ch);
    if (v < 0) throw new Error(`not base58: ${text}`);
    n = n * 58n + BigInt(v);
  }
  const bytes: number[] = [];
  while (n > 0n) {
    bytes.unshift(Number(n & 0xffn));
    n >>= 8n;
  }
  for (const ch of text) {
    if (ch !== "1") break;
    bytes.unshift(0);
  }
  return Buffer.from(bytes);
}
