// The seed tree of the Bell (contract C12), mirrored by game/sim/seeds.gd. The server derives
// only the bell, floor, party, salt, rifts and warden nodes; everything below a floor seed is the
// simulation's. Every value here is checked against docs/vectors/bell.json.
//
//   child(parent, label) = SHA-256(parent || label), the label in ASCII, numbers in decimal
//   bell seed = HMAC-SHA256(SEED_SECRET, "bell:" + bell_id)
//   ├─ floor:<n>                        the floor seed, sent to each party that enters floor n
//   │  └─ rifts                         the floor's rift opening
//   ├─ party:<party>                    the party seed, sent only to that party
//   ├─ salt:<party>                     the salt key, never sent; salt(n) = HMAC(key, u32le n)[0..4]
//   └─ warden:<rift>:<opening>:<party>  the three warden draws (C13)
//
// `<party>` is the party id: the base58 asset of the party's slot-0 character.

import { createHash, createHmac } from "node:crypto";
import { config } from "../config.ts";
import { floorByNumber, rifts } from "./content.ts";

/** Rift Loot Rolls (C13): the essence drops below 33 of 100, the relic below 33, the riftkey below 66. */
export const ESSENCE_BELOW = 33;
export const RELIC_BELOW = 33;
export const RIFTKEY_BELOW = 66;

export function sha256(...parts: Uint8Array[]): Buffer {
  const hash = createHash("sha256");
  for (const part of parts) hash.update(part);
  return hash.digest();
}

export function child(parent: Uint8Array, label: string): Buffer {
  return sha256(parent, Buffer.from(label, "ascii"));
}

function u32le(n: number): Buffer {
  const out = Buffer.alloc(4);
  out.writeUInt32LE(n >>> 0);
  return out;
}

/** HMAC-SHA256(SEED_SECRET, "bell:" + bell_id). Refuses an empty secret: a Bell is never seeded by chance. */
export function bellSeed(secret: string, bell: number): Buffer {
  if (!secret) throw new Error("bellSeed: SEED_SECRET is empty");
  return createHmac("sha256", secret).update(`bell:${bell}`, "ascii").digest();
}

/**
 * The secret that seeds Bell b. The secret rotates each season: the next one is set beside the
 * current with the first Bell it seeds (SEED_SECRET_NEXT, SEED_SECRET_FROM), so the first
 * commitments under it are published before the change (T-058).
 */
export function secretFor(bell: number): string {
  if (config.seedSecretNext && config.seedSecretFrom > 0 && bell >= config.seedSecretFrom) return config.seedSecretNext;
  return config.seedSecret;
}

/** Bell b's seed under the server's own secret. */
export function serverBellSeed(bell: number): Buffer {
  return bellSeed(secretFor(bell), bell);
}

/** The commitment published before the Bell: SHA-256(bell seed). */
export function commitment(seed: Uint8Array): Buffer {
  return sha256(seed);
}

export function floorSeed(seed: Uint8Array, floor: number): Buffer {
  return child(seed, `floor:${floor}`);
}

export function partySeed(seed: Uint8Array, partyId: string): Buffer {
  return child(seed, `party:${partyId}`);
}

export function partyFloorSeed(party: Uint8Array, floor: number): Buffer {
  return child(party, `floor:${floor}`);
}

export function saltKey(seed: Uint8Array, partyId: string): Buffer {
  return child(seed, `salt:${partyId}`);
}

/** The salt of tick n (4 bytes): the salt the TICK frame numbered n carries. Ticks count from 1. */
export function salt(key: Uint8Array, tick: number): Buffer {
  return createHmac("sha256", key).update(u32le(tick)).digest().subarray(0, 4);
}

/** The relic pick of an open rift's warden (C13 M3): u32le(w[12..16]) of the same warden draws. */
export function relicPick(seed: Uint8Array, rift: number, opening: number, partyId: string): number {
  return child(seed, `warden:${rift}:${opening}:${partyId}`).readUInt32LE(12);
}

/** The three warden draws of an open rift (C13), each 0 to 99: [essence, relic, riftkey]. */
export function wardenDraws(seed: Uint8Array, rift: number, opening: number, partyId: string): [number, number, number] {
  const w = child(seed, `warden:${rift}:${opening}:${partyId}`);
  return [w.readUInt32LE(0) % 100, w.readUInt32LE(4) % 100, w.readUInt32LE(8) % 100];
}

