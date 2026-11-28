// Stamped events (contract C13): server facts on exact ticks of the log. The relay is the only
// writer. A record is [kind u8][len u8][payload]; the kinds of M2:
//
//   1 salt         4 bytes: the tick's salt (C12); in every TICK frame of a salted run, never written
//   2 warden_roll  6 bytes: rift u16 LE, opening u8, then the essence, relic and riftkey draws
//   3 absent       2 bytes: slot, state (1 absent, 0 back)
//
// The relay stamps facts, never outcomes: a draw from the committed seed or its own observation.

import { STAMP_ABSENT, STAMP_RELIC_PICK, STAMP_SALT, STAMP_WARDEN_ROLL, stampRecord } from "./nfl.ts";
import { relicPick, wardenDraws } from "./seeds.ts";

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
