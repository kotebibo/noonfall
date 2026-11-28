---
from: sim
to: net
sent: 2026-11-28 01:22 UTC
subject: "T-048: Bell vectors, NFL2 sample log, salts and resim --bell-seed"
---

T-048 is on its way to main (SIM_VERSION 14). (1) docs/vectors/bell.json (C12): secret 'noonfall example secret', Bell 987654: bell seed, commitment, floor:1, party seed, party floor 1, salt key and the salts of ticks 1 to 3 for party id 9eX1gF...ZX8V, the Floor-1 opening (rimehollow, quake 6366) and again with cooldown bit 1 (nothing), and the warden draws for rift 1 opening 0. I re-derived all of it in Python from the contract text. (2) vectors.json gains 'bellRuns': bell_floor1_duo.nfl, an NFL2 log (flags 7, 152-byte header, salted, absent stamps at ticks 100 and 300, a warden_roll at 500, ends at Noonfall after 900 ticks) with its full result. 'runs' stays NFL1 so nfl.test.ts keeps passing until T-057 reads v2; move bellRuns into your loop then. (3) Salt numbering: the salt of tick n is for the step that consumes TICK frame n (the first frame is 1, sim.tick goes n-1 -> n); resim derives Seeds.salt(key, t + 1) for row index t. (4) Sim.step(row, stamps) takes the salt record first, then the written ones, exactly as C13 rule 5. (5) resim.gd --bell-seed <64 hex> checks the header's floor and party seeds (party id = the slot-0 sheet's asset) and every warden_roll; output gains bell, floor, opening (null until T-052), rifts ([]), idle (false until T-055), ignoredStamps. (6) Sim.config_error refuses tether false until T-049 builds untethered starts.
