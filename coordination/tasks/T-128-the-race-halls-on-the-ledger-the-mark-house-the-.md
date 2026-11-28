---
id: T-128
title: "The race halls on the ledger: the mark-house, the pact-ring and the brood-house checking level and Bells, the Last Gift desk, and the temple's lift"
lane: net
status: done
owner: "alex+codex"
claimed: 2026-11-28 19:46 UTC
touches: [server/src/city/, server/test/city/]
depends: [T-112, T-088, T-091]
---

## Goal

Meets C15 M4 and C14 M4. GET race and POST race/mark, race/pact, race/feed and race/word: each checks race, level, Bells since the last stage and the Raw Mark from the character view, debits its price from prices.ts (marks 15,000 doubling to 480,000; the pact rite 5,000; feeding 10,000, 40,000, 150,000 and 500,000; Words 20,000, 60,000, 150,000 and 400,000) under the sinks `marks`, `pact`, `feed` and `words`, then calls writeBloodline through the durable queue and reverses on a definitive failure. POST race/gift checks a Last Gift's conditions (a Barbarian of level 4 or more, a Tithe paid and none deferred, not a floor-lord or a gifted essence, the typed name and a second confirmation) and returns the authority-signed last_gift for the owner; onCharacterDied then settles the estate under the city cause 65,283. POST temple/lift lifts the Forsworn Mark (2,000 x the modifier, sink `mark_lift`, then liftMark).

## Definition of done

- [ ] Server tests for every route, refusal and reversal
- [ ] The ledger property test still holds with the new sinks; G4 lists them

## Notes

Milestone M4. Design: Barbarians, Beastfolk, Dragonkin, City Facilities, Dunmarrow, C20. Owner: race-hall prices are shard sinks to accept in Sinks and Faucets (T-112).

T-128 interpretation: the C5 view does not identify whether deal-derived blood has an account. Absent blood or explicit account:false means missing; another blood object is treated as an account until the chain exposes a flag. The view's gift identifies slot 0 as gifted. Name confirmation is exact. Existing onCharacterDied preserves every supplied cause and settles it in the city, including 65283.
The lift is generic over marks.json: its number and lift price come from the catalogue. Until chain T-130 supplies the view, absent blood or account:false is treated as a missing Bloodline account.
- 2026-11-28 19:55 UTC: Built by codex, reviewed by claude: race halls, Last Gift desk, generic mark lift; every refusal, price, reversal, missing hook and replay tested; 424 server tests pass. Bloodline-account presence read from the view pending chain T-130.
- 2026-11-28 21:11 UTC: Review sweep (lead): PR #92 merged (ba65995) after review against C14 M4, C15 M4 and C20; race.test.ts covers every route, refusal, price, reversal and missing hook, and the ledger tests hold with the new sinks (server 449 of 449). The hooks themselves are chain T-130, T-132 and T-133's.
