// From a delver's descent result (C11, what the re-run reports) to the `DescentRecord` that
// `record_descent` takes (C6). The chain hook adds what the simulation does not know: monster and
// essence numbers, the rated grades, and from the rift its floor and whether a Bell was entered.
//
// A record the program refuses is refused for ever, and the character would stay locked until
// anyone may abandon it (7,200 s), so the builder never sends what the program is known to
// refuse: a first kill already on the account, an essence for a taken or closed slot, an id the
// content data does not know. Each one it drops is reported in `dropped` and logged by the caller.

import { isAssetKind, itemName, itemRef } from "../city/items.ts";
import { parseKey } from "./layout.ts";
import { catalogue, ratedGrade, type Catalogue } from "./catalogue.ts";
import { COLOURS, ESSENCE_SLOTS, HAZARD_BASE, descentIdOf, levelForXp, type Decoded } from "./layout.ts";
import type { CharacterAccount } from "./sheet.ts";

/** One delver of C11 `delvers`. */
export interface DelverResult {
  slot: number;
  asset?: string;
  xpGained: number;
  xp?: number;
  level: number;
  firstKills: string[];
  essences: { slot: number; id: string; colour: string; grade: number }[];
  alive: boolean;
  death: { tick: number; cause: string } | null;
}

export interface BuiltRecord {
  record: Decoded;
  /** Why parts of the result were left out, for the log. Empty when the record is the result. */
  dropped: string[];
}

/** A death cause's number (C10): a monster `number`, 32,768 + n for hazard n, 0 when unknown. */
export function causeNumber(cause: string, cat: Catalogue = catalogue()): number {
  const monster = cat.monsterById.get(cause);
  if (monster) return monster.number;
  const hazard = /^hazard_(\d+)$/.exec(cause);
  if (hazard) return HAZARD_BASE + Number(hazard[1]);
  return 0;
}

export function buildDescentRecord(
  runId: string,
  inputHash: string,
  riftNumber: number,
  delver: DelverResult,
  account: CharacterAccount,
  cat: Catalogue = catalogue(),
): BuiltRecord {
  const dropped: string[] = [];
  const rift = cat.rifts.get(riftNumber);
  if (!rift) dropped.push(`rift ${riftNumber} is not in rifts.json: no floor, no Bell`);
  const xpGained = Math.max(0, Math.trunc(Number(delver.xpGained) || 0));
  const xp = account.xp + xpGained;
  // The program checks the level against its own table; the table is the rule.
  const level = levelForXp(xp);
  if (level !== delver.level) dropped.push(`the re-run reports level ${delver.level}, the XP table gives ${level} for ${xp} XP`);
  if (delver.xp !== undefined && delver.xp !== xp) dropped.push(`the re-run reports ${delver.xp} XP, the account has ${account.xp} + ${xpGained}`);

  const firstKills: number[] = [];
  for (const id of delver.firstKills ?? []) {
    const monster = cat.monsterById.get(id);
    if (!monster) {
      dropped.push(`first kill ${id} is not in monsters.json`);
      continue;
    }
    const n = monster.number;
    if (account.first_kills[n >> 3] & (1 << (n & 7))) {
      dropped.push(`first kill ${id} is already on the account`);
      continue;
    }
    if (!firstKills.includes(n)) firstKills.push(n);
  }
  firstKills.sort((a, b) => a - b);

  const essences: Decoded[] = [];
  for (const e of delver.essences ?? []) {
    const essence = cat.essenceById.get(e.id);
    const colour = COLOURS.indexOf(e.colour as (typeof COLOURS)[number]);
    if (!essence || colour < 1) {
      dropped.push(`essence ${e.id} (${e.colour}) is not in essences.json`);
      continue;
    }
    if (!(e.slot >= 0 && e.slot < ESSENCE_SLOTS && e.slot < level) || account.essences[e.slot]?.id !== 0 || essences.some((x) => x.slot === e.slot)) {
      dropped.push(`essence ${e.id} cannot go to slot ${e.slot}`);
      continue;
    }
    const grade = Math.trunc(e.grade);
    if (!(grade >= 1 && grade <= 9)) {
      dropped.push(`essence ${e.id} has grade ${e.grade}`);
      continue;
    }
    essences.push({ slot: e.slot, id: essence.number, grade, rated: ratedGrade(essence.kind, grade), colour });
  }
  essences.sort((a, b) => a.slot - b.slot);

  let death: Decoded | null = null;
  if (!delver.alive) {
    const cause = delver.death ? causeNumber(delver.death.cause, cat) : 0;
    if (delver.death && cause === 0) dropped.push(`death cause ${delver.death.cause} has no number: written as 0 (unknown)`);
    death = { tick: Math.max(0, Math.trunc(Number(delver.death?.tick ?? 0))), cause };
  }

  return {
    record: {
      descent_id: descentIdOf(runId),
      input_hash: Buffer.from(inputHash, "hex"),
      xp_gained: xpGained,
      level,
      first_kills: firstKills,
      essences,
      bells: rift?.kind === "floor" ? 1 : 0,
      floor: rift?.floor ?? 0,
      death,
      // The chain hook adds the Core build's supported finds from the run's C11 items.
      items: [],
    },
    dropped,
  };
}

