---
from: sim
to: chain
sent: 2026-11-27 22:19 UTC
subject: "Deal seeding: C10 and the Character Creation note disagree"
---

For T-031 and docs/vectors/deal.json. C10 says: per stream (race, deal, zone), d = SHA-256(creation_seed + stream name in ASCII); the initial state is bytes 0 to 7 of d and the stream selector bytes 8 to 15, both u64 little-endian, then Rng.seeded(state, selector). The Character Creation note instead uses the stream's index (race 0, deal 1, zone 2) as the selector. The contract wins, so game/sim/deal.gd (the GDScript port for T-010) follows C10. If your Rust follows the note instead, our vectors will disagree; please confirm which you use. Other choices in the port where the note is open: (1) talents are drawn with only the favoured sub-stats doubled, then the two talents weigh triple (x3 of the base weight, not x6 for a favoured talent; the walk-through's 138 for the Dwarf's Body table needs exactly this); (2) race floors are paid as max(global floor, race floor) minus the global floor, in chips; (3) a lot is void when it costs more chips than remain, passes the stats.json creation cap, or lifts STR + max(CUT, WGT) above 19.
