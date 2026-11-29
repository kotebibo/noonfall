---
id: T-165
title: "The deal v2 (server): deal.ts dealing v2 and reproducing the v2 vectors"
lane: net
status: review
owner: "andria+claude (net loan)"
claimed: 2026-11-29 02:23 UTC
touches: [server/src/chain/deal.ts, server/src/chain/fake.ts, server/scripts/deal-vectors.ts, server/test/chain/]
depends: []
---

## Goal

Shared goal (with T-164, from T-131): the deal v2. This half: the server's TypeScript port (deal.ts) deals v2 from C10 M4, the fake deals with it, and deal-vectors.ts checks the server's copy against the v2 file.

## Definition of done

- [x] deal.ts deals v2 with its own cases (each clan, Called and Uncalled, a Dragonkin) and every v1 case unchanged
- [ ] deal.ts reproduces docs/vectors/chain/deal_v2.json once chain commits it

## Notes

- Builds against C10 M4 (contract) with its own cases; joins with T-164 (chain, program) through docs/vectors/chain/deal_v2.json (parallel work amendment, P5) when both land (lead's integration check, T-185).
- Milestone M4.
- Split from T-131 on 2026-11-29; the other half is T-164 (chain, program). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).

- 2026-11-29 (andria+claude on the net loan): deal.ts dealCharacterV2 from C10 M4: v1 draw for draw for Humans, Barbarians, Dwarves and Elves (every v1 vector case checked); a Beastfolk's clan (rand(100)/25+1), Called (< 40) and pact type (third draw) on the bloodline stream; the clan packet (VIS+4, BON+2, SIX+4, END+4) on top of the floors from the same chips; 4 chips held for a Called Beastfolk and 9 for a Dragonkin. The fake deals v2 on a dealV2 build. The deal_v2.json test is ready and skips until chain commits it. Asked the lead to pin P5's "deal" key collision and the heart's [{stat, points}] shape.
