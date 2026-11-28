---
id: T-098
title: "The temple and the Tithe on chain: delete_essence, record_tithe and condemn_character"
lane: chain
status: done
owner: ""
claimed: 
touches: [programs/noonfall/src/, server/src/chain/hooks.ts, server/test/chain/]
depends: [T-066, T-079]
---

## Goal

Meets C6, C10 and C18. delete_essence(slot) (the authority, the character alive and not in a descent) empties a slot and counts deletions (a floor-lord essence refused); record_tithe(year) writes the paid year so anyone can audit it; condemn_character(cause) (the authority) writes a death with no run: state dead, the Tithe's hazard cause code (32,768 + n, C10), the wallet's living emptied, CharacterDied with an empty input hash. Guard G5 holds: nothing changes a dead character.

## Definition of done

- [ ] LiteSVM tests for each instruction and refusal; a condemned character cannot descend, train or be revived
- [ ] Hooks deleteEssence, recordTithe and condemn are ready for the net lane's services

## Notes

Milestone M3. Design: The Tithe, Essence Deletion and Exchange, Never Sold (G5).
- Review sweep (lead), acceptance left from client T-105 and T-108: a temple deletion works end to end (tools/test-city-live.cmd stops listing temple/delete as waiting), and a character's Tithe can be followed to condemnation on chain.
- 2026-11-28 22:49 UTC: split into T-158 (chain, program) and T-159 (net, server)
