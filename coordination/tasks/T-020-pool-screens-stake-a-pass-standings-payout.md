---
id: T-020
title: "Pool screens with own characters: stake, standings, payout"
lane: chain
status: done
owner: "alex+claude"
claimed: 2026-11-27 20:37 UTC
touches: [game/scenes/pool/]
depends: [T-018, T-019]
---

## Goal

Meets C5 (pool routes with entryLevel, levelCap and bestGrade). The three screens of the rift pass flow, reading the server's pool API: stake with each member's character card and a plain refusal wherever the program would refuse (level 1: the Lantern Caves first; an essence rated above grade 7; dead or locked); standings with BOT rows; payout with Explorer links. LOAN: worked by Alex on a chain/ branch (Plan - Alex R7, hours 24 to 26), reviewed by Nutsa.

## Definition of done

- [ ] A party stakes with its own characters, plays, and sees its payout with an explorer link; a level-1 character is told why it cannot stake

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Pool screens: stake a pass, standings, payout. Entrants bring their own characters; loaned to Alex.
- 2026-11-27 21:10 UTC: Stake-band validation, standings and the payout receipt UI are integrated. A live payout needs T-018/T-035.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #7 and the M1 integration); stake, standings and payout seen locally in docs/e2e/m1-local (21, 22, 30 to 32). Only the devnet payout with an explorer link is left: moved to T-011.
