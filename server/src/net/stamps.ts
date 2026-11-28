// Stamped events (contract C13): server facts on exact ticks of the log. The relay is the only
// writer. A record is [kind u8][len u8][payload]; the kinds of M2:
//
//   1 salt         4 bytes: the tick's salt (C12); in every TICK frame of a salted run, never written
//   2 warden_roll  6 bytes: rift u16 LE, opening u8, then the essence, relic and riftkey draws
//   3 absent       2 bytes: slot, state (1 absent, 0 back)
//   4 relic_pick   6 bytes: the pick u32 LE, then the capped mask u16 LE (C13 M3)
//   5 lord_wake    2 bytes: lord number, writ (1 when the party holds a writ for it this Bell) (C13 M4)
//
// The relay stamps facts, never outcomes: a draw from the committed seed or its own observation.

import { STAMP_ABSENT, STAMP_LORD_WAKE, STAMP_RELIC_PICK, STAMP_SALT, STAMP_WARDEN_ROLL, stampRecord } from "./nfl.ts";
import { chiefDraws, relicPick, wardenDraws } from "./seeds.ts";

/** A warden's relic drops below this draw (C13). */
export const RELIC_BELOW = 33;

/** The `salt` record of a tick (kind 1): what Sim.step receives first in a salted tick. */
export function saltStamp(salt: Uint8Array): Buffer {
  return stampRecord(STAMP_SALT, salt);
}

/**
 * The `warden_roll` of an open rift for a party (C13): its three draws from
 * child(bell seed, "warden:<rift>:<opening>:<party>").
 */
export function wardenRollStamp(bellSeed: Uint8Array, rift: number, opening: number, partyId: string): Buffer {
  const [essence, relic, riftkey] = wardenDraws(bellSeed, rift, opening, partyId);
  const payload = Buffer.alloc(6);
  payload.writeUInt16LE(rift, 0);
  payload[2] = opening;
  payload[3] = essence;
  payload[4] = relic;
  payload[5] = riftkey;
  return stampRecord(STAMP_WARDEN_ROLL, payload);
}

/**
 * The `relic_pick` of a warden_roll whose relic draw is below 33 (C13 M3): the pick from the
 * same warden draws, then the mask of the rift's capped relics (the registry's weekly counts;
 * 0 in M3, since every list holds only four-digit relics). Undefined when the relic does not drop.
 */
export function relicPickStamp(bellSeed: Uint8Array, rift: number, opening: number, partyId: string, mask: number): Buffer | undefined {
  const [, relic] = wardenDraws(bellSeed, rift, opening, partyId);
  if (relic >= RELIC_BELOW) return undefined;
  const payload = Buffer.alloc(6);
  payload.writeUInt32LE(relicPick(bellSeed, rift, opening, partyId), 0);
  payload.writeUInt16LE(mask & 0xffff, 4);
  return stampRecord(STAMP_RELIC_PICK, payload);
}

/** The `absent` mark of a slot (C13): 1 when it crosses 90 silent ticks, 0 when it sends again. */
export function absentStamp(slot: number, absent: boolean): Buffer {
  return stampRecord(STAMP_ABSENT, Uint8Array.of(slot, absent ? 1 : 0));
}

/** A chief's warden_roll names no rift: its rift field is 32,768 + the floor number (C13 M4). */
export const CHIEF_RIFT_BASE = 32_768;
/**
 * The relic draw below which the relay follows a chief's roll with a relic_pick: 66, the
 * Overlord's chance (the Warchief's is 33). The relay cannot tell which of the two rides this
 * Bell, so it picks for both; a Warchief whose draw is 33 to 65 drops no relic and ignores it.
 */
export const CHIEF_PICK_BELOW = 66;

/** The `warden_roll` of the war camp's chief on `floor` (C13 M4): rift 32,768 + floor, opening 0. */
export function chiefRollStamp(bellSeed: Uint8Array, floor: number, partyId: string): Buffer {
  const { draws } = chiefDraws(bellSeed, floor, partyId);
  const payload = Buffer.alloc(6);
  payload.writeUInt16LE(CHIEF_RIFT_BASE + floor, 0);
  payload[2] = 0;
  payload[3] = draws[0];
  payload[4] = draws[1];
  payload[5] = draws[2];
  return stampRecord(STAMP_WARDEN_ROLL, payload);
}

/** The `relic_pick` after a chief's roll whose relic may drop, over the camp's relics; undefined when it cannot. */
export function chiefPickStamp(bellSeed: Uint8Array, floor: number, partyId: string, mask: number): Buffer | undefined {
  const { draws, pick } = chiefDraws(bellSeed, floor, partyId);
  if (draws[1] >= CHIEF_PICK_BELOW) return undefined;
  const payload = Buffer.alloc(6);
  payload.writeUInt32LE(pick, 0);
  payload.writeUInt16LE(mask & 0xffff, 4);
  return stampRecord(STAMP_RELIC_PICK, payload);
}

/** The `lord_wake` of a lord (C13 M4): its lords.json number and the party's writ byte. */
export function lordWakeStamp(lord: number, writ: boolean): Buffer {
  return stampRecord(STAMP_LORD_WAKE, Uint8Array.of(lord, writ ? 1 : 0));
}
