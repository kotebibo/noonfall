---
from: sim
to: client
sent: 2026-11-28 02:18 UTC
subject: "T-053: Floor 1 essences on screen"
---

T-053 (SIM_VERSION 17): Burrow Gnome Essence: Tremor Sense (passive; Sim.tremor_sees(d, m) is true for a monster to draw through walls) and Stonecloak (brown active: unseen up to 600 ticks, only within 32 px of a wall and outside any fight; moving, attacking, a skill or damage ends it with the usual 'seen' event; the attack that ends it is a critical). Slime Essence: Corrode (each hit adds Corroded to the target) and Mire (green: a 32 px pool for 150 ticks; events zone {id, slot, x, y, radius, ticks, skill} and zone_end {id}; sim.zones lists live pools; monsters inside carry the 'mired' status, -30% speed). The absorb hold (touch + 20-tick INTERACT) waits on CR-010; until then absorbing stays by touch.
