use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Character, Config, DescentBegun, PartyEntry, RiftPool},
};

#[derive(Accounts)]
pub struct BeginDescent<'info> {
    pub authority: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    #[account(mut, seeds = [CHARACTER_SEED, character.asset.as_ref()], bump = character.bump)]
    pub character: Box<Account<'info, Character>>,
    /// A pool attempt names its pool and party; any other descent leaves both out.
    pub pool: Option<Box<Account<'info, RiftPool>>>,
    pub party: Option<Box<Account<'info, PartyEntry>>>,
}

/// Locks an alive character for a run (the server sends it before `start`, C5). For a pool
/// attempt the party must be the pool's and hold this character, and the band is checked again:
/// a character may have levelled between entering the pool and playing it.
pub fn handle_begin_descent(ctx: Context<BeginDescent>, descent_id: u64) -> Result<()> {
    let character = &mut ctx.accounts.character;
    character.require_alive()?;

    let pool_key = match (&ctx.accounts.pool, &ctx.accounts.party) {
        (None, None) => Pubkey::default(),
        (Some(pool), Some(party)) => {
            require!(party.pool == pool.key() && party.has_character(&character.asset), NoonfallError::NotPartyCharacter);
            character.require_in_band(pool.band)?;
            pool.key()
        }
        // One without the other names no pool attempt.
        _ => return err!(NoonfallError::NotPartyCharacter),
    };

    character.state = STATE_DESCENT;
    character.descent_id = descent_id;
    character.descent_ts = Clock::get()?.unix_timestamp;

    emit!(DescentBegun { asset: character.asset, descent_id, pool: pool_key, level: character.level });
    Ok(())
}
