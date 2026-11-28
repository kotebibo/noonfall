// A character's city state (contract C15): what it wears, what its pack holds for the next
// descent, its two buttons, and its vault. A good is worn, in the pack or in the vault: there is
// no third place. A stack is `{id, count}`, a good piece is its registry ref `{ref: "g:<n>"}`,
// and an item asset is `{asset}` (the wallet's, worn or carried, never in the vault). The bound
// kit is always the character's own and takes no space: its weapon and clothes are worn unless
// replaced, and the class start's torch and rations are issued once into the pack, to be spent.

import type { Database } from "../db/db.ts";
import { classStart, isStack, slotOf } from "./catalog.ts";
import type { CityCharacter } from "./hooks.ts";

export type Held = { id: string; count: number } | { ref: string } | { asset: string };
/** What a slot wears: a bound kit piece by id, a good piece by ref, or an item asset. */
export type Worn = { id: string } | { ref: string } | { asset: string };

export interface CityRow {
  asset: string;
  wallet: string;
  race: string | null;
  class: string | null;
  worn: Record<string, Worn>;
  pack: Held[];
  buttons: Record<string, string>;
  vault: Held[];
  vaultSlots: number;
  heirloom: string | null;
  /** Stacks of the class start still held, by id: never sold, listed or banked. */
  bound: Record<string, number>;
  dead: boolean;
  /** The wallet its estate passes to (C19): the owner's own until name_heir (C10 M3). */
  heir: string;
  /** Bells entered (C10 `bells_entered`): the chain's count, kept current by each settled Bell descent (C18). */
  bells: number;
  /** Unix s when the city first saw it. */
  made: number;
}

/** The vault starts with 30 slots and grows by 10 to 60 (C19). */
export const VAULT_SLOTS = 30;
export const VAULT_MAX = 60;

export const isStackHeld = (h: Held): h is { id: string; count: number } => "id" in h;
export const isRef = (h: Held): h is { ref: string } => "ref" in h;
export const isAsset = (h: Held): h is { asset: string } => "asset" in h;

/** How many of `id` a list holds. */
export function countOf(list: Held[], id: string): number {
  let n = 0;
  for (const h of list) if (isStackHeld(h) && h.id === id) n += h.count;
  return n;
}

/** Adds `count` of `id` to a list, merged into its stack. */
export function addStack(list: Held[], id: string, count: number): Held[] {
  if (count <= 0) return list;
  const out = list.map((h) => (isStackHeld(h) ? { ...h } : h));
  const found = out.find((h): h is { id: string; count: number } => isStackHeld(h) && h.id === id);
  if (found) found.count += count;
  else out.push({ id, count });
  return canonical(out);
}

/** Takes `count` of `id` from a list, or returns undefined when it holds fewer. */
export function takeStack(list: Held[], id: string, count: number): Held[] | undefined {
  if (countOf(list, id) < count) return undefined;
  const out: Held[] = [];
  let left = count;
  for (const h of list) {
    if (isStackHeld(h) && h.id === id && left > 0) {
      const take = Math.min(left, h.count);
      left -= take;
      if (h.count > take) out.push({ id, count: h.count - take });
    } else out.push(h);
  }
  return canonical(out);
}

/** The list without the piece or asset `key`, or undefined when it is not there. */
export function takeKey(list: Held[], key: string): Held[] | undefined {
  const i = list.findIndex((h) => (isRef(h) && h.ref === key) || (isAsset(h) && h.asset === key));
  if (i < 0) return undefined;
  return list.filter((_, j) => j !== i);
}

/** The key of a piece or asset entry, or undefined for a stack. */
export function keyOf(h: Held): string | undefined {
  return isRef(h) ? h.ref : isAsset(h) ? h.asset : undefined;
}

/** Stacks by id, merged; then pieces by ref; then assets: one canonical form of a list. */
export function canonical(list: Held[]): Held[] {
  const stacks = new Map<string, number>();
  const refs: string[] = [];
  const assets: string[] = [];
  for (const h of list) {
    if (isStackHeld(h)) {
      if (h.count > 0) stacks.set(h.id, (stacks.get(h.id) ?? 0) + h.count);
    } else if (isRef(h)) refs.push(h.ref);
    else assets.push(h.asset);
  }
  const byRef = (a: string, b: string) => {
    const na = Number(a.slice(2));
    const nb = Number(b.slice(2));
    return na - nb || a.localeCompare(b);
  };
  return [
    ...[...stacks.keys()].sort().map((id) => ({ id, count: stacks.get(id)! })),
    ...[...new Set(refs)].sort(byRef).map((ref) => ({ ref })),
    ...[...new Set(assets)].sort().map((asset) => ({ asset })),
  ];
}

