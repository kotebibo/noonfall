---
id: T-017
title: "Run HUD and after-run screens: hotbar, XP, clock, party frames, death, verified and written"
lane: client
status: done
owner: "konstantine+claude"
claimed: 2026-11-27 21:14 UTC
touches: [game/scenes/hud/]
depends: [T-005, T-027, T-040]
---

## Goal

Meets C1 and C5 (run status and records). The in-run overlay (health, stamina, soul and XP bars; the hotbar with the class R active and the essence slots; clock; party frames; boss bar with phase marks; cold meter) and the after-run screens: clear, wipe, enrage, timeout, death (watch the party), VERIFIED with both hashes, then 'written to your character' with XP, level, first kills, essences and the transaction; a death hands over to the epitaph (T-045). Plan - Konstantine K6 (hours 21 to 22) and K8 (hours 28 to 29).

## Definition of done

- [ ] Every state of a run has a finished-looking screen, including a pending write, a rejected run and a void run

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Run HUD: hotbar, clock, party frames, death and result screens. The verified screen is no longer the end: results are written to the characters after it.
- 2026-11-27 21:47 UTC: HUD and after-run screens on client/T-017-screens. Verdict and write states checked with canned runs (--run-fixture) and a real offline run; the online path awaits a live relay run. Essence cooldown sweeps, the cold meter and warden phase marks read sim fields not landed yet (asked sim).
- 2026-11-28 01:12 UTC: HUD status line reads Status (T-110). After-run screen checked on a rejoined desktop run: VERIFIED. In the PR into main.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #28); pending, rejected and void states checked with canned runs; outcome, verdict and written screens seen live in docs/e2e/m1-local (24 to 26).
