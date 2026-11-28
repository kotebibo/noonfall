---
id: T-166
title: "Last Gift (program): last_gift, the Gift account and the roll's gift"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, programs/noonfall/tests/, docs/vectors/chain/]
depends: [T-162, T-158, T-160]
---

## Goal

Shared goal (with T-167, from T-132): meets C20 (the Last Gift) and C6 M4. This half: the program: last_gift(slot), signed by the owner and the authority, for a living Barbarian not in a descent, of level 4 or more, with a Tithe year settled and none deferred, and a filled slot below LORD_ESSENCE_MIN; it creates the Gift at ['gift', asset] with the wallet's next index and writes the death with CAUSE_LAST_GIFT (65,283). roll_character takes the optional gift (the same wallet, the right index, unclaimed), writes the essence into slot 0 and sets the gift's child.

## Definition of done

- [ ] LiteSVM: the whole path and each refusal; a gift skipped by the next roll is lost
- [ ] G5's test extended (last_gift is a writer of a death); docs/vectors/chain/gift.json written from the tests

## Notes

- Builds against C6 M4 and C20 (contract) with LiteSVM alone, and writes docs/vectors/chain/gift.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-167 (net, server) when both land (lead's integration check, T-185).
- Milestone M4. Owner decision 9: the Last Gift as a chosen death is allowed.
- Split from T-132 on 2026-11-29; the other half is T-167 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment). The Wallet autoload's last_gift moved to client T-137.
