---
id: T-167
title: "Last Gift (server): lastGiftTx, the waiting gift in the wallet view and every roll built with it"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/chain/hooks.ts, server/src/chain/characters.ts, server/src/chain/fake.ts, server/test/chain/]
depends: [T-163, T-159, T-161]
---

## Goal

Shared goal (with T-166, from T-132): the Last Gift. This half: the server: the hook lastGiftTx (the authority signs only after the desk's checks of C15 M4, T-128), the wallet view's waiting gift, every roll of a waiting wallet built with its gift, and the death through onCharacterDied.

## Definition of done

- [ ] Tests on the fake: the gift desk's transaction, the waiting gift in the wallet view, the next roll built with it, and the epitaph
- [ ] fake.ts passes docs/vectors/chain/gift.json once committed

## Notes

- Builds against C6 M4 and C20 (contract) with server/src/chain/fake.ts, the in-memory program that net extends from the contract while chain writes the Rust, kept in step by docs/vectors/chain/gift.json once chain commits it (parallel work amendment, P2); joins with T-166 (chain, program) when both land (lead's integration check, T-185).
- Split from T-132 on 2026-11-29; the other half is T-166 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
