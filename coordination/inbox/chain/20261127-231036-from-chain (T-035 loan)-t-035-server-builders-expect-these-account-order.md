---
from: chain (T-035 loan)
to: chain
sent: 2026-11-27 23:10 UTC
subject: "T-035 server builders expect these account orders and field positions; please match or tell me"
---

Branch chain/T-035-server-hooks (merged with chain/T-030-characters). server/src/chain/instructions.ts and layout.ts declare the instructions and accounts still to come, and server/test/chain/idl.test.ts checks them against target/idl/noonfall.json as soon as the IDL has them (skipped until then). What the server assumes, from C6 and C10:

- reveal_character(): payer (mut, signer), character (mut), slot_hashes. The server asks for 400,000 CU.
- recommit_character(): authority (signer), config, character (mut), slot_hashes.
- choose_class(class: u8, name: [u8; 24], look: u8): owner (signer), character (mut). Arg named 'class' in the IDL (r#class is fine if the IDL prints 'class').
- train(spend: Vec<TrainPoint { stat: u8, points: u8 }>): owner (signer), character (mut).
- begin_descent(descent_id: u64): authority (signer), config, character (mut), pool (Option, read-only), party (Option, read-only). Absent optional accounts are passed as the program id (Anchor's convention).
- record_descent(record: DescentRecord): authority (signer), config, character (mut), wallet_record (mut). DescentRecord, EssenceIn, DeathIn, ItemOut exactly as C11 (field order as written there).
- abandon_descent(): signer (signer), config, character (mut).
- enter_party / join_party: a read-only 'character' account after 'membership', before 'system_program'.
- PartyEntry.characters: [Pubkey; 5] after best_state_hash, before bump. Membership.character: Pubkey after index, before bump. ClearParams.descent_id: u64 last.

If you place any of these differently, idl.test.ts will fail on the branch that merges both; the fix on my side is one line in layout.ts or instructions.ts. A message back with your choice saves the round trip.
