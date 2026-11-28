---
id: T-102
title: "Dunmarrow: the ward map, the facility panels and the bank"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 03:34 UTC
touches: [game/scenes/city/, game/scenes/main/]
depends: [T-090, T-079]
---

## Goal

The city between Bells as menu pages (City Facilities: one page per ward, one panel per facility; the walkable plaza comes later): the Gatewards, the Scales and Greenward with the panels M3 serves, the next Bell always in view, the character card with its balance and Tithe line; the bank panel with the vault's shards and slots, the heirloom seal and the heir.

## Definition of done

- [ ] From the haul screen a player walks the city and returns to the gate with no dead end; every panel handles the server's refusals

## Notes

Milestone M3. Design: Dunmarrow, City Facilities. Art: city interface from the art pipeline.

## Client status (2026-11-28, Konstantine+claude)

Built on the stand-in, ready for review: `game/scenes/city/` (CityScreen: the Dunmarrow map, ward pages, facility panels, the top bar with the Bell, the gate, the balance and the year, and the character card with its balance, Tithe line, heir and board), `bank_panel.gd` (the vault and its slots, ten more slots, the heir, the heirloom seal, the purse, estates with redemption, the finder's Keep or Return), reached from the title ("Dunmarrow, between Bells") and from the haul screen ("Dunmarrow"), and back to the gate (the lobby), the character screen or the title. `game/autoload/city_service.gd` (CityService) calls the real routes when `GET /api/city/prices` answers and otherwise `city_mock.gd` (CityMock), an in-memory server that follows C14 to C19; every city screen then says OFFLINE MOCK. `scenes/city/tests/city_checks.gd` checks the stand-in against the contracts' worked examples.

Waits on: net T-088 (the ledger and `GET shards`), T-089 (`GET city`, `GET /api/city/prices`), T-090 (vault slots, the heirloom, finds, inheritance and redemption); chain T-099 (the heir route and `name_heir`) and T-095 (the purse and its transfer). Nothing else changes when they land: CityService switches to them at boot.
- 2026-11-28 04:31 UTC: On the stand-in: city screen, ward map and pages, bank panel; waits on net T-088/T-089/T-090 and chain T-095/T-099 routes
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #53); T-139 (PR #69) walked every city screen and refusal on the live routes (tools/test-city-live.cmd).
