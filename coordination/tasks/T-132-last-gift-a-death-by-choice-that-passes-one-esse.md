---
id: T-132
title: "Last Gift: a death by choice that passes one essence to the wallet's next character at its roll"
lane: chain
status: done
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/, server/test/chain/, game/autoload/wallet.gd]
depends: [T-130, T-098, T-099]
---

## Goal

Meets C20 (the Last Gift) and C6 M4. last_gift(slot), signed by the owner and the authority: a living Barbarian not in a descent, of level 4 or more, with a Tithe year settled and none deferred, and a filled slot below LORD_ESSENCE_MIN; it creates the Gift at ['gift', asset] with the wallet's next index and writes the death with CAUSE_LAST_GIFT (65,283). roll_character takes the optional gift (the same wallet, the right index, unclaimed), writes the essence into slot 0 and sets the gift's child. The hook lastGiftTx, the wallet view's waiting gift, the roll built with it, and the death through onCharacterDied. Wallet autoload: last_gift.

## Definition of done

- [ ] LiteSVM: the whole path and each refusal; a gift skipped by the next roll is lost
- [ ] G5's test extended: last_gift is a writer of a death

## Notes

Milestone M4. Design: Barbarians (Last Gift), Death and Inheritance, C20.
- 2026-11-28 22:49 UTC: split into T-166 (chain, program) and T-167 (net, server); the Wallet autoload's last_gift moved to client T-137
