// The Bell record and the seed scheduler (contract C12, T-058). For every Bell the server keeps
// its commitment, the rift opening of each floor it rebuilds, its rift cooldown (the rifts that
// opened in the three Bells before it) and the signatures of the chain's commit_bell and
// reveal_bell, and it runs the schedule:
//
//   commit   SHA-256(bell seed) is published at GET /api/bells/:id and sent through the chain
//            hook commitBell no later than the ring of the Bell before (here: the next two
//            Bells, every sweep), and never once the Bell has rung (C6 refuses it then)
//   reveal   at b * 1800 + 1800 s, when b's last rebuilt floor has closed, the seed is
//            published and sent through revealBell
//
// The opening is drawn from hash bytes (C12 steps 1 to 3), so the record needs no simulation.
// A Bell's cooldown depends on the three before it, so records are made in order from the first
// Bell this server recorded (its genesis): Bells before it count as having opened nothing.
// After the reveals anyone can rebuild the record from the genesis forward.
//
// Records live as one JSON file per Bell under dataDir/bells until the database (T-060).

import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { randomBytes } from "node:crypto";
import { join } from "node:path";
import { bellAt, BELL_SECONDS, ringTs } from "./bell.ts";
import { floors } from "./content.ts";
import { commitment, floorSeed, opening, serverBellSeed, type Opening } from "./seeds.ts";

/** Bells before the reveal of b-1 that count towards b's cooldown (C12: b-1, b-2, b-3). */
export const COOLDOWN_BELLS = 3;
/** How many Bells ahead of the current one the scheduler commits. */
export const COMMIT_AHEAD = 2;

export interface BellOpening {
  floor: number;
  rift: string | null;
  /** The rift's number (its bit in a cooldown mask), 0 when nothing opens. */
  number: number;
  quakeTick: number | null;
}

export interface BellRecord {
  bell: number;
  /** SHA-256(bell seed), 64 hex. */
  commitment: string;
  /** The mask of rifts that opened in the three Bells before this one: every party of the Bell gets it. */
  riftCooldown: number;
  /** The opening of every floor the Bell rebuilds, in floor order. Secret until the reveal. */
  openings: BellOpening[];
  /** Unix seconds when the record was made (the commitment published). */
  made: number;
  tx: { commit: string | null; reveal: string | null };
  /** The last error from a chain hook, while the scheduler is still trying. */
  commitError?: string;
  revealError?: string;
}

/** The hooks the scheduler calls when the chain lane has them (C5 as amended for M2, T-067). */
export interface BellHooks {
  /** Sends commit_bell (C6); resolves with the signature. `commitment` is 32 bytes. */
  commitBell?(bellId: number, commitment: Uint8Array): Promise<string>;
  /** Sends reveal_bell; resolves with the signature. `seed` is 32 bytes. */
  revealBell?(bellId: number, seed: Uint8Array): Promise<string>;
}

/** The C5 `GET /api/bells/:id` body. */
export interface BellView {
  bell: number;
  ts: number;
  commitment: string;
  revealed: boolean;
  seed: string | null;
  openings: { floor: number; rift: string | null; quakeTick: number | null }[] | null;
  /** Shown once the Bell has rung, when every party of it has been sent it. */
  riftCooldown: number | null;
  tx: { commit: string | null; reveal: string | null };
}

/** Unix seconds at which Bell b's seed is revealed: the ring of b + 1 (C12). */
export function revealTs(bell: number): number {
  return ringTs(bell) + BELL_SECONDS;
}

function writeAtomic(path: string, data: string): void {
  const tmp = `${path}.${randomBytes(6).toString("hex")}.tmp`;
  writeFileSync(tmp, data);
  renameSync(tmp, path);
}

export class BellBook {
  #dir: string;
  #wall: () => number;
  #hooks: () => BellHooks;
  #cache = new Map<number, BellRecord>();
  #genesis: number | null = null;
  #busy = false;

