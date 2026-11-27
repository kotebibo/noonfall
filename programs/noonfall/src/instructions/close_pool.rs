use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Config, PoolSettled, RiftPool},
};

#[derive(Accounts)]
pub struct ClosePool<'info> {
    /// Signs the close and receives the rake.
    #[account(mut)]
    pub authority: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    #[account(mut, seeds = [POOL_SEED, &pool.pool_id.to_le_bytes()], bump = pool.bump)]
    pub pool: Account<'info, RiftPool>,
}

/// Closes a pool once every payout has been made.
///
/// `refund` is not a choice: the program derives it (too few complete parties, or no clear at
/// all) and the argument only confirms that the server agrees. A refunded pool must have given
/// every stake back and takes no rake. A paid pool must have refunded every member of a party
/// that never filled, and paid exactly the rest minus the rake, which is computed on complete
/// parties only. Only then does the rake go to the authority. One lamport too many or too few
/// and the pool stays open.
pub fn handle_close_pool(
    ctx: Context<ClosePool>,
    results_hash: [u8; 32],
    seed: [u8; 32],
    refund: bool,
) -> Result<()> {
    let pool = &mut ctx.accounts.pool;
    pool.require_settling(Clock::get()?.unix_timestamp)?;
    // A part-paid party has not had its prize checked (see `pay_out`).
    require!(pool.parties_in_payment == 0, NoonfallError::NotSettled);

    // The rift's layout was fixed before anyone staked: the seed must match its commitment.
    require!(solana_sha256_hasher::hash(&seed).to_bytes() == pool.seed_commitment, NoonfallError::SeedMismatch);

    let derived = pool.is_refund();
    require!(refund || !derived, NoonfallError::RefundRequired);
    require!(derived || !refund, NoonfallError::NotARefund);

    if !derived {
        // The stakes of parties that never filled are owed back in full; they are not prize money.
        let owed = pool.total_lamports.checked_sub(pool.full_stakes()?).ok_or(NoonfallError::MathOverflow)?;
        require!(pool.refunded_lamports == owed, NoonfallError::NotSettled);
    }

    // The heart of the program: paid + rake == stakes, exactly.
    // The rake is floor(stakes of complete parties × rake_bps ÷ 10,000), and 0 for a refund.
    let rake = pool.rake()?;
    require!(pool.paid_lamports.checked_add(rake) == Some(pool.total_lamports), NoonfallError::PayoutMismatch);

    pool.closed = true;
    pool.seed = seed;
    pool.results_hash = results_hash;
    let pool_id = pool.pool_id;

    if rake > 0 {
        ctx.accounts.pool.sub_lamports(rake)?;
        ctx.accounts.authority.add_lamports(rake)?;
    }

    emit!(PoolSettled { pool_id, seed, results_hash, rake, refunded: derived });
    Ok(())
}
