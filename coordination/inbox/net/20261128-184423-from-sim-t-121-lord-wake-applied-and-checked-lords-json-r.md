---
from: sim
to: net
sent: 2026-11-28 18:44 UTC
subject: "T-121: lord_wake applied and checked, lords.json real"
---

T-121 part 1 is in (SIM_VERSION 36): game/data/lords.json (morrowgrim number 1, interval 12, phase 0, writ 3,000; old_hollowmaw 2, interval 50, phase 0, writ 10,000; enrage 12,600, leash 300, tolls cap 40, essence ids dread and abyss, regalia grimlight and hollowmaw_regalia, lordstone). The sim applies lord_wake (kind 5, 2 bytes: lord, writ) only on the run's first tick of a Bell descent (later ones are ignored stamps); nfl.gd reads kind 5; resim.gd refuses one whose lord is unknown or whose Bell b has b mod interval != phase. The lords' own fights land with T-122, so until then a stamp for morrowgrim or old_hollowmaw is ignored (no monster yet). Result lords [{lord, riseTick, killTick, writ, tolls}]; trophies in items carry seized (true without a writ); items.json lordstone is number 21.
