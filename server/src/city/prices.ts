// Where the city's service prices and the levers of Sinks and Faucets live (contract C15). Goods'
// list prices are content (items.json `price`, the tier prices of bands.json, C7) and never live
// here. The canon's prices (torch, ration, small draught, the phial, the Tether, the first
// deletion, the Tithe and the 5% fee) never move: the content ones are in items.json and the
// rest are the CANON constants below, which no schedule can change.
//
// Every other price is a step in SCHEDULE: it applies from its Bell, and a change is announced a
// week (336 Bells) before it applies, in `GET /api/city/prices` `next`. Pulling a lever is the
// lead's call (C14's weekly report names the next one); it is a new step here, in LEVER_ORDER.

import { WEEK_BELLS } from "./ledger.ts";

/** A price, in shards (or a percentage for the rates), from Bell `fromBell`, announced at `announced`. */
export interface PriceStep {
  name: string;
  price: number;
  fromBell: number;
  announced: number;
}

/** A change is announced this many Bells before it applies (a week). */
export const NOTICE_BELLS = WEEK_BELLS;

/** Prices fixed by the canon: no step may change them (Currency and Prices rule 6). */
export const CANON = {
  /** The Tether scroll, a good, for the whole party of a Bell (Parties and Tether). */
  tether: 1500,
  /** The first essence deletion; each later one doubles (Essence Deletion and Exchange). */
  deletion: 50_000,
  /** The market fee in percent, destroyed (Trade Fee); 10 for a Dragonkin seller. */
  marketFee: 5,
  marketFeeDragonkin: 10,
} as const;

/** The service prices and lever values in force from each Bell. */
export const SCHEDULE: readonly PriceStep[] = [
  { name: "board", price: 400, fromBell: 0, announced: 0 },
  { name: "appraisal", price: 3000, fromBell: 0, announced: 0 },
  { name: "search", price: 30, fromBell: 0, announced: 0 },
  { name: "vault_slots", price: 20_000, fromBell: 0, announced: 0 },
  { name: "heirloom_seal", price: 1000, fromBell: 0, announced: 0 },
  /** Per curse stack cured at the temple. */
  { name: "marks_1", price: 15000, fromBell: 0, announced: 0 },
  { name: "marks_2", price: 30000, fromBell: 0, announced: 0 },
  { name: "marks_3", price: 60000, fromBell: 0, announced: 0 },
  { name: "marks_4", price: 120000, fromBell: 0, announced: 0 },
  { name: "marks_5", price: 240000, fromBell: 0, announced: 0 },
  { name: "marks_6", price: 480000, fromBell: 0, announced: 0 },
  { name: "pact", price: 5000, fromBell: 0, announced: 0 },
  { name: "feed_1", price: 10000, fromBell: 0, announced: 0 },
  { name: "feed_2", price: 40000, fromBell: 0, announced: 0 },
  { name: "feed_3", price: 150000, fromBell: 0, announced: 0 },
  { name: "feed_4", price: 500000, fromBell: 0, announced: 0 },
  { name: "word_1", price: 20000, fromBell: 0, announced: 0 },
  { name: "word_2", price: 60000, fromBell: 0, announced: 0 },
  { name: "word_3", price: 150000, fromBell: 0, announced: 0 },
  { name: "word_4", price: 400000, fromBell: 0, announced: 0 },
  { name: "cure", price: 300, fromBell: 0, announced: 0 },
  /** Lever 1: the Assay House pays this percent of list (half list). */
  { name: "assay_rate", price: 50, fromBell: 0, announced: 0 },
  /** Lever 2: a repair costs this percent of list for a whole life (missing × list ÷ (2 × maximum)). */
  { name: "repair_share", price: 50, fromBell: 0, announced: 0 },
  /** A finder's Keep pays this percent of assay; a Return earns the bounty (C19). */
  { name: "salvage_duty", price: 10, fromBell: 0, announced: 0 },
  { name: "bounty", price: 2, fromBell: 0, announced: 0 },
  /** Returned goods are redeemed at this percent of assay, the sealed rift's at the second. */
  { name: "redeem", price: 10, fromBell: 0, announced: 0 },
  { name: "redeem_sealed", price: 20, fromBell: 0, announced: 0 },
  /**
   * C15 M4 (T-127): each floor lord's writ, per party, from lords.json's `writ` (2 x its grade's
   * shard). A good, so never marked up. A lord without a step here is priced by lords.json.
   */
  { name: "writ:morrowgrim", price: 3000, fromBell: 0, announced: 0 },
  { name: "writ:old_hollowmaw", price: 10_000, fromBell: 0, announced: 0 },
];