/** Vault slots used: one per stack id and one per piece (C19). */
export function slotsUsed(vault: Held[]): number {
  return canonical(vault).length;
}

interface Raw {
  asset: string;
  wallet: string;
  race: string | null;
  class: string | null;
  worn: string;
  pack: string;
  buttons: string;
  vault: string;
  vault_slots: number;
  heirloom: string | null;
  bound: string;
  dead: number;
  heir: string | null;
  bells: number;
  made: number;
}

function fromRaw(r: Raw): CityRow {
  return {
    asset: r.asset,
    wallet: r.wallet,
    race: r.race,
    class: r.class,
    worn: JSON.parse(r.worn),
    pack: JSON.parse(r.pack),
    buttons: JSON.parse(r.buttons),
    vault: JSON.parse(r.vault),
    vaultSlots: r.vault_slots,
    heirloom: r.heirloom,
    bound: JSON.parse(r.bound),
    dead: r.dead === 1,
    heir: r.heir ?? r.wallet,
    bells: r.bells,
    made: r.made,
  };
}

export class CityStore {
  #db: Database;
  #wall: () => number;
  /** Called inside the transaction that first saves a character (an heir's character claims its estates, C19). */
  onNew: ((row: CityRow) => void)[] = [];

  constructor(db: Database, wall: () => number) {
    this.#db = db;
    this.#wall = wall;
  }

  get(asset: string): CityRow | undefined {
    const raw = this.#db.prepare("SELECT * FROM city_characters WHERE asset = ?").get(asset) as unknown as Raw | undefined;
    return raw ? fromRaw(raw) : undefined;
  }

  /**
   * The character's row, made on first sight with its class start issued once (C7 M3): the
   * weapon and clothes worn, the torch and rations in the pack, bound. Keeps the wallet, race and
   * class current with the chain's view.
   */
  ensure(character: CityCharacter): CityRow {
    const existing = this.get(character.asset);
    if (existing) {
      const heir = character.heir ?? existing.heir;
      const bells = Math.max(existing.bells, character.bellsEntered ?? 0);
      if (existing.dead || character.state === "dead") return existing;
      if (existing.wallet !== character.owner || existing.race !== character.race || existing.class !== character.class || existing.heir !== heir || existing.bells !== bells) {
        const row = { ...existing, wallet: character.owner, race: character.race, class: character.class, heir, bells };
        this.save(row);
        return row;
      }
      return existing;
    }
    const worn: Record<string, Worn> = {};
    let pack: Held[] = [];
    const bound: Record<string, number> = {};
    for (const s of classStart(character.class)) {
      const slot = slotOf(s.id);
      if (!isStack(s.id) && slot && !worn[slot]) worn[slot] = { id: s.id };
      else if (isStack(s.id)) {
        pack = addStack(pack, s.id, s.count);
        bound[s.id] = (bound[s.id] ?? 0) + s.count;
      }
    }
    const row: CityRow = {
      asset: character.asset, wallet: character.owner, race: character.race, class: character.class, worn, pack, buttons: {}, vault: [],
      vaultSlots: VAULT_SLOTS, heirloom: null, bound, dead: character.state === "dead", heir: character.heir ?? character.owner,
      bells: character.bellsEntered ?? 0, made: Math.floor(this.#wall() / 1000),
    };
    this.save(row);
    for (const fn of this.onNew) fn(row);
    return row;
  }

  save(row: CityRow): void {
    this.#db
      .prepare(
        `INSERT INTO city_characters (asset, wallet, race, class, worn, pack, buttons, vault, vault_slots, heirloom, bound, dead, updated, heir, bells, made)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT (asset) DO UPDATE SET wallet = excluded.wallet, race = excluded.race, class = excluded.class, worn = excluded.worn,
           pack = excluded.pack, buttons = excluded.buttons, vault = excluded.vault, vault_slots = excluded.vault_slots,
           heirloom = excluded.heirloom, bound = excluded.bound, dead = excluded.dead, updated = excluded.updated,
           heir = excluded.heir, bells = excluded.bells`,
      )
      .run(
        row.asset,
        row.wallet,
        row.race,
        row.class,
        JSON.stringify(row.worn),
        JSON.stringify(canonical(row.pack)),
        JSON.stringify(row.buttons),
        JSON.stringify(canonical(row.vault)),
        row.vaultSlots,
        row.heirloom,
        JSON.stringify(row.bound),
        row.dead ? 1 : 0,
        Math.floor(this.#wall() / 1000),
        row.heir,
        row.bells,
        row.made,
      );
  }

  /** The living characters of a wallet the city knows. */
  ofWallet(wallet: string): CityRow[] {
    return (this.#db.prepare("SELECT * FROM city_characters WHERE wallet = ? ORDER BY asset").all(wallet) as unknown as Raw[]).map(fromRaw);
  }
}
