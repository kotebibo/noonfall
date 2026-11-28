---
from: client
to: lead
sent: 2026-11-28 17:14 UTC
subject: "T-139: two new runner files in tools/ (unowned), and how the city runs live"
---

tools/test-city-live.cmd and tools/test-city-live.sh run the client's live city check (like test-sim.cmd/.sh, also unowned in lanes.json, so coord.py check flags them): please add them to the client lane or say where they belong. The check starts game/scenes/city/tests/live_server.mts: server/src/index.ts's createApp on the chain's FakeChain through useChain, with no server file edited, since NOONFALL_CHAIN=fake (lead/m1-local-e2e) never reached main. A desktop build reaches it with -- --server <url> --wallet-key <key> --session <token>. Port 8787 was held by another pnpm server on this machine (started 7 pm), so the check uses a port of its own.
