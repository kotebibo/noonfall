// The demo's stock of bot characters (T-021): which wallets the demo owns, what each wallet's
// character needs next, and which characters can sit in a band's pool. A fresh character is
// level 1 and band I starts at level 2, so the stock is kept at level 2 or 3 by real descents.
//
// The stock lives in a directory that is never committed (default server/.data/demo/):
//   stock.json          the bots: name, wallet, class
//   wallets/<name>.json each bot's keypair, a Solana 64-byte JSON array (bot_client.gd reads it)
//
// Everything here is plain logic over what the chain answers, so the tests run it without a chain.

import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { Keypair } from "@solana/web3.js";
import { BAND_BEST_GRADE, BAND_ENTRY_LEVEL, BAND_LEVEL_CAP } from "../../src/chain/layout.ts";

/** The classes milestone 1 opens (Config.max_class 3, CR-003); the stock cycles through them. */
export const BOT_CLASSES = ["vanguard", "striker", "ranger"] as const;
const NAMES = ["Aldric", "Brenna", "Corvin", "Dagny", "Edrin", "Fenna", "Garrick", "Hild", "Ivo", "Jorun", "Kesta", "Lorcan", "Maren", "Nils", "Orla", "Pell"];

export interface StockBot {
  /** The file name of its keypair and the start of its character's name. */
  name: string;
  wallet: string;
  class: string;
  /** Set when the wallet can no longer give the stock a character (its living one left the band). */
  retired?: string;
}

interface StockFile {
  version: 1;
  bots: StockBot[];
}

/** The name a bot's `index`-th character is given at choose_class (at most 24 bytes): Aldric, Aldric II, ... */
export function characterName(bot: StockBot, index: number): string {
  const n = Number(bot.name.replace(/\D/g, "")) || 1;
  const base = NAMES[(n - 1) % NAMES.length];
  return index === 0 ? base : `${base} ${toRoman(index + 1)}`.slice(0, 24);
}

