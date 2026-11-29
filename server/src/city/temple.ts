// Dunmarrow III, the temple (contract C15, T-091): essence deletion and curse cures. Each debits
// first and then writes the chain through its hook (C14 rule 5); a definitive failure reverses
// the debit and answers 502 `chain`.
//
//   deletion  50,000 × 2^deletions × the modifier. `name` is the essence's name as typed
//             (`confirm`); a warden essence of printed grade 5 or better also needs "again": true;
//             a floor-lord essence is refused (`not_sold`). Then deleteEssence (C5 M3).
//   cure      300 × stacks × the modifier, then cureCurses. The screen offers stacks − 14.

import type { IncomingMessage } from "node:http";
import { data, essenceInfo } from "./catalog.ts";
import type { City, Reply } from "./city.ts";
import { CityError, refuse } from "./errors.ts";
import { need, type CityCharacter } from "./hooks.ts";
import { int } from "./http.ts";
import { CANON, modified } from "./prices.ts";

/** A floor lord's essences: never deleted, and counted 1 by the soul grade. */
const LORD_KINDS = new Set(["lord", "floor_lord"]);

/** True when `typed` names the essence: its name, or its name without " Essence", in any case. */
export function namesEssence(typed: unknown, name: string): boolean {
  if (typeof typed !== "string") return false;
  const t = typed.trim().toLowerCase();
  const full = name.toLowerCase();
  return t === full || t === full.replace(/ essence$/, "");
}

/** Deletions so far: the chain's count, or the city's own when a deletion has not reached the view yet. */
function deletionsOf(city: City, character: CityCharacter): number {
  const row = city.db
    .prepare("SELECT COUNT(*) AS n FROM ledger_entries d WHERE d.asset = ? AND d.name = 'deletion' AND NOT EXISTS (SELECT 1 FROM ledger_entries r WHERE r.key = 'reversal:' || d.id)")
    .get(character.asset) as { n: number };
  return Math.max(character.deletions ?? 0, Number(row.n));
}

/** The price of a character's next deletion (C15). */
export function deletionPrice(city: City, character: CityCharacter): number {
  return modified(CANON.deletion * 2 ** deletionsOf(city, character), character.race, "deletion");
}

export function installTemple(city: City): void {
  city.route(async (req, _url, parts) => routes(city, req, parts));
}

/** Debits, calls the chain, and reverses the debit when the chain refuses. */
export async function debitThenChain(city: City, key: string, asset: string, name: "deletion" | "cure" | "marks" | "pact" | "feed" | "words" | "mark_lift", price: number, ref: string, call: () => Promise<string>, extra: Record<string, unknown>): Promise<Reply> {
  return city.once(key, async () => {
    const debit = city.ledger.atomic(() => city.ledger.write({ asset, delta: -price, name, key, ref }));
    try {
      const tx = await call();
      return { status: 200, body: { ...city.stateOf(asset), ...extra, paid: price, tx } };
    } catch (err) {
      city.ledger.reverse(debit.id);
      if ((err as { status?: unknown }).status === 503) {
        // The deployed build lacks the instruction: "not yet available", with the shards returned.
        throw new CityError(503, "unavailable", `not built yet on this build of the program; the ${price} shards were returned`);
      }
      throw refuse.chain(`the chain refused it and the ${price} shards were returned: ${(err as Error).message}`);
    }
  });
}

async function routes(city: City, req: IncomingMessage, parts: string[]): Promise<Reply | undefined> {
  const [, resource, asset, action, sub] = parts;
  if (resource !== "characters" || action !== "temple" || req.method !== "POST" || parts.length !== 5) return undefined;
  const { a, body } = await city.actor(req, asset);
  const row = await city.row(asset);
  if (!row) throw refuse.unknown("no such character");
  if (sub === "lift") {
    const id = typeof body.mark === "string" ? body.mark : "";
    const marks = data("marks");
    const mark = Object.hasOwn(marks, id) ? marks[id] : undefined;
    if (!mark || !(a.character.marks ?? []).includes(id)) throw refuse.unknown("the mark is not held");
    if (typeof mark.number !== "number" || typeof mark.lift !== "number") throw refuse.unknown("the mark has no lift price");
    const hook = need("liftMark");
    const price = modified(mark.lift, a.character.race, "mark_lift");
    const number = mark.number;
    return debitThenChain(city, a.key, asset, "mark_lift", price, id, () => hook(asset, number, a.key), { lifted: id });
  }
  if (sub === "delete") {
    const slot = int(body.slot, "slot", 0, 10);
    const essence = (a.character.essences ?? []).find((e) => e.slot === slot);
    if (!essence) throw refuse.unknown(`essence slot ${slot} is empty`);
    const info = essenceInfo(essence.id);
    if (!info) throw refuse.unknown(`no essence ${essence.id}`);
    if (LORD_KINDS.has(info.kind)) throw refuse.notSold("a floor lord's essence is never deleted");
    if (!namesEssence(body.name, info.name)) throw refuse.confirm(`type the essence's name, ${info.name}`);
    if (info.kind === "warden" && essence.grade <= 5 && body.again !== true) throw refuse.confirm(`${info.name} is a warden's essence of grade ${essence.grade}: confirm it again`);
    const hook = need("deleteEssence");
    const price = deletionPrice(city, a.character);
    return debitThenChain(city, a.key, asset, "deletion", price, `${slot}:${essence.id}`, () => hook(asset, slot, a.key), { deleted: { slot, id: essence.id } });
  }
  if (sub === "cure") {
    const curses = a.character.curses ?? 0;
    if (curses < 1) throw refuse.notSold("the character carries no curse");
    const stacks = int(body.stacks, "stacks", 1, curses);
    const price = modified(city.price("cure") * stacks, row.race, "cure");
    return debitThenChain(city, a.key, asset, "cure", price, String(stacks), () => need("cureCurses")(asset, stacks, a.key), { cured: { stacks, left: curses - stacks < 15 ? 0 : curses - stacks } });
  }
  return undefined;
}