/** The levers of Sinks and Faucets, pulled in this order if the stock rises and eased in reverse. */
export const LEVER_ORDER = ["assay_rate", "repair_share", "board", "guild_fees", "vanity", "keeping_fee"] as const;

/** The levers pulled so far, in the order they were pulled. None in M3. */
export const LEVERS_PULLED: readonly string[] = [];

/** True when the schedule holds a price called `name`. */
export function hasPrice(name: string, schedule: readonly PriceStep[] = SCHEDULE): boolean {
  return schedule.some((s) => s.name === name);
}

/** The price of `name` at Bell `bell`: the last step that applies by then. */
export function priceAt(name: string, bell: number, schedule: readonly PriceStep[] = SCHEDULE): number {
  let found: PriceStep | undefined;
  for (const step of schedule) {
    if (step.name === name && step.fromBell <= bell && (!found || step.fromBell >= found.fromBell)) found = step;
  }
  if (!found) throw new Error(`no price for ${name}`);
  return found.price;
}

/** Every service price in force at `bell`. */
export function servicesAt(bell: number, schedule: readonly PriceStep[] = SCHEDULE): Record<string, number> {
  const names = [...new Set(schedule.map((s) => s.name))];
  return Object.fromEntries(names.map((n) => [n, priceAt(n, bell, schedule)]));
}

/** The announced changes that apply after `bell`, soonest first (C15 `next`). */
export function upcoming(bell: number, schedule: readonly PriceStep[] = SCHEDULE): { name: string; price: number; fromBell: number }[] {
  return schedule
    .filter((s) => s.fromBell > bell && s.announced <= bell)
    .sort((a, b) => a.fromBell - b.fromBell || a.name.localeCompare(b.name))
    .map(({ name, price, fromBell }) => ({ name, price, fromBell }));
}

/** Checks a schedule: every change after the first step is announced a week ahead. Returns the faults. */
export function scheduleFaults(schedule: readonly PriceStep[] = SCHEDULE): string[] {
  const faults: string[] = [];
  for (const step of schedule) {
    if (!Number.isSafeInteger(step.price) || step.price < 0) faults.push(`${step.name}: a price is a whole number of shards`);
    const first = !schedule.some((s) => s.name === step.name && s.fromBell < step.fromBell);
    if (!first && step.fromBell - step.announced < NOTICE_BELLS) faults.push(`${step.name} from Bell ${step.fromBell} was announced only ${step.fromBell - step.announced} Bells ahead`);
  }
  return faults;
}

/** The services that cost a Barbarian 125% (Currency and Prices rule 4). Goods are never marked up. */
export const SERVICES = new Set(["board", "repair", "mend", "deletion", "cure", "appraisal", "search", "vault_slots", "heirloom_seal", "mark_lift"]);

/** A race's modifier on a service, in percent. */
export function modifier(race: string | null | undefined, service: string): number {
  if (!SERVICES.has(service)) return 100;
  if (race === "dragonkin" && service === "board") return 200;
  if (race === "barbarian") return 125;
  return 100;
}

/** price × modifier ÷ 100, rounded up. */
export function modified(price: number, race: string | null | undefined, service: string): number {
  return Math.ceil((price * modifier(race, service)) / 100);
}
