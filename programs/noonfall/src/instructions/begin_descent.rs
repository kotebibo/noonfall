use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Character, CharacterV2, Config, DescentBegun, Membership, PartyEntry, RiftPool},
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
    pub party: Option<Box<Account<'info, PartyEntry>>>,
    pub membership: Option<Box<Account<'info, Membership>>>,
}

/// Locks an alive character for a run (the server sends it before `start`, C5). For a pool
/// attempt the party must be the pool's and hold this character. The band is checked again
/// unless every descent the character has made since it entered was an attempt of this party
/// (amended C6, canon section 11): growing inside the pool keeps a place in it, while levelling
/// anywhere else since entering is caught here.
pub fn handle_begin_descent(ctx: Context<BeginDescent>, descent_id: u64) -> Result<()> {
    // A descent is recorded as v2 (C6 M2): a v1 account is migrated first.
    CharacterV2::load(&ctx.accounts.character.to_account_info())?;
    let character = &mut ctx.accounts.character;
    character.require_alive()?;

    let (pool_key, membership_key) = match (&ctx.accounts.pool, &ctx.accounts.party, &ctx.accounts.membership) {
        (None, None, None) => (Pubkey::default(), Pubkey::default()),
        (Some(pool), Some(party), Some(membership)) => {
            let pool_key = pool.key();
            require!(party.pool == pool_key, NoonfallError::NotPartyCharacter);
            let slot = party.slot_of_character(&character.asset).ok_or(NoonfallError::NotPartyCharacter)?;
            let membership_key = Pubkey::find_program_address(
                &[MEMBER_SEED, pool_key.as_ref(), character.owner.as_ref()],
                ctx.program_id,
            ).0;
            require!(
                membership.key() == membership_key
                    && membership.party == party.key()
                    && membership.character == character.asset
                    && membership.index as usize == slot,
                NoonfallError::NotPartyCharacter
            );
            let recorded_here = u32::from(membership.descents_at_entry) + u32::from(membership.recorded_pool_descents);
            let only_this_party = u32::from(character.descents) == recorded_here;
            if !only_this_party {
                character.require_in_band(pool.band)?;
            }
            (pool_key, membership_key)
        }
        // Part of a pool attempt without the rest names no attempt.
        _ => return err!(NoonfallError::NotPartyCharacter),
    };

    character.lock(descent_id, Clock::get()?.unix_timestamp, membership_key);

    emit!(DescentBegun { asset: character.asset, descent_id, pool: pool_key, level: character.level });
    Ok(())
}
