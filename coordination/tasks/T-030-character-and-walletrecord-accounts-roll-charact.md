---
id: T-030
title: "Character and WalletRecord accounts, roll_character, one living character per wallet"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/, Anchor.toml]
depends: [T-004]
---

## Goal

Meets C6 and C10. Character (440 bytes) and WalletRecord (81 bytes) exactly at the C10 offsets; the asset address is the PDA [asset, owner, index]; roll_character: the owner signs and pays rent, refused with HasLivingCharacter while WalletRecord.living is set, records commit_slot, emits CharacterRolled. Without the core-asset feature no asset account exists (rung 1). The new constants and errors of C6. Plan - Nutsa P1, hours 0 to 4.

## Definition of done

- [ ] anchor build --arch v0 && cargo test -p noonfall: a roll creates both accounts at the C10 offsets; a second roll while living is refused; a first roll's rent is 5,407,920 lamports; the 22 pool tests still pass

## Notes

