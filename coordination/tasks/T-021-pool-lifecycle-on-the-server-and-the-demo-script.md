---
id: T-021
title: "Demo scripts: a stock of level-2 bot characters, funding, rival parties and reset"
lane: chain
status: in-progress
owner: "Konstantine+claude (loan for Nutsa)"
claimed: 2026-11-28 01:08 UTC
touches: [server/scripts/]
depends: [T-018, T-041, T-028]
---

## Goal

Meets C5 and C6. demo-bots.ts keeps at least 12 living level-2 bot characters (funded keypairs that roll, are revealed, choose a class and play one verified Lantern Caves descent with the pilot bot of T-041), because a fresh character cannot enter a band I pool; demo-fund.ts; demo-parties.ts --party-size 3 --entry 50000000 --closes-in 1035 creates the pool, stakes three bot parties from the stock and starts their runs; demo-reset.ts. Nothing bypasses the relay, the re-run or record_descent. The pool lifecycle half moved to T-018. Plan - Nutsa P9, hours 32 to 34.

## Definition of done

- [ ] One command leaves a pool with four parties (three bot parties from the stock) that settles and pays; dead bot characters are replaced on the next stock run

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Pool lifecycle on the server and the demo script with rival parties. Bots now need characters that earned level 2; the lifecycle half went to T-018.
