// The city's side of the chain seam (contract C5 as amended for M3). The chain lane owns
// server/src/chain/hooks.ts; the city never edits it. Like net's descent adapter, this reads
// every chain export it needs *only when it exists*, so a hook the chain lane adds (T-095 to
// T-100) lights up here without an edit, and a city action that needs a hook not yet built
// refuses with 503 rather than pretend.
//
// Tests install their own hooks with setCityHooks.

import type { IncomingMessage } from "node:http";
import * as chainHooks from "../chain/hooks.ts";
import { seam } from "../net/descent.ts";
import { CityError } from "./errors.ts";

/** The C5 M4 bloodline view; account is false when the account has not been opened. */
export interface Blood {
  marks?: number;
  branch?: string;
  raw?: number;
  rawTicks?: number;
  clan?: string;
  called?: boolean;
  pact?: string;
  beast?: number;
  beastBells?: number;
  heart?: string;
  words?: string[];
  account?: boolean;
}

/** The parts of the C5 character view the city reads. Fields the chain does not send yet read as 0. */
export interface CityCharacter {
  asset: string;
  owner: string;
  state: "rolled" | "dealt" | "alive" | "descent" | "dead";
  race: string | null;
  class: string | null;
  name?: string;
  level?: number;
  essences?: { slot: number; id: string; colour?: string; grade: number; rated?: number }[];
  blood?: Blood;
  rites?: string[];
  marks?: string[];
  gift?: { id: string; colour?: string } | null;
  bellsEntered?: number;
  curses?: number;
  deletions?: number;
  titheYear?: number;
  titheDeferred?: boolean;
  titheDeferrals?: number;
  /** The heir wallet (C5 M3): the owner's own when none is named. */
  heir?: string;
  parent?: string | null;
  /** The character's first roll time, unix s, for the trade gate (C17). */
  rolledTs?: number;
}

/** The hooks of C5's M3 seam the city calls, plus the reads it needs. */
export interface CityHooks {
  /** The wallet of a valid session (C5). */
  sessionWallet(req: IncomingMessage): string | undefined;
  /** The C5 character view, or null when there is no such character. */
  character(asset: string): Promise<CityCharacter | null>;
  /** The wallet's characters (C5 `GET /api/wallets/:wallet`), oldest first, and its living one. */
  wallet?(wallet: string): Promise<{ living: string | null; characters: string[] }>;
  deleteEssence?(asset: string, slot: number, key: string): Promise<string>;
  cureCurses?(asset: string, stacks: number, key: string): Promise<string>;
  recordTithe?(asset: string, year: number, amount: number, deferred: boolean): Promise<string>;
  condemn?(asset: string): Promise<string>;
  listItemTx?(owner: string, asset: string, character: string, price: number, listingId: string, rail?: "shards" | "sol" | "usdc"): Promise<string>;
  /** P7: the buyer's buy_item for a SOL or USDC listing, for the buyer's wallet to sign. */
  buyItemTx?(buyerWallet: string, asset: string): Promise<{ transaction: string; rail: "shards" | "sol" | "usdc"; price: string; fee: string }>;
  settleSale?(asset: string, buyerWallet: string, listingId: string): Promise<string>;
  delist?(asset: string): Promise<string>;
  releaseItem?(asset: string, toWallet: string): Promise<string>;
  burnItem?(asset: string, returnTo: string): Promise<string>;
  ownerBurnTx?(owner: string, asset: string, why: "salvage" | "assay"): Promise<string>;
  purseLamports?(wallet: string): Promise<number>;
  /** Who owns an item asset now and whether its listing account is still open (market recovery, C17). */
  itemState?(asset: string): Promise<{ owner: string; listed: boolean } | null>;
  /** C5 M4 (T-134): record_lord_first for the world's first writ kill of a lord; a retry that meets the account reads as done. */
  writeBloodline?(asset: string, op: number, arg: number, key: string): Promise<string>;
  liftMark?(asset: string, mark: number, key: string): Promise<string>;
  lastGiftTx?(owner: string, asset: string, slot: number): Promise<string>;
  recordLordFirst?(lord: number, bell: number, inputHash: string, characters: string[]): Promise<string>;
}

type Exports = Partial<Omit<CityHooks, "sessionWallet" | "character">> & {
  characterView?: (asset: string) => Promise<unknown>;
  chain?: () => { view(asset: string): Promise<unknown>; walletView(wallet: string): Promise<unknown> };
};
const chain = chainHooks as unknown as Exports;

/** The hooks the chain lane exports today; each optional one is present only once it is. */
export const defaultCityHooks: CityHooks = {
  sessionWallet: (req) => seam().sessionWallet(req),
  async character(asset) {
    try {
      const view = chain.characterView ? await chain.characterView(asset) : await chain.chain?.().view(asset);
      return (view as CityCharacter | null | undefined) ?? null;
    } catch (err) {
      const status = (err as { status?: number }).status;
      if (status === 404 || status === 400) return null;
      throw new CityError(status ?? 503, "chain", `the character could not be read: ${(err as Error).message}`);
    }
  },
  async wallet(wallet) {
    const view = (await chain.chain?.().walletView(wallet)) as { living?: string | null; characters?: string[] } | undefined;
    return { living: view?.living ?? null, characters: view?.characters ?? [] };
  },
};
for (const name of ["deleteEssence", "cureCurses", "recordTithe", "condemn", "listItemTx", "buyItemTx", "settleSale", "delist", "releaseItem", "burnItem", "ownerBurnTx", "purseLamports", "itemState", "recordLordFirst", "writeBloodline", "liftMark", "lastGiftTx"] as const) {
  const hook = chain[name];
  if (typeof hook === "function") (defaultCityHooks as unknown as Record<string, unknown>)[name] = hook;
}

let current: CityHooks = defaultCityHooks;

export function cityHooks(): CityHooks {
  return current;
}

export function setCityHooks(next: CityHooks): void {
  current = next;
}

export function resetCityHooks(): void {
  current = defaultCityHooks;
}

/** A hook the action needs, or 503 while the chain lane has not built it. */
export function need<K extends keyof CityHooks>(name: K): NonNullable<CityHooks[K]> {
  const hook = current[name];
  if (!hook) throw new CityError(503, "unavailable", `the chain hook ${String(name)} is not built yet`);
  return hook as NonNullable<CityHooks[K]>;
}
