use anchor_lang::{prelude::*, solana_program::sysvar::SysvarId};

use crate::{
    constants::*,
    error::NoonfallError,
    instructions::reveal_character::{target_slot, window, Window},
    state::{Character, CharacterRecommitted, Config},
};

#[derive(Accounts)]
pub struct RecommitCharacter<'info> {
    pub authority: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    #[account(mut, seeds = [CHARACTER_SEED, character.asset.as_ref()], bump = character.bump)]
    pub character: Box<Account<'info, Character>>,
    /// CHECK: the SlotHashes sysvar, read raw; the address is checked.
    #[account(address = SlotHashes::id())]
    pub slot_hashes: UncheckedAccount<'info>,
}

/// Commits a roll again, to this slot, once the slot that should have seeded it has left
/// SlotHashes. The authority's alone: once a slot hash is public anyone can compute the deal
/// before it is revealed, so an owner who could re-commit could reroll.
pub fn handle_recommit_character(ctx: Context<RecommitCharacter>) -> Result<()> {
    let character = &mut ctx.accounts.character;
    require!(character.state == STATE_ROLLED, NoonfallError::NotRolled);
    let expired = matches!(window(&ctx.accounts.slot_hashes.to_account_info(), target_slot(character)?)?, Window::Expired);
    require!(expired, NoonfallError::NotExpired);

    character.commit_slot = Clock::get()?.slot;
    character.recommits = character.recommits.checked_add(1).ok_or(NoonfallError::MathOverflow)?;

    emit!(CharacterRecommitted {
        asset: character.asset,
        commit_slot: character.commit_slot,
        recommits: character.recommits,
    });
    Ok(())
}
