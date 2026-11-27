use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Character, Config, DescentAbandoned},
};

#[derive(Accounts)]
pub struct AbandonDescent<'info> {
    /// The authority at any time (a void run, C5), or anyone once ABANDON_SECONDS have passed.
    pub signer: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump)]
    pub config: Account<'info, Config>,
    #[account(mut, seeds = [CHARACTER_SEED, character.asset.as_ref()], bump = character.bump)]
    pub character: Box<Account<'info, Character>>,
}

/// Unlocks a character with nothing changed: in descent → alive. It gives the server no new
/// power, since withholding a record ends the same way after 7,200 s.
pub fn handle_abandon_descent(ctx: Context<AbandonDescent>) -> Result<()> {
    let character = &mut ctx.accounts.character;
    require!(character.state == STATE_DESCENT, NoonfallError::NotInDescent);
    let by = ctx.accounts.signer.key();
    if by != ctx.accounts.config.authority {
        let free_at = character.descent_ts.checked_add(ABANDON_SECONDS).ok_or(NoonfallError::MathOverflow)?;
        require!(Clock::get()?.unix_timestamp >= free_at, NoonfallError::TooEarlyToAbandon);
    }

    let descent_id = character.descent_id;
    character.unlock();
    character.state = STATE_ALIVE;

    emit!(DescentAbandoned { asset: character.asset, descent_id, by });
    Ok(())
}