/**
 * The war camp chief's draws (C13 M4): w = child(bell seed, "chief:<floor>:<party>"), the
 * essence, relic and (unused) third draw as for a warden, and the relic pick u32le(w[12..16]).
 */
export function chiefDraws(seed: Uint8Array, floor: number, partyId: string): { draws: [number, number, number]; pick: number } {
  const w = child(seed, `chief:${floor}:${partyId}`);
  return { draws: [w.readUInt32LE(0) % 100, w.readUInt32LE(4) % 100, w.readUInt32LE(8) % 100], pick: w.readUInt32LE(12) };
}

/** A floor's scheduled rift opening as this Bell drew it (C12 steps 1 to 4). */
export interface Opening {
  /** The rift's content id, or null when nothing opens. */
  rift: string | null;
  /** The rift's number, 0 when nothing opens. */
  number: number;
  /** The quake's Bell tick, null when nothing opens. */
  quakeTick: number | null;
  /** u(3): taken mod the floor's anchor count by the simulation (step 4). */
  anchorDraw: number;
}

/**
 * The opening of floor `floor` from its seed (C12, Rift Rules), with u(i) = bytes 4i to 4i + 3 of
 * child(floor seed, "rifts") as a u32 LE:
 *  1. a rift opens when u(0) mod 100 < the floor's rift_chance;
 *  2. of this floor's rifts with weight above 0 and their bit clear in `cooldown`, in ascending
 *     number, the first whose running weight exceeds u(1) mod W opens (none when W is 0);
 *  3. the quake tick is close x 10 / 100 + u(2) mod (close x 20 / 100 + 1);
 *  4. the anchor is u(3) mod the floor's anchor count (the simulation's).
 * The server needs no simulation for it, so it keeps the three-Bell record alone.
 */
export function opening(floorSeedBytes: Uint8Array, floor: number, cooldown: number): Opening {
  const o = child(floorSeedBytes, "rifts");
  const u = (i: number) => o.readUInt32LE(4 * i);
  const none: Opening = { rift: null, number: 0, quakeTick: null, anchorDraw: u(3) };
  const info = floorByNumber(floor);
  if (!info || u(0) % 100 >= info.riftChance) return none;
  const eligible = rifts().filter((r) => r.floor === floor && r.weight > 0 && ((cooldown >>> r.number) & 1) === 0);
  const total = eligible.reduce((sum, r) => sum + r.weight, 0);
  if (total === 0) return none;
  const draw = u(1) % total;
  let running = 0;
  let chosen = eligible[eligible.length - 1];
  for (const r of eligible) {
    running += r.weight;
    if (running > draw) {
      chosen = r;
      break;
    }
  }
  const close = info.closeTick;
  return { rift: chosen.id, number: chosen.number, quakeTick: Math.floor((close * 10) / 100) + (u(2) % (Math.floor((close * 20) / 100) + 1)), anchorDraw: u(3) };
}

/** Index picked from eligible rifts in ascending number, or -1 when none are eligible. */
export function stelePick(u: number, eligible: readonly { id: string }[], favours: string): number {
  const total = eligible.reduce((sum, r) => sum + (r.id === favours ? 70 : 10), 0);
  if (!total) return -1;
  const draw = u % total;
  let running = 0;
  return eligible.findIndex((r) => (running += r.id === favours ? 70 : 10) > draw);
}

/** The Stele redraw, including the simulation's exclusion of unmapped rifts. */
export function offeringOpening(seed: Uint8Array, floor: number, cooldown: number, favours: string): Opening | undefined {
  const info = floorByNumber(floor);
  if (!info) return undefined;
  const o = child(seed, "rifts");
  const eligible = rifts().filter((r) => r.floor === floor && r.offering && r.mapped && ((cooldown >>> r.number) & 1) === 0);
  const pick = stelePick(o.readUInt32LE(4), eligible, favours);
  if (pick < 0) return undefined;
  const chosen = eligible[pick];
  const close = info.closeTick;
  return { rift: chosen.id, number: chosen.number, quakeTick: Math.floor(close * 10 / 100) + o.readUInt32LE(8) % (Math.floor(close * 20 / 100) + 1), anchorDraw: o.readUInt32LE(12) };
}

/** Public weekly practice seed (C15 M4). */
export function practiceSeed(rift: number, week: number): Buffer {
  return sha256(Buffer.from(`noonfall-practice:${rift}:${week}`, "ascii"));
}
