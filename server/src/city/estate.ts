// What passes at a death, to whom, and at what duty (contract C19, T-090). The heir is a wallet:
// the owner's own by default. The heir's character is that wallet's living character when the
// death is settled, or else its next character once it has chosen its class; the estate waits.
//
// At a death (record_descent with a death, through settleRun; or condemn_character and a
// surrender, through onCharacterDied) the steps run in order, each keyed death:<asset>:<step>:
//   1. the dead character's listings close (C17);
//   2. the open Tithe (C18) is taken from the estate (tithe.ts does it, G7);
//   3. the estate: its shards and the vault's goods, plus the pack's for a death in the city;
//      A = the shards + each good at assay; duty = (A × 30 + 99) ÷ 100;
//   4. the duty from the estate's shards first: covered, the vault opens and the rest passes
//      (`inheritance`), the goods into the heir's character's vault; not covered, every shard goes
//      to the duty and the vault stays sealed with its goods, owing duty − shards;
//   5. a sealed vault opens when the heir's character pays the rest (`POST inheritance/redeem`);
//      still sealed at that character's first Tithe (its 12th entered Bell), it is forfeited.
//
// Item assets are the wallet's and are never part of an estate.

import { assayPrice } from "./catalog.ts";
import type { City, DelverOut, SettleRun } from "./city.ts";
import { refuse } from "./errors.ts";
import { addStack, canonical, isStackHeld, keyOf, type CityRow, type Held } from "./state.ts";
import { TITHE_BELLS } from "./tithe.ts";

export interface EstateRow {
  dead: string;
  name: string;
  wallet: string;
  heir_wallet: string;
  heir: string | null;
  state: "waiting" | "open" | "sealed" | "forfeit";
  cause: string;
  signature: string | null;
  shards: number;
  goods: string;
  assayed: number;
  duty: number;
  owed: number;
  tithe_goods: string;
  made: number;
  settled: number | null;
}

/** The duty on an estate assayed at A (C19), rounded in the city's favour. */
export function dutyOf(assayed: number): number {
  return Math.floor((assayed * 30 + 99) / 100);
}

/** One good's value at assay (C15), as the estate and the Tithe on death count it. */
export function goodAssay(city: City, h: Held): number {
  const bell = city.bell();
  if (isStackHeld(h)) return assayPrice({ id: h.id }, bell) * h.count;
  const r = city.registry.get(keyOf(h)!);
  return r ? assayPrice({ id: r.id, pattern: r.pattern ?? undefined, tier: r.tier }, bell) : 0;
}

/** The goods of an estate: the vault's, and the pack's for a death in the city; never the bound kit or an asset. */
function estateGoods(row: CityRow, inCity: boolean): Held[] {
  let goods: Held[] = [...row.vault];
  if (inCity) {
    for (const h of row.pack) {
      if (isStackHeld(h)) {
        const spare = h.count - (row.bound[h.id] ?? 0);
        if (spare > 0) goods = addStack(goods, h.id, spare);
      } else if ("ref" in h) goods.push(h);
    }
    for (const w of Object.values(row.worn)) if ("ref" in w) goods.push({ ref: w.ref });
  }
  return canonical(goods);
}

export class Estates {
  #city: City;
  /** Step 1 (C17): closes the dead character's listings; the market sets it. */
  closeListings: (asset: string) => void = () => {};
  /** Step 2 (C18): takes the open Tithe from the estate; tithe.ts sets it. Returns the goods it took. */
  collectTithe: (row: CityRow, goods: Held[]) => Held[] = (_row, goods) => goods;

  constructor(city: City) {
    this.#city = city;
  }

  get(dead: string): EstateRow | undefined {
    return this.#city.db.prepare("SELECT * FROM estates WHERE dead = ?").get(dead) as unknown as EstateRow | undefined;
  }

