use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Config, MemberPaid, PartyEntry, RiftPool},
};

#[derive(Accounts)]
pub struct PayOut<'info> {
    /// The authority; or anyone once WAY_OUT_SECONDS have passed since the closing time, for
    /// stakes given back only (the way out if the server disappears).
    pub signer: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump)]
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
    /// CHECK: the handler requires this to be one of the party's recorded members;
    /// it can only receive lamports here.
    #[account(mut)]
    pub member: UncheckedAccount<'info>,
}

/// Pays one member of one party, after entries have stopped and before the pool is closed.
/// Each member is paid at most once and the running total can never exceed the stakes.
///
/// Whether a payout is a refund is the program's own decision. In a refunded pool (too few
/// complete parties, or no clear), and for every member of a party that never filled, it is
/// exactly the entry. Otherwise it is a share of a prize, and the program holds the server to
/// the published rule as far as it can see it:
///
/// - the party has a posted clear;
/// - its members' shares are equal, with the lamports that do not divide in slot 0;
/// - when the last member is paid, the party's prize is at least 1.5 times its stake, no more
///   than the pool's paid places have been paid, the first prize went to the party with the
///   pool's best clear, and no later prize is above the first.
///
/// So the server must pay first place in full before any other prize. The order of places two
/// and below, and the weights, are the server's (`server/src/chain/payout.ts`); the sum check in
/// `close_pool` makes the amounts add up.
///
/// **The way out.** If the server is gone, its stakes must not be stuck: from WAY_OUT_SECONDS
/// after the closing time anyone may send `pay_out`, and it pays the member's stake back,
/// nothing else. It is open only while no prize has been paid, and its first use makes the pool
/// a refunded pool for good (`RiftPool::way_out`), so the authority, if it returns, can only
/// finish the refund and close the pool as one. A pool whose prizes had begun is the
/// authority's to finish.
pub fn handle_pay_out(ctx: Context<PayOut>, amount: u64) -> Result<()> {
    let now = Clock::get()?.unix_timestamp;
    let pool = &mut ctx.accounts.pool;
    pool.require_settling(now)?;
    if ctx.accounts.signer.key() != ctx.accounts.config.authority {
        let opens = pool.closes_ts.checked_add(WAY_OUT_SECONDS).ok_or(NoonfallError::MathOverflow)?;
        require!(now >= opens, NoonfallError::Unauthorized);
        require!(pool.no_prize_paid(), NoonfallError::NotARefund);
        pool.way_out = true;
    }

    let party = &mut ctx.accounts.party;
    let slot = party.slot_of(&ctx.accounts.member.key()).ok_or(NoonfallError::WrongMember)?;
    require!(!party.paid[slot], NoonfallError::AlreadyPaid);
    require!(amount > 0, NoonfallError::InvalidAmount);

    let refund = pool.is_refund() || !party.is_full(pool);
    if refund {
        // Nobody could have played, or nobody won: the stake goes back, no more, no less.
        require!(amount == pool.entry_lamports, NoonfallError::WrongAmount);
    } else {
        require!(party.has_clear(), NoonfallError::InvalidClear);
        require!(party.fits_split(slot, amount), NoonfallError::UnevenSplit);
    }
    let paid = pool.paid_lamports.checked_add(amount).ok_or(NoonfallError::Overpaid)?;
    require!(paid <= pool.total_lamports, NoonfallError::Overpaid);

    let first_of_party = party.paid_count() == 0;
    pool.paid_lamports = paid;
    if refund {
        pool.refunded_lamports = pool.refunded_lamports.checked_add(amount).ok_or(NoonfallError::MathOverflow)?;
    }
    party.paid[slot] = true;
    party.payouts[slot] = amount;
    let party_complete = party.paid_count() == party.member_count;

    // A part-paid party blocks the close, so a prize can never escape the checks below.
    if first_of_party {
        pool.parties_in_payment = pool.parties_in_payment.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
    }
    if party_complete {
        pool.parties_in_payment = pool.parties_in_payment.checked_sub(1).ok_or(NoonfallError::MathOverflow)?;
    }

    if party_complete && !refund {
        let prize = party.paid_total()?;
        // At least 1.5 times the stake, tested without rounding: prize × 2 ≥ stake × 3.
        require!(
            (prize as u128) * 2 >= (pool.party_stake()? as u128) * 3,
            NoonfallError::BelowFloor
        );
        require!(pool.prize_parties < pool.max_prizes(), NoonfallError::TooManyPaid);
        if pool.prize_parties == 0 {
            require_keys_eq!(party.key(), pool.best_party, NoonfallError::NotBestParty);
            pool.top_payout = prize;
        } else {
            require!(prize <= pool.top_payout, NoonfallError::AboveFirstPrize);
        }
        pool.prize_parties = pool.prize_parties.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
    }

    // The pool account is owned by this program, so its lamports are moved directly.
    // It always keeps its rent: at most `total_lamports` ever leaves it.
    ctx.accounts.pool.sub_lamports(amount)?;
    ctx.accounts.member.add_lamports(amount)?;

    emit!(MemberPaid {
        pool_id: ctx.accounts.pool.pool_id,
        party_id: ctx.accounts.party.party_id,
        member: ctx.accounts.member.key(),
        member_index: slot as u8,
        amount,
        refund,
    });
    Ok(())
}