function toRoman(n: number): string {
  const table: [number, string][] = [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"], [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]];
  let out = "";
  for (const [value, letters] of table) {
    while (n >= value) {
      out += letters;
      n -= value;
    }
  }
  return out;
}

export class Stock {
  readonly dir: string;
  bots: StockBot[];

  private constructor(dir: string, bots: StockBot[]) {
    this.dir = dir;
    this.bots = bots;
  }

  static load(dir: string): Stock {
    const file = join(dir, "stock.json");
    const saved = existsSync(file) ? (JSON.parse(readFileSync(file, "utf8")) as StockFile) : { version: 1, bots: [] };
    return new Stock(resolve(dir), saved.bots ?? []);
  }

  save(): void {
    mkdirSync(this.dir, { recursive: true });
    const file = join(this.dir, "stock.json");
    writeFileSync(`${file}.tmp`, JSON.stringify({ version: 1, bots: this.bots } satisfies StockFile, null, 1));
    renameSync(`${file}.tmp`, file);
  }

  walletFile(bot: StockBot): string {
    return join(this.dir, "wallets", `${bot.name}.json`);
  }

  keypair(bot: StockBot): Keypair {
    const kp = Keypair.fromSecretKey(Uint8Array.from(JSON.parse(readFileSync(this.walletFile(bot), "utf8")) as number[]));
    if (kp.publicKey.toBase58() !== bot.wallet) throw new Error(`${this.walletFile(bot)} is not the key of ${bot.wallet}`);
    return kp;
  }

  /** The bots still in service, in name order. */
  active(): StockBot[] {
    return this.bots.filter((b) => !b.retired).sort((a, b) => a.name.localeCompare(b.name));
  }

  /** A new bot with a fresh keypair file; its class follows the one before it. */
  add(): StockBot {
    const n = this.bots.reduce((max, b) => Math.max(max, Number(b.name.replace(/\D/g, "")) || 0), 0) + 1;
    const kp = Keypair.generate();
    const bot: StockBot = { name: `bot${String(n).padStart(2, "0")}`, wallet: kp.publicKey.toBase58(), class: BOT_CLASSES[(n - 1) % BOT_CLASSES.length] };
    mkdirSync(join(this.dir, "wallets"), { recursive: true });
    writeFileSync(this.walletFile(bot), JSON.stringify(Array.from(kp.secretKey)), { mode: 0o600 });
    this.bots.push(bot);
    this.save();
    return bot;
  }
}

// ---------------------------------------------------------------- what each bot needs

/** The next step a bot's wallet needs before its character can sit in a pool of the band. */
export type Need = "roll" | "reveal" | "class" | "level" | "ready" | "locked" | "retire";

/** The fields of the C5 character view the stock reads. */
export interface ViewLike {
  asset: string;
  state: string;
  level: number;
  xp?: number;
  descents?: number;
  essences?: { rated: number }[];
}

export interface BotStatus {
  bot: StockBot;
  need: Need;
  asset?: string;
  view?: ViewLike;
  /** A line for the table the scripts print. */
  why: string;
}

/** What a bot needs, from its wallet's living character (null when it has none: never rolled, or dead). */
export function assess(bot: StockBot, living: string | null, view: ViewLike | null, band = 1): BotStatus {
  const b = band - 1;
  if (!living || !view) return { bot, need: "roll", why: "no living character" };
  const base = { bot, asset: living, view };
  if (view.state === "rolled") return { ...base, need: "reveal", why: "rolled, not yet revealed" };
  if (view.state === "dealt") return { ...base, need: "class", why: "dealt, no class yet" };
  if (view.state === "descent") return { ...base, need: "locked", why: "locked in a descent" };
  if (view.state !== "alive") return { bot, need: "roll", why: `its character is ${view.state}` };
  if (view.level < BAND_ENTRY_LEVEL[b]) return { ...base, need: "level", why: `level ${view.level}, band ${band} starts at ${BAND_ENTRY_LEVEL[b]}` };
  if (view.level > BAND_LEVEL_CAP[b]) return { ...base, need: "retire", why: `level ${view.level}, above band ${band}'s cap of ${BAND_LEVEL_CAP[b]}` };
  if ((view.essences ?? []).some((e) => e.rated < BAND_BEST_GRADE[b])) return { ...base, need: "retire", why: `an essence above band ${band}'s best grade ${BAND_BEST_GRADE[b]}` };
  return { ...base, need: "ready", why: `level ${view.level}, ${view.xp ?? 0} xp, in band ${band}` };
}

export interface StockPlan {
  ready: BotStatus[];
  /** Rolled, revealed or classed here, then levelled. */
  prepare: BotStatus[];
  /** Characters that still need a descent to reach the band. */
  level: BotStatus[];
  locked: BotStatus[];
  retire: BotStatus[];
  /** New wallets the stock needs to reach its target. */
  add: number;
}

/** Sorts the bots by what they need; `target` is how many ready characters the stock keeps. */
export function planStock(statuses: BotStatus[], target: number): StockPlan {
  const by = (need: Need) => statuses.filter((s) => s.need === need);
  const retire = by("retire");
  const serving = statuses.length - retire.length;
  return {
    ready: by("ready"),
    prepare: statuses.filter((s) => s.need === "roll" || s.need === "reveal" || s.need === "class"),
    level: by("level"),
    locked: by("locked"),
    retire,
    add: Math.max(0, target - serving),
  };
}

/** Splits bots into parties of `size` (the last may be smaller), keeping name order. */
export function chunk<T>(items: T[], size: number): T[][] {
  if (!Number.isInteger(size) || size < 1) throw new Error("a party has 1 to 5 members");
  const out: T[][] = [];
  for (let i = 0; i < items.length; i += size) out.push(items.slice(i, i + size));
  return out;
}

/** `parties` full parties of `size` from the ready bots, in name order; throws when the stock is short. */
export function pickParties(ready: BotStatus[], parties: number, size: number): BotStatus[][] {
  const need = parties * size;
  const sorted = [...ready].sort((a, b) => a.bot.name.localeCompare(b.bot.name));
  if (sorted.length < need) {
    throw new Error(`${parties} parties of ${size} need ${need} ready characters and the stock has ${sorted.length}: run server/scripts/demo-bots.ts first`);
  }
  return chunk(sorted.slice(0, need), size);
}
