---
id: T-036
title: "Stretch: the Metaplex Core asset frozen to the wallet"
lane: chain
status: done
owner: "Konstantine+claude (loan for Nutsa)"
claimed: 2026-11-28 00:10 UTC
touches: [programs/, server/src/chain/]
depends: [T-030, T-035]
---

## Goal

Meets C10 (the core-asset feature). roll_character creates the Core asset by CPI (create_v2) at the asset PDA with the Permanent Freeze Delegate held by Config; choose_class renames it; its uri points at the server's metadata route. Rung 1 of the Fallback Ladder keeps it out unless CP3 is shown by hour 26. Plan - Nutsa P8, hours 30 to 31.

## Definition of done

- [ ] A devnet wallet shows the character with its portrait and live metadata (not done: nothing is deployed; needs the server's metadata route from T-035 and a devnet build with NOONFALL_METADATA_BASE set)
- [x] test_soulbound: a transfer fails alive and dead
- [x] with the feature off every other test still passes

## Notes

- 2026-11-28 (Konstantine+claude, loan for Nutsa; branch chain/T-022-program-finish). Program side done behind `core-asset`; CR-008 has the contract readings.
  - **mpl-core route:** the `mpl-core` crate 0.12.1 (default features: borsh 1, solana-program 3.0). Its Solana crates unify with Anchor 1.2.2's (one solana-pubkey 3.0, solana-account-info 3.1.1, solana-cpi 3.1), so the CPI builders (`CreateV2CpiBuilder`, `UpdateV1CpiBuilder`) take Anchor's `AccountInfo` directly; no hand-built CPI. Optional dependency, pulled in only by the feature (`core-asset = ["dep:mpl-core"]`). The program grows from 451 KB to 534 KB with it.
  - `src/core_asset.rs`: `create_character_asset` (roll: CreateV2 signed by the asset PDA, owner and payer the wallet, update authority Config, name `Unrevealed delver`, uri `METADATA_BASE` + asset + `/metadata.json`, one Permanent Freeze Delegate {frozen: true} held by Config) and `rename_character_asset` (choose_class: UpdateV1 signed by Config, the owner paying the longer name's rent). The accounts are `#[cfg]` fields, so the fallback build's accounts, arguments and IDL are exactly as before.
  - `METADATA_BASE` comes from `NOONFALL_METADATA_BASE` at build time (default `http://localhost:8787/api/characters/`), since no deployed origin exists yet.
  - Tests (`tests/core_asset.rs`, compiled only with the feature): `roll_mints_the_frozen_asset_to_the_wallet` (address, owner, update authority, name, uri, the single frozen plugin and its authority, rent and fee, 45,851 CU per roll, 23,649 per class with the rename), `choose_class_renames_only_the_characters_own_asset`, `test_soulbound` (a plain Core asset is the control that the same transfer and burn work; then owner and stranger transfers and burns, ordinary delegates the owner adds, and adding permanent delegates all fail, alive and dead; the wallet rolls again beside its epitaph), `a_roll_needs_the_real_core_program`. Core is loaded into LiteSVM from `tests/fixtures/mpl_core.so` (dumped from mainnet).
  - Core's mainnet build charges a 1,500,000-lamport creation fee kept in the asset account: the asset adds about 0.0041 SOL to a roll, not 0.0026 (CR-008).
  - **Two builds, two test runs:** `anchor build --arch v0 && cargo test -p noonfall` (58 tests, the fallback) and `anchor build --arch v0 -- --features core-asset && cargo test -p noonfall --features core-asset` (62). The harness refuses a mismatch between the build and the tests (it reads the IDL the same build wrote). `target/idl/noonfall.json` stays the fallback's; `target/idl/noonfall-core-asset.json` is the feature's, for the server.
- 2026-11-28 00:21 UTC: Core asset behind core-asset via the mpl-core crate; test_soulbound; CR-008; devnet check left for the deploy
- 2026-11-28 02:00 UTC (Konstantine+claude, loan for Nutsa): rebuilt on chain/m1-program-finish on top of Nutsa's CR-007 work and CR-003's class gate (merge 8067de8). CR-008 accepted by the lead (main 95bcf4d). One change from CR-008's account list: `choose_class` now names `config` in both builds (it holds the class gate), so its accounts are owner, character, config, then with `core-asset` asset, Core program, system program; Core's update still signs as Config. The asset is still at account index 3. `target/idl/noonfall-core-asset.json` regenerated from this branch (it now carries CR-007's membership accounts, `set_max_class`, and T-037's item accounts). Measured here: 53,352 CU per roll with the asset, 23,634 per class with the rename, asset 249 bytes (2,623,920 rent + 1,500,000 Core fee). Tests: 60 without the feature, 69 with it.
- 2026-11-28 03:00 UTC: Konstantine+claude (integration for Nutsa): code on main with PR #26 (9d81ad0, via PR #32); core-asset tests 69 pass on main. Stays in review: the DoD's first box, a devnet wallet showing the character, needs a deploy, which is deferred.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #26 via #32); test_soulbound and the fallback build pass. Only the devnet wallet check is left: moved to T-011.
