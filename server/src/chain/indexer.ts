// The program's events into the database (C5, T-175): the archive public verifiability needs.
//
// sync() lists the program's transactions newer than its cursor (getSignaturesForAddress on the
// program, paged back to the cursor, so a restart or an outage backfills the whole gap), reads
// each one's events oldest first, and writes one chain_events row per event, keyed by
// (signature, index), so a transaction is never written twice. The cursor moves only past a
// transaction that was written, so nothing is skipped. A CharacterDied writes the character's
// epitaph from its account (name, race, class, the death's cause and input hash), which never
// changes again: a dead account is its epitaph.
//
// Events are told apart by their eight-byte discriminator, SHA-256("event:<Name>"). Those whose
// payload the server declares (instructions.ts) are decoded; any other keeps its bytes as hex,
// so a program event the server does not know yet is still archived.

import { createHash } from "node:crypto";
import { PublicKey } from "@solana/web3.js";
import { transaction, type Database } from "../db/db.ts";
import { onCharacterDied } from "../city/city.ts";
import type { ChainAdapter } from "./adapter.ts";
import type { CharacterService } from "./characters.ts";
import { HEIR_EVENTS } from "./instructions.ts";
import { decodeFields, type Field } from "./layout.ts";

/** Every program event of C6, by name (decoded when its payload is declared). */
const EVENT_NAMES = [
  "CharacterRolled", "CharacterDealt", "CharacterRecommitted", "ClassChosen", "Trained", "DescentBegun", "DescentRecorded",
  "DescentAbandoned", "CharacterDied", "HeirNamed", "EssenceDeleted", "CursesCured", "TitheRecorded", "ItemMinted", "ItemOwed",
  "ItemListed", "ItemSold", "ItemBought", "ItemDelisted", "ItemReleased", "ItemBurnt", "BellCommitted", "BellRevealed", "BellClosed",
  "PoolCreated", "PartyEntered", "PartyJoined", "ClearPosted", "PayoutSent", "PoolClosed", "BloodlineOpened", "BloodlineWritten",
  "HeartSet", "LastGiftMade", "MarkLifted", "LordFirstKill",
];
const BY_DISCRIMINATOR = new Map(EVENT_NAMES.map((name) => [createHash("sha256").update(`event:${name}`).digest().subarray(0, 8).toString("hex"), name]));

/** A decoded value as JSON: keys in base58, u64s as strings, bytes in hex. */
function plain(v: unknown): unknown {
  if (v instanceof PublicKey) return v.toBase58();
  if (typeof v === "bigint") return v.toString();
  if (Buffer.isBuffer(v)) return v.toString("hex");
  if (Array.isArray(v)) return v.map(plain);
  if (v && typeof v === "object") return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, plain(x)]));
  return v;
}

/** One event: its name and its fields (or its raw payload when the server declares none). */
export function decodeEvent(base64: string): { name: string; data: Record<string, unknown> } {
  const bytes = Buffer.from(base64, "base64");
  const name = BY_DISCRIMINATOR.get(bytes.subarray(0, 8).toString("hex")) ?? "Unknown";
  const fields: Field[] | undefined = (HEIR_EVENTS as Record<string, Field[]>)[name];
  if (fields) {
    try {
      return { name, data: plain(decodeFields(fields, bytes, 8).value) as Record<string, unknown> };
    } catch {
      // A payload longer or shorter than declared (a later build): kept raw below.
    }
  }
  return { name, data: { raw: bytes.subarray(8).toString("hex") } };
}

export class ChainIndexer {
  #db: Database;
  #chain: () => CharacterService;
  #running?: Promise<number>;

  constructor(db: Database, chain: () => CharacterService) {
    this.#db = db;
    this.#chain = chain;
  }

