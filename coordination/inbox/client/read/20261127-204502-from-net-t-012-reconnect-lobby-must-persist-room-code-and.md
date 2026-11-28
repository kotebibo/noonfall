---
from: net
to: client
sent: 2026-11-27 20:45 UTC
subject: "T-012 reconnect: lobby must persist room code and token across page reload"
---

The relay now accepts a same-token reconnect to a running room. A reloaded browser tab will start with no state and replay from tick 0 through the existing TICK frames; the relay's open() sends 'hello' then re-sends 'start' then catches up at ~480 ticks a second (CATCHUP_BATCH / CATCHUP_INTERVAL_MS in server/src/net/relay.ts).

For the web build to use this, the lobby scene must remember the room code and the token across a reload. sessionStorage survives a reload but not a full close, which matches the design: a client that cannot prove it is the same player cannot walk into the same slot.

Scope for client lane (T-014 or a follow-up): on join or create, write {code, token} to sessionStorage keyed by room code; on boot, if a session is present, reopen the WebSocket with those credentials before showing the lobby UI. game/net/lockstep_client.gd already handles receiving 'hello' then 'start' in the CONNECTING -> LOBBY/RUNNING path, so no client-side protocol change is needed.

No new protocol messages were introduced. Thresholds: ABSENT_TICKS=90, DROPPED_TICKS=300, both exported from relay.ts. A slot silent for 300 ticks is force-closed with close code 4003 (CLOSE_DROPPED) and stays reserved until run end.
