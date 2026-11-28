// Race halls and the Last Gift desk (C15 M4, C20). The halls check the character's
// view before debiting the ledger and writing the corresponding bloodline operation.

import type { IncomingMessage } from "node:http";
import { essenceInfo } from "./catalog.ts";
import type { City, Reply } from "./city.ts";
import { CityError, refuse } from "./errors.ts";
import { cityHooks, need, type Blood, type CityCharacter } from "./hooks.ts";
import { int } from "./http.ts";
import { debitThenChain } from "./temple.ts";

const WORDS = ["stay", "fall", "burn", "mend"];
const BRANCHES = ["ember", "iron", "feral"];
const WORD_LEVELS = [3, 5, 7, 9];
type HallSink = "marks" | "pact" | "feed" | "words";
interface Step { step: string; price: number; needs: { level: number; bells: number; raw: number } }
interface Purchase { op: number; arg: number; price: number; sink: HallSink }

function deny(code: string, extra: Record<string, unknown> = {}): never {
  throw new CityError(409, code, code, extra);
}

function hallOf(race: string | null): string | null {
  if (race === "barbarian") return "mark-house";
  if (race === "beastfolk") return "pact-ring";
  if (race === "dragonkin") return "brood-house";
  return null;
}

function nextStep(character: CityCharacter, city: City): Step | null {
  const blood: Blood = character.blood ?? {};
  if (character.race === "barbarian" && (blood.marks ?? 0) < 6) {
    return { step: "mark", price: city.price(`marks_${(blood.marks ?? 0) + 1}`), needs: { level: 0, bells: 0, raw: blood.rawTicks ?? blood.raw ?? 0 } };
  }
  if (character.race === "beastfolk" && !blood.pact) {
    return { step: "pact", price: city.price("pact"), needs: { level: 2, bells: 0, raw: 0 } };
  }
  if (character.race === "beastfolk" && blood.pact && (blood.beast ?? 1) < 5) {
    const bells = Math.max(0, (blood.beastBells ?? 0) + 3 - (character.bellsEntered ?? 0));
    return { step: "feed", price: city.price(`feed_${blood.beast ?? 1}`), needs: { level: 0, bells, raw: 0 } };
  }
  const learned = blood.words?.length ?? 0;
  if (character.race === "dragonkin" && learned < 4) {
    return { step: "word", price: city.price(`word_${learned + 1}`), needs: { level: WORD_LEVELS[learned], bells: 0, raw: 0 } };
  }
  return null;
}

function purchaseOf(sub: string, body: Record<string, unknown>, c: CityCharacter, blood: Blood, city: City): Purchase {
  if (sub === "mark") {
    const stage = blood.marks ?? 0;
    if (stage >= 6) deny("complete");
    const raw = blood.rawTicks ?? blood.raw ?? 0;
    if (raw) deny("raw", { left: raw });
    let arg = 0;
    if (stage === 2) {
      arg = BRANCHES.indexOf(String(body.branch)) + 1;
      if (!arg) throw refuse.bad("choose a branch");
    } else if (body.branch !== undefined) {
      throw refuse.bad("branch is chosen at stage 3");
    }
    return { op: 1, arg, sink: "marks", price: city.price(`marks_${stage + 1}`) };
  }
  if (sub === "pact") {
    if (!blood.called) deny("uncalled");
    if (blood.pact) deny("taken");
    if ((c.level ?? 0) < 2) deny("level", { need: 2 });
    return { op: 2, arg: 0, sink: "pact", price: city.price("pact") };
  }
  if (sub === "feed") {
    if (!blood.pact) deny("no_pact");
    const stage = blood.beast ?? 1;
    if (stage >= 5) deny("complete");
    const left = Math.max(0, (blood.beastBells ?? 0) + 3 - (c.bellsEntered ?? 0));
    if (left) deny("bells", { bellsLeft: left });
    return { op: 3, arg: 0, sink: "feed", price: city.price(`feed_${stage}`) };
  }
  const arg = WORDS.indexOf(String(body.word)) + 1;
  if (!arg) throw refuse.bad("choose a Word");
  const known = blood.words ?? [];
  if (known.includes(String(body.word))) deny("known");
  if (known.length >= 4) deny("complete");
  const level = WORD_LEVELS[known.length];
  if ((c.level ?? 0) < level) deny("level", { need: level });
  return { op: 4, arg, sink: "words", price: city.price(`word_${known.length + 1}`) };
}

async function gift(city: City, asset: string, wallet: string, key: string, c: CityCharacter, body: Record<string, unknown>): Promise<Reply> {
  if ((c.level ?? 0) < 4) deny("level", { need: 4 });
  if ((c.titheYear ?? 0) < 1 || c.titheDeferred) deny("tithe");
  const slot = int(body.slot, "slot", 0, 10);
  const essence = c.essences?.find((e) => e.slot === slot);
  if (!essence) throw refuse.unknown();
  if (["lord", "floor_lord"].includes(essenceInfo(essence.id)?.kind ?? "")) deny("lord");
  if (slot === 0 && c.gift) deny("gifted");
  if (body.name !== c.name || body.again !== true) throw refuse.confirm();
  const hook = need("lastGiftTx");
  return city.once(key, async () => ({ status: 200, body: { transaction: await hook(wallet, asset, slot) } }));
}

/** Installs the C15 M4 race halls and Last Gift routes. */
export function installRace(city: City): void {
  city.route(async (req, _url, parts) => routes(city, req, parts));
}

async function routes(city: City, req: IncomingMessage, parts: string[]): Promise<Reply | undefined> {
  const [, resource, asset, action, sub] = parts;
  if (resource !== "characters" || action !== "race") return undefined;
  if (req.method === "GET" && parts.length === 4) {
    const character = await cityHooks().character(asset);
    if (!character) throw refuse.unknown();
    return { status: 200, body: { hall: hallOf(character.race), blood: character.blood ?? {}, next: nextStep(character, city) } };
  }
  if (req.method !== "POST" || parts.length !== 5 || !["mark", "pact", "feed", "word", "gift"].includes(sub)) return undefined;
  const { a, body } = await city.actor(req, asset);
  const c = a.character;
  const race = sub === "mark" || sub === "gift" ? "barbarian" : sub === "word" ? "dragonkin" : "beastfolk";
  if (c.race !== race) deny("race");
  if (sub === "gift") return gift(city, asset, a.wallet, a.key, c, body);
  if (!c.blood || c.blood.account === false) deny("bloodline");
  const purchase = purchaseOf(sub, body, c, c.blood, city);
  const hook = need("writeBloodline");
  await city.row(asset);
  return debitThenChain(city, a.key, asset, purchase.sink, purchase.price, sub, () => hook(asset, purchase.op, purchase.arg, a.key), {});
}
