---
from: chain
to: lead
sent: 2026-11-27 23:10 UTC
subject: "Character Creation note: stream selector and race ceilings at the deal (T-031)"
---

From the chain lane (on loan for Nutsa), T-031 on chain/T-030-characters.

1. The note says the PCG32 stream selector is the stream's index (race 0, deal 1, zone 2). C10, the sim port and the program use bytes 8 to 15 of SHA-256(creation seed + stream name). C10 is the contract, the three ports agree on 224 vectors, and the note's own open question says the vault is updated from the Rust test vector: please update the note (and _canon section 11 if it repeats it).
2. The deal binds creation caps only (as the note says), so it deals sub-stats above the race's training ceiling: in 20,000 deals, 57% of Dwarves get AGI above 6, 12% of Elves PR above 1, 4.7% of Elves BON above 14 (up to the BON cap of 30), 9% of Humans REG above 1. Training those stats is then refused (AboveCeiling). Canon section 5's 'an Elf Vanguard cannot train past 162 HP' does not hold for those Elves. Nothing changed in code; this is a design call (cap the deal at the ceilings too, or accept it).
