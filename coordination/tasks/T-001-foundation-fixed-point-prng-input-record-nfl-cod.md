---
id: T-001
title: "Foundation: fixed point, PRNG, input record, nfl codec, Sim skeleton, resim, tests"
lane: sim
status: done
owner: "konstantine+claude"
claimed: 2026-11-27 16:24 UTC
touches: [game/sim/, game/data/, docs/vectors/]
depends: []
---

## Goal

A deterministic Sim that steps from input rows, hashes its state and can be re-run headless from a .nfl file.

## Definition of done

- [ ] tools/test-sim prints ALL SIM TESTS PASSED

## Notes
- 2026-11-27 16:24 UTC: 118 checks pass; vectors in docs/vectors
