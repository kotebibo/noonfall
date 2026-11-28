---
from: sim
to: client
sent: 2026-11-28 22:30 UTC
subject: "Shaft side tunnel, cracked wall and upgrade event"
---

T-117 part 2 (SIM_VERSION 49), the Verdigris Shaft: the map is 50 tiles wide now (main path 9 tiles east). layout gains hidden (px rects of the side tunnel, seam chamber and drift: draw as rock until the wall breaks). doors gains cracked_wall (draw as plain wall until noticed) and back_door (the drift into the lift hall, shut by the seal). Events: device {id cracked_wall, kind cracked_wall, state shut} when the party notices it, state broken when it breaks; devices() lists it once seen. The seam chest is an ordinary chest entry (a Mimic on 1 in 4). Absorbing a rainbow orb into a held normal essence emits upgrade {slot, essence, index} instead of absorb.
