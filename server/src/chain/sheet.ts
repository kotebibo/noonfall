// From a Character account (C10) to what the rest of the server and the client read: the C9
// sheet (`sheetOf`), the C5 character view and the Metaplex-style metadata JSON. The server only
// reads here; nothing in this file writes to the chain.

import { PublicKey } from "@solana/web3.js";
import { sheetHash, type Sheet } from "../net/sheets.ts";
import { catalogue, essenceShortName, type Catalogue } from "./catalogue.ts";
import { CHARACTER_V2_SIZE, COLOURS, ELEMENTS, HAZARD_BASE, STAT_COUNT, STATES, ZONES, decodeAccount, runIdOf, type CharacterState, type Decoded } from "./layout.ts";

/** A decoded `Character` account (C10), field names as in the program. */
export interface CharacterAccount {
  asset: PublicKey;
  owner: PublicKey;
  index: number;
  state: number;
  race: number;
  class: number;
  level: number;
  xp: number;
  training_unspent: number;
  training_spent: number;
  attuned: number;
  warded: number;
  zone: number;
  look: number;
  name: Buffer;
  stats: Buffer;
  essences: { id: number; grade: number; rated: number; colour: number }[];
  first_kills: Buffer;
  commit_slot: bigint;
  recommits: number;
  hash_slot: bigint;
  creation_seed: Buffer;
  rolled_ts: bigint;
  bells_entered: number;
  descents: number;
  deepest_floor: number;
  descent_id: bigint;
  descent_ts: bigint;
  died_slot: bigint;
  death_input_hash: Buffer;
  death_tick: number;
  death_cause: number;
  bump: number;
  reserved: Buffer;
  version?: number;
  curse_stacks?: number;
  deletions?: number;
  tithe_year?: number;
  tithe_flags?: number;
  tithe_deferrals?: number;
  carried?: number;
  carried_hash?: Buffer;
}

export interface WalletRecordAccount {
  wallet: PublicKey;
  living: PublicKey;
  characters: number;
  deaths: number;
  bump: number;
}

export function decodeCharacter(data: Buffer): CharacterAccount {
  const account = decodeAccount("Character", data) as CharacterAccount;
  account.version = data.length === CHARACTER_V2_SIZE ? data[440] : 0;
  if (data.length === CHARACTER_V2_SIZE) {
    account.curse_stacks = data[443];
    account.deletions = data[576];
    account.tithe_year = data.readUInt16LE(577);
    account.tithe_flags = data[579];
    account.tithe_deferrals = data[580];
    account.carried = data[581];
    account.carried_hash = Buffer.from(data.subarray(582, 598));
  }
  return account;
}

export function decodeWalletRecord(data: Buffer): WalletRecordAccount {
  return decodeAccount("WalletRecord", data) as WalletRecordAccount;
}

export function stateName(account: CharacterAccount): CharacterState {
  return STATES[account.state] ?? "dead";
}

/** The name: the bytes up to the first zero, as UTF-8. */
export function nameOf(account: CharacterAccount): string {
  const end = account.name.indexOf(0);
  return account.name.subarray(0, end < 0 ? account.name.length : end).toString("utf8");
}

/** The monster numbers whose first-kill bit is set, ascending (bit n = byte n ÷ 8, bit n mod 8). */
export function firstKillNumbers(firstKills: Buffer): number[] {
  const out: number[] = [];
  for (let n = 1; n < firstKills.length * 8; n++) if (firstKills[n >> 3] & (1 << (n & 7))) out.push(n);
  return out;
}

/** The content id of a death cause: a monster by number, a hazard, or "unknown" for 0. */
export function causeId(cause: number, cat: Catalogue = catalogue()): string {
  if (cause >= HAZARD_BASE) return `hazard_${cause - HAZARD_BASE}`;
  return cat.monsters.get(cause)?.id ?? "unknown";
}

