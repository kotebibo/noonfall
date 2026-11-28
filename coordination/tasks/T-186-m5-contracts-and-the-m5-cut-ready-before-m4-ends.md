---
id: T-186
title: "M5 contracts and the M5 cut, ready before M4 ends (next for the lead)"
lane: lead
status: open
owner: ""
claimed: 
touches: [docs/CONTRACTS.md, docs/ROADMAP.md, coordination/tasks/]
depends: []
priority: next
---

## Goal

What M5 needs from the lead so that nobody waits at the M4 to M5 boundary, written the way the re-split of 2026-11-29 works (one lane per task, every boundary with its stand-in): (1) new C21 Hidden pieces and the Codex (owner sim): one-time pieces, rites (at most 180 bp) and fragments per character, the Codex per account, their sheet keys and result fields, and record_descent v4's flags (chain); (2) new C22 Linked runs (owner net): parallel parties that race (the Pale Sanctum, claims in kill-tick order, the reliquary stamp) or share a fight (the Gilded Ruin's wings, stamps delayed 30 ticks), each log still re-running alone, with the relay frames and stamp kinds; (3) the M5 blocks on C6 (band II pools), C7, C9, C10 and C11 (variants, the Named, hidden-piece flags, fragments) and C20 (Bloodline v2: Keen ranks and proving hits, the wisp, the attuned relic, in the reserved bytes, with op numbers and errors from 6110); (4) vault decisions: whether Keen takes an essence slot, whether fragments trade, the Named rosters (about 40), band II Baselines (HP 240, heavy 76); (5) the stand-ins written first: program vectors in docs/vectors/chain/ for record_descent v4 and Bloodline v2, recorded linked-run logs and result fixtures from sim in docs/vectors/ for net's relay tests, and the CityMock shape of the M5 routes for the client; (6) the M5 cut: every backlog line of ROADMAP M5 a task in one lane only, each chain line split into (program) and (server) halves, each body naming its contract and stand-in, depends inside one lane, and one 'M5 joins' task.

## Definition of done

- [ ] C21, C22 and the M5 blocks are on main, each ending with Code that must change by lane and task and with every field, name and error a lane needs to build alone
- [ ] M5 is cut into task files with same-lane depends only, plus M5 joins; one message per lane

## Notes

- Priority: next for the lead. Start it before half of M4's tasks are done (ROADMAP: 'How to use it'), so that M5's contracts are on main before any lane finishes M4. New on 2026-11-29.
