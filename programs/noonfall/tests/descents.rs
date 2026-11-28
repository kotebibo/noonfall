//! Descents (contracts C6, C10 and C11): begin_descent, record_descent, abandon_descent and death
//! for ever, run inside LiteSVM against the built `target/deploy/noonfall.so`.

mod common;

use common::*;

fn u16_at(data: &[u8], at: usize) -> u16 {
    u16::from_le_bytes(data[at..at + 2].try_into().unwrap())
}
fn u32_at(data: &[u8], at: usize) -> u32 {
    u32::from_le_bytes(data[at..at + 4].try_into().unwrap())
}
fn u64_at(data: &[u8], at: usize) -> u64 {
    u64::from_le_bytes(data[at..at + 8].try_into().unwrap())
}

#[test]
fn a_descent_locks_the_character_and_its_record_unlocks_it() {
    let mut w = World::new();
    let owner = w.wallet();
    let stranger = w.wallet();
    let asset = w.alive(&owner);

    refused(w.begin_as(&stranger, &asset, None, 77), NoonfallError::Unauthorized);
    refused(w.begin_as(&owner, &asset, None, 77), NoonfallError::Unauthorized);
    let logs = w.begin(&asset, 77).unwrap();
    assert_eq!(events(&logs), 1, "DescentBegun");
    let c = w.character(&asset);
    assert_eq!((c.state, c.descent_id, c.descent_ts), (STATE_DESCENT, 77, w.now()));
    let data = w.raw(&character_pda(&asset));
    assert_eq!((data[76], u64_at(&data, 345)), (STATE_DESCENT, 77));

    // Locked: no training, no second lock, no class.
    refused(w.train(&owner, &asset, &[(stat::BON, 1)]), NoonfallError::InDescent);
    refused(w.begin(&asset, 78), NoonfallError::InDescent);
    refused(w.choose(&owner, &asset, 2, name("Other"), 0), NoonfallError::NotDealt);

    // Only the authority writes the record, and only for this descent.
    refused(w.record_as(&stranger, &asset, descent(77, 3, 2)), NoonfallError::Unauthorized);
    refused(w.record(&asset, descent(76, 3, 2)), NoonfallError::WrongDescent);
    let logs = w.record(&asset, descent(77, 3, 2)).unwrap();
    assert_eq!(events(&logs), 1, "DescentRecorded");
    let c = w.character(&asset);
    assert_eq!((c.state, c.descent_id, c.xp, c.level, c.descents), (STATE_ALIVE, 0, 3, 2, 1));
    assert_eq!((c.training_unspent, c.training_spent), (30, 0), "reaching level 2 leaves 30 bp unspent");

    // A retry after success (the hook's "done") meets NotInDescent.
    refused(w.record(&asset, descent(77, 3, 2)), NoonfallError::NotInDescent);
    assert_eq!(w.character(&asset).xp, 3);

    // STR costs 10 bp and has no race ceiling, so every dealt character can spend its 30 bp.
    let strength = c.stats[stat::STR as usize];
    w.train(&owner, &asset, &[(stat::STR, 3)]).unwrap();
    let trained = w.character(&asset);
    assert_eq!(trained.stats[stat::STR as usize], strength + 3);
    assert_eq!((trained.training_unspent, trained.training_spent), (0, 30));

    // Only an alive character is locked.
    let other = w.wallet();
    let rolled = w.roll(&other).unwrap();
    refused(w.begin(&rolled, 1), NoonfallError::NotAlive);
    let commit = w.character(&rolled).commit_slot;
    w.slot_window(commit, commit + 3, &[]);
    w.reveal(&rolled).unwrap();
    refused(w.begin(&rolled, 1), NoonfallError::NotAlive);
}

