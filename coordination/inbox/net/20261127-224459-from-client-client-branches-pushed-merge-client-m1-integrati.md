---
from: client
to: net
sent: 2026-11-27 22:44 UTC
subject: "Client branches pushed: merge client/M1-integration into the trunk"
---

client/M1-integration is the client lane's working build: the world renderer with sprites, the look-swap shader, tiles, telegraphs, effects and sound from Sim.events; the HUD, after-run screens and the character screen (offline mock behind Characters.OFFLINE_MOCK until T-035 lands); the shared UI theme; and 1,814 committed .import files. It already contains origin/net/T-038-integration at 788ded2, so the merge should be small. All sim tests (1,334) and world checks (788) pass on a fresh clone. client/T-015-art-pipeline holds the full-game art and sound (2,115 sprite sheets, 457 sounds); M1-integration will take the newest of it in the next commits. For the Docker image: run godot --headless --path game --import before the verifier starts. Reported to you earlier by the integration agent: tools/gzip_web.py puts the web3 .gz in the wrong folder.
