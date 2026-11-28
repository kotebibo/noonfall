use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{level_for, Character, CharacterDied, CharacterV2, Config, DescentRecorded, EssenceSlot, Membership, WalletRecord},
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
    /// A monster number 1 to 511; 32,768 + n for trap n; 49,152 + n for field effect n; 0 unknown (C10 M2).
    pub cause: u16,
}

/// A mintable item carried out by this delver (C11): `id` its `items.json` number, `asset` set
/// for an item asset carried in (refused: not yet) and `None` for a new find, which is minted
/// with `core-asset` (T-037) and refused without it.
#[derive(AnchorSerialize, AnchorDeserialize, Clone, Copy, PartialEq, Eq, Debug)]
pub struct ItemOut {
    pub id: u16,
    pub asset: Option<Pubkey>,
}

/// What a verified (or rejected) run gives one character: DescentRecord v2 (C11 as amended for M2).
#[derive(AnchorSerialize, AnchorDeserialize, Clone, PartialEq, Eq, Debug)]
pub struct DescentRecord {
    /// The run id's 8 bytes, little-endian (`begin_descent`'s).
    pub descent_id: u64,
    /// The input hash of the run's merged log (C3).
    pub input_hash: [u8; 32],
    /// Includes +2 for each first portal.
    pub xp_gained: u32,
    /// The level at the end; the program checks it against its own XP table.
    pub level: u8,
    /// Monster numbers first killed in this run.
    pub first_kills: Vec<u16>,
    pub essences: Vec<EssenceIn>,
    /// The Bell entered; 0 for a rift run. Replaces v1's `bells`.
    pub bell_id: u32,
    /// The deepest floor reached; kept as `deepest_floor` when larger.
    pub floor: u8,
    /// Bit n - 1: floor n's portal first opened in this run.
    pub portals: u16,
    /// Persistent curse stacks after the run: 0, or 15 to 30 (for the dead, the stacks at death).
    pub curses: u8,
    /// Open-rift numbers entered, at most 8; empty when `bell_id` is 0.
    pub rifts: Vec<u8>,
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
    /// The holder's wallet, the owner of any item minted (feature `core-asset`, as are the four
    /// below; the item assets themselves follow as remaining accounts, one per item in order).
    /// CHECK: only its address is used, and it must be the character's owner.
    #[cfg(feature = "core-asset")]
    #[account(address = character.owner @ NoonfallError::NotOwner)]
    pub owner: UncheckedAccount<'info>,
    /// The owner's purse, which pays each mint (C10).
    #[cfg(feature = "core-asset")]
    #[account(mut, seeds = [PURSE_SEED, character.owner.as_ref()], bump)]
    pub purse: SystemAccount<'info>,
    /// CHECK: the items collection PDA; Core checks the rest.
    #[cfg(feature = "core-asset")]
    #[account(mut, seeds = [ITEMS_SEED], bump)]
    pub items: UncheckedAccount<'info>,
    /// CHECK: the address is Core's.
    #[cfg(feature = "core-asset")]
    #[account(address = mpl_core::ID)]
    pub core_program: UncheckedAccount<'info>,
    #[cfg(feature = "core-asset")]
    pub system_program: Program<'info, System>,
}

