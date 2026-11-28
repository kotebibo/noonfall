---
id: T-033
title: "Descents: begin_descent, record_descent, abandon_descent and death for ever"
lane: chain
status: done
owner: "nutsa"
claimed: 2026-11-28 00:49 UTC
touches: [programs/]
depends: [T-032]
---

## Goal

Meets C6, C10 and C11 (DescentRecord). begin_descent locks an alive character and, for a pool attempt, checks the party and the band again; record_descent adds XP and checks the level against XP_FOR_LEVEL (LevelMismatch), adds 30 bp of training per level gained, new first-kill bits, essences with rated grades into empty slots below the new level, bells, descents and deepest floor; or sets the character dead for ever with slot, input hash, tick and cause and empties WalletRecord.living. abandon_descent: the authority at once (a void run), anyone after 7,200 s. items must be empty until item assets ship. Plan - Nutsa P4, hours 12 to 14.

## Definition of done

- [x] Tests: a locked character cannot train, enter or begin again; after a recorded death every later write is refused; a retried record meets NotInDescent; both abandon paths; reaching level 2 leaves 30 bp unspent; the epitaph fields read back exactly

## Notes

- 2026-11-28 (Konstantine+claude, on loan for Nutsa): built on branch chain/T-030-characters; tests in tests/descents.rs (7).
  - `begin_descent(descent_id)`: authority; alive and not locked (`InDescent`, `NotAlive`). A pool attempt passes the pool and the party as Anchor optional accounts (the program id in a slot means none); the party must be the pool's and hold this asset, else `NotPartyCharacter` (also for a pool without its party or a party without its pool); then the band checks 3 and 4 again (`BelowBand`, `AboveBand`, `EssenceAboveBand`). `PartyEntry` gains `characters: [Pubkey; 5]`, appended after `bump` so no earlier offset moves (330 → 490 bytes); T-034 fills it at entry.
  - `record_descent(record)`: C6's order. A first kill outside 1 to 511 raises `AlreadyKilled` too (C6 names one error for the rule). Essences go to empty slots below the new level, so a record that levels up may fill the slot it opens. `descent_ts` is kept after the unlock (it says when the last lock began). A death writes `died_slot` = the slot of the record, empties `WalletRecord.living` (when it names this asset) and counts the death; the wallet can then roll its next character.
  - `abandon_descent()`: the authority at once; anyone from `descent_ts + 7,200` s inclusive. The record that arrives after an abandon meets `NotInDescent`.
  - *Reading chosen (C6 over canon):* C6's choice checks the band again at every pool attempt, so a character that levels past the cap between attempts cannot play the next one. `_canon` section 11 says instead 'a character that levels past the band cap during its attempts keeps its place in that pool'. The program follows C6 (and the task); the lead is asked to settle the canon line.
  - 'A locked character cannot enter' is tested in T-034, where entries take characters.
- 2026-11-28 00:14 UTC: nutsa verified lock ownership, the matching record ID, retry refusal, progression and epitaph writes, and both abandon paths in LiteSVM. The pool-specific band exception and pending account changes are tracked under T-034 and CR-007.
- 2026-11-28 00:50 UTC: nutsa applied the lead local-run finding. The descent unlock test now spends its full 30 bp on STR, a ten-bp stat with no creation race ceiling, and verifies both balances. All 54 Rust tests and 1491 simulation checks passed.
- 2026-11-28 02:59 UTC: Konstantine+claude (integration for Nutsa): on main with PR #26 (9d81ad0); Nutsa verified it; program tests 60 (69 with core-asset) pass on main.
