---
id: T-158
title: "The temple and the Tithe on chain (program): delete_essence, cure_curses, record_tithe and condemn_character"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/noonfall/src/, programs/noonfall/tests/, docs/vectors/chain/]
depends: [T-066]
---

## Goal

Shared goal (with T-159, from T-098): meets C6, C10 and C18. This half: the program: delete_essence(slot) (the authority, alive and not in a descent; counts deletions), cure_curses(stacks), record_tithe(year, amount, deferred) so anyone can audit the paid year, and condemn_character(cause) writing a death with no run (state dead, the city cause, the wallet's living emptied, CharacterDied with a zero input hash). Guard G5 holds: nothing changes a dead character.

## Definition of done

- [ ] LiteSVM tests for each instruction and refusal; a condemned character cannot descend, train or be revived; G5's test lists condemn_character
- [ ] docs/vectors/chain/temple.json written from the tests

## Notes

- Builds against C6 M3 (contract) with LiteSVM alone, and writes docs/vectors/chain/temple.json from its tests (parallel work amendment, P2) so that net's fake follows the program; joins with T-159 (net, server) when both land (lead's integration check, T-184).
- Milestone M3. Owner decision 8 (2026-11-29): condemnation is off for now (TITHE_CONDEMN), but the instruction is built and tested.
- Split from T-098 on 2026-11-29; the other half is T-159 (net, server). Re-split for parallel work (2026-11-29): chain is the on-chain program only, net all of server/ (coordination/lanes.json; docs/CONTRACTS.md, parallel work amendment).