  /**
   * Settles a death (steps 1 to 4), once: a death seen again (a retried verdict, the indexer
   * after a settlement) changes nothing. `inCity` is true for a condemned or surrendered
   * character, whose pack is at home.
   */
  death(asset: string, cause: string, options: { inCity: boolean; signature?: string; row?: CityRow; name?: string }): EstateRow | undefined {
    const city = this.#city;
    return city.ledger.atomic(() => {
      const done = this.get(asset);
      if (done) return done;
      // Step 1 first: its listings close, and listed goods come home to the vault the estate counts.
      this.closeListings(asset);
      const row = city.store.get(asset) ?? options.row;
      if (!row) return undefined;
      let goods = estateGoods(row, options.inCity);
      const before = goods;
      goods = this.collectTithe(row, goods);
      const titheGoods = before.filter((g) => !goods.some((h) => JSON.stringify(h) === JSON.stringify(g)));
      const shards = city.ledger.balance(asset).balance;
      const assayed = shards + goods.reduce((n, g) => n + goodAssay(city, g), 0);
      const duty = dutyOf(assayed);
      const paid = Math.min(duty, shards);
      if (paid > 0) city.ledger.write({ asset, delta: -paid, name: "death_duty", key: `death:${asset}:duty`, ref: asset });
      const owed = duty - paid;
      const now = Math.floor(city.wall() / 1000);
      city.db
        .prepare("INSERT INTO estates (dead, name, wallet, heir_wallet, heir, state, cause, signature, shards, goods, assayed, duty, owed, tithe_goods, made) VALUES (?, ?, ?, ?, NULL, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)")
        .run(asset, options.name ?? "", row.wallet, row.heir || row.wallet, owed > 0 ? "sealed" : "waiting", cause, options.signature ?? null, shards - paid, JSON.stringify(goods), assayed, duty, owed, JSON.stringify(titheGoods), now);
      // The dead one's goods leave its rows: banked goods to the estate, an heirloom's seal with it.
      for (const g of goods) {
        const key = keyOf(g);
        if (key) city.registry.update(key, { state: "vault", heirloom: false }, "estate", asset);
      }
      row.dead = true;
      row.vault = [];
      if (options.inCity) {
        row.pack = [];
        row.worn = {};
      }
      row.heirloom = null;
      city.store.save(row);
      // The heir wallet's living character, if it has one, receives it now.
      const heir = city.store.ofWallet(row.heir || row.wallet).find((r) => !r.dead && r.asset !== asset);
      if (heir) this.claim(heir, asset);
      return this.get(asset);
    });
  }

  /** The heir's character takes what waits for it (C19 step 4), or becomes the one who may redeem a sealed vault. */
  claim(heir: CityRow, dead?: string): void {
    const city = this.#city;
    const rows = (dead
      ? city.db.prepare("SELECT * FROM estates WHERE dead = ? AND heir IS NULL").all(dead)
      : city.db.prepare("SELECT * FROM estates WHERE heir_wallet = ? AND heir IS NULL AND state IN ('waiting', 'sealed') ORDER BY made, dead").all(heir.wallet)) as unknown as EstateRow[];
    for (const e of rows) {
      if (e.heir_wallet !== heir.wallet || e.dead === heir.asset) continue;
      city.db.prepare("UPDATE estates SET heir = ? WHERE dead = ?").run(heir.asset, e.dead);
      if (e.state === "waiting") this.#pass(e.dead, heir);
    }
  }

