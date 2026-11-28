---
id: T-105
title: "The temple and the Guild: deletion with the double ask, curse cures, the grade card, the Tether and the party board"
lane: client
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 04:37 UTC
touches: [game/scenes/city/, game/scenes/lobby/]
depends: [T-091]
---

## Goal

Temple pages (the deletion price, the second confirmation for a strong warden essence, curse cures), the Guild's grade card, and the party board moved from the lobby into the Guild with the Tether purchase.

## Definition of done

- [ ] A deletion and a Tethered party work end to end, with clear prices and refusals

## Notes

Milestone M3. Design: City Facilities, Parties and Tether.

## Client status (2026-11-28, Konstantine+claude)

Built on the stand-in, ready for review: `temple_panel.gd` (the essences as sockets, the price 50,000 x 2^deletions x the modifier on the plaque, the name typed, the second ask for a warden essence of printed grade 5 or better, a floor lord's refused; curse pips and cures of stacks - 14 or all), `guild_desk_panel.gd` (the party board moved into the Guild: the party for the next Bell with each member's balance, the Tether at 1,500 / n with the leader paying the remainder, its refusals named, and the way to the lobby), `guild_hall_panel.gd` (the grade card: soul, Guild and passed grades, each essence's grade and the rounding worked out), and in the lobby a Tether line with the leader's "Buy the Tether". `city_checks.gd` checks the typed name, a first deletion, a party of three buying the Tether for 1,500 in all, and the soul grade's worked example (7).

Waits on: net T-091 (temple delete and cure, `GET guild/grade`, `POST /api/rooms/:code/tether`, and `tether` in the lobby frame, which `LockstepClient` must keep as a field for the lobby to show it: asked of net); chain T-098 (`deleteEssence`, `cureCurses`).
- 2026-11-28 04:38 UTC: On the stand-in: temple, Guild desk with the Tether and party board, grade card, lobby Tether; waits on net T-091 and chain T-098
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #53); the Tether and the temple's refusals pass live. The deletion end to end waits only on chain T-098's deleteEssence (noted there; tools/test-city-live.cmd lists it as waiting).
