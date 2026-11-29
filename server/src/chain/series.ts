// The pool series of Rift Passes (T-174): the launch schedule and its add and retire rules.
//
// At launch each day has four pools: one rift (the Rimehollow), band I, party sizes 1 and 3,
// Copper and Silver, open for 24 hours. A new kind of pool is added when its nearest neighbour
// averaged 12 or more complete parties over the last 7 days, and retired when it refunded on 4 of
// its last 7. A kind's neighbours differ from it in one dimension by one step: the party size
// (1, 3, 5), the tier (Copper, Silver, Gold) or the band (with that band's rift).
//
// *Choice:* the four launch kinds are never retired: "a new kind ... retired when it refunded"
// names the added kinds, and a quiet launch must not empty the schedule.
//
// The job (PoolSeries.tick) is idempotent: it creates each active kind's pool for the day once,
// reads each closed day's complete parties and refund from the chain, and recomputes the active
// kinds at the day's turn. The settlement itself stays PoolService's (settleDue, the crank).
// Devnet and local only: stakes stay devnet SOL until the legal answers (M9). It runs when
// NOONFALL_POOL_SERIES=1.

import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { randomBytes } from "node:crypto";
import { config } from "../config.ts";
import { ChainRefusal } from "./characters.ts";
import type { PoolService } from "./pools.ts";

export type Tier = "copper" | "silver" | "gold";
export const TIERS: readonly Tier[] = ["copper", "silver", "gold"];
/** Entry per member, in lamports (Rift Passes). */
export const TIER_LAMPORTS: Readonly<Record<Tier, bigint>> = { copper: 10_000_000n, silver: 50_000_000n, gold: 250_000_000n };
export const SIZES: readonly number[] = [1, 3, 5];
/** The sealed rift a band's pools name: band I the Rimehollow (1), band II the Duke's Bastion (6). */
export const BAND_RIFT: Readonly<Record<number, number>> = { 1: 1, 2: 6 };
export const SERIES = { day: 86_400, addAverage: 12, window: 7, retireRefunds: 4, rakeBps: 1_000, minParties: 4 } as const;

export interface PoolKind {
  rift: number;
  band: number;
  size: number;
  tier: Tier;
}

export const LAUNCH: readonly PoolKind[] = [
  { rift: 1, band: 1, size: 1, tier: "copper" },
  { rift: 1, band: 1, size: 1, tier: "silver" },
  { rift: 1, band: 1, size: 3, tier: "copper" },
  { rift: 1, band: 1, size: 3, tier: "silver" },
];

/**
 * T-171: the M4 sealed rifts' pools beside the Rimehollow's: Sanguine Bastion (3), the Verdigris
 * Shaft (4) and the Iron Barrow (5) at band I, and the Duke's Bastion (6) at band II, three-party
 * Copper pools open 24 hours. They join the launch kinds with NOONFALL_POOL_SERIES_M4=1.
 */
export const M4_KINDS: readonly PoolKind[] = [
  { rift: 3, band: 1, size: 3, tier: "copper" },
  { rift: 4, band: 1, size: 3, tier: "copper" },
  { rift: 5, band: 1, size: 3, tier: "copper" },
  { rift: 6, band: 2, size: 3, tier: "copper" },
];

/** The kinds that are never retired: the launch's, and with the M4 switch the M4 rifts'. */
export function launchKinds(m4 = process.env.NOONFALL_POOL_SERIES_M4 === "1"): PoolKind[] {
  return m4 ? [...LAUNCH, ...M4_KINDS] : [...LAUNCH];
}

export function kindId(k: PoolKind): string {
  return `r${k.rift}-b${k.band}-s${k.size}-${k.tier}`;
}

export function parseKind(id: string): PoolKind {
  const m = /^r(\d+)-b(\d+)-s(\d+)-(copper|silver|gold)$/.exec(id);
  if (!m) throw new Error(`not a pool kind: ${id}`);
  return { rift: Number(m[1]), band: Number(m[2]), size: Number(m[3]), tier: m[4] as Tier };
}

/** The kinds one step away in one dimension. */
export function neighbours(k: PoolKind): PoolKind[] {
  const out: PoolKind[] = [];
  const s = SIZES.indexOf(k.size);
  for (const d of [-1, 1]) {
    if (s >= 0 && SIZES[s + d] !== undefined) out.push({ ...k, size: SIZES[s + d] });
    const t = TIERS.indexOf(k.tier);
    if (TIERS[t + d] !== undefined) out.push({ ...k, tier: TIERS[t + d] });
    const band = k.band + d;
    if (BAND_RIFT[band] !== undefined) out.push({ ...k, band, rift: BAND_RIFT[band] });
  }
  return out;
}

/** One day's pool of one kind, once its entries closed: complete parties, and whether it refunded. */
export interface DayResult {
  day: number;
  kind: string;
  complete: number;
  refund: boolean;
}

/**
 * The next day's kinds: added kinds that refunded on 4 of their last 7 are retired; a kind one step
 * from an active one is added when that neighbour's last 7 days averaged 12 or more complete
 * parties (with all 7 days on record). Launch kinds always stay.
 */
