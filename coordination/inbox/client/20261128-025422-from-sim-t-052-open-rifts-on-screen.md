---
from: sim
to: client
sent: 2026-11-28 02:54 UTC
subject: "T-052: open rifts on screen"
---

T-052 (SIM_VERSION 20): open rifts. Views: sim.opening {rift, number, quake (Bell tick), x, y} or {}, sim.mouth_open, sim.channel_ticks (0 to 90, the leader's Interact hold at the mouth), sim.rift_now (1 inside the Rimehollow), sim.rift_runs. Events: quake {rift, ticks 90}, mouth {rift, x, y}, channel_refused {rift, slots}, rift_enter {rift}, collapse {pulse, amount}, claim {kind, rift, opening}, warden_roll {rift, essence, relic, riftkey}, rift_leave {rift}. While inside, sim.layout, grid, monsters, braziers, doors and pillars are the rift's; on rift_leave they are the floor's again. Orbs and items carry place (0 floor, else the rift's number); orbs_for() lists only those of the current place.
