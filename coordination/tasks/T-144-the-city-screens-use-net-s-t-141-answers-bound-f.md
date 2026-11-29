---
id: T-144
title: "The city screens use net's T-141 answers: bound, finds by name, the real audit"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 22:23 UTC
touches: [game/scenes/city/, game/autoload/city_service.gd]
depends: []
---

## Goal

Net's T-141 (PR #95) answered the six T-139 asks. tools/test-city-live.cmd now checks the Assay pieces (582 checks pass), but three of its notes to net are hard-coded and still print: 'budgetAudit still passes every sheet', 'the city state has no bound' and 'a find names its dead by asset only'. The screens still use the fallbacks: the class start's stacks for bound, and A GOOD PIECE from an address for a find. Read bound, the find's name and its piece from the city state, check the server's audit code against GearAudit's preview on a refused loadout, give CityMock bound (city_live_checks.gd line 775 asserts it has none), and replace the three notes with live checks.

## Definition of done

- [ ] tools/test-city-live.cmd prints none of the three notes and checks bound, the find's name and piece, and the audit code live; the bank shows the dead's name

## Notes
- 2026-11-29 (lead, re-split for parallel work): T-141 (net) is done; the checks run against the live server on the fake chain.
- 2026-11-29 02:45 UTC: On client/m4-screens (PR with T-014): the screens read the server's bound, the find's name and its piece row; CityMock answers the same; the equipment page previews the audit at band V as the server checks it, with a line for a band I pool; tools/test-city-live.cmd prints none of the three notes and checks bound against the class start, the find's name against the dead one's chain view and its piece, and the band V preview against the server's answers. It also runs the M3 program build on the fake now (net T-159, T-161), so the temple's deletion, heirs and the surrender are checked as built.
