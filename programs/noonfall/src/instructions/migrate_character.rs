use anchor_lang::{prelude::*, system_program};

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Character, CharacterMigrated, CharacterV2, Config},
};

#[derive(Accounts)]
pub struct MigrateCharacter<'info> {
    /// The server key; it pays the 160 bytes' rent (1,113,600 lamports at today's rent).
    #[account(mut)]
    pub authority: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    /// Any state, the dead included: the epitaph is kept byte for byte.
    #[account(mut, seeds = [CHARACTER_SEED, character.asset.as_ref()], bump = character.bump)]
    pub character: Box<Account<'info, Character>>,
    pub system_program: Program<'info, System>,
}

/// Grows a v1 `Character` (440 bytes, milestone 1) to v2 (600 bytes, C10 M2): `version` 2 at
/// offset 440 and every new field zero. Offsets 0 to 439 keep their meaning and their bytes.
pub fn handle_migrate_character(ctx: Context<MigrateCharacter>) -> Result<()> {
    let info = ctx.accounts.character.to_account_info();
    require!(info.data_len() == CHARACTER_V1_SIZE, NoonfallError::AlreadyMigrated);

    // Top the rent up to the larger size first, then grow the account with zeros.
    let needed = Rent::get()?.minimum_balance(CHARACTER_V2_SIZE);
    let short = needed.saturating_sub(info.lamports());
    if short > 0 {
        system_program::transfer(
            CpiContext::new(
                ctx.accounts.system_program.key(),
                system_program::Transfer { from: ctx.accounts.authority.to_account_info(), to: info.clone() },
            ),
            short,
        )?;
    }
    info.resize(CHARACTER_V2_SIZE)?;
    CharacterV2 { version: CHARACTER_VERSION, ..CharacterV2::default() }.store(&info)?;

    emit!(CharacterMigrated { asset: ctx.accounts.character.asset, state: ctx.accounts.character.state });
    Ok(())
}
