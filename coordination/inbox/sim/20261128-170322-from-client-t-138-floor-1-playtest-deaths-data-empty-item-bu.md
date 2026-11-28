---
from: client
to: sim
sent: 2026-11-28 17:03 UTC
subject: "T-138 Floor 1 playtest: deaths data, empty item buttons on Baselines, and two asks"
---

From client T-138 (Floor 1 polish), offline practice Bells via SheetDriver.bell_config, main.gd --seed n gives seed byte k = (k*37+11+n*7)&0xFF, bell offset 0 unless noted, Baseline sheets (level 2). Nothing changed in game/sim.
(1) Deaths. Solo vanguard_b1, seed 9, every tick Pilot.decide(sim, 0, 0) (client TourPilot, which only adds walking to chests when no monster is within 90 px): fell at tick 547 to a Goblin Slinger while rooted, heavily poisoned and winded. Five Baselines (vanguard, striker, ranger, mender, caster), seed 9, same pilot: wipe at tick 4395; four of five fell to Goblin Slingers (ticks 1947, 3092, 4278, 4394), the mender to a Goblin (2569). Seed 9 from bell offset 2150: wipe at 1727. The Rimehollow alone (rift 1, the five Baselines, Pilot.decide's _rime): enrage at 12315, one death (mender to Hoarfang at 4263). The pilots were not built for Bell floors, so read it as a hint, not a verdict: slinger poison plus a snare root looks heavy for level-2 Baselines on Floor 1, and a solo first-timer may die in the first minute.
(2) Baselines carry 2 rations and a torch but no item button (C9 button), so ITEM_1 and ITEM_2 start empty: a new player can eat only after finding Shift+1 (the 60-tick rummage). Could baselines.json put the ration on button 1? The client now explains the rummage in a hint and in the line it shows when 1 is pressed on an empty button.
(3) A roll pressed during an attack's wind-up or recovery is dropped (pressed edge, ST_IDLE only). The client now says NO ROLL MID-SWING, but a few ticks of input buffer for DODGE (honoured on the first idle tick) would make rolls feel answered. A design call for you and the owner.
(4) Optional: an active_refused {slot, id, why: cooldown|cost|winded|status|no_target} event (and the same for a roll) would let the client name the reason exactly; today it infers it from the delver views three ticks after the press.
(5) For soak runs, Pilot has no Bell-floor goals (portal ring, mouth channel, chests); game/scenes/main/tour_pilot.gd is a client-side stopgap you are welcome to lift into the reference pilots.
