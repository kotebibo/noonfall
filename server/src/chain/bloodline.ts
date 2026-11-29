// The race mechanic's account and its sheet form (contract C20, C9 M4; T-163).
//
// What is dealt (a Beastfolk's clan, Called and pact type) is recomputed from creation_seed's
// `bloodline` stream; what is bought and chosen lives in the Bloodline account. The sheet's `blood`
// holds only the race's keys, each omitted when 0, false or empty; a pool attempt's sheet carries it
// at the pool's band (bands.json `blood`, else C20's table), with dormant stages left out.

import { readFileSync } from "node:fs";
import { join } from "node:path";
import { config } from "../config.ts";
import { Pcg32 } from "./deal.ts";
import type { Decoded } from "./layout.ts";

export const MARK_STAGES = 6;
export const BRANCH_STAGE = 3;
export const RAW_MARK_TICKS = [18_000, 27_000, 36_000, 54_000, 72_000, 108_000];
export const PACT_LEVEL = 2;
export const BEAST_STAGES = 5;
export const BEAST_STAGE_BELLS = 3;
export const WORD_LEVELS = [3, 5, 7, 9];
export const OP = { mark: 1, pact: 2, feed: 3, word: 4 } as const;

export const CLANS = ["", "ember_lynx", "tar_bear", "snow_hare", "slate_wolf"] as const;
export const BRANCHES = ["", "ember", "iron", "feral"] as const;
export const PACTS = ["", "summon", "empower", "sense"] as const;
export const HEARTS = ["", "body", "mind", "spirit"] as const;
export const WORDS = ["stay", "fall", "burn", "mend"] as const;

/** C20's dormancy caps of a pool attempt, by band I to V, when bands.json has no `blood` yet. */
const CAPS = { marks: [2, 3, 4, 5, 6], beast: [1, 2, 3, 4, 5], words: [1, 2, 2, 3, 4] };

/** A Beastfolk's dealt clan (1 to 4), Called (a v2 deal only) and pact type (1 to 3) from its creation seed. */
export function dealtBlood(creationSeed: Uint8Array, v2: boolean): { clan: number; called: boolean; pact: number } {
  const bl = Pcg32.stream(creationSeed, "bloodline");
  const clan = Math.floor(bl.below(100) / 25) + 1;
  const called = bl.below(100) < 40;
  const type = bl.below(100);
  return { clan, called: v2 && called, pact: type <= 33 ? 1 : type <= 66 ? 2 : 3 };
}

/** The Words learned, in order, from the account's two bits a Word. */
export function wordsOf(words: number, learned: number): string[] {
  return Array.from({ length: learned }, (_, i) => WORDS[(words >> (2 * i)) & 3]);
}

/** The pool caps of a band (bands.json `blood`, else C20's). */
export function bloodCaps(band: number): { marks: number; beast: number; words: number } {
  let fromData: { marks?: number; beast?: number; words?: number } | undefined;
  try {
    const bands = JSON.parse(readFileSync(join(config.gameDir, "data", "bands.json"), "utf8")) as Record<string, { blood?: typeof fromData }>;
    fromData = bands[String(band)]?.blood;
  } catch {
    fromData = undefined;
  }
  const i = Math.max(0, Math.min(4, band - 1));
  return { marks: fromData?.marks ?? CAPS.marks[i], beast: fromData?.beast ?? CAPS.beast[i], words: fromData?.words ?? CAPS.words[i] };
}

/**
 * The sheet's `blood` (C9 M4) for a race, from its Bloodline account, or from the deal when it has
 * none (a v2 Beastfolk's clan and called, a v2 Dragonkin's heart `body`). `band` caps a pool
 * attempt's sheet. Undefined when every key is empty or the race has no mechanic in M4.
 */
export function bloodOf(race: string, account: Decoded | null, dealt: { v2: boolean; creationSeed: Uint8Array }, band?: number): Record<string, unknown> | undefined {
  const out: Record<string, unknown> = {};
  const caps = band !== undefined ? bloodCaps(band) : undefined;
  if (race === "barbarian" && account) {
    let marks = Number(account.marks ?? 0);
    if (caps) marks = Math.min(marks - (Number(account.raw_ticks ?? 0) > 0 ? 1 : 0), caps.marks);   // the last set stage
    if (marks > 0) out.marks = marks;
    if (marks >= BRANCH_STAGE && Number(account.branch ?? 0) > 0) out.branch = BRANCHES[Number(account.branch)];
    if (!caps && Number(account.raw_ticks ?? 0) > 0) out.raw = Number(account.raw_ticks);
  } else if (race === "beastfolk") {
    const d = dealtBlood(dealt.creationSeed, dealt.v2);
    const clan = account ? Number(account.clan) : dealt.v2 ? d.clan : 0;
    const called = account ? Number(account.called) === 1 : d.called;
    if (clan > 0) out.clan = CLANS[clan];
    if (called) out.called = true;
    if (account && Number(account.pact) > 0) {
      out.pact = PACTS[Number(account.pact)];
      const beast = caps ? Math.min(Number(account.beast), caps.beast) : Number(account.beast);
      if (beast > 0) out.beast = beast;
    }
  } else if (race === "dragonkin") {
    const heart = account ? Number(account.heart) : dealt.v2 ? 1 : 0;
    if (heart > 0) out.heart = HEARTS[heart];
    if (account) {
      let words = wordsOf(Number(account.words), Number(account.words_learned));
      if (caps) words = words.slice(0, caps.words);
      if (words.length) out.words = words;
    }
  }
  return Object.keys(out).length ? out : undefined;
}
