// Dunmarrow III, the Guild (contract C15, T-091): the grade card and the Tether.
//
//   grade card  soul grade = (2 × sum + n) ÷ (2n) over the printed grades of the character's
//               essences, a floor-lord essence counting 1, and 9 with none (Guild and Delver
//               Grades). In M3 the Guild grade is the soul grade and no exam is passed (9).
//   the Tether  1,500 for a room's Bell, ÷ n from each of its n members, the leader paying any
//               remainder (sink `tether`; a good, so never marked up). Refused for a solo room, a
//               started room or one already Tethered, and when a member is short (`short` with
//               `slot`). The room's party then starts Tethered (C1 M3, C4 M3).

import type { IncomingMessage } from "node:http";
import { essenceInfo } from "./catalog.ts";
import type { City, Reply } from "./city.ts";
import { CityError, refuse } from "./errors.ts";
import { cityHooks } from "./hooks.ts";
import { remember, replayed, requestId, sessionWalletOf } from "./http.ts";
import { CANON } from "./prices.ts";
import { transaction } from "../db/db.ts";

/** The soul grade of a character's essences (Guild and Delver Grades). */
export function soulGrade(grades: number[]): number {
  if (!grades.length) return 9;
  const sum = grades.reduce((n, g) => n + g, 0);
  return Math.floor((2 * sum + grades.length) / (2 * grades.length));
}

/** The relay's rooms as the Guild sees them (index.ts sets it). */
export interface GuildRooms {
  get(code: string): {
    code: string;
    state: string;
    bell: number | null;
    floor?: number;
    solo: boolean;
    tether?: boolean;
    writs?: { lord: string; bell: number }[];
    host: { slot: number; wallet: string; character: string };
    players: { slot: number; wallet: string; character: string }[];
  } | undefined;
  /** Marks the room Tethered and tells its lobby. */
  tether(code: string): void;
  /** Files a writ for the room's Bell and tells its lobby (C15 M4). */
  writ?(code: string, lord: string): void;
}

export function installGuild(city: City, rooms: () => GuildRooms | undefined): void {
  city.route(async (req, _url, parts) => routes(city, rooms, req, parts));
}

async function routes(city: City, rooms: () => GuildRooms | undefined, req: IncomingMessage, parts: string[]): Promise<Reply | undefined> {
  const [, resource, id, action, sub] = parts;
  if (req.method === "GET" && resource === "characters" && action === "guild" && sub === "grade" && parts.length === 5) {
    const character = await cityHooks().character(id);
    if (!character) throw refuse.unknown("no such character");
    const essences = (character.essences ?? []).map((e) => {
      const info = essenceInfo(e.id);
      const lord = info && (info.kind === "lord" || info.kind === "floor_lord");
      return { id: e.id, grade: lord ? 1 : e.grade };
    });
    const soul = soulGrade(essences.map((e) => e.grade));
    return { status: 200, body: { soul, guild: soul, passed: 9, essences } };
  }
  if (req.method === "POST" && resource === "rooms" && action === "tether" && parts.length === 4) {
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
    if (room.bell === null) throw refuse.notSold("a rift run starts together at its entrance: it needs no Tether");
    if (room.solo || room.players.length === 1) throw refuse.notSold("a solo delver is always Tethered");
    if (room.state !== "lobby") throw refuse.notSold("the room has started");
    if (room.tether) throw refuse.notSold("the room is already Tethered");
    const n = room.players.length;
    const share = Math.floor(CANON.tether / n);
    const answer = transaction(city.db, () => {
      const paid: { slot: number; character: string; amount: number }[] = [];
      for (const p of room.players) {
        const amount = p.slot === room.host.slot ? CANON.tether - share * (n - 1) : share;
        const balance = city.ledger.balance(p.character).balance;
        if (balance < amount) throw new CityError(409, "short", `slot ${p.slot} has ${balance} of its ${amount} shards`, { need: amount, balance, slot: p.slot });
        city.ledger.write({ asset: p.character, delta: -amount, name: "tether", key: `req:${p.character}:${request}`, ref: `${room.code}:${room.bell}` });
        paid.push({ slot: p.slot, character: p.character, amount });
      }
      const reply = { status: 200, body: { code: room.code, bell: room.bell, tether: true, paid } };
      remember(city.db, key, 200, reply.body, city.wall());
      return reply;
    });
    list.tether(room.code);
    return answer;
  }
  return undefined;
}
