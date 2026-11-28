// The calendar and the Tithe (contract C18, T-092). A character's age is `bells_entered` (C10),
// so time passes only for a character that enters: year y is entered Bells 12(y - 1) + 1 to 12y.
//
// The amount is computed here and nowhere else (guard G7, test_tithe_sources):
//   T(y) = min(60,000 + 30,000 × (y − 1), 300,000) × rate ÷ 100
// and it is paid from earned shards only (the ledger refuses a `tithe` debit marked shards would
// cover, C14); only a dead character's estate may spend marked shards on its open debt (C19).
//
//   Due      at the Noonfall of the 12y-th entered Bell, in settleRun, after drop and board; a
//            character that dies in that descent owes nothing for it
//   Paid     whole, as one `tithe` entry keyed tithe:<asset>:<year>, then recordTithe(y, T, false)
//   Grace    unpaid, the debt is T; entering the g-th grace Bell makes it T × (100 + 10g) ÷ 100,
//            taken whole at that Noonfall when earned shards cover it, or paid between Bells
//   Deferred a Beastfolk (2 in life) or an Elf (3) may defer year y before its 12y-th Bell: the
//            year is recorded deferred and T(y) falls due with T(y + 1), paid together
//   The end  still open after the second grace Noonfall: condemned (condemn_character) while
//            TITHE_CONDEMN is on; while it is off, the default, barred from Bells until paid

import type { IncomingMessage } from "node:http";
import type { City, DelverOut, Reply, SettleRun } from "./city.ts";
import { refuse } from "./errors.ts";
import { goodAssay } from "./estate.ts";
import { cityHooks, need } from "./hooks.ts";
import { canonical, isStackHeld, keyOf, type CityRow, type Held } from "./state.ts";

/** Entered Bells in a year (C6 TITHE_BELLS). */
export const TITHE_BELLS = 12;
/** Grace Bells after an unpaid due Noonfall (C6 TITHE_GRACE_BELLS). */
export const GRACE_BELLS = 2;

/** The race rates in percent and the deferrals a race has in its life (C18; C6 TITHE_DEFERRALS). */
export const RACE_TITHE: Readonly<Record<string, { rate: number; deferrals: number }>> = {
  human: { rate: 80, deferrals: 0 },
  barbarian: { rate: 120, deferrals: 0 },
  dwarf: { rate: 100, deferrals: 0 },
  beastfolk: { rate: 100, deferrals: 2 },
  elf: { rate: 100, deferrals: 3 },
  dragonkin: { rate: 0, deferrals: 0 },
};

/** The Tithe of year `year` for `race` (C18). An unknown race pays the full rate. */
export function titheFor(year: number, race: string | null | undefined): number {
  if (!Number.isSafeInteger(year) || year < 1) throw new Error(`a Tithe year is 1 or more, not ${year}`);
  const base = Math.min(60_000 + 30_000 * (year - 1), 300_000);
  const rate = RACE_TITHE[race ?? ""]?.rate ?? 100;
  return Math.floor((base * rate) / 100);
}

/** The year shown for a character: bells_entered ÷ 12 + 1. */
export function yearOf(bellsEntered: number): number {
  return Math.floor(bellsEntered / TITHE_BELLS) + 1;
}

/** A debt after g grace Bells entered: T × (100 + 10g) ÷ 100. */
export function withGrace(base: number, grace: number): number {
  return Math.floor((base * (100 + 10 * grace)) / 100);
}

/** The server setting TITHE_CONDEMN (ROADMAP owner decision 8): off unless set to 1. */
export const titheSettings = { condemn: process.env.TITHE_CONDEMN === "1" };

export interface TitheRow {
  asset: string;
  year: number;
  deferrals: number;
  deferred_year: number | null;
  deferred_amount: number;
  defer_next: number | null;
  debt_year: number | null;
  debt_base: number;
  debt_grace: number;
  barred: number;
  condemned: number;
  updated: number;
}

export class Tithes {
  #city: City;

  constructor(city: City) {
    this.#city = city;
  }

  get(asset: string): TitheRow {
    const row = this.#city.db.prepare("SELECT * FROM tithes WHERE asset = ?").get(asset) as unknown as TitheRow | undefined;
    return row ?? { asset, year: 0, deferrals: 0, deferred_year: null, deferred_amount: 0, defer_next: null, debt_year: null, debt_base: 0, debt_grace: 0, barred: 0, condemned: 0, updated: 0 };
  }

