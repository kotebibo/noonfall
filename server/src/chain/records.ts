// From a delver's descent result (C11, what the re-run reports) to the `DescentRecord` that
// `record_descent` takes (C6): DescentRecord v2 in the milestone 2 build (C11 M2), with v1's
// `bells` kept for PR #26's build. The chain hook adds what the simulation does not know:
// monster, essence, trap, field and rift numbers, the rated grades, and the Bell and floor.
//
// A record the program refuses is refused for ever, and the character would stay locked until
// anyone may abandon it (7,200 s), so the builder never sends what the program is known to
// refuse: a first kill already on the account, an essence for a taken or closed slot, an id the
// content data does not know, a Bell not after the account's last one, a portal already opened,
// curses outside 0 or 15 to 30, a rift entered fewer than 4 Bells ago. Each one it drops is
// reported in `dropped` and logged by the caller.

import { isAssetKind, itemName, itemRef } from "../city/items.ts";
import { parseKey } from "./layout.ts";
import { catalogue, ratedGrade, type Catalogue } from "./catalogue.ts";
import {
  COLOURS,
  CURSE_LIMIT,
  CURSE_PERSIST,
  ESSENCE_SLOTS,
  FIELD_BASE,
  HAZARD_BASE,
  MAX_OPEN_RIFT,
  MAX_RIFTS_OUT,
  PORTAL_FLOORS,
  RIFT_REOPEN_BELLS,
  TRAP_BASE,
  descentIdOf,
  levelForXp,
  type Decoded,
} from "./layout.ts";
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
  // C11 M2
  /** Floors whose portal it first opened in this run, ascending. */
  portals?: number[];
  /** Persistent stacks after the run: 0, or 15 to 30; for the dead, the stacks at death. */
  curses?: number;
  /** Open rifts entered, by rift id, in order of entry. */
  rifts?: string[];
}

/** Where the run was: the Bell and the deepest floor for a Bell descent, else the rift (C11 M2). */
export interface RunPlace {
  /** `rifts.json` number of a rift run; 0 for a Bell descent. */
  rift: number;
  /** The Bell entered, 0 for a rift run. */
  bell?: number;
  /** The deepest floor reached (the result's `floor`); a rift run's comes from rifts.json. */
  floor?: number;
}

export interface BuiltRecord {
  record: Decoded;
  /** Why parts of the result were left out, for the log. Empty when the record is the result. */
  dropped: string[];
}

/**
 * A death cause's number (C10 M2): a monster `number`; 32,768 + n for trap n (`traps.json`, the
 * cause is its id); 49,152 + n for field effect n (`fields.json`); 0 when unknown.
 */
export function causeNumber(cause: string, cat: Catalogue = catalogue()): number {
  const monster = cat.monsterById.get(cause);
  if (monster) return monster.number;
  const trap = cat.trapById.get(cause);
  if (trap) return TRAP_BASE + trap.number;
  const field = cat.fieldById.get(cause);
  if (field) return FIELD_BASE + field.number;
  const hazard = /^hazard_(\d+)$/.exec(cause);
  if (hazard) return HAZARD_BASE + Number(hazard[1]);
  return 0;
}

export function buildDescentRecord(
  runId: string,
  inputHash: string,
  place: number | RunPlace,
  delver: DelverResult,
  account: CharacterAccount,
  cat: Catalogue = catalogue(),
): BuiltRecord {
  const dropped: string[] = [];
  const where: RunPlace = typeof place === "number" ? { rift: place } : place;
  const bellRun = (where.bell ?? 0) > 0;
  const rift = bellRun ? undefined : cat.rifts.get(where.rift);
  if (!bellRun && !rift) dropped.push(`rift ${where.rift} is not in rifts.json: no floor, no Bell`);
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
    essences.push({ slot: e.slot, id: essence.number, grade, rated: ratedGrade(essence.kind, grade, essence.rated), colour });
  }
  essences.sort((a, b) => a.slot - b.slot);

  let death: Decoded | null = null;
  if (!delver.alive) {
    const cause = delver.death ? causeNumber(delver.death.cause, cat) : 0;
    if (delver.death && cause === 0) dropped.push(`death cause ${delver.death.cause} has no number: written as 0 (unknown)`);
    death = { tick: Math.max(0, Math.trunc(Number(delver.death?.tick ?? 0))), cause };
  }

  // C11 M2: the Bell (each once, never an older one), first portals, curses and open rifts.
  let bellId = bellRun ? Math.trunc(where.bell!) : 0;
  if (bellRun && !(bellId <= 0xffff_ffff && bellId > (account.last_bell ?? 0))) {
    dropped.push(`Bell ${bellId} is not after the last Bell on the account (${account.last_bell}): written as a descent outside a Bell`);
    bellId = 0;
  }
  const floor = bellRun ? Math.max(0, Math.min(255, Math.trunc(Number(where.floor ?? 0) || 0))) : (rift?.floor ?? 0);

  let portals = 0;
  for (const n of delver.portals ?? []) {
    if (!(Number.isInteger(n) && n >= 1 && n <= PORTAL_FLOORS)) {
      dropped.push(`portal of floor ${n} is not a floor 1 to ${PORTAL_FLOORS}`);
      continue;
    }
    const bit = 1 << (n - 1);
    if ((account.first_portals ?? 0) & bit) dropped.push(`the first portal of floor ${n} is already on the account`);
    else portals |= bit;
  }

  let curses = Math.trunc(Number(delver.curses ?? 0) || 0);
  if (curses !== 0 && !(curses >= CURSE_PERSIST && curses <= CURSE_LIMIT)) {
    const written = curses > CURSE_LIMIT ? CURSE_LIMIT : 0;
    dropped.push(`curses ${delver.curses} are not 0 or ${CURSE_PERSIST} to ${CURSE_LIMIT}: written as ${written}`);
    curses = written;
  }

  const rifts: number[] = [];
  for (const id of delver.rifts ?? []) {
    const entered = cat.riftById.get(id);
    if (bellId === 0) {
      dropped.push(`open rift ${id} outside a Bell`);
      continue;
    }
    if (!entered || !(entered.number >= 1 && entered.number <= MAX_OPEN_RIFT)) {
      dropped.push(`open rift ${id} has no rift number 1 to ${MAX_OPEN_RIFT}`);
      continue;
    }
    const last = rifts.includes(entered.number) ? bellId : (account.rift_bells?.[entered.number] ?? 0);
    if (last !== 0 && bellId < last + RIFT_REOPEN_BELLS) {
      dropped.push(`open rift ${id} was entered at Bell ${last}, fewer than ${RIFT_REOPEN_BELLS} Bells ago`);
      continue;
    }
    if (rifts.length >= MAX_RIFTS_OUT) {
      dropped.push(`open rift ${id}: more than ${MAX_RIFTS_OUT} in one record`);
      continue;
    }
    rifts.push(entered.number);
  }

  return {
    record: {
      descent_id: descentIdOf(runId),
      input_hash: Buffer.from(inputHash, "hex"),
      xp_gained: xpGained,
      level,
      first_kills: firstKills,
      essences,
      // v1 (PR #26's build): 1 when the rift's kind is "floor". The M2 build sends bell_id instead.
      bells: rift?.kind === "floor" ? 1 : 0,
      bell_id: bellId,
      floor,
      portals,
      curses,
      rifts,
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