/** C16 item actions prepared for one M3 record. */
export interface M3ItemPlan {
  items: Decoded[];
  finders: (import("@solana/web3.js").PublicKey | undefined)[];
  finds: { source: import("../city/items.ts").ItemEntry; place: number; index: number; action: number }[];
}

/** Build finds and affordable earlier owed mints, keeping their account order. */
export function buildM3Items(
  finds: import("../city/items.ts").ItemEntry[],
  slot: number,
  alive: boolean,
  owner: string,
  purse: bigint,
  registry: import("../city/registry.ts").Registry | undefined,
  settlement: Decoded[] = [],
  origin?: { runId: string; character: string },
  carried: Decoded[] = [],
): M3ItemPlan {
  const plan: M3ItemPlan = { items: [...carried], finders: carried.map(() => undefined), finds: [] };
  if (!alive) return plan;
  const eligible = finds.filter((find) => find && find.holder === slot && !find.seized && !find.asset && (find.from === undefined || find.from < 0) && isAssetKind(find));
  let settlementIndex = 0;
  for (const find of eligible) {
    const ref = itemRef(find);
    if (!ref) throw new Error(`cannot build item reference for ${find.id}`);
    if (ref.kind === 1 && (ref.tier < 2 || ref.tier > 5)) throw new Error(`invalid equipment tier for ${find.id}`);
    const decision = settlement.filter((item) => item.action === 1 || item.action === 2)[settlementIndex++];
    const findIndex = plan.finds.length;
    const place = carried.length + findIndex;
    const row = origin && registry?.get(`find:${origin.runId}:${origin.character}:${findIndex}`);
    const action = decision?.action === 2 || row?.state === "owed" ? 2 : 1;
    plan.finds.push({ source: find, place, index: findIndex, action });
    if (findIndex < 8) {
      plan.items.push({ action, item: ref, descents: 0, place: 0, name: action === 2 ? "" : itemName(find) });
      plan.finders.push(undefined);
      if (action === 1 && purse >= MINT_BUDGET) purse -= MINT_BUDGET;
    }
  }
  if (registry) {
    for (const row of registry.where("wallet", owner, ["owed"])) {
      if (plan.items.length - carried.length >= 8 || purse < MINT_BUDGET) break;
      const finder = parseKey(row.origin.character ?? row.character);
      const descent = Number(row.origin.descent);
      const place = Number(row.origin.place);
      const ref = itemRef({ id: row.id, pattern: row.pattern, tier: row.tier, ...row.extra });
      if (!finder || !ref || !Number.isInteger(descent) || descent < 1 || descent > 65535 || !Number.isInteger(place) || place < 0 || place > 255) continue;
      const name = itemName({ id: row.id, pattern: row.pattern, tier: row.tier, ...row.extra });
      plan.items.push({ action: 6, item: ref, descents: descent, place, name });
      plan.finders.push(finder);
      purse -= MINT_BUDGET;
    }
  }
  return plan;
}

const MINT_BUDGET = 7_736_160n;
