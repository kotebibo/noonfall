use anchor_lang::{prelude::*, solana_program::sysvar::SysvarId};

use crate::{
    constants::*,
    deal::deal,
    error::NoonfallError,
    state::{Character, CharacterDealt},
};

#[derive(Accounts)]
pub struct RevealCharacter<'info> {
    /// Anyone may reveal (the server does, within seconds of the roll); it only pays the fee.
    pub payer: Signer<'info>,
    #[account(mut, seeds = [CHARACTER_SEED, character.asset.as_ref()], bump = character.bump)]
    pub character: Box<Account<'info, Character>>,
    /// CHECK: the SlotHashes sysvar, read raw (it is too large to deserialise); the address is checked.
    #[account(address = SlotHashes::id())]
    pub slot_hashes: UncheckedAccount<'info>,
}

/// Where a roll's target slot stands in SlotHashes (contract C10, the reveal rule).
pub(crate) enum Window {
    /// The newest listed slot is below the target (or nothing is listed).
    TooEarly,
    /// The oldest listed slot is above the target: a slot at or after it may have dropped out.
    Expired,
    /// The smallest listed slot at or above the target, and its hash.
    Open(u64, [u8; 32]),
}

/// Reads SlotHashes raw: a u64 count, then (slot u64, hash [u8; 32]) entries, newest first.
pub(crate) fn window(slot_hashes: &AccountInfo, target: u64) -> Result<Window> {
    let data = slot_hashes.try_borrow_data()?;
    let listed = if data.len() < 8 { 0 } else { u64::from_le_bytes(data[0..8].try_into().unwrap()) as usize };
    let count = listed.min(data.len().saturating_sub(8) / 40);
    let slot_at = |i: usize| u64::from_le_bytes(data[8 + 40 * i..16 + 40 * i].try_into().unwrap());
    if count == 0 || slot_at(0) < target {
        return Ok(Window::TooEarly);
    }
    if slot_at(count - 1) > target {
        return Ok(Window::Expired);
    }
    // The slots fall from index 0. Find the last index whose slot is still at or above the
    // target: slot_at(lo) >= target holds throughout, and the answer lies in [lo, hi].
    let (mut lo, mut hi) = (0, count - 1);
    while lo < hi {
        let mid = (lo + hi + 1) / 2;
        if slot_at(mid) >= target {
            lo = mid;
        } else {
            hi = mid - 1;
        }
    }
    let hash: [u8; 32] = data[16 + 40 * lo..48 + 40 * lo].try_into().unwrap();
    Ok(Window::Open(slot_at(lo), hash))
}

/// The slot a roll's deal is seeded from must be at least this.
pub(crate) fn target_slot(character: &Character) -> Result<u64> {
    Ok(character.commit_slot.checked_add(REVEAL_DELAY_SLOTS).ok_or(NoonfallError::MathOverflow)?)
}

/// Derives the creation seed from the first listed slot at or after `commit_slot + 2` and deals
/// the character: race, the 900 bp, the marks and the zone. Rolled → dealt.
pub fn handle_reveal_character(ctx: Context<RevealCharacter>) -> Result<()> {
    let character = &mut ctx.accounts.character;
    require!(character.state == STATE_ROLLED, NoonfallError::NotRolled);
    let (hash_slot, slot_hash) = match window(&ctx.accounts.slot_hashes.to_account_info(), target_slot(character)?)? {
        Window::TooEarly => return err!(NoonfallError::RevealTooEarly),
        Window::Expired => return err!(NoonfallError::RevealExpired),
        Window::Open(slot, hash) => (slot, hash),
    };
    let creation_seed =
        solana_sha256_hasher::hashv(&[CREATE_PREFIX, character.asset.as_ref(), &slot_hash]).to_bytes();
    let dealt = deal(&creation_seed);

    character.race = dealt.race;
    character.stats[..STAT_COUNT].copy_from_slice(&dealt.stats);
    character.attuned = dealt.attuned;
    character.warded = dealt.warded;
    character.zone = dealt.zone;
    character.hash_slot = hash_slot;
    character.creation_seed = creation_seed;
    character.state = STATE_DEALT;

    emit!(CharacterDealt {
        asset: character.asset,
        race: dealt.race,
        attuned: dealt.attuned,
        warded: dealt.warded,
        zone: dealt.zone,
        hash_slot,
        creation_seed,
    });
    Ok(())
}