  #save(t: TitheRow): void {
    this.#city.db
      .prepare(
        `INSERT INTO tithes (asset, year, deferrals, deferred_year, deferred_amount, defer_next, debt_year, debt_base, debt_grace, barred, condemned, updated)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT (asset) DO UPDATE SET year = excluded.year, deferrals = excluded.deferrals, deferred_year = excluded.deferred_year,
           deferred_amount = excluded.deferred_amount, defer_next = excluded.defer_next, debt_year = excluded.debt_year, debt_base = excluded.debt_base,
           debt_grace = excluded.debt_grace, barred = excluded.barred, condemned = excluded.condemned, updated = excluded.updated`,
      )
      .run(t.asset, t.year, t.deferrals, t.deferred_year, t.deferred_amount, t.defer_next, t.debt_year, t.debt_base, t.debt_grace, t.barred, t.condemned, Math.floor(this.#city.wall() / 1000));
  }

  /** The open debt now, with its grace surcharge; 0 when none. */
  debt(t: TitheRow): number {
    return t.debt_year ? withGrace(t.debt_base, t.debt_grace) : 0;
  }

  /** True while the character may not enter a Bell (C18: barred at the end of grace, or condemned). */
  barred(asset: string): boolean {
    const t = this.get(asset);
    return t.barred === 1 || t.condemned === 1;
  }

  /** Writes a settled year and sends its record_tithe once the settlement has committed. */
  #record(t: TitheRow, year: number, amount: number, deferred: boolean): void {
    this.#city.db.prepare("INSERT OR IGNORE INTO tithe_years (asset, year, amount, deferred, bell, tx, attempts) VALUES (?, ?, ?, ?, ?, NULL, 0)").run(t.asset, year, amount, deferred ? 1 : 0, this.#city.bell());
    t.year = Math.max(t.year, year);
    this.#city.after(() => this.flush());
  }

