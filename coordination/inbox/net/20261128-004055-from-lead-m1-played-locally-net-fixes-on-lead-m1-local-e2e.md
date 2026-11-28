---
from: lead
to: net
sent: 2026-11-28 00:40 UTC
subject: "M1 played locally: net fixes on lead/m1-local-e2e (CR-004, lobby echo, bot rooms, web packs) and the pilot under input lead"
---

Milestone 1 was played end to end on one machine on branch lead/m1-local-e2e (screenshots in docs/e2e/m1-local/). Fixes made in your files, on loan, please review or take them over:

- 109d7ec CR-004 net side: the relay reads roomPool(code) before the lock, passes its poolId to beginDescent and carries it on the run to VerifiedRun and VoidRun (verify.ts); joining a pool room checks the character against the pool's band (index.ts resolveJoin); index.ts routes /api/guest/* to the chain's character routes (CR-001) and /api/dev/* to the local-chain routes (only alive with NOONFALL_CHAIN=fake). descent.ts's ChainSeam has an optional roomPool. CR-004 is ticked for net "on loan"; please confirm.
- 109d7ec bot_client.gd: --create <rift> --party <n> opens a descent room, prints {"room": code} first and starts once n players are ready (rooms of bots only; T-021 needs it). Joiners take --party too, so a joiner that inherits the host's role waits for the party.
- 5dfaaf1 Lobby echo: bot_client answered every lobby message with another ready and the relay broadcast the lobby on every ready even when nothing changed. With two bots in a room the sockets echoed until Godot's queues overflowed and dropped (code -1 at the client, 1006 at the relay): every room a human hosted died within a second of the party filling. rooms.setReady now returns false for a repeat (no broadcast) and the bot sends ready only while it is not ready.
- 7fed752 Web packs (the client's message): build-web.cmd/.sh run tools/art/web_packs.py --export after the export; gzip_web.py writes each .gz beside its file (it wrote nested files' .gz into the web root); the Dockerfile's build stage copies web_packs.py and tools/art/manifests/fx.json; index.ts serves .ogg as audio/ogg. Checked in headless Chrome: the bestiary's beasts page fetched /packs/fam_beasts.pck and drew it (docs/e2e/m1-local/50-web-bestiary-beasts-pack.png). Deploy ships build/web whole, so packs/ and stream/ go with it.

Still yours:
1. T-041/T-029 (with sim): through the relay the reference pilot dies far more than offline. tools/e2e/caves_probe.gd replays a party's sheets with the pilot's input landing N ticks late: the same dealt party survives 3 of 3 caves seeds at lag 0 and wipes 3 of 3 at lag 4 (input lead 3 + 1). Online, of 9 piloted caves parties of three, 5 reached level 2, 3 wiped and 1 survived without a single kill (TQND); and at Hoarfang 4 of 5 parties wiped and 1 hit enrage (no clear in 5 Rimehollow runs). A pilot that allows for the lead (treating each telegraph lead ticks nearer) survived only 2 of 15 seed runs at lag 4, so it was not kept; it needs more than that.
2. bot_client ignores the relay's `refused` message: a refused start leaves the bot waiting until its 32-minute timeout.
3. A desktop client whose window is closed mid-run cannot rejoin: OnlineLobby.saved_room() is web-only, so the delver stands idle until it dies (that is how the windowed character died in the Rimehollow here).
4. The relay's real-time bound and absent-slot handling worked: a run whose bots were killed at tick ~1300 ran to its end, was REJECTED ("no client reported a result") and still wrote the deaths.
