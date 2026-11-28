use anchor_lang::prelude::*;

use crate::{constants::*, error::NoonfallError, state::Config};

#[derive(Accounts)]
pub struct SetMaxClass<'info> {
    pub authority: Signer<'info>,
    #[account(mut, seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
}

/// The class gate of C6 (CR-003): `choose_class` accepts 1 to `max_class`. Milestone 1 plays
/// three classes; milestone 2 raises the gate to five once the simulation's Mender and Caster
/// are complete, with no program upgrade. Never below the three classes of milestone 1, never
/// above the classes the program knows. A character's class is chosen once, so moving the gate
/// changes only the classes offered to characters not yet given one.
pub fn handle_set_max_class(ctx: Context<SetMaxClass>, max_class: u8) -> Result<()> {
    require!((MIN_MAX_CLASS..=MAX_CLASS).contains(&max_class), NoonfallError::InvalidChoice);
    ctx.accounts.config.max_class = max_class;
    Ok(())
}
