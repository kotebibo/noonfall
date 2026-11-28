use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{level_for, Character, CharacterDied, Config, DescentRecorded, EssenceSlot, Membership, WalletRecord},
};

/// An essence absorbed in the run (C11), with the rated grade the authority read from essences.json.
#[derive(AnchorSerialize, AnchorDeserialize, Clone, Copy, PartialEq, Eq, Debug)]
pub struct EssenceIn {
    pub slot: u8,
    pub id: u16,
    pub grade: u8,
    pub rated: u8,
    pub colour: u8,
}

/// How the character died (C11).
#[derive(AnchorSerialize, AnchorDeserialize, Clone, Copy, PartialEq, Eq, Debug)]
pub struct DeathIn {
    pub tick: u32,
    /// A monster number; 32,768 + n for hazard n; 0 unknown.
    pub cause: u16,
}

/// An item asset carried out by this delver (C11); refused until item assets ship.
#[derive(AnchorSerialize, AnchorDeserialize, Clone, Copy, PartialEq, Eq, Debug)]
pub struct ItemOut {
    pub id: u16,
    pub asset: Option<Pubkey>,
}

/// What a verified (or rejected) run gives one character (C11).
#[derive(AnchorSerialize, AnchorDeserialize, Clone, PartialEq, Eq, Debug)]
pub struct DescentRecord {
    /// The run id's 8 bytes, little-endian (`begin_descent`'s).
    pub descent_id: u64,
    /// The input hash of the run's merged log (C3).
    pub input_hash: [u8; 32],
    pub xp_gained: u32,
    /// The level at the end; the program checks it against its own XP table.
    pub level: u8,
    /// Monster numbers first killed in this run.
    pub first_kills: Vec<u16>,
    pub essences: Vec<EssenceIn>,
    /// 1 when the rift's kind is "floor", else 0.
    pub bells: u8,
    /// The rift's floor; kept as `deepest_floor` when larger.
    pub floor: u8,
    pub death: Option<DeathIn>,
    pub items: Vec<ItemOut>,
}

#[derive(Accounts)]
pub struct RecordDescent<'info> {
    pub authority: Signer<'info>,
    #[account(seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    #[account(mut, seeds = [CHARACTER_SEED, character.asset.as_ref()], bump = character.bump)]
    pub character: Box<Account<'info, Character>>,
    /// The owner's record: a death empties its `living`.
    #[account(mut, seeds = [WALLET_SEED, character.owner.as_ref()], bump = wallet_record.bump)]
    pub wallet_record: Box<Account<'info, WalletRecord>>,
    /// Required only for a pool descent. Its address must match the membership in the lock.
    #[account(mut)]
    pub membership: Option<Box<Account<'info, Membership>>>,
}

/// Writes a run's result to a locked character and unlocks it, alive or dead for ever. Sent
/// only after the server's re-run (C5): everything gained before a death is written with it.
pub fn handle_record_descent(ctx: Context<RecordDescent>, record: DescentRecord) -> Result<()> {
    let character = &mut ctx.accounts.character;
    require!(character.state == STATE_DESCENT, NoonfallError::NotInDescent);
    require!(character.descent_id == record.descent_id, NoonfallError::WrongDescent);
    let locked_membership = character.descent_membership();
    match &ctx.accounts.membership {
        None => require!(locked_membership == Pubkey::default(), NoonfallError::NotPartyCharacter),
        Some(membership) => require!(
            membership.key() == locked_membership && membership.character == character.asset,
            NoonfallError::NotPartyCharacter
        ),
    }

    // Experience and the level it reaches; 30 bp of training per level gained.
    character.xp = character.xp.checked_add(record.xp_gained).ok_or(NoonfallError::MathOverflow)?;
    let level = level_for(character.xp);
    require!(level == record.level, NoonfallError::LevelMismatch);
    let gained = level.saturating_sub(character.level) as u16;
    character.training_unspent = character
        .training_unspent
        .checked_add(gained * TRAINING_BP_PER_LEVEL)
        .ok_or(NoonfallError::MathOverflow)?;
    character.level = level;

    // First kills: new monster numbers only (a repeat inside the record is a repeat too).
    for &monster in &record.first_kills {
        require!((1..=MAX_MONSTER).contains(&monster) && !character.has_killed(monster), NoonfallError::AlreadyKilled);
        character.set_killed(monster);
    }

    // Essences go to empty slots that the new level has opened.
    for e in &record.essences {
        require!(
            e.slot < level
                && e.id > 0
                && (1..=9).contains(&e.grade)
                && (1..=e.grade).contains(&e.rated)
                && (1..=MAX_COLOUR).contains(&e.colour),
            NoonfallError::InvalidEssence
        );
        let slot = &mut character.essences[e.slot as usize];
        require!(slot.id == 0, NoonfallError::SlotTaken);
        *slot = EssenceSlot { id: e.id, grade: e.grade, rated: e.rated, colour: e.colour };
    }

    character.bells_entered = character.bells_entered.checked_add(record.bells as u16).ok_or(NoonfallError::MathOverflow)?;
    character.descents = character.descents.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
    character.deepest_floor = character.deepest_floor.max(record.floor);
    require!(ITEMS_ENABLED || record.items.is_empty(), NoonfallError::ItemsNotEnabled);
    if let Some(membership) = &mut ctx.accounts.membership {
        membership.recorded_pool_descents = membership
            .recorded_pool_descents
            .checked_add(1)
            .ok_or(NoonfallError::MathOverflow)?;
    }

    let descent_id = character.descent_id;
    character.unlock();
    match record.death {
        Some(death) => {
            let slot = Clock::get()?.slot;
            character.state = STATE_DEAD;
            character.died_slot = slot;
            character.death_input_hash = record.input_hash;
            character.death_tick = death.tick;
            character.death_cause = death.cause;
            let wallet = &mut ctx.accounts.wallet_record;
            if wallet.living == character.asset {
                wallet.living = Pubkey::default();
            }
            wallet.deaths = wallet.deaths.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
            emit!(CharacterDied {
                asset: character.asset,
                slot,
                input_hash: record.input_hash,
                tick: death.tick,
                cause: death.cause,
                level,
            });
        }
        None => character.state = STATE_ALIVE,
    }

    emit!(DescentRecorded {
        asset: character.asset,
        descent_id,
        input_hash: record.input_hash,
        xp: character.xp,
        level,
        died: record.death.is_some(),
    });
    Ok(())
}
