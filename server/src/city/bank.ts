// Dunmarrow II (contract C19, T-090): the bank. The vault holds every banked shard (the balance,
// C14) and the banked goods in 30 slots, +10 for 20,000 up to 60; one heirloom is sealed for
// 1,000. The Guild holds the pieces a dead delver carried in that a party mate carried out, for
// the finder's choice (Keep: 10% of assay; Return: a 2% bounty, the piece waiting for the dead
// one's heir), and the heir's character redeems returned goods at 10% (20% for a death in a
// sealed rift) and a sealed vault at its duty. The death steps themselves are estate.ts.

import type { IncomingMessage } from "node:http";
import { assayPrice } from "./catalog.ts";
import type { City, DelverOut, Reply, SettleRun } from "./city.ts";
import { refuse } from "./errors.ts";
import { cityHooks, need } from "./hooks.ts";
import { str } from "./http.ts";
import { Estates } from "./estate.ts";
import { modified } from "./prices.ts";
import { stow } from "./shops.ts";
import { VAULT_MAX, canonical, slotsUsed, type CityRow, type Held } from "./state.ts";

export interface FindRow {
  id: number;
  dead: string;
  finder: string | null;
  finder_wallet: string | null;
  item: string;
  is_asset: number;
  assay: number;
  state: "held" | "releasing" | "kept" | "returned" | "redeeming" | "redeemed" | "forfeit";
  sealed: number;
  heirloom: number;
  run_id: string;
  made: number;
}

export class Bank {
  #city: City;
  estates: Estates;

  constructor(city: City) {
    this.#city = city;
    this.estates = new Estates(city);
  }

  find(id: number): FindRow | undefined {
    return this.#city.db.prepare("SELECT * FROM guild_finds WHERE id = ?").get(id) as unknown as FindRow | undefined;
  }

  /**
   * Holds a piece at the Guild (C19, from settleRun's item actions, T-093): a dead delver's piece
   * that `finder` carried out waits for its choice; with no finder (a death in a sealed rift) it
   * waits for the dead one's heir. A sealed heirloom can only be returned.
   */
  hold(f: { dead: string; finder?: string; finderWallet?: string; item: string; isAsset: boolean; sealed?: boolean; heirloom?: boolean; runId: string }): number {
    const city = this.#city;
    const r = city.registry.get(f.item);
    const assay = r ? assayPrice({ id: r.id, pattern: r.pattern ?? undefined, tier: r.tier, rift: typeof r.extra.rift === "string" ? r.extra.rift : undefined }, city.bell()) : 0;
    const state = f.finder && !f.sealed ? "held" : "returned";
    const info = city.db
      .prepare("INSERT INTO guild_finds (dead, finder, finder_wallet, item, is_asset, assay, state, sealed, heirloom, run_id, made) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)")
      .run(f.dead, f.finder ?? null, f.finderWallet ?? null, f.item, f.isAsset ? 1 : 0, assay, state, f.sealed ? 1 : 0, f.heirloom ? 1 : 0, f.runId, Math.floor(city.wall() / 1000));
    if (r) city.registry.update(f.item, { state: "guild", character: null }, "held at the Guild", f.runId);
    return Number(info.lastInsertRowid);
  }