#[test]
fn the_level_must_be_the_one_the_xp_table_gives() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive(&owner);

    // 8 XP is level 2, 9 is level 3 (canon: 3, 9, 22, ...).
    w.begin(&asset, 1).unwrap();
    refused(w.record(&asset, descent(1, 8, 3)), NoonfallError::LevelMismatch);
    refused(w.record(&asset, descent(1, 8, 1)), NoonfallError::LevelMismatch);
    w.record(&asset, descent(1, 8, 2)).unwrap();
    w.begin(&asset, 2).unwrap();
    refused(w.record(&asset, descent(2, 1, 2)), NoonfallError::LevelMismatch);
    w.record(&asset, descent(2, 1, 3)).unwrap();
    let c = w.character(&asset);
    assert_eq!((c.xp, c.level, c.training_unspent), (9, 3, 60));

    // Several levels in one record: 30 bp for each.
    w.begin(&asset, 3).unwrap();
    w.record(&asset, descent(3, 541, 10)).unwrap();
    let c = w.character(&asset);
    assert_eq!((c.xp, c.level, c.training_unspent, c.training_spent), (550, 10, 270, 0));
    assert_eq!(c.training_unspent + c.training_spent, 30 * (c.level as u16 - 1));
    // Level 10 is the cap: more XP is kept, but no more levels or training.
    w.begin(&asset, 4).unwrap();
    refused(w.record(&asset, descent(4, 1_000, 11)), NoonfallError::LevelMismatch);
    w.record(&asset, descent(4, 1_000, 10)).unwrap();
    assert_eq!((w.character(&asset).xp, w.character(&asset).training_unspent), (1_550, 270));
    // A record with no XP is a descent too.
    w.begin(&asset, 5).unwrap();
    w.record(&asset, descent(5, 0, 10)).unwrap();
    assert_eq!(w.character(&asset).descents, 5);

    // XP that would pass u32 is refused.
    w.forge(&asset, |c| c.xp = u32::MAX - 1);
    w.begin(&asset, 6).unwrap();
    refused(w.record(&asset, descent(6, 2, 10)), NoonfallError::MathOverflow);
    assert_eq!(level_for(0), 1);
    assert_eq!(level_for(2), 1);
    assert_eq!(level_for(549), 9);
    assert_eq!(level_for(u32::MAX), 10);
}