export function nextKinds(active: readonly string[], history: readonly DayResult[], today: number): { active: string[]; added: string[]; retired: string[] } {
  const launch = new Set(launchKinds().map(kindId));
  const byKind = new Map<string, DayResult[]>();
  for (const r of history) {
    if (r.day >= today) continue;
    if (!byKind.has(r.kind)) byKind.set(r.kind, []);
    byKind.get(r.kind)!.push(r);
  }
  for (const list of byKind.values()) list.sort((a, b) => a.day - b.day);
  const retired = active.filter((k) => {
    if (launch.has(k)) return false;
    const last = (byKind.get(k) ?? []).slice(-SERIES.window);
    return last.filter((r) => r.refund).length >= SERIES.retireRefunds;
  });
  const keep = active.filter((k) => !retired.includes(k));
  const average = (k: string): number | null => {
    const days = (byKind.get(k) ?? []).filter((r) => r.day >= today - SERIES.window);
    if (new Set(days.map((r) => r.day)).size < SERIES.window) return null;
    return days.reduce((sum, r) => sum + r.complete, 0) / SERIES.window;
  };
  const added: string[] = [];
  for (const k of keep) {
    const avg = average(k);
    if (avg === null || avg < SERIES.addAverage) continue;
    for (const n of neighbours(parseKind(k)).map(kindId)) {
      if (!keep.includes(n) && !added.includes(n) && !retired.includes(n)) added.push(n);
    }
  }
  added.sort();
  return { active: [...keep, ...added], added, retired };
}

interface SeriesState {
  active: string[];
  planned: number;
  pools: Record<string, { kind: string; day: number; complete?: number; refund?: boolean }>;
}

export class PoolSeries {
  #pools: PoolService;
  #file: string;
  #log: (m: string) => void;
  #state: SeriesState = { active: launchKinds().map(kindId), planned: -1, pools: {} };

  constructor(pools: PoolService, options: { stateFile?: string; log?: (m: string) => void } = {}) {
    this.#pools = pools;
    this.#file = options.stateFile ?? join(config.dataDir, "chain", "series.json");
    this.#log = options.log ?? ((m) => console.log(`series: ${m}`));
    if (existsSync(this.#file)) this.#state = { ...this.#state, ...(JSON.parse(readFileSync(this.#file, "utf8")) as Partial<SeriesState>) };
  }

  get active(): string[] {
    return [...this.#state.active];
  }

  /** Every closed day's results on record (the rules' input). */
  history(): DayResult[] {
    return Object.values(this.#state.pools)
      .filter((p) => p.complete !== undefined && p.refund !== undefined)
      .map((p) => ({ day: p.day, kind: p.kind, complete: p.complete!, refund: p.refund! }));
  }

  #save(): void {
    mkdirSync(dirname(this.#file), { recursive: true });
    const tmp = `${this.#file}.${randomBytes(4).toString("hex")}.tmp`;
    writeFileSync(tmp, JSON.stringify(this.#state, null, 1));
    renameSync(tmp, this.#file);
  }

  /** One round: read the closed days, turn the day, and create today's pools that are missing. */
  async tick(nowTs?: number): Promise<{ created: string[]; added: string[]; retired: string[] }> {
    const adapter = this.#pools.characters.adapter;
    if (!["devnet", "localnet", "fake"].includes(adapter.cluster)) throw new ChainRefusal(409, `the pool series runs on devnet only, not on ${adapter.cluster}`);
    const now = nowTs ?? (await adapter.now());
    const today = Math.floor(now / SERIES.day);
    for (const [id, p] of Object.entries(this.#state.pools)) {
      if (p.day >= today || (p.complete !== undefined && p.refund !== undefined)) continue;
      const pool = await this.#pools.pool(BigInt(id));
      if (!pool) {
        // A refunded pool's account is closed (CR-006): fewer than the minimum completed.
        p.complete ??= 0;
        p.refund = true;
      } else {
        p.complete ??= Number(pool.full_parties);
        if (pool.closed) p.refund = (pool.refunded_lamports as bigint) > 0n;
      }
    }
    let added: string[] = [];
    let retired: string[] = [];
    if (this.#state.planned < today) {
      const next = nextKinds(this.#state.active, this.history(), today);
      ({ added, retired } = next);
      // The M4 switch can be turned on after launch: its kinds join the next day's.
      this.#state.active = [...next.active, ...launchKinds().map(kindId).filter((k) => !next.active.includes(k))];
      this.#state.planned = today;
      if (added.length || retired.length) this.#log(`day ${today}: added ${added.join(", ") || "none"}; retired ${retired.join(", ") || "none"}`);
    }
    const created: string[] = [];
    for (const kind of this.#state.active) {
      if (Object.values(this.#state.pools).some((p) => p.day === today && p.kind === kind)) continue;
      const k = parseKind(kind);
      const { poolId } = await this.#pools.create({
        rift: k.rift, band: k.band, partySize: k.size, entryLamports: TIER_LAMPORTS[k.tier],
        closesTs: (today + 1) * SERIES.day, rakeBps: SERIES.rakeBps, minParties: SERIES.minParties,
      });
      this.#state.pools[poolId] = { kind, day: today };
      this.#save();
      created.push(poolId);
    }
    this.#save();
    return { created, added, retired };
  }
}