function need<T>(value: T | undefined, what: string): T {
  if (value === undefined) throw new Error(`the account names ${what}, which is not in the content data`);
  return value;
}

/**
 * The C9 sheet of a character whose class is chosen. Exactly the C9 keys, in the C9 orders:
 * stats above 0 only, first kills by ascending monster number, filled essence slots in slot order,
 * and the class's bound kit as the items.
 */
export function sheetOf(account: CharacterAccount, cat: Catalogue = catalogue(), items?: import("../city/audit.ts").SheetItem[]): Sheet {
  if (account.class === 0) throw new Error("a sheet needs a chosen class");
  const race = need(cat.races.get(account.race), `race ${account.race}`);
  const cls = need(cat.classes.get(account.class), `class ${account.class}`);
  const stats: Record<string, number> = {};
  for (let i = 0; i < STAT_COUNT; i++) {
    const points = account.stats[i];
    if (points > 0) stats[need(cat.stats[i], `stat ${i}`).code] = points;
  }
  const essences = account.essences.flatMap((slot, i) =>
    slot.id === 0
      ? []
      : [{ slot: i, id: need(cat.essences.get(slot.id), `essence ${slot.id}`).id, colour: need(COLOURS[slot.colour], `colour ${slot.colour}`), grade: slot.grade }],
  );
  return {
    asset: account.asset.toBase58(),
    name: nameOf(account),
    race: race.id,
    class: cls.id,
    look: account.look,
    level: account.level,
    xp: account.xp,
    stats,
    attuned: need(ELEMENTS[account.attuned], `element ${account.attuned}`),
    warded: need(ELEMENTS[account.warded], `element ${account.warded}`),
    zone: need(ZONES[account.zone], `zone ${account.zone}`),
    firstKills: firstKillNumbers(account.first_kills).map((n) => need(cat.monsters.get(n), `monster ${n}`).id),
    essences,
    items: items ?? cls.start.map((item) => ({ id: item.id, count: item.count })),
  };
}

/** The C5 character view. */
export function characterView(account: CharacterAccount, cat: Catalogue = catalogue(), m3 = false): Decoded {
  const state = stateName(account);
  const dealt = account.state >= 1;
  const chosen = account.class !== 0;
  const stats: Record<string, number> = {};
  for (let i = 0; i < STAT_COUNT; i++) stats[cat.stats[i]?.code ?? `#${i}`] = account.stats[i];
  let sheet: Sheet | null = null;
  let hash: string | null = null;
  if (chosen) {
    sheet = sheetOf(account, cat);
    hash = sheetHash(sheet).toString("hex");
  }
  return {
    asset: account.asset.toBase58(),
    owner: account.owner.toBase58(),
    // C10 M3: the heir is the reserved bytes, all zero for the owner's own wallet. A build before
    // M3 keeps the Membership there during a descent, so only an M3 build reads them as the heir.
    heir: m3 && !account.reserved.equals(Buffer.alloc(32))
      ? new PublicKey(account.reserved).toBase58()
      : account.owner.toBase58(),
    parent: null,
    curses: m3 ? account.curse_stacks ?? 0 : 0,
    deletions: m3 ? account.deletions ?? 0 : 0,
    titheYear: m3 ? account.tithe_year ?? 0 : 0,
    titheDeferred: m3 ? !!((account.tithe_flags ?? 0) & 1) : false,
    titheDeferrals: m3 ? account.tithe_deferrals ?? 0 : 0,
    index: account.index,
    state,
    race: dealt ? (cat.races.get(account.race)?.id ?? null) : null,
    class: chosen ? (cat.classes.get(account.class)?.id ?? null) : null,
    name: nameOf(account),
    look: account.look,
    level: account.level,
    xp: account.xp,
    trainingUnspent: account.training_unspent,
    trainingSpent: account.training_spent,
    stats,
    attuned: dealt ? (ELEMENTS[account.attuned] ?? null) : null,
    warded: dealt ? (ELEMENTS[account.warded] ?? null) : null,
    zone: dealt ? (ZONES[account.zone] ?? null) : null,
    essences: account.essences.flatMap((slot, i) =>
      slot.id === 0
        ? []
        : [{ slot: i, id: cat.essences.get(slot.id)?.id ?? `#${slot.id}`, colour: COLOURS[slot.colour] ?? "empty", grade: slot.grade, rated: slot.rated }],
    ),
    firstKills: firstKillNumbers(account.first_kills).map((n) => cat.monsters.get(n)?.id ?? `#${n}`),
    bellsEntered: account.bells_entered,
    descents: account.descents,
    deepestFloor: account.deepest_floor,
    roll: {
      commitSlot: Number(account.commit_slot),
      hashSlot: Number(account.hash_slot),
      creationSeed: account.creation_seed.toString("hex"),
      recommits: account.recommits,
    },
    rolledTs: Number(account.rolled_ts),
    descent: account.state === 3 ? { id: runIdOf(account.descent_id), since: Number(account.descent_ts) } : null,
    death:
      account.state === 4
        ? { slot: Number(account.died_slot), inputHash: account.death_input_hash.toString("hex"), tick: account.death_tick, cause: causeId(account.death_cause, cat) }
        : null,
    sheet,
    sheetHash: hash,
  };
}

