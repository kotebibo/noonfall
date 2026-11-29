use anchor_lang::prelude::*;

use crate::{constants::*, error::NoonfallError, program::Noonfall, state::Config};

#[derive(Accounts)]
pub struct Initialize<'info> {
    #[account(mut)]
    pub payer: Signer<'info>,
    #[account(
        init,
        payer = payer,
        space = 8 + Config::INIT_SPACE,
        seeds = [CONFIG_SEED],
        bump
    )]
    pub config: Account<'info, Config>,
    pub system_program: Program<'info, System>,
    pub program: Program<'info, Noonfall>,
    #[account(
        constraint = program.programdata_address()? == Some(program_data.key()) @ NoonfallError::Unauthorized,
        constraint = program_data.upgrade_authority_address == Some(payer.key()) @ NoonfallError::Unauthorized
    )]
    pub program_data: Account<'info, ProgramData>,
}

/// One-time setup. `init` makes a second call fail, so neither key can be replaced. The
/// treasury only receives (the rake, and the royalty of item assets): it signs nothing here.
/// Characters start with the three classes of milestone 1 (`MIN_MAX_CLASS`, CR-003).
pub fn handle_initialize(ctx: Context<Initialize>, authority: Pubkey, treasury: Pubkey) -> Result<()> {
    let config = &mut ctx.accounts.config;
    config.authority = authority;
    config.bump = ctx.bumps.config;
    config.treasury = treasury;
    config.last_pool_id = 0;
    config.max_class = MIN_MAX_CLASS;
    Ok(())
}
