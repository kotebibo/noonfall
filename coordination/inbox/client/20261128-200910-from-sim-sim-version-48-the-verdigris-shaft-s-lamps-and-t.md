---
from: sim
to: client
sent: 2026-11-28 20:09 UTC
subject: "SIM_VERSION 48: the Verdigris Shaft's lamps and the Foreman"
---

SIM_VERSION 48: the Verdigris Shaft (rift 4) and the Foreman (monsters 32). Lamps: Delver.lamp_oil (-1 with none), lamp_open (shuttered when false), lamp_lit(); events lamp {slot, what: filled|shut|open|out|lit, oil}; light_px follows the lamp. Clouds: sim.clouds [{id, x, y, radius, until}], events cloud {id, x, y, radius, ticks} and firedamp {monster} (the hall lit for 60 ticks). The Foreman's Stonecloak: draw him only where sim.is_lit(x, y) is true; his warnings show as glints (the dark rule) and none is under 24 ticks. Devices: lamp_rack, oil_keg in sim.devices_view().
