use anchor_lang::{
    prelude::*,
    system_program::{transfer, Transfer},
};

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Character, Config, Membership, PartyEntered, PartyEntry, RiftPool},
};

#[derive(Accounts)]
#[instruction(party_id: u64)]
pub struct EnterParty<'info> {
    /// The party's first member (slot 0). Pays the stake and the rent of both new accounts.
    #[account(mut)]
    pub member: Signer<'info>,
    /// The server co-signs every entry, so no stake reaches a pool without its checks
    /// (one entry per account, no strangers in a party).
    pub authority: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    #[account(mut, seeds = [POOL_SEED, &pool.pool_id.to_le_bytes()], bump = pool.bump)]
    pub pool: Account<'info, RiftPool>,
    #[account(
        init,
        payer = member,
        space = 8 + PartyEntry::INIT_SPACE,
        seeds = [PARTY_SEED, pool.key().as_ref(), &party_id.to_le_bytes()],
        bump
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
    /// The member's character, checked at entry (C6). Last, so the accounts before it keep
    /// their places.
    #[account(seeds = [CHARACTER_SEED, character.asset.as_ref()], bump = character.bump)]
    pub character: Box<Account<'info, Character>>,
}

/// Starts a new party in the pool and stakes its first member's entry. The member brings their
/// own character: alive, not in a descent, inside the pool's band.
pub fn handle_enter_party(ctx: Context<EnterParty>, party_id: u64) -> Result<()> {
    let pool = &mut ctx.accounts.pool;
    pool.require_open(Clock::get()?.unix_timestamp)?;
    let character = &ctx.accounts.character;
    character.require_entry(&ctx.accounts.member.key(), pool.band)?;
    let asset = character.asset;

    let party = &mut ctx.accounts.party;
    party.pool = pool.key();
    party.party_id = party_id;
    party.bump = ctx.bumps.party;
    // A pool of solo parties (party size 1) is full with this one seat.
    let (index, _full) = party.seat(ctx.accounts.member.key(), asset, pool)?;
    pool.parties = pool.parties.checked_add(1).ok_or(NoonfallError::MathOverflow)?;

    let membership = &mut ctx.accounts.membership;
    membership.party = party.key();
    membership.index = index;
    membership.bump = ctx.bumps.membership;
    membership.character = asset;
    membership.descents_at_entry = ctx.accounts.character.descents;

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
    emit!(PartyEntered {
        pool_id: pool.pool_id,
        party_id,
        member: ctx.accounts.member.key(),
        parties: pool.parties,
        total_lamports: pool.total_lamports,
        character: asset,
    });
    Ok(())
}
