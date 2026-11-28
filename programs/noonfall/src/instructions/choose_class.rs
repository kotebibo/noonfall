use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Character, ClassChosen, Config},
};

#[derive(Accounts)]
pub struct ChooseClass<'info> {
    pub owner: Signer<'info>,
    #[account(
        mut,
        seeds = [CHARACTER_SEED, character.asset.as_ref()],
        bump = character.bump,
        constraint = character.owner == owner.key() @ NoonfallError::NotOwner
    )]
    pub character: Box<Account<'info, Character>>,
    /// Holds the class gate, `max_class` (C6, CR-003).
    #[account(seeds = [CONFIG_SEED], bump = config.bump)]
    pub config: Account<'info, Config>,
}

/// A name is 1 to 24 bytes of UTF-8 then zero padding, with no control character (C6).
pub fn valid_name(name: &[u8; NAME_LEN]) -> bool {
    let len = name.iter().position(|&b| b == 0).unwrap_or(NAME_LEN);
    len > 0
        && name[len..].iter().all(|&b| b == 0)
        && core::str::from_utf8(&name[..len]).is_ok_and(|text| !text.chars().any(char::is_control))
}

/// The owner's one choice after seeing the roll: the class (once, never changed), the name and
/// the look. Dealt → alive.
pub fn handle_choose_class(ctx: Context<ChooseClass>, class: u8, name: [u8; NAME_LEN], look: u8) -> Result<()> {
    let max_class = ctx.accounts.config.max_class;
    let character = &mut ctx.accounts.character;
    require!(character.state == STATE_DEALT, NoonfallError::NotDealt);
    // 1 to the gate: 3 in milestone 1, 5 once the authority raises it for Mender and Caster.
    require!((CLASS_FIRST..=max_class).contains(&class), NoonfallError::ClassNotAvailable);
    require!(valid_name(&name) && look < LOOK_COUNT, NoonfallError::InvalidChoice);

    character.class = class;
    character.name = name;
    character.look = look;
    character.state = STATE_ALIVE;

    emit!(ClassChosen { asset: character.asset, class, name, look });
    Ok(())
}
