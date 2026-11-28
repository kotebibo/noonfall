---
id: T-099
title: "Heirs on chain: name_heir and the parent link on the heir's next roll"
lane: chain
status: done
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/hooks.ts, server/test/chain/]
depends: [T-066]
---

## Goal

Meets C10 and C19. name_heir(heir wallet) (the owner signs, the character alive) writes the heir into the character's reserved bytes, effective at the next Bell; when the heir wallet rolls its next character after the death, the new character records its parent asset, so the epitaph wall can show lineages. The vault itself stays off chain (T-090). By default the heir is the owner's own wallet.

## Definition of done

- [ ] LiteSVM: an heir is named, the character dies, the heir's next roll carries the parent
- [ ] The character view shows parent and heir

## Notes

Milestone M3. Design: Death and Inheritance, Character Records. Owner: may the heir be another wallet.
- 2026-11-28 22:49 UTC: split into T-160 (chain, program) and T-161 (net, server)
