// The calendar and the Tithe (contract C18). A character's age is `bells_entered` (C10), so time
// passes only for a character that enters: year y is entered Bells 12(y - 1) + 1 to 12y.
//
// The amount is computed here and nowhere else (guard G7, test_tithe_sources):
//   T(y) = min(60,000 + 30,000 × (y − 1), 300,000) × rate ÷ 100
// and it is paid from earned shards only (the ledger refuses a `tithe` debit marked shards would
// cover, C14).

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
