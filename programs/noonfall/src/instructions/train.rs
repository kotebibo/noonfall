use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Character, TrainPoint, Trained},
};

#[derive(Accounts)]
pub struct Train<'info> {
    pub owner: Signer<'info>,
    #[account(
        mut,
        seeds = [CHARACTER_SEED, character.asset.as_ref()],
        bump = character.bump,
        constraint = character.owner == owner.key() @ NoonfallError::NotOwner
    )]
    pub character: Box<Account<'info, Character>>,
}

/// Spends unspent training on sub-stats, in whole points (canon section 5). The race's ceilings
/// bind training; the creation caps do not (the structural caps are effect caps the simulation
/// applies, so points past them are wasted, not refused). Nothing lowers a stat: no respec.
pub fn handle_train(ctx: Context<Train>, spend: Vec<TrainPoint>) -> Result<()> {
    let character = &mut ctx.accounts.character;
    character.require_alive()?;
    require!(
        !spend.is_empty()
            && spend.len() <= STAT_COUNT
            && spend.iter().all(|p| (p.stat as usize) < STAT_COUNT && p.points > 0),
        NoonfallError::InvalidStat
    );

    let mut cost: u32 = 0;
    for p in &spend {
        cost += p.points as u32 * BP_PER_POINT[p.stat as usize] as u32;
    }
    require!(cost <= character.training_unspent as u32, NoonfallError::NotEnoughTraining);

    // Entries for the same sub-stat add up, and the ceiling applies to the sum.
    let ceilings = &RACE_CEILING[character.race as usize - 1];
    for p in &spend {
        let s = p.stat as usize;
        let after = character.stats[s].checked_add(p.points).filter(|&v| v <= ceilings[s]);
        character.stats[s] = after.ok_or(NoonfallError::AboveCeiling)?;
    }
    // cost ≤ training_unspent ≤ u16::MAX, and unspent + spent stays 30 × (level − 1).
    character.training_unspent -= cost as u16;
    character.training_spent = character.training_spent.checked_add(cost as u16).ok_or(NoonfallError::MathOverflow)?;

    emit!(Trained { asset: character.asset, spend, training_unspent: character.training_unspent });
    Ok(())
}
