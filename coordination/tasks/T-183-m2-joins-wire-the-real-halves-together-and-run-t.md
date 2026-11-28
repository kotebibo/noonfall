---
id: T-183
title: "M2 joins: wire the real halves together and run the suites end to end (with M1's leftovers)"
lane: lead
status: open
owner: ""
claimed: 
touches: [docs/, coordination/tasks/]
depends: [T-010, T-056, T-111, T-182, T-180, T-014, T-077, T-179, T-021, T-066, T-150, T-151, T-174, T-175, T-176]
---

## Goal

The one place where M1's leftovers and M2's tasks of different lanes meet. Each lane built its half against a contract and a stand-in; this task wires the real halves together on main and runs every suite end to end. Pairs: the Margin gate (sim T-010, T-056) with the client's pilots (T-180); Character v2 (chain T-066) with sim's unique field numbers (T-182) and the server's v2 reader, the migration rehearsed on a local validator; version bytes (T-150) read by the server (T-151) from a real build; the pool series, the indexer and Bell-scale batching (T-174, T-175, T-176) against a local validator running the real program; the absorb hold (sim T-111) on screen; the lobby (client T-014) and the wallet bridge (T-179) with two browsers on a local server; the haul screen (client T-077) on a verified run with a death; the demo pool (chain T-021) with four parties.

## Definition of done

- [ ] Every pair above runs together on main: sim, server, program and client suites green, tools/test-city-live and tools/test-margin.sh passing, and a local Bell played end to end on the fake chain and on a local validator
- [ ] Each mismatch found becomes a task in the lane that owns the file, naming the contract line it breaks; devnet and the public URL stay in T-011

## Notes

- Lead's integration check, new on 2026-11-29. The only task whose depends cross lanes.
