---
id: T-163
title: "Bloodline accounts (C20) (server): writeBloodline, the open and heart transactions, the view's blood and sheetOf"
lane: net
status: review
owner: "andria+claude (net loan)"
claimed: 2026-11-29 03:28 UTC
touches: [server/src/chain/hooks.ts, server/src/chain/characters.ts, server/src/chain/sheet.ts, server/src/chain/layout.ts, server/src/chain/fake.ts, server/test/chain/]
depends: [T-151]
---

## Goal

Shared goal (with T-162, from T-130): Bloodline accounts. This half: the server: the hook writeBloodline (called by T-128's race halls after the ledger's debit), the open_bloodline and set_heart transactions for the owner to sign, the character view's `blood`, and sheetOf writing `blood` (capped at the pool's band for a pool attempt, C9 M4).

## Definition of done

- [x] A pool sheet carries the band-capped blood; the view and the sheet decode from test accounts; the halls' writeBloodline runs on the fake
- [ ] fake.ts passes docs/vectors/chain/bloodline.json once committed

## Notes

- Builds against C6 M4 and C20 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/bloodline.json once chain commits it (parallel work amendment, P2); joins with T-162 (chain, program) when both land (lead's integration check, T-185).
- Character v2 is chain's T-066: builds against C10 M2 with the v2 layout layout.ts declares; joins with T-066 when both land (lead's integration check, T-185).
- Split from T-130 on 2026-11-29; the other half is T-162 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).

- 2026-11-29 (andria+claude on the net loan): behind the `bloodlines` build flag (off). layout.ts has Bloodline (128 bytes, C20's offsets) and bloodlineAddress. instructions.ts has open_bloodline, set_heart and write_bloodline with BloodlineOpened, HeartSet and BloodlineWritten. fake.ts runs C20's checks in order: owner, alive and not in a descent, WrongRace, StageMax, RawMark, the branch at stage 3, NotCalled, PactTaken, LevelTooLow, NoPact, TooSoonToGrow, WordKnown, NoHeart. A Beastfolk's clan, Called and pact type come from the bloodline stream. server/src/chain/bloodline.ts has dealtBlood, the C9 M4 blood form, and the band caps (bands.json blood, else C20's table). CharacterService gains openBloodlineTx, heartTransaction (open and set in one transaction, a v2 Dragonkin only) and writeBloodline (keyed); the view's blood with rawTicks and beastBells; and beginDescent's sheets with blood, capped at a pool attempt's band. Routes: POST /api/characters/:asset/bloodline and /heart. Hook: writeBloodline. Tests: bloodline.test.ts. bloodline.json runs in vectors.test.ts once chain commits it.