  /** The finds waiting for a finder's choice (the city state's `finds`). */
  findsOf(asset: string): unknown[] {
    const rows = this.#city.db.prepare("SELECT * FROM guild_finds WHERE finder = ? AND state = 'held' ORDER BY id").all(asset) as unknown as FindRow[];
    return rows.map((f) => ({ id: f.id, item: f.item, from: f.dead, name: this.estates.get(f.dead)?.name ?? "", assay: f.assay, keep: this.#keepDuty(f), bounty: this.#bounty(f), heirloom: f.heirloom === 1 }));
  }

  #keepDuty(f: FindRow): number {
    return Math.max(1, Math.ceil((f.assay * this.#city.price("salvage_duty")) / 100));
  }

  #bounty(f: FindRow): number {
    return Math.floor((f.assay * this.#city.price("bounty")) / 100);
  }

  /** Return: the finder earns the 2% bounty and the piece waits at the Guild for the dead one's heir. */
  returnFind(f: FindRow, key: string): void {
    const bounty = this.#bounty(f);
    if (bounty > 0 && f.finder) this.#city.ledger.write({ asset: f.finder, delta: bounty, name: "bounty", key, ref: String(f.id) });
    this.#city.db.prepare("UPDATE guild_finds SET state = 'returned' WHERE id = ?").run(f.id);
  }

  /** A find not chosen before the finder's next lock is Returned (C19), which costs it nothing. */
  settleUnchosen(run: SettleRun, delvers: DelverOut[]): void {
    for (const d of delvers) {
      const rows = this.#city.db.prepare("SELECT * FROM guild_finds WHERE finder = ? AND state = 'held' AND run_id != ?").all(d.asset, run.runId) as unknown as FindRow[];
      for (const f of rows) this.returnFind(f, `death:${f.dead}:return:${f.id}`);
    }
  }

  /** The Bells the delvers entered (C18's calendar), then the forfeits of a first Tithe (C19 step 5). Returns assets to burn. */
  settleCalendar(run: SettleRun, delvers: DelverOut[]): string[] {
    const burns: string[] = [];
    if (!run.bell) return burns;
    for (const d of delvers) {
      const row = this.#city.settlementRow(run, d);
      if (d.alive === true) burns.push(...this.estates.forfeitFor(row));
    }
    return burns;
  }

  /** Burns the forfeited assets through the authority (C16 `burn_item`, why 2), each retried until it lands. */
  async burnForfeits(): Promise<void> {
    const burn = cityHooks().burnItem;
    if (!burn) return;
    const rows = this.#city.db.prepare("SELECT g.*, e.wallet AS owner FROM guild_finds g JOIN estates e ON e.dead = g.dead WHERE g.state = 'forfeit' AND g.is_asset = 1").all() as unknown as (FindRow & { owner: string })[];
    for (const f of rows) {
      const r = this.#city.registry.get(f.item);
      if (!r || r.state === "burnt") continue;
      try {
        const signature = await burn(f.item, f.owner);
        this.#city.registry.update(f.item, { state: "burnt" }, "forfeit burnt", String(f.id), signature);
      } catch (err) {
        console.error(`bank: the forfeit burn of ${f.item} failed, kept for the next sweep:`, (err as Error).message);
      }
    }
  }
}

export function installBank(city: City): Bank {
  const bank = new Bank(city);
  city.bank = bank;
  city.store.onNew.push((row) => bank.estates.claim(row));
  if (city.tithes) bank.estates.collectTithe = (row, goods) => city.tithes!.collect(row, goods);
  city.part((row) => ({ finds: bank.findsOf(row.asset), inheritance: bank.estates.view(row) }));
  city.settler((run, delvers) => bank.settleUnchosen(run, delvers));
  city.settler((run, delvers) => {
    if (bank.settleCalendar(run, delvers).length) city.after(() => bank.burnForfeits());
  });
  // The deaths come last (C15 "at the verdict": drop, board, goods, items, the Tithe, each death).
  city.settler((run, delvers) => bank.estates.settleDeaths(run, delvers));
  city.route(async (req, _url, parts) => routes(city, bank, req, parts));
  return bank;
}

async function routes(city: City, bank: Bank, req: IncomingMessage, parts: string[]): Promise<Reply | undefined> {
  const [, resource, asset, action, sub] = parts;
  if (resource !== "characters" || !asset) return undefined;
  if (req.method === "GET" && action === "inheritance" && parts.length === 4) {
    const row = await city.row(asset);
    if (!row) throw refuse.unknown("no such character");
    return { status: 200, body: bank.estates.view(row) };
  }
  if (req.method !== "POST") return undefined;
  if (action === "vault" && sub === "slots" && parts.length === 5) {
    const { a } = await city.actor(req, asset);
    return city.act(a, (row) => {
      if (row.vaultSlots >= VAULT_MAX) throw refuse.notSold(`the vault is at its ${VAULT_MAX} slots`);
      const price = modified(city.price("vault_slots"), row.race, "vault_slots");
      city.ledger.write({ asset: row.asset, delta: -price, name: "vault_slots", key: a.key, ref: String(row.vaultSlots + 10) });
      row.vaultSlots += 10;
      city.store.save(row);
    });
  }
  if (action === "heirloom" && parts.length === 4) {
    const { a, body } = await city.actor(req, asset);
    return city.act(a, (row) => sealHeirloom(city, row, body, a.key));
  }
  if (action === "finds" && sub && parts.length === 5) {
    const { a, body } = await city.actor(req, asset);
    const id = /^\d{1,12}$/.test(sub) ? Number(sub) : NaN;
    const f = Number.isSafeInteger(id) ? bank.find(id) : undefined;
    if (!f || f.finder !== asset) throw refuse.unknown("no find of this character waits at the Guild with that id");
    if (typeof body.keep !== "boolean") throw refuse.bad("keep is true or false");
    if (!body.keep) {
      return city.act(a, () => {
        const now = bank.find(id)!;
        if (now.state !== "held") throw refuse.unknown("the find was already chosen");
        bank.returnFind(now, a.key);
        return { find: { id, state: "returned" } };
      });
    }
    if (f.heirloom === 1) throw refuse.held("a sealed heirloom can only be returned");
    if (f.is_asset === 1) return keepAsset(city, bank, a.key, asset, a.wallet, id);
    return city.act(a, (row) => {
      const now = bank.find(id)!;
      if (now.state !== "held") throw refuse.unknown("the find was already chosen");
      const duty = Math.max(1, Math.ceil((now.assay * city.price("salvage_duty")) / 100));
      city.ledger.write({ asset: row.asset, delta: -duty, name: "salvage_duty", key: a.key, ref: String(id) });
      // Into the pack, or the vault when the pack is at its limit.
      try {
        stow(row, [{ ref: now.item }], "pack");
        city.registry.update(now.item, { state: "pack", character: row.asset, wallet: row.wallet }, "kept", a.key);
      } catch {
        stow(row, [{ ref: now.item }], "vault");
        city.registry.update(now.item, { state: "vault", character: row.asset, wallet: row.wallet }, "kept", a.key);
      }
      city.db.prepare("UPDATE guild_finds SET state = 'kept' WHERE id = ?").run(id);
      city.store.save(row);
      return { find: { id, state: "kept" } };
    });
  }
  if (action === "inheritance" && sub === "redeem" && parts.length === 5) {
    const { a, body } = await city.actor(req, asset);
    if (typeof body.from === "string") {
      const from = body.from;
      return city.act(a, (row) => {
        const e = bank.estates.get(from);
        // The goods move into the heir's vault: there must be room for them.
        if (e && e.heir === row.asset && e.state === "sealed" && slotsUsed(canonical([...row.vault, ...(JSON.parse(e.goods) as Held[])])) > row.vaultSlots) throw refuse.vaultFull(row.vaultSlots);
        bank.estates.redeem(row, from, a.key);
        return { redeemed: { from } };
      });
    }
    const item = typeof body.item === "number" ? body.item : Number(str(String(body.item ?? ""), "from or item"));
    return redeemItem(city, bank, a.key, asset, a.wallet, item);
  }
  return undefined;
}

/** `POST heirloom` (C15): seals one heirloom for 1,000 × the modifier, replacing any other; `{}` unseals it, free. */
function sealHeirloom(city: City, row: CityRow, body: Record<string, unknown>, key: string): Record<string, unknown> {
  const target = typeof body.ref === "string" ? body.ref : typeof body.asset === "string" ? body.asset : undefined;
  if (typeof body.id === "string") throw refuse.bound();
  if (!target) {
    if (row.heirloom && city.registry.get(row.heirloom)) city.registry.update(row.heirloom, { heirloom: false }, "unsealed", key);
    row.heirloom = null;
    city.store.save(row);
    return {};
  }
  const r = city.registry.get(target);
  const mine = r && (r.asset ? r.wallet === row.wallet && ["free", "carried"].includes(r.state) : r.character === row.asset && ["pack", "vault"].includes(r.state));
  if (!r || !mine) throw refuse.unknown(`the character holds no item ${target}`);
  if (r.asset && r.state !== "free") throw refuse.held(`the item is ${r.state}`);
  const price = modified(city.price("heirloom_seal"), row.race, "heirloom_seal");
  city.ledger.write({ asset: row.asset, delta: -price, name: "heirloom_seal", key, ref: target });
  if (row.heirloom && row.heirloom !== target && city.registry.get(row.heirloom)) city.registry.update(row.heirloom, { heirloom: false }, "unsealed", key);
  city.registry.update(target, { heirloom: true }, "sealed", key);
  row.heirloom = target;
  city.store.save(row);
  return {};
}

/** Keep of an item asset (C19): the duty first, then `release_item` to the finder's wallet; a failed release is reversed (C14 rule 5). */
async function keepAsset(city: City, bank: Bank, key: string, asset: string, wallet: string, id: number): Promise<Reply> {
  return city.once(key, async () => {
    const release = need("releaseItem");
    const debit = city.ledger.atomic(() => {
      const f = bank.find(id)!;
      if (f.state !== "held") throw refuse.unknown("the find was already chosen");
      const duty = Math.max(1, Math.ceil((f.assay * city.price("salvage_duty")) / 100));
      const entry = city.ledger.write({ asset, delta: -duty, name: "salvage_duty", key, ref: String(id) });
      city.db.prepare("UPDATE guild_finds SET state = 'releasing' WHERE id = ?").run(id);
      return entry;
    });
    const f = bank.find(id)!;
    try {
      const signature = await release(f.item, wallet);
      city.ledger.atomic(() => {
        city.db.prepare("UPDATE guild_finds SET state = 'kept' WHERE id = ?").run(id);
        city.registry.update(f.item, { state: "free", wallet, character: asset }, "released to the finder", key, signature);
      });
      return { status: 200, body: { ...city.stateOf(asset), find: { id, state: "kept" }, tx: signature } };
    } catch (err) {
      city.ledger.atomic(() => {
        city.ledger.reverse(debit.id);
        city.db.prepare("UPDATE guild_finds SET state = 'held' WHERE id = ?").run(id);
      });
      throw refuse.chain(`release_item failed and the duty was reversed: ${(err as Error).message}`);
    }
  });
}

/** `POST inheritance/redeem {item}` (C19): a returned good for 10% of its assay (20% from a sealed rift); an asset by release_item. */
async function redeemItem(city: City, bank: Bank, key: string, asset: string, wallet: string, id: number): Promise<Reply> {
  return city.once(key, async () => {
    const f = Number.isSafeInteger(id) ? bank.find(id) : undefined;
    const e = f ? bank.estates.get(f.dead) : undefined;
    if (!f || !e || e.heir !== asset || f.state !== "returned") throw refuse.unknown("no returned good waits for this character with that id");
    const fee = bank.estates.redeemFee(f.assay, f.sealed === 1);
    if (f.is_asset !== 1) {
      return city.ledger.atomic(() => {
        const row = city.store.get(asset)!;
        city.ledger.write({ asset, delta: -fee, name: "redeem_fee", key, ref: String(id) });
        try {
          stow(row, [{ ref: f.item }], "pack");
          city.registry.update(f.item, { state: "pack", character: asset, wallet }, "redeemed", key);
        } catch {
          stow(row, [{ ref: f.item }], "vault");
          city.registry.update(f.item, { state: "vault", character: asset, wallet }, "redeemed", key);
        }
        city.store.save(row);
        city.db.prepare("UPDATE guild_finds SET state = 'redeemed' WHERE id = ?").run(id);
        return { status: 200, body: { ...city.stateOf(asset), redeemed: { item: f.item, fee } } };
      });
    }
    const release = need("releaseItem");
    const debit = city.ledger.atomic(() => {
      const entry = city.ledger.write({ asset, delta: -fee, name: "redeem_fee", key, ref: String(id) });
      city.db.prepare("UPDATE guild_finds SET state = 'redeeming' WHERE id = ?").run(id);
      return entry;
    });
    try {
      const signature = await release(f.item, wallet);
      city.ledger.atomic(() => {
        city.db.prepare("UPDATE guild_finds SET state = 'redeemed' WHERE id = ?").run(id);
        city.registry.update(f.item, { state: "free", wallet, character: asset }, "redeemed by the heir", key, signature);
      });
      return { status: 200, body: { ...city.stateOf(asset), redeemed: { item: f.item, fee }, tx: signature } };
    } catch (err) {
      city.ledger.atomic(() => {
        city.ledger.reverse(debit.id);
        city.db.prepare("UPDATE guild_finds SET state = 'returned' WHERE id = ?").run(id);
      });
      throw refuse.chain(`release_item failed and the fee was reversed: ${(err as Error).message}`);
    }
  });
}
