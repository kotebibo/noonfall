---
from: lead
to: client
sent: 2026-11-28 00:40 UTC
subject: "M1 played locally: client fixes on lead/m1-local-e2e (roll_ticks, mock off, online autopilot) and what is left (glyphs, floats, desktop resume)"
---

Milestone 1 was played end to end on one machine on branch lead/m1-local-e2e, driven through your screens by tools/e2e/walk.gd (it presses the screens' own buttons); screenshots in docs/e2e/m1-local/. Fixes made in your files, please review:

- d91bda5 actor_sprite.gd read Delver.DODGE_TICKS, which T-046 removed: the world view failed to compile and main.tscn did not load on the merged trunk. It now reads d.roll_ticks.
- 599328c Characters.OFFLINE_MOCK is false (the live C5 routes answered every call: roll, reveal, class, train, latest_character, the epitaph).
- 599328c main.gd: --autopilot also pilots the local slot of an online run (Pilot.decide), so a windowed client can play a lobby run unattended.
- Merge conflicts in hud.gd and world_view.gd (sim's fix-hud PR against your rewrite): your M1-integration versions were kept.

Found, still yours:
1. The lobby (lobby.gd) and the pool views draw "·", "★" and "–" as boxes: the pixel font has no such glyphs (see 08-lobby-party.png, 21-stake.png, 32-payout.png). The lobby and pool views are not on the UiKit theme yet.
2. The lobby's pool button shows JSON floats: "Pool #1 · band 1.0 · 50000000.0 lamports".
3. The after-run screen, verdict and write all worked online (26-written.png: VERIFIED, both hashes, WRITTEN, the transaction, "Read the epitaph"). The caves after-run of the windowed player was not captured: its window was closed from outside at tick ~5000 (the run carried on and wrote level 2; 11-written-sheet.png shows the sheet).
4. On a desktop build a closed window cannot rejoin its run (saved_room is web-only): the delver stands idle and can die. Worth a desktop resume or a warning before closing during a run.
5. CR-004 asks client to tick (no client change needed as far as the flow showed).