#[test]
fn first_kills_and_essences_are_written_once() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive(&owner);

    // The Lantern Caves at level 1: the three grade-9 first kills (goblin 2, slinger 3,
    // razorhound 4) reach level 2 at 3 XP, and the first orb goes into slot 0.
    w.begin(&asset, 1).unwrap();
    let caves = DescentRecord { first_kills: vec![2, 3, 4], essences: vec![essence(0, 1)], ..descent(1, 3, 2) };
    w.record(&asset, caves).unwrap();
    let c = w.character(&asset);
    assert!(c.has_killed(2) && c.has_killed(3) && c.has_killed(4) && !c.has_killed(1) && !c.has_killed(5));
    let data = w.raw(&character_pda(&asset));
    assert_eq!(data[219], 0b0001_1100, "bits 2, 3 and 4 of byte 0 (offset 219)");
    assert_eq!(&data[164..169], &[1, 0, 9, 9, 5], "slot 0: id 1, grade 9, rated 9, green");

    w.begin(&asset, 2).unwrap();
    for kills in [vec![3], vec![0], vec![MAX_MONSTER + 1], vec![5, 5], vec![u16::MAX]] {
        let r = DescentRecord { first_kills: kills.clone(), ..descent(2, 0, 2) };
        refused(w.record(&asset, r), NoonfallError::AlreadyKilled);
    }
    let bad = [
        ("slot 2 at level 2", EssenceIn { slot: 2, ..essence(2, 2) }),
        ("slot 10", EssenceIn { slot: 10, ..essence(10, 2) }),
        ("no id", essence(1, 0)),
        ("grade 0", EssenceIn { grade: 0, rated: 0, ..essence(1, 2) }),
        ("grade 10", EssenceIn { grade: 10, rated: 9, ..essence(1, 2) }),
        ("rated 0", EssenceIn { rated: 0, ..essence(1, 2) }),
        ("rated worse than printed", EssenceIn { grade: 8, rated: 9, ..essence(1, 2) }),
        ("no colour", EssenceIn { colour: 0, ..essence(1, 2) }),
        ("colour 14", EssenceIn { colour: MAX_COLOUR + 1, ..essence(1, 2) }),
    ];
    for (what, e) in bad {
        let r = DescentRecord { essences: vec![e], ..descent(2, 0, 2) };
        let sent = w.record(&asset, r);
        assert!(matches!(&sent, Err(e) if e.contains(&format!("Custom({})", u32::from(NoonfallError::InvalidEssence)))), "{what}: {sent:?}");
    }
    refused(w.record(&asset, DescentRecord { essences: vec![essence(0, 2)], ..descent(2, 0, 2) }), NoonfallError::SlotTaken);
    let twice = vec![essence(1, 2), essence(1, 3)];
    refused(w.record(&asset, DescentRecord { essences: twice, ..descent(2, 0, 2) }), NoonfallError::SlotTaken);
    // Hoarfang's: printed 8, rated 6, rainbow, into slot 2 that the same record's level 3 opens.
    let hoarfang = EssenceIn { slot: 2, id: 5, grade: 8, rated: 6, colour: 13 };
    let rimehollow = DescentRecord {
        first_kills: vec![5, 6],
        essences: vec![essence(1, 3), hoarfang],
        bell_id: 1,
        floor: 1,
        ..descent(2, 6, 3)
    };
    w.record(&asset, rimehollow).unwrap();
    let c = w.character(&asset);
    assert_eq!(c.essences[1], EssenceSlot { id: 3, grade: 9, rated: 9, colour: 5 });
    assert_eq!(c.essences[2], EssenceSlot { id: 5, grade: 8, rated: 6, colour: 13 });
    assert!(c.has_killed(5) && c.has_killed(6));
    assert_eq!((c.xp, c.level, c.bells_entered, c.deepest_floor, c.descents), (9, 3, 1, 1, 2));
    // The highest monster number has its bit: byte 63, bit 7.
    w.begin(&asset, 3).unwrap();
    w.record(&asset, DescentRecord { first_kills: vec![MAX_MONSTER], ..descent(3, 0, 3) }).unwrap();
    assert_eq!(w.raw(&character_pda(&asset))[219 + 63], 0x80);
}

#[test]
fn bells_floors_and_items() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive(&owner);
    w.begin(&asset, 1).unwrap();
    // Without item assets every item is refused. With them (core-asset, tests/items.rs) a new
    // find is minted, but an item asset carried in is still refused until carrying in is built.
    #[cfg(not(feature = "core-asset"))]
    {
        let find = ItemOut { id: 9311, asset: None };
        refused(w.record(&asset, DescentRecord { items: vec![find], ..descent(1, 0, 1) }), NoonfallError::ItemsNotEnabled);
    }
    let carried = ItemOut { id: 9311, asset: Some(Pubkey::new_unique()) };
    refused(w.record(&asset, DescentRecord { items: vec![carried], ..descent(1, 0, 1) }), NoonfallError::ItemsNotEnabled);
    w.record(&asset, DescentRecord { bell_id: 987_654, floor: 2, ..descent(1, 0, 1) }).unwrap();
    w.begin(&asset, 2).unwrap();
    // A shallower floor or a training rift leaves the deepest floor where it was.
    w.record(&asset, DescentRecord { floor: 1, ..descent(2, 0, 1) }).unwrap();
    let c = w.character(&asset);
    assert_eq!((c.bells_entered, c.deepest_floor, c.descents), (1, 2, 2));
    let data = w.raw(&character_pda(&asset));
    assert_eq!((u16_at(&data, 340), u16_at(&data, 342), data[344]), (1, 2, 2));
}

