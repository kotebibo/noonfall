use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Character, Config, DescentBegun, Membership, PartyEntry, RiftPool},
};

#[derive(Accounts)]
pub struct BeginDescent<'info> {
    pub authority: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    #[account(mut, seeds = [CHARACTER_SEED, character.asset.as_ref()], bump = character.bump)]
    pub character: Box<Account<'info, Character>>,
    /// A pool attempt names its pool, the party and the member's membership; any other descent
    /// leaves all three out.
    pub pool: Option<Box<Account<'info, RiftPool>>>,
    #[account(mut)]
    pub party: Option<Box<Account<'info, PartyEntry>>>,
    pub membership: Option<Box<Account<'info, Membership>>>,
}

/// Locks an alive character for a run (the server sends it before `start`, C5). For a pool
/// attempt the party must be the pool's and hold this character. The band is checked again
/// unless every descent the character has made since it entered was an attempt of this party
/// (amended C6, canon section 11): growing inside the pool keeps a place in it, while levelling
/// anywhere else since entering is caught here.
pub fn handle_begin_descent(ctx: Context<BeginDescent>, descent_id: u64) -> Result<()> {
    let character = &mut ctx.accounts.character;
    character.require_alive()?;

    let pool_key = match (&ctx.accounts.pool, &mut ctx.accounts.party, &ctx.accounts.membership) {
        (None, None, None) => Pubkey::default(),
        (Some(pool), Some(party), Some(membership)) => {
            require!(party.pool == pool.key(), NoonfallError::NotPartyCharacter);
            let slot = party.slot_of_character(&character.asset).ok_or(NoonfallError::NotPartyCharacter)?;
            require!(
                membership.party == party.key()
                    && membership.character == character.asset
                    && membership.index as usize == slot,
                NoonfallError::NotPartyCharacter
            );
            let begun = party.attempts_begun[slot];
            let only_this_party = character.descents as u32 == membership.descents_at_entry as u32 + begun as u32;
            if !only_this_party {
                character.require_in_band(pool.band)?;
            }
            party.attempts_begun[slot] = begun.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
            pool.key()
        }
        // Part of a pool attempt without the rest names no attempt.
        _ => return err!(NoonfallError::NotPartyCharacter),
    };

    character.state = STATE_DESCENT;
    character.descent_id = descent_id;
    character.descent_ts = Clock::get()?.unix_timestamp;

    emit!(DescentBegun { asset: character.asset, descent_id, pool: pool_key, level: character.level });
    Ok(())
}