  /** Pays a year whole from earned shards: the `tithe` entry, then its record. */
  #pay(t: TitheRow, year: number, amount: number, key = `tithe:${t.asset}:${year}`): void {
    if (amount > 0) this.#city.ledger.write({ asset: t.asset, delta: -amount, name: "tithe", key, ref: String(year) });
    this.#record(t, year, amount, false);
    t.debt_year = null;
    t.debt_base = 0;
    t.debt_grace = 0;
    t.barred = 0;
  }

  /** The year a debt or due year opens on: grace, or the end of grace. */
  #unpaid(t: TitheRow, year: number, base: number): void {
    t.debt_year = year;
    t.debt_base = base;
    t.debt_grace = 0;
  }

  /** The Tithe step of the settlement (C18 "Due", "Grace"): each living delver of a Bell descent. */
  settle(run: SettleRun, delvers: DelverOut[]): void {
    if (!run.bell) return;
    const city = this.#city;
    for (const d of delvers) {
      if (d.alive !== true) continue;
      const row = city.settlementRow(run, d);
      const t = this.get(d.asset);
      const earned = () => city.ledger.balance(d.asset).earned;
      if (t.debt_year) {
        // A grace Bell entered: the surcharge, then the whole debt if earned shards cover it.
        t.debt_grace = Math.min(GRACE_BELLS, Math.max(t.debt_grace, row.bells - TITHE_BELLS * t.debt_year));
        const debt = this.debt(t);
        if (earned() >= debt) this.#pay(t, t.debt_year, debt);
        else if (t.debt_grace >= GRACE_BELLS) this.#endOfGrace(t);
      } else {
        const y = t.year + 1;
        if (row.bells >= TITHE_BELLS * y) {
          const due = titheFor(y, row.race);
          const carry = t.deferred_amount;
          const rules = RACE_TITHE[row.race ?? ""] ?? { rate: 100, deferrals: 0 };
          const canDefer = t.defer_next === y && t.deferrals < rules.deferrals && due > 0;
          t.defer_next = null;
          if (canDefer && (carry === 0 || earned() >= carry)) {
            // Deferred: recorded with 0. A year deferred before it is paid now, alone (C18).
            if (carry > 0) this.#city.ledger.write({ asset: d.asset, delta: -carry, name: "tithe", key: `tithe:${d.asset}:${t.deferred_year}`, ref: String(t.deferred_year) });
            this.#record(t, y, 0, true);
            t.deferrals += 1;
            t.deferred_year = y;
            t.deferred_amount = due;
          } else {
            // A deferred year falls due with this one, as one entry (keyed by this year).
            const amount = due + carry;
            t.deferred_year = null;
            t.deferred_amount = 0;
            if (amount === 0) this.#record(t, y, 0, false);
            else if (earned() >= amount) this.#pay(t, y, amount);
            else this.#unpaid(t, y, amount);
          }
        }
      }
      this.#save(t);
    }
  }

  /** Grace spent: condemned while TITHE_CONDEMN is on, else barred from Bells until paid (C18). */
  #endOfGrace(t: TitheRow): void {
    if (titheSettings.condemn) {
      t.condemned = 1;
      this.#city.after(() => this.condemnDue());
    } else t.barred = 1;
  }

  /** Sends condemn_character for every character condemned and not yet dead, then settles its estate (C19). */
  async condemnDue(): Promise<void> {
    const city = this.#city;
    const rows = city.db.prepare("SELECT t.asset FROM tithes t LEFT JOIN estates e ON e.dead = t.asset WHERE t.condemned = 1 AND e.dead IS NULL").all() as { asset: string }[];
    for (const { asset } of rows) {
      try {
        const signature = await need("condemn")(asset);
        city.bank?.estates.death(asset, "tithe", { inCity: true, signature });
      } catch (err) {
        console.error(`tithe: condemn_character for ${asset} failed, kept for the next sweep:`, (err as Error).message);
      }
    }
  }

  /** Sends record_tithe for every settled year not yet on chain (idempotent by the hook's rule). */
  async flush(): Promise<void> {
    const hook = cityHooks().recordTithe;
    if (!hook) return;
    const rows = this.#city.db.prepare("SELECT * FROM tithe_years WHERE tx IS NULL ORDER BY asset, year").all() as { asset: string; year: number; amount: number; deferred: number }[];
    for (const r of rows) {
      try {
        const tx = await hook(r.asset, r.year, r.amount, r.deferred === 1);
        this.#city.db.prepare("UPDATE tithe_years SET tx = ? WHERE asset = ? AND year = ?").run(tx, r.asset, r.year);
      } catch (err) {
        this.#city.db.prepare("UPDATE tithe_years SET attempts = attempts + 1 WHERE asset = ? AND year = ?").run(r.asset, r.year);
        console.error(`tithe: record_tithe ${r.asset} year ${r.year} failed, kept for the next flush:`, (err as Error).message);
      }
    }
  }

  /**
   * C19 step 2: the open Tithe taken from a dead character's estate, from earned shards, then
   * marked, then the vault's goods at assay, highest first, with no change given. A year not
   * yet due is never charged. Returns the goods left.
   */
  collect(row: CityRow, goods: Held[]): Held[] {
    const city = this.#city;
    const t = this.get(row.asset);
    let owed = this.debt(t) + t.deferred_amount;
    if (owed <= 0) return goods;
    const shards = Math.min(owed, city.ledger.balance(row.asset).balance);
    if (shards > 0) city.ledger.write({ asset: row.asset, delta: -shards, name: "tithe", key: `death:${row.asset}:tithe`, ref: String(t.debt_year ?? t.deferred_year), estate: true });
    owed -= shards;
    // Goods one at a time, the most valuable first, until the debt is covered.
    const units: { h: Held; value: number }[] = [];
    for (const g of goods) {
      if (isStackHeld(g)) for (let i = 0; i < g.count; i++) units.push({ h: { id: g.id, count: 1 }, value: goodAssay(city, { id: g.id, count: 1 }) });
      else units.push({ h: g, value: goodAssay(city, g) });
    }
    units.sort((a, b) => b.value - a.value || JSON.stringify(a.h).localeCompare(JSON.stringify(b.h)));
    const kept: Held[] = [];
    for (const u of units) {
      if (owed > 0 && u.value > 0) {
        owed -= u.value;
        const key = keyOf(u.h);
        if (key) city.registry.update(key, { state: "lost", character: null }, "taken for the Tithe", row.asset);
      } else kept.push(u.h);
    }
    t.debt_year = null;
    t.debt_base = 0;
    t.debt_grace = 0;
    t.deferred_year = null;
    t.deferred_amount = 0;
    this.#save(t);
    return canonical(kept);
  }

  /** The Tithe desk's view (C18 `GET tithe`). */
  view(row: CityRow): Record<string, unknown> {
    const t = this.get(row.asset);
    const rules = RACE_TITHE[row.race ?? ""] ?? { rate: 100, deferrals: 0 };
    const next = t.year + 1;
    const paid = (this.#city.db.prepare("SELECT year, amount, bell, tx FROM tithe_years WHERE asset = ? AND deferred = 0 ORDER BY year").all(row.asset) as { year: number; amount: number; bell: number; tx: string | null }[]).map((p) => ({ year: p.year, amount: p.amount, bell: p.bell, tx: p.tx }));
    return {
      year: yearOf(row.bells),
      owedYear: next,
      bellsEntered: row.bells,
      dueAt: TITHE_BELLS * next,
      bellsLeft: Math.max(0, TITHE_BELLS * next - row.bells),
      rate: rules.rate,
      amount: t.debt_year ? t.debt_base : titheFor(next, row.race) + t.deferred_amount,
      deferralsLeft: Math.max(0, rules.deferrals - t.deferrals),
      deferred: t.deferred_year ? { year: t.deferred_year, amount: t.deferred_amount } : null,
      deferring: t.defer_next,
      debt: t.debt_year ? { amount: this.debt(t), grace: t.debt_grace, condemnAfter: TITHE_BELLS * t.debt_year + GRACE_BELLS, year: t.debt_year } : null,
      barred: t.barred === 1,
      paid,
      condemns: titheSettings.condemn,
    };
  }
}

