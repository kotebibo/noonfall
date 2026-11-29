use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Character, CharacterRolled, CharacterV2, Config, WalletRecord},
};

#[derive(Accounts)]
pub struct RollCharacter<'info> {
    /// The wallet that rolls. It signs and pays the rent of the new accounts.
    #[account(mut)]
    pub owner: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump)]
    pub config: Account<'info, Config>,
    /// Created by the wallet's first roll and kept for ever after.
    // Check the record before Anchor tries to allocate the next Character account.
    #[account(
        init_if_needed,
        payer = owner,
        space = 8 + WalletRecord::INIT_SPACE,
        seeds = [WALLET_SEED, owner.key().as_ref()],
        bump,
        constraint = wallet_record.living == Pubkey::default() @ NoonfallError::HasLivingCharacter
    )]
    pub wallet_record: Box<Account<'info, WalletRecord>>,
    /// The character's id: the PDA `["asset", owner, index]` of the wallet's count. Without the
    /// `core-asset` feature nothing is created here (C10's fallback); a later instruction can mint
    /// the asset at this address. With it, Core creates the asset here, signed by this PDA.
    /// CHECK: the seeds fix the address; Core creates the account (it must not exist yet).
    #[cfg_attr(
        feature = "core-asset",
        account(mut, seeds = [ASSET_SEED, owner.key().as_ref(), &wallet_record.characters.to_le_bytes()], bump)
    )]
    #[cfg_attr(
        not(feature = "core-asset"),
        account(seeds = [ASSET_SEED, owner.key().as_ref(), &wallet_record.characters.to_le_bytes()], bump)
    )]
    pub asset: UncheckedAccount<'info>,
    /// A v2 account of 600 bytes (C10 M2): the `Character` fields, then `CharacterV2`.
    #[account(
        init,
        payer = owner,
        space = CHARACTER_V2_SIZE,
        seeds = [CHARACTER_SEED, asset.key().as_ref()],
        bump
    )]
    pub character: Box<Account<'info, Character>>,
    /// Metaplex Core (feature `core-asset` only; C6 puts it before the system program).
    /// CHECK: the address is Core's.
    #[cfg(feature = "core-asset")]
    #[account(address = mpl_core::ID)]
    pub core_program: UncheckedAccount<'info>,
    pub system_program: Program<'info, System>,
}

/// Rolls a new character: state rolled, `commit_slot` = this slot. Its deal is fixed by the hash
/// of a later slot that nobody can see yet (`reveal_character`). One living character per wallet.
pub fn handle_roll_character(ctx: Context<RollCharacter>) -> Result<()> {
    let owner = ctx.accounts.owner.key();
    let asset = ctx.accounts.asset.key();
    let record = &mut ctx.accounts.wallet_record;
    if record.wallet == Pubkey::default() {
        // The first roll of this wallet created the record just now.
        record.wallet = owner;
        record.bump = ctx.bumps.wallet_record;
    }
    let index = record.characters;
    record.characters = index.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
    record.living = asset;

    // `init` hands over a zeroed account: race, class, stats, essences, first kills, the seed, the
    // descent and the death all start at zero, and the state at 0 (rolled).
    let clock = Clock::get()?;
    let character = &mut ctx.accounts.character;
    character.asset = asset;
    character.owner = owner;
    character.index = index;
    character.state = STATE_ROLLED;
    character.level = 1;
    character.commit_slot = clock.slot;
    character.rolled_ts = clock.unix_timestamp;
    character.bump = ctx.bumps.character;
    // The v2 part: version 2, no portal, no curse, no Bell, no rift yet.
    CharacterV2 { version: CHARACTER_VERSION, ..CharacterV2::default() }.store(&character.to_account_info())?;

    // The Core asset at the same address, frozen to the wallet from the start (C10).
    #[cfg(feature = "core-asset")]
    {
        let index_bytes = index.to_le_bytes();
        let bump = [ctx.bumps.asset];
        let seeds: &[&[u8]] = &[ASSET_SEED, owner.as_ref(), &index_bytes, &bump];
        let core = crate::core_asset::CoreAccounts {
            core_program: &ctx.accounts.core_program.to_account_info(),
            asset: &ctx.accounts.asset.to_account_info(),
            owner: &ctx.accounts.owner.to_account_info(),
            config: &ctx.accounts.config.to_account_info(),
            system_program: &ctx.accounts.system_program.to_account_info(),
        };
        crate::core_asset::create_character_asset(&core, seeds)?;
    }

    emit!(CharacterRolled { asset, owner, index, commit_slot: clock.slot });
    Ok(())
}
