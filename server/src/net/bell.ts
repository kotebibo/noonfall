// The Bell clock of contract C12: the Hollow opens every 30 minutes, on the hour and the half
// hour UTC, and a party may enter only while the Bell's gate is open (its first 300 s).
//
//   bell_id     = floor(unix seconds / 1800); Bell b rings at b * 1800 s
//   Bell tick   = floor(milliseconds since the ring * 30 / 1000)
//   the gate    = Bell ticks 0 to 8,999
//   bell_offset = the Bell tick at which the relay sends `start` (sim tick k is Bell tick offset + k)
//   close tick  = floors.json close_tick, counted from the ring: a party on floor n plays to
//                 sim tick close_tick - bell_offset, where Noonfall falls (C1)
//
// The relay reads the wall clock once per party, at `start`; after that its own monotonic
// schedule runs the run (C4). Everything here takes the wall clock as an argument, so tests
// pick the instant they need.

import { floorByNumber, floors } from "./content.ts";
import { TICK_RATE } from "./nfl.ts";

export const BELL_SECONDS = 1800;
/** The gate is open for Bell ticks 0 to GATE_TICKS - 1: the first 300 seconds. */
export const GATE_TICKS = 9000;
export const GATE_SECONDS = GATE_TICKS / TICK_RATE;
/** The entry floor of every Bell descent in M2. */
export const ENTRY_FLOOR = 1;
/** The largest bell id a u32 header field can hold. */
const MAX_BELL = 0xffffffff;

/** The Bell that rang most recently at `unixMs` (or rings at exactly that instant). */
export function bellAt(unixMs: number): number {
  return Math.floor(unixMs / 1000 / BELL_SECONDS);
}

/** Unix seconds of Bell b's ring. */
export function ringTs(bell: number): number {
  return bell * BELL_SECONDS;
}

/** The Bell tick of `unixMs` counted from Bell b's ring; negative before the ring. */
export function bellTick(unixMs: number, bell: number): number {
  return Math.floor(((unixMs - ringTs(bell) * 1000) * TICK_RATE) / 1000);
}

/** True while Bell b's gate is open: Bell ticks 0 to 8,999. */
export function gateOpen(unixMs: number, bell: number): boolean {
  const tick = bellTick(unixMs, bell);
  return tick >= 0 && tick < GATE_TICKS;
}

/** True once Bell b's gate has closed for good. */
export function gateClosed(unixMs: number, bell: number): boolean {
  return bellTick(unixMs, bell) >= GATE_TICKS;
}

/** When Bell b's gate opens and closes, in unix seconds (C4 `lobby`, C5 `/api/bells/next`). */
export function gate(bell: number): { opens: number; closes: number } {
  return { opens: ringTs(bell), closes: ringTs(bell) + GATE_SECONDS };
}

/** The Bell whose gate is open at `unixMs`, else the next to ring. */
export function nextBell(unixMs: number): number {
  const current = bellAt(unixMs);
  return gateOpen(unixMs, current) ? current : current + 1;
}

/**
 * The Bells a party may post for at `unixMs` (C5 `POST /api/rooms` with `bell`): the current
 * Bell while its gate is open, and the next one to ring. Any other is refused with "gate".
 */
export function postableBells(unixMs: number): number[] {
  const current = bellAt(unixMs);
  return gateOpen(unixMs, current) ? [current, current + 1] : [current + 1];
}

/** True when `value` can be a bell id: a whole number that fits the header's u32. */
export function validBellId(value: unknown): value is number {
  return typeof value === "number" && Number.isInteger(value) && value >= 0 && value <= MAX_BELL;
}

/** Floor n's close tick (C12): the Bell tick at which Noonfall falls on it. */
export function closeTick(floor: number): number {
  const info = floorByNumber(floor);
  if (!info) throw new Error(`floor ${floor} is not in floors.json`);
  return info.closeTick;
}

/** How many ticks a party that entered floor n at `bellOffset` plays: close_tick - bell_offset (C1, C12). */
export function descentTicks(floor: number, bellOffset: number): number {
  return closeTick(floor) - bellOffset;
}

/** The C5 `GET /api/bells/next` body, less the commitment (seeds.ts adds it). */
export function bellSchedule(bell: number) {
  return {
    bell,
    ts: ringTs(bell),
    gate: gate(bell),
    floors: floors()
      .filter((f) => f.rebuilt)
      .map((f) => ({ floor: f.number, closeTick: f.closeTick, closesTs: ringTs(bell) + Math.floor(f.closeTick / TICK_RATE) })),
  };
}
