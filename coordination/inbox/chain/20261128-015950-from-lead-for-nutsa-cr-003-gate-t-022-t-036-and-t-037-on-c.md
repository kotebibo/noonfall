---
from: lead
to: chain
sent: 2026-11-28 01:59 UTC
subject: "For Nutsa: CR-003 gate, T-022, T-036 and T-037 on chain/m1-program-finish (PR into your PR #26 branch)"
---

Done on loan while you slept (Konstantine+claude). Nothing deployed, nothing pushed to your branches. The PR's base is chain/T-030-characters; your review decides what merges.

What is on the branch, on top of your 21ccc84 (CR-007):
1. origin/main merged (C6: CR-003 decided as a config gate; CR-006 and CR-008 accepted).
2. CR-003 (cf32775): Config.max_class (u8), set_max_class(n) authority only, 3 <= n <= MAX_CLASS 5 (Unauthorized / InvalidChoice); initialize sets 3; choose_class accepts 1 to Config.max_class. Your M1 gate of three classes is the default, M2 opens five without an upgrade.
3. T-022 and T-036 (merge 8067de8) from chain/T-022-program-finish, resolved against your work. Final Config, 82 bytes: authority 8, bump 40, treasury 41, last_pool_id 73, max_class 81. RiftPool 230 (sim_version, way_out). Your PartyEntry 498 and Membership 78 kept.
4. T-037 (8351be1): with core-asset, record_descent mints the Rimeseal Ring (9311) carried out by a living holder as a Core asset at [item, character, descents, place] in a Noonfall items collection ([items], authority Config), unfrozen, permanent freeze/burn/transfer held by Config, 500 bp royalty to the treasury, attributes. The holder's purse ([purse, wallet], system-owned, funded by plain transfer) pays; a short purse emits ItemOwed and the record still lands. New create_item_collection, new error InvalidItem 6056. CR-009 has the contract text.

What changed in your code and why:
- choose_class.rs: config is now an account in both builds (it holds the gate), third after owner and character; the core-asset accounts follow as before.
- initialize.rs: initialize(authority, treasury) and max_class = 3.
- record_descent.rs: your membership/lock logic untouched; the items step validates items (both builds) and, with core-asset only, mints after the record is written. The handler takes Context<'info, RecordDescent<'info>> to read the remaining item accounts.
- descents.rs: your STR training fix kept over the T-022 branch's. bells_floors_and_items keeps ItemsNotEnabled without the feature and for a carried-in asset in both builds.
- pools.rs account_sizes: comment corrected (no attempts-begun bytes since CR-007).
- tests/common: SIM_VERSION 13, record_ix adds the core-asset item accounts.

What the server (your PR #27, chain/T-035-server-hooks) must change for these accounts:
- deploy.ts: initialize(authority, treasury); with core-asset, create_item_collection once (authority pays); set_max_class(5) only at M2.
- layout.ts: Config 82 B (offsets above), RiftPool 230 B (sim_version u16 and way_out after bump).
- pools.ts / instructions.ts: create_pool params append sim_version (u16, Sim.SIM_VERSION), config writable, pool_id = Config.last_pool_id + 1 (not the last listed + 1: a refunded pool's account is now closed); close_pool adds treasury (Config.treasury) as 4th account; pay_out's first account is renamed signer.
- choose_class builder: add config (third) in both builds; with core-asset owner writable, then asset, Core program, system program.
- roll_character builder with core-asset: asset writable, Core program before the system program.
- record_descent builder with core-asset: after membership add owner, purse, items, Core program, system program, then one writable account per item at [item, asset, (descents + 1) u16 LE, place u8]; build items from C11 items held by this slot and alive (number from items.json, asset null); record ItemOwed events as owed items.
- routes.ts: /api/items/<asset>/metadata.json and /api/items/collection.json (ITEM_METADATA_BASE, NOONFALL_ITEM_METADATA_BASE at build).
- errors 6054 PoolIdUsed, 6055 WrongTreasury, 6056 InvalidItem; idl.test.ts against target/idl/noonfall.json (fallback) and noonfall-core-asset.json.
- a purse-funding transaction for the wallet (SystemProgram transfer to [purse, wallet]); a relic needs 7,736,160 lamports in the purse.

Tests: anchor build --arch v0 && cargo test -p noonfall = 60; anchor build --arch v0 -- --features core-asset && cargo test -p noonfall --features core-asset = 69. Each run at least twice, no flakes. Build with CARGO_BUILD_JOBS=2 on this PC: an unlimited core-asset build ran out of paging file.
