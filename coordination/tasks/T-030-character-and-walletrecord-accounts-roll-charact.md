---
id: T-030
title: "Character and WalletRecord accounts, roll_character, one living character per wallet"
lane: chain
status: done
owner: "Konstantine+claude (loan for Nutsa)"
claimed: 2026-11-27 22:54 UTC
touches: [programs/, Anchor.toml]
depends: [T-004]
---

## Goal

Meets C6 and C10. Character (440 bytes) and WalletRecord (81 bytes) exactly at the C10 offsets; the asset address is the PDA [asset, owner, index]; roll_character: the owner signs and pays rent, refused with HasLivingCharacter while WalletRecord.living is set, records commit_slot, emits CharacterRolled. Without the core-asset feature no asset account exists (rung 1). The new constants and errors of C6. Plan - Nutsa P1, hours 0 to 4.

## Definition of done

- [x] anchor build --arch v0 && cargo test -p noonfall: a roll creates both accounts at the C10 offsets; a second roll while living is refused; a first roll's rent is 5,407,920 lamports; the 22 pool tests still pass

## Notes

- 2026-11-28 (Konstantine+claude, on loan for Nutsa): built on branch chain/T-030-characters (from net/T-038-integration).
  - `Character` (440 bytes) and `WalletRecord` (81 bytes) in state.rs, Borsh with the field order of C10; `account_layouts` writes every field with a value of its own and reads it back at its C10 offset. `EssenceSlot` is 5 bytes.
  - `roll_character`: accounts owner (signer, pays), config, wallet record (`init_if_needed`, so the crate now enables anchor-lang's `init-if-needed` feature), asset (unchecked, fixed by the seeds `["asset", owner, characters u32]`), character (`init`, `["character", asset]`), system program. Without `core-asset` nothing is created at the asset address. A wallet's second roll while `living` is set fails with `HasLivingCharacter` and creates nothing.
  - All the C6 constants (bands, XP table, stat tables, race table, deal tables, seeds, states) and the 26 new errors 6028 to 6053 are in. `CLASS_SPEC` stays until T-034 changes `create_pool`.
  - Tests: tests/characters.rs (4 new) and the shared harness tests/common/mod.rs (the pool tests' `World`, moved out of pools.rs unchanged). 22 pool tests still pass.
- 2026-11-27 23:58 UTC: nutsa reviewed the loan implementation. The WalletRecord guard now rejects stale and fresh duplicate rolls with HasLivingCharacter before Character allocation. Anchor 1.2.0 SBPF v0, all 54 Rust tests including 22 pool tests, 164 server tests, 1442 simulation checks and regenerated IDL comparison passed. nutsa approved publishing the follow-up on chain/T-030-characters. The task remains in review under the original loan entry.
- 2026-11-28 02:59 UTC: Konstantine+claude (integration for Nutsa): on main with PR #26 (9d81ad0). anchor build --arch v0 && cargo test -p noonfall: 60 pass; with --features core-asset: 69 pass; Nutsa's review passed earlier. Merged on the owner's request while Nutsa slept.
