---
id: T-185
title: "M4 joins: wire the real halves together and run the suites end to end"
lane: lead
status: open
owner: ""
claimed: 
touches: [docs/, coordination/tasks/]
depends: [T-115, T-116, T-119, T-120, T-122, T-123, T-124, T-125, T-126, T-162, T-163, T-164, T-165, T-166, T-167, T-168, T-169, T-170, T-171, T-135, T-136, T-137, T-181]
---

## Goal

The one place where M4's tasks of different lanes meet: wire the real halves together and run the suites end to end. Pairs: the deal v2 in three ports (chain T-164, net T-165, sim T-124) on docs/vectors/chain/deal_v2.json; bloodlines, the Last Gift, record_descent v3 and the lords (T-162 to T-170 with T-163 to T-171) with the race halls; the four rifts, the lords and the war camp on screen (client T-135, T-136) from logs recorded on the sim as it lands (T-115, T-116, T-119, T-120, T-122); the race mechanics (sim T-123 to T-125) with their screens and the Wallet's open_bloodline, set_heart and last_gift (client T-137); the M4 pilots (T-181) with the M4 Margin Rule (sim T-126).

## Definition of done

- [ ] Every pair runs together on main: suites green, deal_v2.json passed by deal.rs, deal.ts and deal.gd, each race hall's flow against a server on a local validator, every M4 event drawn or heard from a recorded log, and the band I Margin Rule passing with M4's content
- [ ] Each mismatch becomes a task in the owning lane, naming the contract line it breaks

## Notes

- Lead's integration check, new on 2026-11-29. The only task whose depends cross lanes.
