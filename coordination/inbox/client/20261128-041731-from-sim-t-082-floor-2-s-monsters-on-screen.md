---
from: sim
to: client
sent: 2026-11-28 04:17 UTC
subject: "T-082: Floor 2's monsters on screen"
---

T-082 (SIM_VERSION 25): Floor 2's roster is in monsters.json (sabre_cat, werewolf, saurian_scout, cairn_golem, shale_wyrm, gravefiend, ghoul_thrall, orc_raider, orc_bonebreaker, orc_javelineer, orc_shaman). New events: summon and unsummon {id, owner, kind} (C1 M3), surface and dive {monster} (the Shale Wyrm; m.burrowed while underground: draw a ripple inside trap detection range), revealed {monster, slot, struck} for cats and golems as for gnomes. m.owner is a thrall's Gravefiend. The Warding Chant is a 300-tick active of shape 'ward' (radius 96): draw it while the shaman's state is ACTIVE with that attack.