  get #adapter(): ChainAdapter {
    return this.#chain().adapter;
  }

  cursor(): string | null {
    return (this.#db.prepare("SELECT signature FROM chain_index_cursor WHERE id = 1").get() as { signature: string } | undefined)?.signature ?? null;
  }

  /** Indexes every program transaction since the cursor; resolves with how many it wrote. One round at a time. */
  sync(): Promise<number> {
    this.#running ??= this.#sync().finally(() => (this.#running = undefined));
    return this.#running;
  }

  async #sync(): Promise<number> {
    const adapter = this.#adapter;
    const until = this.cursor() ?? undefined;
    const found: string[] = [];
    let before: string | undefined;
    for (;;) {
      const page = await adapter.signatures(adapter.programId, { until, before, limit: 1_000 });
      for (const s of page) if (!s.failed) found.push(s.signature);
      if (page.length < 1_000) break;
      before = page[page.length - 1].signature;
    }
    let written = 0;
    for (const signature of found.reverse()) {
      const tx = await adapter.transactionEvents(signature);
      if (!tx) break;                                 // not confirmed yet: the next round resumes here
      const deaths: Record<string, unknown>[] = [];
      transaction(this.#db, () => {
        tx.events.forEach((b64, idx) => {
          const { name, data } = decodeEvent(b64);
          const asset = typeof data.asset === "string" ? data.asset : null;
          const info = this.#db.prepare("INSERT OR IGNORE INTO chain_events (signature, idx, slot, ts, name, asset, data) VALUES (?, ?, ?, ?, ?, ?, ?)")
            .run(signature, idx, tx.slot, tx.blockTime, name, asset, JSON.stringify(data));
          if (Number(info.changes) > 0) written += 1;
          if (name === "CharacterDied") deaths.push({ ...data, diedTs: tx.blockTime });
        });
        this.#db.prepare("INSERT INTO chain_index_cursor (id, signature) VALUES (1, ?) ON CONFLICT(id) DO UPDATE SET signature = excluded.signature").run(signature);
      });
      for (const d of deaths) {
        await this.#epitaph(d);
        // A death written without a run (C5 M3 seam): a condemnation, a surrender or a Last Gift starts the estate.
        if ([65_281, 65_282, 65_283].includes(Number(d.cause))) {
          const cause = (this.#db.prepare("SELECT cause FROM epitaphs WHERE asset = ?").get(String(d.asset)) as { cause: string } | undefined)?.cause ?? String(d.cause);
          await onCharacterDied(String(d.asset), cause, signature).catch(() => undefined);
        }
      }
    }
    return written;
  }

  /** The epitaph of a death: the account's name, race and class, the event's level, the death's cause. */
  async #epitaph(d: Record<string, unknown>): Promise<void> {
    const asset = String(d.asset);
    const view = await this.#chain().view(asset).catch(() => null);
    const death = (view?.death ?? null) as { cause?: string; tick?: number; inputHash?: string } | null;
    this.#db.prepare(
      `INSERT INTO epitaphs (asset, name, race, class, level, cause, tick, input_hash, died_ts) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
       ON CONFLICT(asset) DO UPDATE SET name = excluded.name, race = excluded.race, class = excluded.class, cause = excluded.cause`,
    ).run(asset, (view?.name as string) ?? null, (view?.race as string) ?? null, (view?.class as string) ?? null, Number(d.level ?? view?.level ?? 0),
      death?.cause ?? String(d.cause ?? ""), Number(d.tick ?? death?.tick ?? 0), String(d.input_hash ?? death?.inputHash ?? ""), (d.diedTs as number | null) ?? null);
  }

  /** `GET /api/characters/:asset/history` (C5): the asset's events, oldest first. */
  history(asset: string): { asset: string; events: { event: string; signature: string; slot: number; ts: number | null; data: unknown }[] } {
    const rows = this.#db.prepare("SELECT signature, slot, ts, name, data FROM chain_events WHERE asset = ? ORDER BY seq").all(asset) as { signature: string; slot: number; ts: number | null; name: string; data: string }[];
    return { asset, events: rows.map((r) => ({ event: r.name, signature: r.signature, slot: r.slot, ts: r.ts, data: JSON.parse(r.data) })) };
  }

  /** `GET /api/epitaphs` (C5): highest level first, then the most recent death, `limit` a page after `before`. */
  epitaphs(limit = 50, before?: string): { epitaphs: Record<string, unknown>[]; next: string | null } {
    const n = Math.max(1, Math.min(200, Math.floor(limit)));
    let where = "";
    const params: (string | number)[] = [];
    if (before) {
      const [level, died, asset] = Buffer.from(before, "base64url").toString("utf8").split("|");
      where = "WHERE (level < ?) OR (level = ? AND IFNULL(died_ts, 0) < ?) OR (level = ? AND IFNULL(died_ts, 0) = ? AND asset > ?)";
      params.push(Number(level), Number(level), Number(died), Number(level), Number(died), asset);
    }
    const rows = this.#db.prepare(`SELECT * FROM epitaphs ${where} ORDER BY level DESC, IFNULL(died_ts, 0) DESC, asset LIMIT ?`).all(...params, n + 1) as Record<string, unknown>[];
    const page = rows.slice(0, n);
    const last = page[page.length - 1];
    return {
      epitaphs: page.map((r) => ({ asset: r.asset, name: r.name, race: r.race, class: r.class, level: r.level, cause: r.cause, tick: r.tick, inputHash: r.input_hash, diedTs: r.died_ts })),
      next: rows.length > n && last ? Buffer.from(`${last.level}|${last.died_ts ?? 0}|${last.asset}`).toString("base64url") : null,
    };
  }
}
