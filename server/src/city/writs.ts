// The Guild's floor lords (contracts C14, C15 and C16 as amended for M4, T-127): the posted
// schedule, the writ a party files for its Bell, and the world's first writ kill of each lord.
//
//   GET /api/lords          the schedule from lords.json: awake in Bell b when b mod interval =
//                           phase; `asleep` when the server holds it asleep this Bell; the next
//                           three wakings and the writ's price
//   POST rooms/:code/writ   a writ for the room's Bell, filed by its leader: the lord's writ
//                           price ÷ n from each of the n members, the leader paying any remainder
//                           (sink `writ`, keyed writ:<bell>:<lord>:<room>:<asset>), no refund.
//                           Refused `not_awake` (not on that Bell, held asleep, or on a floor the
//                           party cannot reach), `tether` (an untethered party of two or more),
//                           `started`, `filed` and `short` (with `slot`). The lobby's `writs`
//                           gains it, and the lord's waking stamp carries writ 1 (C13 M4).
//   at the verdict          the first verified writ kill of each lord (the result's `lords`,
//                           C1 M4) is kept and sent as recordLordFirst, retried on the sweep
//                           until the chain has it. A writless kill's trophies are `seized`
//                           (items.ts); they never reach the ledger.
//
// Until lords.json exists (sim T-121, T-122) the schedule is empty and a writ is refused
// `unknown`: no lord wakes, so the relay stamps nothing.

import type { IncomingMessage } from "node:http";
import { transaction } from "../db/db.ts";
import { bellAt } from "../net/bell.ts";
import { floorsBelow, lordById, lords, type LordInfo } from "../net/content.ts";
import { LordBook, nextWakings, scheduled } from "../net/lords.ts";
import type { City, DelverOut, Reply, SettleRun } from "./city.ts";
import { CityError, refuse } from "./errors.ts";
import type { GuildRooms } from "./guild.ts";
import { cityHooks } from "./hooks.ts";
import { remember, replayed, requestId, sessionWalletOf, str } from "./http.ts";
import { hasPrice, priceAt } from "./prices.ts";

/** A lord's writ price at Bell `bell`: prices.ts's step, else lords.json's `writ` (C15 M4). */
export function writPrice(lord: LordInfo, bell: number): number {
  return hasPrice(`writ:${lord.id}`) ? priceAt(`writ:${lord.id}`, bell) : lord.writ;
}

/** The Guild's posted schedule at Bell `bell` (C15 M4 `GET /api/lords`). */
export function lordSchedule(book: LordBook, bell: number) {
  return lords().map((l) => ({
    lord: l.id,
    name: l.name,
    floor: l.floor,
    grade: l.grade,
    interval: l.interval,
    phase: l.phase,
    awake: scheduled(l, bell),
    asleep: book.heldAsleep(l, bell),
    next: nextWakings(l, bell, 3),
    writ: writPrice(l, bell),
  }));
}

export function installWrits(city: City, book: LordBook, rooms: () => GuildRooms | undefined): void {
  city.route(async (req, _url, parts) => routes(city, book, rooms, req, parts));
  city.settler((run, delvers) => settleFirsts(city, run, delvers));
  city.lordFirsts = () => flushFirsts(city);
}

