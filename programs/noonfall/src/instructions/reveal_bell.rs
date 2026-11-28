use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Bell, BellRevealed},
};

#[derive(Accounts)]
pub struct RevealBell<'info> {
    /// Anyone: it only pays the fee. The seed is public at this time whoever sends it.
    pub payer: Signer<'info>,
    #[account(mut, seeds = [BELL_SEED, &bell.bell_id.to_le_bytes()], bump = bell.bump)]
    pub bell: Account<'info, Bell>,
}

/// Publishes Bell `bell_id`'s seed once its last rebuilt floor has closed, at the ring of the
/// next Bell (C12), and only if it is the seed committed before the Bell (C6 M2).
pub fn handle_reveal_bell(ctx: Context<RevealBell>, seed: [u8; 32]) -> Result<()> {
    let now = Clock::get()?.unix_timestamp;
    let bell = &mut ctx.accounts.bell;
    let open = i64::from(bell.bell_id)
        .checked_mul(BELL_SECONDS)
        .and_then(|ring| ring.checked_add(BELL_REVEAL_SECONDS))
        .ok_or(NoonfallError::MathOverflow)?;
    require!(now >= open, NoonfallError::TooEarlyToReveal);
    require!(bell.revealed_ts == 0, NoonfallError::AlreadyRevealed);
    require!(solana_sha256_hasher::hash(&seed).to_bytes() == bell.commitment, NoonfallError::BellSeedMismatch);

    bell.seed = seed;
    bell.revealed_ts = now;

    emit!(BellRevealed { bell_id: bell.bell_id, seed });
    Ok(())
}