/// Writes a run's result to a locked character and unlocks it, alive or dead for ever. Sent
/// only after the server's re-run (C5): everything gained before a death is written with it.
pub fn handle_record_descent<'info>(
    ctx: Context<'info, RecordDescent<'info>>,
    record: DescentRecord,
) -> Result<()> {
    // DescentRecord v2 writes the v2 part (C6 M2): a v1 account is migrated first.
    let info = ctx.accounts.character.to_account_info();
    let mut v2 = CharacterV2::load(&info)?;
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

    character.descents = character.descents.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
    character.deepest_floor = character.deepest_floor.max(record.floor);
    // Items: refused without item assets. With them, only new finds of mintable items, carried
    // out by a delver standing at the end (a wipe or an item left in remains lists none, C11).
    require!(ITEMS_ENABLED || record.items.is_empty(), NoonfallError::ItemsNotEnabled);
    require!(record.items.len() <= MAX_ITEMS_OUT, NoonfallError::InvalidItem);
    require!(record.items.is_empty() || record.death.is_none(), NoonfallError::InvalidItem);
    for item in &record.items {
        // Carrying an item asset in (C10: frozen by begin_descent, settled here) is not built yet.
        require!(item.asset.is_none(), NoonfallError::ItemsNotEnabled);
        require!(mintable_item(item.id).is_some(), NoonfallError::InvalidItem);
    }
    // Milestone 2 (C6 as amended), in this order: the Bell, first portals, curses, open rifts.
    if record.bell_id != 0 {
        // Each Bell counts once towards the character's age, and never an older one.
        require!(record.bell_id > v2.last_bell, NoonfallError::StaleBell);
        character.bells_entered = character.bells_entered.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
        v2.last_bell = record.bell_id;
    }
    require!(record.portals & v2.first_portals == 0, NoonfallError::PortalTwice);
    v2.first_portals |= record.portals;
    require!(
        record.curses == 0 || (CURSE_PERSIST..=CURSE_LIMIT).contains(&record.curses),
        NoonfallError::InvalidCurses
    );
    v2.curse_stacks = record.curses;
    require!(
        record.rifts.len() <= MAX_RIFTS_OUT && (record.bell_id != 0 || record.rifts.is_empty()),
        NoonfallError::InvalidRift
    );
    for &rift in &record.rifts {
        require!((1..=MAX_OPEN_RIFT).contains(&rift), NoonfallError::InvalidRift);
        // Entered at Bell b, a rift opens to the character again from Bell b + 4; the same rift
        // twice in one record is entered at the same Bell, so the second is too soon.
        let last = v2.rift_bells[rift as usize];
        let reopens = last.checked_add(RIFT_REOPEN_BELLS).ok_or(NoonfallError::MathOverflow)?;
        require!(last == 0 || record.bell_id >= reopens, NoonfallError::RiftTooSoon);
        v2.rift_bells[rift as usize] = record.bell_id;
    }
    v2.store(&info)?;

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
        bell_id: record.bell_id,
    });

    #[cfg(feature = "core-asset")]
    if !record.items.is_empty() {
        let origin = crate::core_asset::ItemOrigin { character: character.asset, descent: character.descents };
        mint_items(&ctx, &record.items, &origin)?;
    }
    Ok(())
}

/// Mints each item at its address, paid by the holder's purse; an item the purse cannot pay
/// for is owed (`ItemOwed`), and nothing is minted for it. The record is written either way.
#[cfg(feature = "core-asset")]
fn mint_items<'info>(
    ctx: &Context<'info, RecordDescent<'info>>,
    items: &[ItemOut],
    origin: &crate::core_asset::ItemOrigin,
) -> Result<()> {
    use crate::{
        core_asset::{item_mint_cost, mint_item_asset, ItemAccounts},
        state::{ItemMinted, ItemOwed},
    };

    let a = &ctx.accounts;
    require!(ctx.remaining_accounts.len() >= items.len(), NoonfallError::InvalidItem);
    let owner = a.owner.key();
    let accounts = ItemAccounts {
        core_program: &a.core_program.to_account_info(),
        collection: &a.items.to_account_info(),
        config: &a.config.to_account_info(),
        owner: &a.owner.to_account_info(),
        purse: &a.purse.to_account_info(),
        system_program: &a.system_program.to_account_info(),
    };
    let config_bump = [a.config.bump];
    let config_seeds: &[&[u8]] = &[CONFIG_SEED, &config_bump];
    let purse_bump = [ctx.bumps.purse];
    let purse_seeds: &[&[u8]] = &[PURSE_SEED, owner.as_ref(), &purse_bump];
    let descent = origin.descent.to_le_bytes();
    let needed = item_mint_cost()?;

    for (place, item) in items.iter().enumerate() {
        let spec = mintable_item(item.id).ok_or(NoonfallError::InvalidItem)?;
        let place_byte = [place as u8];
        let (address, bump) = Pubkey::find_program_address(
            &[ITEM_SEED, origin.character.as_ref(), &descent, &place_byte],
            ctx.program_id,
        );
        let asset = &ctx.remaining_accounts[place];
        require!(asset.key() == address && asset.is_writable, NoonfallError::InvalidItem);

        let held = accounts.purse.lamports();
        if held < needed {
            emit!(ItemOwed {
                item: address,
                character: origin.character,
                descent: origin.descent,
                place: place as u8,
                number: spec.number,
                owner,
                needed,
                purse: held,
            });
            continue;
        }
        let item_bump = [bump];
        let item_seeds: &[&[u8]] = &[ITEM_SEED, origin.character.as_ref(), &descent, &place_byte, &item_bump];
        mint_item_asset(&accounts, asset, spec, origin, a.config.treasury, &[item_seeds, purse_seeds, config_seeds])?;
        emit!(ItemMinted {
            item: address,
            character: origin.character,
            descent: origin.descent,
            place: place as u8,
            number: spec.number,
            owner,
        });
    }
    Ok(())
}
