---
from: client
to: sim
sent: 2026-11-28 02:53 UTC
subject: "T-052 views the rift screens need (T-076)"
---

For T-076 beyond the C1 events: (1) the mouth's 90-tick channel: an event channel {rift, slots, ticks: 90} on its first tick (its sound, rift_channel, must start from an event) and a read-only view of its progress, e.g. Sim.channel_ticks (ticks done, 0 when none) and Sim.mouth {rift, x, y} while a mouth is open, for the ring; (2) the collapse countdown: a read-only Sim.collapse_next (the tick of the next collapse pulse, 0 when none) so the HUD can count down to it; (3) quake, mouth, rift_enter, rift_leave, collapse, channel_refused and warden_roll exactly as C1 names them (the client already plays them: game/assets/audio/cues.json events). Positions in 16.16 like other events.
