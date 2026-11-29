---
id: T-167
title: "Last Gift (server): lastGiftTx, the waiting gift in the wallet view and every roll built with it"
lane: net
status: review
owner: "andria+claude (net loan)"
claimed: 2026-11-29 03:48 UTC
touches: [server/src/chain/hooks.ts, server/src/chain/characters.ts, server/src/chain/fake.ts, server/test/chain/]
depends: [T-163, T-159, T-161]
---

## Goal

Shared goal (with T-166, from T-132): the Last Gift. This half: the server: the hook lastGiftTx (the authority signs only after the desk's checks of C15 M4, T-128), the wallet view's waiting gift, every roll of a waiting wallet built with its gift, and the death through onCharacterDied.

## Definition of done

- [x] Tests on the fake: the gift desk's transaction, the waiting gift in the wallet view, the next roll built with it, and the epitaph
- [ ] fake.ts passes docs/vectors/chain/gift.json once committed

## Notes

- Builds against C6 M4 and C20 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/gift.json once chain commits it (parallel work amendment, P2); joins with T-166 (chain, program) when both land (lead's integration check, T-185).
- Split from T-132 on 2026-11-29; the other half is T-166 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).

- 2026-11-29 (andria+claude on the net loan): behind the `bloodlines` build flag (off). layout.ts has Gift (115 bytes: giver, wallet, next_index, essence as the EssenceSlot's five bytes, child), giftAddress, CAUSE_LAST_GIFT 65,283, GIFT_LEVEL and LORD_ESSENCE_MIN, plus the M4 error block 6085 to 6104 (P3). instructions.ts has last_gift (the owner pays and signs, the authority signs), roll_character's optional gift after parent and lineage, LastGiftMade, and CharacterRolled with gift on this build. fake.ts runs C20's checks in order (owner, alive, Barbarian, level 4, the Tithe paid, the slot filled, no lord essence), writes the Gift and the death, and builds the gifted roll (NotGiftee, GiftClaimed, slot 0 from the gift). Server: lastGiftTx (the authority co-signs after refusing an essence that itself arrived by a gift), waitingGift on GET /api/wallets/:wallet, bornGift on the character view, every roll of a waiting wallet built with its gift, and the indexer calling onCharacterDied for deaths without a run (condemnation, surrender, Last Gift). Tests: gift.test.ts. gift.json runs in vectors.test.ts once chain commits it.