  constructor(options: { dir: string; wall?: () => number; hooks?: () => BellHooks }) {
    this.#dir = options.dir;
    this.#wall = options.wall ?? Date.now;
    this.#hooks = options.hooks ?? (() => ({}));
    mkdirSync(this.#dir, { recursive: true });
    for (const name of readdirSync(this.#dir)) {
      const match = /^(\d+)\.json$/.exec(name);
      if (match) this.#genesis = Math.min(this.#genesis ?? Infinity, Number(match[1]));
    }
  }

  /** The first Bell this server recorded, or null before any. */
  get genesis(): number | null {
    return this.#genesis;
  }

  #path(bell: number): string {
    return join(this.#dir, `${bell}.json`);
  }

  #read(bell: number): BellRecord | undefined {
    const cached = this.#cache.get(bell);
    if (cached) return cached;
    if (!existsSync(this.#path(bell))) return undefined;
    const record = JSON.parse(readFileSync(this.#path(bell), "utf8")) as BellRecord;
    this.#cache.set(bell, record);
    return record;
  }

  #save(record: BellRecord): void {
    writeAtomic(this.#path(record.bell), JSON.stringify(record));
    this.#cache.set(record.bell, record);
  }

  /** The mask of rift numbers that opened (on any floor) in Bell b's record, 0 if it has none. */
  #opened(bell: number): number {
    const record = this.#read(bell);
    if (!record) return 0;
    let mask = 0;
    for (const o of record.openings) if (o.number > 0) mask |= 1 << o.number;
    return mask >>> 0;
  }

  /**
   * Bell b's record, made (with every record between the genesis and it) if it is missing. A
   * Bell before the genesis has none and opened nothing. Never made more than COMMIT_AHEAD
   * Bells past the current one, so a rotated secret (T-058) is never committed to early.
   */
  record(bell: number): BellRecord | undefined {
    const existing = this.#read(bell);
    if (existing) return existing;
    const current = bellAt(this.#wall());
    if (bell > current + COMMIT_AHEAD) return undefined;
    if (this.#genesis !== null && bell < this.#genesis) return undefined;
    // The genesis is the first Bell asked for, or the current one if that is earlier.
    if (this.#genesis === null) this.#genesis = Math.min(bell, current);
    // Make the missing ones in order: each cooldown needs the three openings before it.
    let from = bell;
    while (from > this.#genesis && !this.#read(from - 1)) from--;
    for (let b = from; b <= bell; b++) {
      if (this.#read(b)) continue;
      let cooldown = 0;
      for (let k = 1; k <= COOLDOWN_BELLS; k++) cooldown |= this.#opened(b - k);
      cooldown >>>= 0;
      const seed = serverBellSeed(b);
      const openings = floors()
        .filter((f) => f.rebuilt && f.riftChance > 0)
        .map((f): BellOpening => {
          const o: Opening = opening(floorSeed(seed, f.number), f.number, cooldown);
          return { floor: f.number, rift: o.rift, number: o.number, quakeTick: o.quakeTick };
        });
      this.#save({
        bell: b,
        commitment: commitment(seed).toString("hex"),
        riftCooldown: cooldown,
        openings,
        made: Math.floor(this.#wall() / 1000),
        tx: { commit: null, reveal: null },
      });
    }
    return this.#read(bell);
  }

  /** The cooldown every party of Bell b gets in `start` (C12). */
  riftCooldown(bell: number): number {
    return this.record(bell)?.riftCooldown ?? 0;
  }

  /** The opening the record holds for `floor`, or undefined when the record has none. */
  opening(bell: number, floor: number): BellOpening | undefined {
    return this.record(bell)?.openings.find((o) => o.floor === floor);
  }

  /**
   * The public view of Bell b (C5 `GET /api/bells/:id`), or undefined for a Bell too far ahead
   * to be committed yet. Before the reveal it holds only the commitment and the signatures.
   */
  view(bell: number): BellView | undefined {
    const nowS = Math.floor(this.#wall() / 1000);
    const current = bellAt(this.#wall());
    if (bell > current + COMMIT_AHEAD) return undefined;
    const record = this.record(bell);
    const seed = serverBellSeed(bell);
    const revealed = nowS >= revealTs(bell);
    return {
      bell,
      ts: ringTs(bell),
      commitment: record?.commitment ?? commitment(seed).toString("hex"),
      revealed,
      seed: revealed ? seed.toString("hex") : null,
      openings: revealed && record ? record.openings.map(({ floor, rift, quakeTick }) => ({ floor, rift, quakeTick })) : null,
      riftCooldown: nowS >= ringTs(bell) && record ? record.riftCooldown : null,
      tx: record?.tx ?? { commit: null, reveal: null },
    };
  }

  /**
   * One pass of the schedule: make and commit the next Bells, reveal the ones whose time has
   * come. A hook that fails is tried again on the next pass; a commit that missed its Bell's ring
   * is given up (commit_bell would refuse it). Safe to call often; one pass runs at a time.
   */
  async sweep(): Promise<void> {
    if (this.#busy) return;
    this.#busy = true;
    try {
      const nowS = Math.floor(this.#wall() / 1000);
      const current = bellAt(this.#wall());
      const hooks = this.#hooks();
      for (let b = current; b <= current + COMMIT_AHEAD; b++) {
        const record = this.record(b);
        if (!record || record.tx.commit || !hooks.commitBell || nowS >= ringTs(b)) continue;
        try {
          const signature = await hooks.commitBell(b, Buffer.from(record.commitment, "hex"));
          this.#save({ ...record, tx: { ...record.tx, commit: signature }, commitError: undefined });
        } catch (err) {
          this.#save({ ...record, commitError: (err as Error).message });
        }
      }
      if (!hooks.revealBell || this.#genesis === null) return;
      for (let b = this.#genesis; revealTs(b) <= nowS; b++) {
        const record = this.#read(b);
        if (!record || record.tx.reveal) continue;
        // A Bell never committed on chain cannot be revealed there; its seed is public here anyway.
        if (!record.tx.commit) continue;
        try {
          const signature = await hooks.revealBell(b, serverBellSeed(b));
          this.#save({ ...record, tx: { ...record.tx, reveal: signature }, revealError: undefined });
        } catch (err) {
          this.#save({ ...record, revealError: (err as Error).message });
        }
      }
    } finally {
      this.#busy = false;
    }
  }
}
