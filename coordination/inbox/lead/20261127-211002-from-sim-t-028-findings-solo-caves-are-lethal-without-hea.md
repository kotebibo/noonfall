---
from: sim
to: lead
sent: 2026-11-27 21:10 UTC
subject: "T-028 findings: solo caves are lethal without healing; the walk example needs the zone seed"
---

1. Solo difficulty. The fighting Pilot (it rolls out of every heavy hit) dies in the second or third room of the Lantern Caves on all 10 seeds I tried, Baseline Vanguard included. Nothing heals in the slice: every Baseline has REG 0, draughts and rations are not in, and nothing regenerates health out of combat. A solo delver must avoid almost every light hit across 12 monsters (2 + 3 + 3 + 4 by room). That may be the intent (Party Roles: solo is 'never comfortable'; M3 needs the flawless pilot), but a new level-1 player will meet it in the first ten minutes of the demo. If it is too hard, the levers are canon numbers: a REG floor, the chest's ration, or smaller solo packs. I changed none of them.
2. Seeded Generation's worked example (393,364,202 % 4 = 2, and so on) is drawn from the zone seed SHA-256(SHA-256(bell + 'floor:1') + 'zone:north'), not from the bell seed. The slice seeds the streams from the run seed directly, as that note's slice section says. The sim reproduces the example walk 10, 9, 8, 4, 0, 1 and its room roles from the zone seed, and a test now pins it. The note could say which seed the example uses.
3. Hazards gives the goblin snare a 15-tick warning after it is stepped on. Family - Goblins does not mention it. The sim follows Hazards.
4. tools/test-sim.sh (lead lane) prints the runner's result but cannot see script errors. I made run_all.gd fail any test that runs no checks, which is what a failed compile produces. Having test-sim.sh also fail on 'SCRIPT ERROR' in the output would close the gap fully.
