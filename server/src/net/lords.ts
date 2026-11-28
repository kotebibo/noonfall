// The floor lords' calendar (contracts C7, C13 and C15 as amended for M4, T-127). A lord is
// awake in Bell b when b mod its `interval` equals its `phase` (lords.json): the Guild posts
// that schedule, and the relay stamps each waking lord of the floors a party can reach onto its
// run's first tick (`lord_wake`, C13 M4).
//
// The server has one lever and only one: a switch per lord that keeps it asleep (a fault found
// live). It can never wake a lord off schedule (the re-run refuses such a stamp), and every
// party of a Bell must get the same wakings, so the switch is read once per Bell and that
// reading is kept: the first time a Bell's wakings are asked for (the Guild's schedule, a writ,
// a party's start), each lord awake in it is frozen awake or asleep for the whole Bell. Turning
// the switch changes only Bells not yet read.
//
// The switch is the table lord_switches (POST /api/admin/lords/:lord, signed by the authority),
// or LORDS_ASLEEP (lord ids, comma-separated) in the environment.

import type { Database } from "../db/db.ts";
import { lords, type LordInfo } from "./content.ts";

/** True when the schedule wakes `lord` in Bell `bell` (b mod interval = phase). */
export function scheduled(lord: Pick<LordInfo, "interval" | "phase">, bell: number): boolean {
  return lord.interval > 0 && bell % lord.interval === lord.phase;
}

/** The next `n` Bells from `fromBell` (itself included) in which the schedule wakes `lord`. */
export function nextWakings(lord: Pick<LordInfo, "interval" | "phase">, fromBell: number, n = 3): number[] {
  if (lord.interval <= 0) return [];
  const out: number[] = [];
  let b = fromBell + ((((lord.phase - fromBell) % lord.interval) + lord.interval) % lord.interval);
  while (out.length < n) {
    out.push(b);
    b += lord.interval;
  }
  return out;
}

/** The lords held asleep by the environment (LORDS_ASLEEP). */
function envAsleep(): Set<string> {
  return new Set((process.env.LORDS_ASLEEP ?? "").split(",").map((s) => s.trim()).filter(Boolean));
}

export class LordBook {
  #db?: Database;
  /** Without a database (tests of the relay alone) the readings live here. */
  #frozen = new Map<string, boolean>();
  #switches = new Map<string, boolean>();

  constructor(db?: Database) {
    this.#db = db;
  }

  /** The switch now: true when `lord` is to be kept asleep in the Bells not yet read. */
  switchedAsleep(lord: string): boolean {
    if (envAsleep().has(lord)) return true;
    if (!this.#db) return this.#switches.get(lord) === true;
    const row = this.#db.prepare("SELECT asleep FROM lord_switches WHERE lord = ?").get(lord) as { asleep: number } | undefined;
    return row?.asleep === 1;
  }

  /** Turns the switch (the admin route). Bells already read keep their reading. */
  setAsleep(lord: string, asleep: boolean, nowMs = Date.now()): void {
    if (!this.#db) {
      this.#switches.set(lord, asleep);
      return;
    }
    this.#db
      .prepare("INSERT INTO lord_switches (lord, asleep, ts) VALUES (?, ?, ?) ON CONFLICT (lord) DO UPDATE SET asleep = excluded.asleep, ts = excluded.ts")
      .run(lord, asleep ? 1 : 0, new Date(nowMs).toISOString());
  }

  /**
   * True when the server holds `lord` asleep in Bell `bell`, a lord its schedule wakes there.
   * The first reading for the Bell is kept, so every party of the Bell sees the same.
   */
  heldAsleep(lord: LordInfo, bell: number): boolean {
    if (!scheduled(lord, bell)) return false;
    const key = `${bell}:${lord.id}`;
    if (!this.#db) {
      if (!this.#frozen.has(key)) this.#frozen.set(key, this.switchedAsleep(lord.id));
      return this.#frozen.get(key)!;
    }
    this.#db.prepare("INSERT OR IGNORE INTO lord_bells (bell, lord, asleep) VALUES (?, ?, ?)").run(bell, lord.id, this.switchedAsleep(lord.id) ? 1 : 0);
    const row = this.#db.prepare("SELECT asleep FROM lord_bells WHERE bell = ? AND lord = ?").get(bell, lord.id) as { asleep: number };
    return row.asleep === 1;
  }

  /** True when `lord` wakes in Bell `bell`: on schedule and not held asleep. */
  awake(lord: LordInfo, bell: number): boolean {
    return scheduled(lord, bell) && !this.heldAsleep(lord, bell);
  }

  /**
   * The lords a party of Bell `bell` that can reach `floors` meets awake, in lord-number order:
   * the `lord_wake` stamps of its first tick (C13 M4). The same for every party of the Bell.
   */
  wakings(bell: number, floors: number[]): LordInfo[] {
    return lords().filter((l) => floors.includes(l.floor) && this.awake(l, bell));
  }
}
