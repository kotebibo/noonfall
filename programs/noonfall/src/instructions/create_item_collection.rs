use anchor_lang::prelude::*;

use crate::{constants::*, error::NoonfallError, state::Config};

#[derive(Accounts)]
pub struct CreateItemCollection<'info> {
    /// Signs and pays the collection's rent.
    #[account(mut)]
    pub authority: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    /// CHECK: the collection PDA `["items"]`; Core creates it (once: a second create fails).
    #[account(mut, seeds = [ITEMS_SEED], bump)]
    pub items: UncheckedAccount<'info>,
    /// CHECK: the address is Core's.
    #[account(address = mpl_core::ID)]
    pub core_program: UncheckedAccount<'info>,
    pub system_program: Program<'info, System>,
}

/// One-time setup for item assets (T-037, feature `core-asset`): the Noonfall items collection
/// at its PDA, update authority `Config`. Every item `record_descent` mints goes into it.
pub fn handle_create_item_collection(ctx: Context<CreateItemCollection>) -> Result<()> {
    let bump = [ctx.bumps.items];
    let seeds: &[&[u8]] = &[ITEMS_SEED, &bump];
    crate::core_asset::create_items_collection(
        &ctx.accounts.core_program.to_account_info(),
        &ctx.accounts.items.to_account_info(),
        &ctx.accounts.config.to_account_info(),
        &ctx.accounts.authority.to_account_info(),
        &ctx.accounts.system_program.to_account_info(),
        seeds,
    )
}