async function routes(city: City, book: LordBook, rooms: () => GuildRooms | undefined, req: IncomingMessage, parts: string[]): Promise<Reply | undefined> {
  const [, resource, id, action] = parts;
  if (req.method === "GET" && resource === "lords" && parts.length === 2) {
    return { status: 200, body: lordSchedule(book, bellAt(city.wall())) };
  }
  if (req.method !== "POST" || resource !== "rooms" || action !== "writ" || parts.length !== 4) return undefined;
  const wallet = sessionWalletOf(req);
  const body = await city.readBody(req);
  const request = requestId(body);
  const list = rooms();
  const room = list?.get(id);
  if (!list || !room) throw refuse.unknown("no such room");
  if (room.host.wallet !== wallet) throw refuse.notOwner();
  const key = `req:${room.host.character}:${request}`;
  const done = replayed(city.db, key);
  if (done) return done;
  const lord = lordById(str(body.lord, "lord"));
  if (!lord) throw refuse.unknown(`no floor lord ${String(body.lord)}`);
  if (room.state !== "lobby") throw new CityError(409, "started", "the room has started");
  const bell = room.bell;
  if (bell === null) throw new CityError(409, "not_awake", "a rift run meets no floor lord");
  const reach = [room.floor ?? 1, ...floorsBelow(room.floor ?? 1)];
  if (!scheduled(lord, bell) || !reach.includes(lord.floor) || book.heldAsleep(lord, bell)) {
    throw new CityError(409, "not_awake", `${lord.name} does not wake in Bell ${bell}`, { next: nextWakings(lord, bell + 1, 3) });
  }
  const tethered = room.solo || room.players.length === 1 || room.tether === true;
  if (!tethered) throw new CityError(409, "tether", "a hunt is one Tethered party: buy the Tether first");
  const filed = (room.writs ?? []).some((w) => w.bell === bell && w.lord === lord.id) || city.db.prepare("SELECT 1 FROM lord_writs WHERE bell = ? AND lord = ? AND room = ?").get(bell, lord.id, room.code);
  if (filed) throw new CityError(409, "filed", `the party already holds a writ for ${lord.name}`);
  const price = writPrice(lord, bell);
  const n = room.players.length;
  const share = Math.floor(price / n);
  const answer = transaction(city.db, () => {
    const paid: { slot: number; character: string; amount: number }[] = [];
    for (const p of room.players) {
      const amount = p.slot === room.host.slot ? price - share * (n - 1) : share;
      if (amount <= 0) continue;
      const balance = city.ledger.balance(p.character).balance;
      if (balance < amount) throw new CityError(409, "short", `slot ${p.slot} has ${balance} of its ${amount} shards`, { need: amount, balance, slot: p.slot });
      city.ledger.write({ asset: p.character, delta: -amount, name: "writ", key: `writ:${bell}:${lord.id}:${room.code}:${p.character}`, ref: `${room.code}:${bell}:${lord.id}` });
      paid.push({ slot: p.slot, character: p.character, amount });
    }
    city.db.prepare("INSERT INTO lord_writs (bell, lord, room, price, members, ts) VALUES (?, ?, ?, ?, ?, ?)").run(bell, lord.id, room.code, price, JSON.stringify(paid), Math.floor(city.wall() / 1000));
    const reply = { status: 200, body: { code: room.code, bell, lord: lord.id, price, writs: [...new Set([...(room.writs ?? []).filter((w) => w.bell === bell).map((w) => w.lord), lord.id])], paid } };
    remember(city.db, key, 200, reply.body, city.wall());
    return reply;
  });
  list.writ?.(room.code, lord.id);
  return answer;
}

/** One `lords` entry of a result (C1 M4). */
interface LordOut {
  lord: string;
  killTick?: number;
  writ?: boolean;
}

/**
 * At the verdict: the world's first writ kill of each lord (C15 M4). Only a verified Bell
 * descent counts; the first one settled is kept, and its recordLordFirst is sent after the
 * settlement commits (and on every sweep until the chain has it).
 */
function settleFirsts(city: City, run: SettleRun, _delvers: DelverOut[]): void {
  if (run.status !== "verified" || !run.bell || !Array.isArray(run.lords)) return;
  const characters = [...run.players].sort((a, b) => a.slot - b.slot).map((p) => p.character).filter(Boolean).slice(0, 5);
  let added = false;
  for (const raw of run.lords as LordOut[]) {
    if (!raw || typeof raw.lord !== "string" || raw.writ !== true || !(Number(raw.killTick) > 0)) continue;
    const lord = lordById(raw.lord);
    if (!lord) continue;
    const info = city.db
      .prepare("INSERT OR IGNORE INTO lord_firsts (lord, number, run_id, bell, input_hash, characters, ts) VALUES (?, ?, ?, ?, ?, ?, ?)")
      .run(lord.id, lord.number, run.runId, run.bell, run.inputHash ?? "", JSON.stringify(characters), Math.floor(city.wall() / 1000));
    if (Number(info.changes) > 0) added = true;
  }
  if (added) city.after(() => flushFirsts(city));
}

let flushing: Promise<void> | undefined;

/** Sends every kept first kill the chain has not confirmed; a missing hook leaves them waiting. */
export function flushFirsts(city: City): Promise<void> {
  if (flushing) return flushing;
  const job = (async () => {
    // Yield first, so `flushing` is set before the body can finish.
    await Promise.resolve();
    {
      const hook = cityHooks().recordLordFirst;
      if (!hook) return;
      const rows = city.db.prepare("SELECT lord, number, bell, input_hash, characters FROM lord_firsts WHERE tx IS NULL ORDER BY ts, lord").all() as { lord: string; number: number; bell: number; input_hash: string; characters: string }[];
      for (const r of rows) {
        try {
          const tx = await hook(r.number, r.bell, r.input_hash, JSON.parse(r.characters) as string[]);
          city.db.prepare("UPDATE lord_firsts SET tx = ?, last_error = NULL, attempts = attempts + 1 WHERE lord = ?").run(tx, r.lord);
        } catch (err) {
          city.db.prepare("UPDATE lord_firsts SET last_error = ?, attempts = attempts + 1 WHERE lord = ?").run((err as Error).message, r.lord);
        }
      }
    }
  })();
  flushing = job.finally(() => {
    flushing = undefined;
  });
  return flushing;
}