#[test]
fn death_is_for_ever_and_frees_the_wallet() {
    let mut w = World::new();
    let owner = w.wallet();
    let authority = w.authority.insecure_clone();
    let asset = w.alive_at(&owner, 2);
    assert_eq!(w.character(&asset).training_unspent, 30);
    refused(w.roll(&owner).map(|_| vec![]), NoonfallError::HasLivingCharacter);

    // The Rimehollow: the Yeti's first kill takes it to level 3 and Hoarfang's orb is taken,
    // then it falls to Hoarfang at tick 4,512. Everything gained is written with the death.
    w.begin(&asset, 0xfeed).unwrap();
    w.warp(777);
    let fatal = DescentRecord {
        input_hash: [0xab; 32],
        first_kills: vec![5],
        essences: vec![EssenceIn { slot: 2, id: 5, grade: 8, rated: 6, colour: 13 }],
        bell_id: 1,
        floor: 1,
        death: Some(DeathIn { tick: 4_512, cause: 6 }),
        ..descent(0xfeed, 6, 3)
    };
    let logs = w.record(&asset, fatal).unwrap();
    assert_eq!(events(&logs), 2, "CharacterDied and DescentRecorded");

    // The epitaph, read back at its offsets.
    let data = w.raw(&character_pda(&asset));
    assert_eq!(data[76], STATE_DEAD);
    assert_eq!((data[79], u32_at(&data, 80)), (3, 9), "the final level and XP");
    assert_eq!(u64_at(&data, 361), 777, "died_slot");
    assert_eq!(&data[369..401], &[0xab; 32], "death_input_hash");
    assert_eq!(u32_at(&data, 401), 4_512, "death_tick");
    assert_eq!(u16_at(&data, 405), 6, "death_cause: Hoarfang's number");
    assert_eq!(u64_at(&data, 345), 0, "no descent lock");
    let c = w.character(&asset);
    assert_eq!((c.training_unspent, c.bells_entered, c.descents), (60, 1, 2));
    assert_eq!(c.essences[2].rated, 6);
    let record = w.wallet_record(&owner.pubkey());
    assert_eq!((record.living, record.deaths, record.characters), (Pubkey::default(), 1, 1));

    // Every later write is refused.
    refused(w.train(&owner, &asset, &[(stat::BON, 1)]), NoonfallError::NotAlive);
    refused(w.choose(&owner, &asset, 1, name("Again"), 0), NoonfallError::NotDealt);
    refused(w.begin(&asset, 0xfeee), NoonfallError::NotAlive);
    refused(w.record(&asset, descent(0xfeed, 0, 3)), NoonfallError::NotInDescent);
    refused(w.abandon_as(&authority, &asset), NoonfallError::NotInDescent);
    refused(w.reveal(&asset), NoonfallError::NotRolled);
    w.slot_window(2_000, 2_400, &[]);
    refused(w.recommit_as(&authority, &asset), NoonfallError::NotRolled);
    let after = w.raw(&character_pda(&asset));
    assert_eq!(after, data, "the account is unchanged");

    // The only reroll is death: the wallet may roll again, as its second character.
    let next = w.roll(&owner).unwrap();
    assert_eq!(next, asset_pda(&owner.pubkey(), 1));
    assert_eq!(w.character(&next).index, 1);
    let record = w.wallet_record(&owner.pubkey());
    assert_eq!((record.living, record.deaths, record.characters), (next, 1, 2));
    assert_eq!(w.character(&asset).state, STATE_DEAD, "the epitaph stays");
}

