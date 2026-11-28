---
id: T-031
title: "reveal_character: SlotHashes, the creation seed and the on-chain deal, with test vectors"
lane: chain
status: done
owner: "Konstantine+claude (loan for Nutsa)"
claimed: 2026-11-27 23:01 UTC
touches: [programs/, server/src/chain/deal.ts, server/test/chain/]
depends: [T-030]
---

## Goal

Meets C6 and C10 (the reveal rule and the deal). Read SlotHashes raw and choose the smallest listed slot at or above commit_slot + 2 (RevealTooEarly, RevealExpired); creation_seed = SHA-256('noonfall-create' || asset || slot hash); streams race, deal and zone from SHA-256(creation_seed || name) as PCG-XSH-RR (game/sim/rng.gd); the Character Creation deal without the kit step; recommit_character for the authority. An independent TypeScript port (server/src/chain/deal.ts) generates docs/vectors/deal.json, which the sim lane commits on request (its folder); the Rust must reproduce it. Request 400,000 compute units and log what is used. Plan - Nutsa P1; rung 7 moves the deal off chain if it fails at hour 11.

## Definition of done

- [x] LiteSVM with SlotHashes set through set_sysvar: too early and expired reveals are refused; 20 creation seeds give identical deals in Rust and TypeScript; every deal sums to 900 bp with BON at least 10 and an edge of 10 to 19; compute used is logged and under the limit

## Notes

- 2026-11-28 (Konstantine+claude, on loan for Nutsa): built on branch chain/T-030-characters.
  - `reveal_character` reads SlotHashes raw (count, then entries newest first; a binary search finds the smallest listed slot at or above `commit_slot + 2`), refuses `RevealTooEarly` / `RevealExpired` by the C10 rule, derives the creation seed and deals in Rust (`programs/noonfall/src/deal.rs`). `recommit_character` is the authority's alone and only once the target has left SlotHashes (`NotExpired` otherwise). The sysvar account is checked by address, so a look-alike account is refused.
  - Compute: at most 20,206 units over the 24 vector reveals (asked for 400,000; logged by `every_vector_case_is_dealt_on_chain`).
  - Vectors: `server/src/chain/deal.ts` is an independent TypeScript port (Node built-ins only; it reads game/data and falls back to the note's draw tables while stats.json has no `deal` key); `node server/scripts/deal-vectors.ts` writes `server/test/chain/vectors/deal.json`: 24 cases from an owner key to the deal (four of every race, each rolled and revealed on chain in LiteSVM) and 200 creation seeds with their deals. The Rust deal reproduces all 224; `server/test/chain/deal.test.ts` checks the TypeScript side.
  - The sim lane's GDScript port (`game/sim/deal.gd` on sim/T-010-deal-port, run headless against the same file) reproduces all 224 too: the three ports agree.
  - The file is in the chain lane because docs/vectors/ is the sim lane's; the sim lane is asked to commit the same bytes as docs/vectors/deal.json, and `docs_vectors_match_the_chain_copy_when_present` then holds the two together.
  - *Reading chosen:* the stream selector is bytes 8 to 15 of SHA-256(creation seed ‖ stream name), as C10 and the sim port say. The Character Creation note says the selector is the stream's index (race 0, deal 1, zone 2); C10 is the contract, so the note is the one to change (message to lead).
  - *Observation for the lead:* the deal binds creation caps only, as the note says, so it can deal a sub-stat above the race's training ceiling (in 20,000 deals: 57% of Dwarves get AGI above 6, 4.7% of Elves BON above 14, 12% of Elves PR above 1). Training such a stat is then refused (`AboveCeiling`). Canon section 5's "an Elf Vanguard cannot train past 162 HP" is not true of those Elves. No code change: all three ports follow the note.
  - Server note: `server/test/chain/wallet_bridge.test.ts` fails in a checkout without node_modules (`@solana/web3.js` missing); not related to this task.
- 2026-11-28 00:14 UTC: nutsa verified the reveal, recommit and three deterministic deal ports. The main and chain vector files are byte-identical. All 224 vectors agree, 24 roll-to-reveal cases ran in LiteSVM, and the highest sampled reveal used 20,210 of 400,000 compute units.
- 2026-11-28 02:59 UTC: Konstantine+claude (integration for Nutsa): on main with PR #26 (9d81ad0); Nutsa verified the reveal and the three deal ports; program tests 60 (69 with core-asset) pass on main.
