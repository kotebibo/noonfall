---
id: T-108
title: "The calendar, the Tithe and the epitaph wall"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 04:41 UTC
touches: [game/scenes/city/, game/scenes/]
depends: [T-092, T-069]
---

## Goal

The character's year and the Bells left to the Tithe on its card, the Tithe desk with grace warnings, the condemned character's epitaph, and the epitaph wall (the Noon Wall) from GET /api/epitaphs.

## Definition of done

- [ ] A character's Tithe can be followed from its first Bell to payment or to condemnation

## Notes

Milestone M3. Design: The Tithe, Character Records.

## Client status (2026-11-28, Konstantine+claude)

Built on the stand-in, ready for review: the year, the month and the Bells left to the Tithe on the city's top bar and character card (red with the debt and its grace once due); `tithe_panel.gd`, the Guild's Tithe desk (the twelve months with the Tithe's mark, the year's amount by race, earned against marked, the debt with its two grace pips and what each grace Bell means, payment, a Beastfolk's or an Elf's deferral, the settled years with their `record_tithe` signatures, what condemnation does while the owner's switch is off and on, and a surrender with the name typed); `wall_panel.gd`, the Noon Wall from `GET /api/epitaphs` (by level then recency, the cause named: the Hollow's monster, the Tithe, a surrender; tick and input hash; an heir's arrow where a dead character's heir rolled the next); and the character screen's epitaph naming a condemnation (65,281) or a surrender (65,282). On the stand-in "Mock: play a Bell" settles one Bell at a time, so a character's Tithe can be followed from its first Bell through grace to payment, or with the mock's TITHE_CONDEMN switch on, to condemnation, the Noon Wall and the epitaph. `city_checks.gd` checks the Tithe table, C18's worked grace (52,800 at Bell 13, paid at Bell 14 with 600 left), the bar while the switch is off and condemnation while it is on.

Waits on: net T-092 (`GET tithe`, `POST tithe/pay`, `POST tithe/defer`, the due year and grace at settlement); chain T-069 (`GET /api/epitaphs`), T-098 (`record_tithe`, `condemn_character`, the surrender route). Lineage on the wall needs an epitaph's `parent` (or the heir's) in the epitaph rows: C5 M2 does not list it, so the wall shows arrows only where the rows carry `parent`.
- 2026-11-28 04:44 UTC: On the stand-in: calendar on the card, the Tithe desk, the Noon Wall, condemned and surrendered epitaphs; waits on net T-092, chain T-069/T-098
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #53); the Tithe desk passes live. Condemnation on chain and the Noon Wall's live rows are chain T-098's and T-069's (noted there).
