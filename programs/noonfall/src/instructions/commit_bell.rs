use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Bell, BellCommitted, Config},
};

#[derive(Accounts)]
#[instruction(bell_id: u32)]
pub struct CommitBell<'info> {
    /// The server key; it pays the Bell's rent.
    #[account(mut)]
    pub authority: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    /// Created here, once per Bell: a second commitment for the same Bell cannot be posted.
    #[account(
        init,
        payer = authority,
        space = 8 + Bell::INIT_SPACE,
        seeds = [BELL_SEED, &bell_id.to_le_bytes()],
        bump
    )]
    pub bell: Account<'info, Bell>,
    pub system_program: Program<'info, System>,
}

/// Posts SHA-256 of Bell `bell_id`'s seed before the Bell rings (C6 M2, C12). Every party of the
/// Bell plays from that seed, so once the commitment is on chain the server cannot choose the
/// seed after seeing who entered; after the reveal anyone can check each Bell descent against it.
pub fn handle_commit_bell(ctx: Context<CommitBell>, bell_id: u32, commitment: [u8; 32]) -> Result<()> {
    let now = Clock::get()?.unix_timestamp;
    let ring = i64::from(bell_id).checked_mul(BELL_SECONDS).ok_or(NoonfallError::MathOverflow)?;
    require!(now < ring, NoonfallError::BellStarted);

    let bell = &mut ctx.accounts.bell;
    bell.version = BELL_VERSION;
    bell.bell_id = bell_id;
    bell.commitment = commitment;
    bell.seed = [0; 32];
    bell.committed_ts = now;
    bell.revealed_ts = 0;
    bell.bump = ctx.bumps.bell;

    emit!(BellCommitted { bell_id, commitment });
    Ok(())
}
