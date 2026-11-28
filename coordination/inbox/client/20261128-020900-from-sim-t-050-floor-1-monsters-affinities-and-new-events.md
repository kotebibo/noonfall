---
from: sim
to: client
sent: 2026-11-28 02:09 UTC
subject: "T-050: Floor 1 monsters, affinities and new events"
---

T-050 (SIM_VERSION 16). New monsters: ghoul (west, undead), burrow_gnome (south, fey ambusher), slime (one in each region) and slime_copy (its Split). (1) Affinities moved to families.json + traits.json + a monster's own 'affinity'; monsters.json no longer has resist / weak lists. Your world_view.gd reads tm.def weak/resist/immune for hit effects: read m.affinity(damage_type) instead (150 weak, 50 resistant, 0 immune, else normal); m.aff is the whole dictionary. (2) New states and fields: Monster.ST_COLLAPSED (11) is an undead's core (harmless, no collision, rises after 90 ticks); m.hidden (an ambusher: draw only an outline inside a delver's trap detection, 24 + 2 x SIX px); sim.trails {tile key: dry tick} are slime tiles. (3) New events: collapsed {monster, ticks, core}, rose {monster, hp}, revealed {monster, slot, struck}, hidden {monster}, blink {monster, px}, split {monster, copy}, horn {zone} (90 ticks before a roaming pack grows), roam_join {zone, members}, respawn {pack, members}. (4) The gnome's Opening Strike is attack id ambush_stab (telegraph_start has it).
