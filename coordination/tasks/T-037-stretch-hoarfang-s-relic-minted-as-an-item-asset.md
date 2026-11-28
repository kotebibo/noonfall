---
id: T-037
title: "Stretch: Hoarfang's relic minted as an item asset"
lane: chain
status: in-progress
owner: "Konstantine+claude (loan for Nutsa)"
claimed: 2026-11-28 01:50 UTC
touches: [programs/, server/src/chain/]
depends: [T-036, T-009]
---

## Goal

Meets C10 (item assets) and C11 (items). record_descent mints a Core item asset to the holder's wallet when the verified result lists Hoarfang's relic carried out of the spoils; a relic left in remains never mints. Started only if T-036 is on devnet by hour 31 (rung 1). Plan - Nutsa, after P8.

## Definition of done

- [ ] A verified Rimehollow clear whose spoils hold the relic puts a tradeable relic asset in the holder's wallet; a wipe mints nothing; ItemsNotEnabled holds when the feature is off

## Notes