  /** An open vault passes: the rest of the shards as `inheritance`, the goods into the heir's vault (past its slots if need be). */
  #pass(dead: string, heir: CityRow): void {
    const city = this.#city;
    const e = this.get(dead)!;
    const rest = city.ledger.balance(dead).balance;
    if (rest > 0) city.ledger.transfer({ name: "inheritance", from: dead, to: heir.asset, amount: rest, fromKey: `death:${dead}:inheritance`, toKey: `death:${dead}:inheritance:${heir.asset}`, ref: dead });
    const row = city.store.get(heir.asset) ?? heir;
    let vault = row.vault;
    for (const g of JSON.parse(e.goods) as Held[]) {
      vault = isStackHeld(g) ? addStack(vault, g.id, g.count) : canonical([...vault, g]);
      const key = keyOf(g);
      if (key) city.registry.update(key, { state: "vault", character: heir.asset }, "inherited", dead);
    }
    row.vault = vault;
    city.store.save(row);
    city.db.prepare("UPDATE estates SET state = 'open', settled = ? WHERE dead = ?").run(Math.floor(city.wall() / 1000), dead);
  }

  /** `POST inheritance/redeem {from}` (C19 step 5): the heir's character pays a sealed vault's rest and it opens. */
  redeem(heir: CityRow, dead: string, key: string): void {
    const city = this.#city;
    const e = this.get(dead);
    if (!e || e.heir !== heir.asset || e.state !== "sealed") throw refuse.unknown("no sealed vault waits for this character from that death");
    city.ledger.write({ asset: heir.asset, delta: -e.owed, name: "death_duty", key, ref: dead });
    city.db.prepare("UPDATE estates SET owed = 0, state = 'waiting' WHERE dead = ?").run(dead);
    this.#pass(dead, heir);
  }

  /** The sealed vaults and returned goods waiting for a character (C19 `GET inheritance`). */
  view(heir: CityRow): unknown[] {
    const city = this.#city;
    const estates = city.db.prepare("SELECT * FROM estates WHERE heir = ? AND state = 'sealed' ORDER BY made, dead").all(heir.asset) as unknown as EstateRow[];
    const deads = new Set(estates.map((e) => e.dead));
    const returned = city.db.prepare("SELECT g.* FROM guild_finds g JOIN estates e ON e.dead = g.dead WHERE e.heir = ? AND g.state = 'returned' ORDER BY g.id").all(heir.asset) as { id: number; dead: string; item: string; assay: number; sealed: number }[];
    for (const r of returned) deads.add(r.dead);
    const out: unknown[] = [];
    for (const dead of [...deads].sort()) {
      const e = this.get(dead)!;
      const goods = e.state === "sealed" ? (JSON.parse(e.goods) as Held[]) : [];
      const back = returned.filter((r) => r.dead === dead).map((r) => ({ id: r.id, item: r.item, fee: this.redeemFee(r.assay, r.sealed === 1) }));
      out.push({ from: dead, name: e.name, state: e.state === "sealed" ? "sealed" : "waiting", owed: e.state === "sealed" ? e.owed : 0, goods, returned: back, forfeitAt: TITHE_BELLS });
    }
    return out;
  }

  /** 10% of a returned good's assay, or 20% for a death in a sealed rift (C19), rounded up, at least 1. */
  redeemFee(assay: number, sealed: boolean): number {
    const rate = this.#city.price(sealed ? "redeem_sealed" : "redeem");
    return Math.max(1, Math.ceil((assay * rate) / 100));
  }

  /**
   * At a living character's first Tithe (its 12th entered Bell), what still waits for it is
   * forfeited (C19 step 5): a sealed vault's goods are destroyed and its returned goods with them
   * (an asset is burnt by the authority, its rent to the purse of the wallet that owned it).
   * Returns the assets to burn.
   */
  forfeitFor(heir: CityRow): string[] {
    const city = this.#city;
    if (heir.bells < TITHE_BELLS) return [];
    const burns: string[] = [];
    const sealed = city.db.prepare("SELECT * FROM estates WHERE heir = ? AND state = 'sealed'").all(heir.asset) as unknown as EstateRow[];
    for (const e of sealed) {
      for (const g of JSON.parse(e.goods) as Held[]) {
        const key = keyOf(g);
        if (key) city.registry.update(key, { state: "lost", character: null }, "forfeit", e.dead);
      }
      city.db.prepare("UPDATE estates SET state = 'forfeit', settled = ? WHERE dead = ?").run(Math.floor(city.wall() / 1000), e.dead);
    }
    const returned = city.db.prepare("SELECT g.* FROM guild_finds g JOIN estates e ON e.dead = g.dead WHERE e.heir = ? AND g.state = 'returned'").all(heir.asset) as { id: number; item: string; is_asset: number }[];
    for (const r of returned) {
      city.db.prepare("UPDATE guild_finds SET state = 'forfeit' WHERE id = ?").run(r.id);
      if (r.is_asset) burns.push(r.item);
      else city.registry.update(r.item, { state: "lost", character: null }, "forfeit", String(r.id));
    }
    return burns;
  }

  /** The settlement's death step (C15 "then each death"): every delver who fell in the run. */
  settleDeaths(run: SettleRun, delvers: DelverOut[]): void {
    for (const d of delvers) {
      if (d.alive !== false) continue;
      const row = this.#city.settlementRow(run, d);
      const name = String((run.sheets[d.slot] as { name?: string } | undefined)?.name ?? "");
      this.death(d.asset, d.death?.cause ?? "hollow", { inCity: false, row, name });
    }
  }
}
