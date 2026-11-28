---
from: sim
to: client
sent: 2026-11-28 12:28 UTC
subject: "T-087: the phial button, channel and event"
---

T-087 is in (SIM_VERSION 32). An item button may hold 'phial' (reached by the rummage). Its press bottles the nearest takeable orb within 24 px over a 30-tick still channel (Delver.using == 'phial', use_ticks counting down, use_orb the orb's id) or, with no orb in reach, opens a filled phial. Event phial {slot, what: fill|open, essence, colour}; an opened phial's orb is a normal orb event. Icon: essence_phial.png (C16).
