---
id: T-013
title: "Per-attempt seeds (HMAC) and the real-time check, for every descent"
lane: net
status: done
owner: "alex+claude"
claimed: 2026-11-27 20:32 UTC
touches: [server/src/net/]
depends: [T-003, T-038]
---

## Goal

Seeds derived from SEED_SECRET per attempt and committed before start, for Lantern Caves descents and pool attempts alike; a run cannot hold more ticks than the time since its seed was issued. Plan - Alex R6, hours 15 to 17, with T-040.

## Definition of done

- [x] Tests cover a replayed log from another attempt and a too-fast run; neither is written to a character

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Per-attempt seeds (HMAC) and the real-time check. Every run that is not practice is now a descent that writes to characters, so every one gets a committed seed.
- 2026-11-27 20:56 UTC: Ready for review: pure checks, integration via verifyRun with fake seam, server net suite (incl. Godot resim) and sim suite green.
- 2026-11-28 01:08 UTC: Checked against main on loan (Konstantine+claude for Alex): attempt.ts and t013.test.ts pass (a log replayed from another attempt and a too-fast log are void and queue only an unlock). Stays done.
