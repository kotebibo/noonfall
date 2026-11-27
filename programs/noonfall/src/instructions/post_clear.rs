use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{ClearPosted, Config, PartyEntry, RiftPool},
};

#[derive(AnchorSerialize, AnchorDeserialize, Clone)]
pub struct ClearParams {
    /// The clear tick (C11: the warden's death, not the end of the spoils window), in ticks of
    /// 30 per second, as re-run by the server.
    pub ticks: u32,
    pub deaths: u8,
    /// Which of the party's attempts this was, 1 to 3.
    pub attempt: u8,
    /// The input hash of the merged input log (contract C3).
    pub input_hash: [u8; 32],
    /// The final state hash of the re-run.
    pub state_hash: [u8; 32],
    /// The run's descent id (`begin_descent`'s): the run id's 8 bytes, little-endian.
    pub descent_id: u64,
}

#[derive(Accounts)]
pub struct PostClear<'info> {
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
}

/// Records a clear the server has re-run and verified, and keeps the party's best one.
///
/// Allowed while the pool is open and for CLEAR_WINDOW_SECONDS after entries stop (a run that
/// started just before the closing time is verified after it), but never once payouts have
/// begun: from the first payout on, the field the prizes are paid from is fixed.
///
/// Each clear takes the next sequence number of the pool, its place in the order of
/// verification. The same comparison keeps the party's best and the pool's best: fewer ticks,
/// or the same ticks and fewer deaths. An equal clear never replaces the one already stored,
/// so the earlier verification keeps its place.
pub fn handle_post_clear(ctx: Context<PostClear>, clear: ClearParams) -> Result<()> {
    let now = Clock::get()?.unix_timestamp;
    let pool = &mut ctx.accounts.pool;
    require!(!pool.closed, NoonfallError::PoolClosed);
    let window_ends = pool.closes_ts.checked_add(CLEAR_WINDOW_SECONDS).ok_or(NoonfallError::MathOverflow)?;
    require!(now < window_ends && !pool.payouts_started(), NoonfallError::ClearsClosed);

    let party = &mut ctx.accounts.party;
    // A party that never filled could not have played the rift.
    require!(party.is_full(pool), NoonfallError::PartyNotFull);
    require!(party.clears < MAX_ATTEMPTS, NoonfallError::TooManyClears);
    require!(clear.ticks > 0 && (1..=MAX_ATTEMPTS).contains(&clear.attempt), NoonfallError::InvalidClear);

    pool.clears_posted = pool.clears_posted.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
    let seq = pool.clears_posted;
    party.clears = party.clears.checked_add(1).ok_or(NoonfallError::MathOverflow)?;

    let result = (clear.ticks, clear.deaths);
    let best = party.clears == 1 || result < (party.best_ticks, party.best_deaths);
    if best {
        party.best_ticks = clear.ticks;
        party.best_deaths = clear.deaths;
        party.best_attempt = clear.attempt;
        party.best_seq = seq;
        party.best_input_hash = clear.input_hash;
        party.best_state_hash = clear.state_hash;
        party.best_descent_id = clear.descent_id;
    }
    // The pool's best is the best of all clears posted, which is also the best of the parties'
    // bests: a clear that did not improve its own party cannot improve the pool.
    let pool_best = seq == 1 || result < (pool.best_ticks, pool.best_deaths);
    if pool_best {
        pool.best_party = party.key();
        pool.best_ticks = clear.ticks;
        pool.best_deaths = clear.deaths;
    }

    emit!(ClearPosted {
        pool_id: pool.pool_id,
        party_id: party.party_id,
        seq,
        ticks: clear.ticks,
        deaths: clear.deaths,
        attempt: clear.attempt,
        input_hash: clear.input_hash,
        state_hash: clear.state_hash,
        best,
        pool_best,
        descent_id: clear.descent_id,
    });
    Ok(())
}
