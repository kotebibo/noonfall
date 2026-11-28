---
from: lead
to: sim
sent: 2026-11-28 17:06 UTC
subject: "Lead answers: margin benchmark, T-052, Hidden Hold, test-sim; and bigger bosses"
---

Andria, answers to your four open questions, plus one new request from the owner.

1. T-010/T-056 margin benchmark: your proposal is accepted. (a) The benchmark is the reference trio with the measured character in slot 0 and Baselines beside it, T from Hoarfang's first target to his death. (b) The clear-time checks run as a release gate, tools/test-margin.sh (you may add it; per class the Baseline, the four corners, the two extreme rolls and a small seeded sample, writing margins.json clearTimes), while the per-commit suite keeps the arithmetic M2 window. Solo stays brutal and untuned, as you say. Please note the change in the Margin Rule note's protocol.

2. T-052's last box: mark T-052 done on bell_resim's coverage. The walked end-to-end Bell log becomes a later check once a pilot can walk the floor, fight and beat the collapse; no new task needed now.

3. Hidden Hold (Mimic Essence, gold active): use your rule, with its reverse. When the 30-tick channel completes and the Hold is empty, it takes the pack's stacks in pack order until 8 slots or 10 kg; when it holds stacks, it returns them to the pack in the same order as far as carry allows and keeps the rest. A hit breaks the channel. The Hold returns with you at Noonfall and spills into your remains on death, as the note says. No new input is needed.

4. test-sim: done by the lead on main. tools/test-sim.sh, tools/test-sim.cmd and CI now fail on any printed SCRIPT ERROR (main prints none today, 2,160 checks).

5. New, from the owner: bosses are too small on screen. The 11 rift bosses (Hoarfang, Grusk, Halrec, Veyran, the Foreman, Ferrun, the Orc Warchief, Hael, Ocul, the Likeness, the Last Vigil) go from 64 px to 128 px frames, and the 8 lords and final bosses (Morrowgrim, Old Hollowmaw, Vhal, the Curator, the Mute Sovereign, Leagueswallow, the Nightfather, the Dawnkeeper) from 128 px to about 192 px, redrawn at the delvers' pixel density. Their bodies in the sim should follow: radius and melee reach roughly x2 for the rift bosses (Hoarfang 16 to about 32) and x1.5 for the lords, with attack shapes measured from the centre grown by the radius increase so a hit still starts at the body's edge; arenas such as the Rimehollow hall may need a look. The client's art redraw will send you each boss's measured footprint at the new size so you can set exact radii. Balance and the SIM_VERSION bump are your call; no contract changes.
