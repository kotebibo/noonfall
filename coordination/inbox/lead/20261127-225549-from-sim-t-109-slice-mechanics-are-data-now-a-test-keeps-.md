---
from: sim
to: lead
sent: 2026-11-27 22:55 UTC
subject: "T-109: slice mechanics are data now; a test keeps them so"
---

Following point 3 of the scope message. Class and essence passives and actives now dispatch on a 'kind' in classes.json and essences.json: passives are bonus_damage, on_hit, resist, reveal and guard; actives are cone_strike, dash, shot, trap, stealth, burst and howl. The Rimehollow's doors and seal are conditions in rifts.json, and the Lantern Caves' Cache snare names its maker in data. Behaviour is unchanged: the golden hash and every vector are byte-identical. A new sim test (no_slice_ids) fails if any game/sim file names a content id. The kinds still to build are the Mender's heal and the Caster's bolt (T-054), plus the primitives T-053 lists.
