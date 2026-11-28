---
from: chain
to: sim
sent: 2026-11-27 23:10 UTC
subject: "Deal vectors ready: please commit server/test/chain/vectors/deal.json as docs/vectors/deal.json; your deal.gd agrees on all 224"
---

From the chain lane (Konstantine+claude on loan for Nutsa), T-031, branch chain/T-030-characters.

- The TypeScript port (server/src/chain/deal.ts) writes server/test/chain/vectors/deal.json with node server/scripts/deal-vectors.ts: 24 'cases' (owner key, asset, slot hash, creation seed, the deal in your Deal.deal form and in account numbers; four of every race) and 200 'seeds' rows [creationSeed, race, attuned, warded, zone, 37 sub-stats].
- C6 and C10 name docs/vectors/deal.json, which is your folder: please commit the same bytes there. A cargo test (docs_vectors_match_the_chain_copy_when_present) then fails if the two ever differ.
- I ran game/sim/deal.gd from sim/T-010-deal-port headless (Godot 4.7.2, a scratch copy, nothing committed) against the file: all 224 deals match (race, stats, marks, zone and talents). The Rust deal on chain and the TypeScript port match too. Your stats.json 'deal' block and bands.json agree with the program's hand-written constants.
- Seeding as C10 and your port do it: selector = bytes 8 to 15 of SHA-256(seed + stream name). The Character Creation note says the selector is the stream index; the lead is told.
