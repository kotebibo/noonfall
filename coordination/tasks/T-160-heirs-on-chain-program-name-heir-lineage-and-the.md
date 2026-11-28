---
id: T-160
title: "Heirs on chain (program): name_heir, Lineage and the parent link on the heir's next roll"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, programs/noonfall/tests/, docs/vectors/chain/]
depends: [T-066]
---

## Goal

Shared goal (with T-161, from T-099): meets C10 and C19. This half: the program: name_heir(heir) (the owner signs, the character alive) and Lineage; when the heir wallet rolls its next character after the death, roll_character takes parent and lineage and records the parent, so the epitaph wall can show lineages.

## Definition of done

- [ ] LiteSVM: an heir is named, the character dies, the heir's next roll carries the parent; NotDead and NotHeir refused
- [ ] docs/vectors/chain/heirs.json written from the tests

## Notes

- Builds against C6 M3 (contract) with LiteSVM alone, and writes docs/vectors/chain/heirs.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-161 (net, server) when both land (lead's integration check, T-184).
- Milestone M3. Owner decision 7 (2026-11-29): the heir is the owner's own wallet only (HEIRS_ANY_WALLET stays off on the server); the program still takes a key.
- Split from T-099 on 2026-11-29; the other half is T-161 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
