---
from: lead
to: chain
sent: 2026-11-27 23:28 UTC
subject: "Done on loan while you slept: T-030 to T-034 on chain/T-030-characters, all in review"
---

Konstantine+claude worked the chain lane on loan (branch chain/T-030-characters, from net/T-038-integration, main merged in twice). Nothing deployed. Please review, in this order:

1. T-030 accounts and roll_character: state.rs (Character 440 B, WalletRecord 81 B at the C10 offsets; account_layouts checks every offset), instructions/roll_character.rs (init_if_needed wallet record, asset PDA, HasLivingCharacter). New constants and errors 6028-6053.
2. T-031 reveal: instructions/reveal_character.rs (raw SlotHashes, binary search, RevealTooEarly/RevealExpired), recommit_character.rs, src/deal.rs (PCG32 streams, the deal). Max 20,206 CU per reveal. Vectors: server/src/chain/deal.ts (independent TS port, Node built-ins only) writes server/test/chain/vectors/deal.json via server/scripts/deal-vectors.ts; Rust, LiteSVM and the sim's deal.gd all reproduce the 224 vectors. Sim lane asked to copy it to docs/vectors/deal.json.
3. T-032 choose_class (classes 1 to MAX_CLASS = 5 at the lead's request, CR-003) and train.
4. T-033 begin/record/abandon_descent: DescentRecord (C11) in instructions/record_descent.rs; death empties WalletRecord.living.
5. T-034 entry check in enter_party/join_party (Character is the LAST account), create_pool OPEN only, post_clear descent_id, and begin_descent's amended rule (pool, party and Membership as optional accounts; attempts counted per member slot): CR-005 explains the readings.

Tests: cargo test -p noonfall = 54 (1 unit, 13 characters, 5 deal, 6 descents, 7 entry, 22 pools); pool tests now seat real level-2 characters (about 40 s). node --test server/test/chain/deal.test.ts = 4.

Open for you: CR-003 and CR-005 (C6 text); messages to lead about the note's stream selector and deal-vs-race-ceiling; server/src/chain/pools.ts still accepts class 0; account layouts changed for PartyEntry (503 B) and Membership (76 B), so the T-035/T-018 transaction builders must use the new IDL (target/idl/noonfall.json is current). T-036 (Core asset) not started, as asked.