#[test]
fn a_descent_is_abandoned_by_the_authority_at_once_or_by_anyone_after_7200_s() {
    let mut w = World::new();
    let owner = w.wallet();
    let stranger = w.wallet();
    let authority = w.authority.insecure_clone();
    let asset = w.alive_at(&owner, 2);

    refused(w.abandon_as(&authority, &asset), NoonfallError::NotInDescent);
    // A void run: the authority abandons at once and nothing changes but the lock.
    let before = w.raw(&character_pda(&asset));
    w.begin(&asset, 10).unwrap();
    refused(w.abandon_as(&stranger, &asset), NoonfallError::TooEarlyToAbandon);
    let logs = w.abandon_as(&authority, &asset).unwrap();
    assert_eq!(events(&logs), 1, "DescentAbandoned");
    let mut after = w.raw(&character_pda(&asset));
    assert_eq!(after[76], STATE_ALIVE);
    // descent_ts (353..361) keeps when the lock began; everything else is as before the lock.
    after[353..361].copy_from_slice(&before[353..361]);
    assert_eq!(after, before);
    // The record that would have come is now refused.
    refused(w.record(&asset, descent(10, 6, 3)), NoonfallError::NotInDescent);

    // A record withheld: anyone may unlock it once 7,200 s have passed, and not a second sooner.
    w.begin(&asset, 11).unwrap();
    w.advance(ABANDON_SECONDS - 1);
    refused(w.abandon_as(&stranger, &asset), NoonfallError::TooEarlyToAbandon);
    refused(w.abandon_as(&owner, &asset), NoonfallError::TooEarlyToAbandon);
    w.advance(1);
    w.abandon_as(&stranger, &asset).unwrap();
    let c = w.character(&asset);
    assert_eq!((c.state, c.descent_id, c.xp, c.level, c.descents), (STATE_ALIVE, 0, 3, 2, 1));
    // The owner may too.
    w.begin(&asset, 12).unwrap();
    w.advance(ABANDON_SECONDS);
    w.abandon_as(&owner, &asset).unwrap();
    assert_eq!(w.character(&asset).state, STATE_ALIVE);
}

#[test]
fn a_mender_and_a_caster_descend_are_recorded_and_play_a_band_i_pool() {
    let mut w = World::new();
    // Milestone 2 opens the gate to the five classes of classes.json (T-065).
    w.set_max_class(MAX_CLASS).unwrap();
    let (mender_owner, caster_owner) = (w.wallet(), w.wallet());
    let mender = w.roll_and_reveal(&mender_owner);
    let caster = w.roll_and_reveal(&caster_owner);
    w.choose(&mender_owner, &mender, 4, name("Ilse"), 0).unwrap();
    w.choose(&caster_owner, &caster, 5, name("Orrin"), 3).unwrap();

    // A Lantern Caves descent each: level 2, an essence in slot 0, training to spend.
    w.descend(&mender, XP_FOR_LEVEL[1], vec![essence(0, 1)]);
    w.descend(&caster, XP_FOR_LEVEL[1], vec![essence(0, 3)]);
    for (asset, class) in [(&mender, 4), (&caster, 5)] {
        let c = w.character(asset);
        assert_eq!((c.state, c.class, c.level, c.descents, c.training_unspent), (STATE_ALIVE, class, 2, 1, TRAINING_BP_PER_LEVEL));
        assert_ne!(c.essences[0].id, 0);
    }

    // Both enter one band I party of two and play an attempt: the Caster falls, the Mender lives.
    w.create_pool(POOL, 2, MIN_PARTIES);
    w.enter(POOL, 1, &mender_owner).unwrap();
    w.join(POOL, 1, &caster_owner).unwrap();
    assert_eq!(&w.party(POOL, 1).characters[..2], &[mender, caster]);
    w.begin_ix_sent(&mender, Some((POOL, 1)), 50).unwrap();
    w.begin_ix_sent(&caster, Some((POOL, 1)), 50).unwrap();
    w.record_pool(&mender, POOL, descent(50, 1, 2)).unwrap();
    let fell = DescentRecord { death: Some(DeathIn { tick: 4_512, cause: 9 }), ..descent(50, 0, 2) };
    w.record_pool(&caster, POOL, fell).unwrap();
    let (m, c) = (w.character(&mender), w.character(&caster));
    assert_eq!((m.state, m.class, m.descents, m.xp), (STATE_ALIVE, 4, 2, XP_FOR_LEVEL[1] + 1));
    assert_eq!((c.state, c.class, c.descents, c.death_tick), (STATE_DEAD, 5, 2, 4_512));
    assert_eq!(w.wallet_record(&caster_owner.pubkey()).living, Pubkey::default());
}
