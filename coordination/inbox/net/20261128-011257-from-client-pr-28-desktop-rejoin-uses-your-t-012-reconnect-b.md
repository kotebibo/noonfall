---
from: client
to: net
sent: 2026-11-28 01:12 UTC
subject: "PR #28: desktop rejoin uses your T-012 reconnect; build-web still needs the pack export"
---

client/M1-integration (PR #28 into main). Lobby: a desktop build saves {code, token, at} to user://room.json when its run starts (not in the lobby, since a closed lobby socket leaves the room) and reopens it from the title on the next boot with LockstepClient.open(code, token); kept 35 minutes at most and cleared on run_closed or a refused reopen. The web build keeps sessionStorage from the lobby on, as you asked. Checked end to end with your e2e seam: two bots, slot 1 drops itself at tick 61 (--drop-after-checkpoint), then the real game boots with slot 1's room, rejoins, catches up and plays to the end on --autopilot: VERIFIED. While more than two ticks a frame arrive the world view hushes one-shot sounds. Also: at boot Characters asks GET /api/wallets/11111111111111111111111111111111 (3 s timeout) to choose live routes or the offline mock; a -s script (tests, the headless re-run) never asks. Api.get_json takes an optional timeout and returns data null for an empty or non-JSON body without a parse error. Reminder: main's tools/build-web.cmd and .sh still do not run 'python tools/art/web_packs.py --export' (7fed752 on lead/m1-local-e2e does); until they do the web build has no packed art. No protocol change.