const STATE_WORDS: Record<CharacterState, string> = { rolled: "Unrevealed", dealt: "Dealt", alive: "Alive", descent: "In descent", dead: "Fallen" };

/** The metadata JSON the Core asset's `uri` points at (C5). `origin` has no trailing slash. */
export function metadataJson(account: CharacterAccount, origin: string, cat: Catalogue = catalogue()): Decoded {
  const asset = account.asset.toBase58();
  const state = stateName(account);
  const race = account.state >= 1 ? cat.races.get(account.race) : undefined;
  const cls = account.class !== 0 ? cat.classes.get(account.class) : undefined;
  const image = `${origin}/api/characters/${asset}/portrait.png`;
  const name = cls ? nameOf(account) : "Unrevealed delver";
  let description: string;
  if (!race) description = "An unrevealed delver of Noonfall, soulbound to its wallet.";
  else if (!cls) description = `A ${race.name} delver, dealt and not yet sworn to a class, soulbound to its wallet.`;
  else if (state === "dead") description = `A ${race.name} ${cls.name} who fell at level ${account.level}, soulbound to its wallet.`;
  else description = `A ${race.name} ${cls.name} of level ${account.level}, soulbound to its wallet.`;
  const attributes: { trait_type: string; value: string | number }[] = [];
  if (race) attributes.push({ trait_type: "Race", value: race.name });
  if (cls) attributes.push({ trait_type: "Class", value: cls.name });
  attributes.push({ trait_type: "Level", value: account.level });
  attributes.push({ trait_type: "State", value: STATE_WORDS[state] });
  const essences = account.essences.flatMap((slot) => {
    const essence = slot.id === 0 ? undefined : cat.essences.get(slot.id);
    return essence ? [`${essenceShortName(essence)} (${COLOURS[slot.colour] ?? "empty"})`] : [];
  });
  if (essences.length > 0) attributes.push({ trait_type: "Essences", value: essences.join(", ") });
  if (state === "dead") {
    const cause = account.death_cause;
    const fellTo = cause >= HAZARD_BASE ? `Hazard ${cause - HAZARD_BASE}` : (cat.monsters.get(cause)?.name ?? "Unknown");
    attributes.push({ trait_type: "Fell to", value: fellTo });
    attributes.push({ trait_type: "Died at tick", value: account.death_tick });
  }
  return {
    name,
    symbol: "NOONFALL",
    description,
    image,
    external_url: `${origin}/#character=${asset}`,
    attributes,
    properties: { category: "image", files: [{ uri: image, type: "image/png" }] },
  };
}