export function installTithe(city: City): Tithes {
  const tithes = new Tithes(city);
  city.tithes = tithes;
  city.settler((run, delvers) => tithes.settle(run, delvers));
  city.part((row) => ({ tithe: tithes.view(row) }));
  if (city.bank) city.bank.estates.collectTithe = (row, goods) => tithes.collect(row, goods);
  city.route(async (req, _url, parts) => routes(city, tithes, req, parts));
  return tithes;
}

async function routes(city: City, tithes: Tithes, req: IncomingMessage, parts: string[]): Promise<Reply | undefined> {
  const [, resource, asset, action, sub] = parts;
  if (resource !== "characters" || action !== "tithe") return undefined;
  if (req.method === "GET" && parts.length === 4) {
    const row = await city.row(asset);
    if (!row) throw refuse.unknown("no such character");
    return { status: 200, body: tithes.view(row) };
  }
  if (req.method !== "POST" || parts.length !== 5) return undefined;
  if (sub === "pay") {
    const { a } = await city.actor(req, asset);
    return city.act(a, (row) => {
      const t = tithes.get(row.asset);
      if (!t.debt_year) throw refuse.notSold("no Tithe is owed now");
      const debt = tithes.debt(t);
      const earned = city.ledger.balance(row.asset).earned;
      if (earned < debt) throw refuse.short(debt, earned);
      city.ledger.write({ asset: row.asset, delta: -debt, name: "tithe", key: `tithe:${row.asset}:${t.debt_year}`, ref: String(t.debt_year) });
      city.db.prepare("INSERT OR IGNORE INTO tithe_years (asset, year, amount, deferred, bell, tx, attempts) VALUES (?, ?, ?, 0, ?, NULL, 0)").run(row.asset, t.debt_year, debt, city.bell());
      city.db.prepare("UPDATE tithes SET year = MAX(year, debt_year), debt_year = NULL, debt_base = 0, debt_grace = 0, barred = 0, updated = ? WHERE asset = ?").run(Math.floor(city.wall() / 1000), row.asset);
      city.after(() => tithes.flush());
      return { paid: debt };
    });
  }
  if (sub === "defer") {
    const { a } = await city.actor(req, asset);
    return city.act(a, (row) => {
      const t = tithes.get(row.asset);
      const rules = RACE_TITHE[row.race ?? ""] ?? { rate: 100, deferrals: 0 };
      const y = t.year + 1;
      if (t.deferrals >= rules.deferrals) throw refuse.notSold("no deferral left in this life");
      if (t.debt_year) throw refuse.notSold("a Tithe in grace cannot be deferred");
      if (t.deferred_year === y) throw refuse.notSold("a deferred year cannot be deferred again");
      if (row.bells >= TITHE_BELLS * y) throw refuse.notSold(`year ${y} is already due`);
      city.db
        .prepare("INSERT INTO tithes (asset, year, deferrals, deferred_amount, defer_next, debt_base, debt_grace, barred, condemned, updated) VALUES (?, ?, ?, 0, ?, 0, 0, 0, 0, ?) ON CONFLICT (asset) DO UPDATE SET defer_next = excluded.defer_next, updated = excluded.updated")
        .run(row.asset, t.year, t.deferrals, y, Math.floor(city.wall() / 1000));
      return { deferring: y };
    });
  }
  return undefined;
}
