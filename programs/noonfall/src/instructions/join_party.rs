use anchor_lang::{
    prelude::*,
    system_program::{transfer, Transfer},
};

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Config, Membership, PartyEntry, PartyJoined, RiftPool},
};

#[derive(Accounts)]
pub struct JoinParty<'info> {
    /// Pays the stake and the rent of the membership account.
    #[account(mut)]
    pub member: Signer<'info>,
    /// The server co-signs every join, as it does every entry.
    pub authority: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    #[account(mut, seeds = [POOL_SEED, &pool.pool_id.to_le_bytes()], bump = pool.bump)]
    pub pool: Account<'info, RiftPool>,
    #[account(
        mut,
        seeds = [PARTY_SEED, pool.key().as_ref(), &party.party_id.to_le_bytes()],
        bump = party.bump,
        has_one = pool
    )]
    pub party: Account<'info, PartyEntry>,
    // One per pool and wallet: `init` fails if this wallet is already in a party of the pool.
    #[account(
        init,
        payer = member,
        space = 8 + Membership::INIT_SPACE,
        seeds = [MEMBER_SEED, pool.key().as_ref(), member.key().as_ref()],
        bump
    )]
    pub membership: Account<'info, Membership>,
    pub system_program: Program<'info, System>,
}

/// Adds a member to a party that still has a free slot and stakes their entry.
pub fn handle_join_party(ctx: Context<JoinParty>) -> Result<()> {
    let pool = &mut ctx.accounts.pool;
    pool.require_open(Clock::get()?.unix_timestamp)?;

    let party = &mut ctx.accounts.party;
    // Refuses a full party, and counts the party as full when this is its last seat.
    let (index, full) = party.seat(ctx.accounts.member.key(), pool)?;

    let membership = &mut ctx.accounts.membership;
    membership.party = party.key();
    membership.index = index;
    membership.bump = ctx.bumps.membership;

    // The books are written; now the stake itself moves from the wallet into the pool account.
    // If the wallet cannot pay, the whole instruction is undone.
    transfer(
        CpiContext::new(
            ctx.accounts.system_program.key(),
            Transfer { from: ctx.accounts.member.to_account_info(), to: ctx.accounts.pool.to_account_info() },
        ),
        ctx.accounts.pool.entry_lamports,
    )?;

    let pool = &ctx.accounts.pool;
    emit!(PartyJoined {
        pool_id: pool.pool_id,
        party_id: ctx.accounts.party.party_id,
        member: ctx.accounts.member.key(),
        member_index: index,
        full,
        total_lamports: pool.total_lamports,
    });
    Ok(())
}
