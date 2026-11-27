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

    // The 30 bp spend: BON + 3.
    let bon = c.stats[stat::BON as usize];
    w.train(&owner, &asset, &[(stat::BON, 3)]).unwrap();
    assert_eq!(w.character(&asset).stats[stat::BON as usize], bon + 3);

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
        bells: 1,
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
    let item = ItemOut { id: 9311, asset: None };
    refused(w.record(&asset, DescentRecord { items: vec![item], ..descent(1, 0, 1) }), NoonfallError::ItemsNotEnabled);
    w.record(&asset, DescentRecord { bells: 1, floor: 2, ..descent(1, 0, 1) }).unwrap();
    w.begin(&asset, 2).unwrap();
    // A shallower floor or a training rift leaves the deepest floor where it was.
    w.record(&asset, DescentRecord { bells: 0, floor: 1, ..descent(2, 0, 1) }).unwrap();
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
        bells: 1,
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
fn a_pool_attempt_checks_the_party_and_the_band_again() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive(&owner);
    let other = w.wallet();
    let stranger_asset = w.alive_at(&other, 2);
    // A band I pool and a band II pool, each with a party of one holding the character.
    w.create_pool(POOL, 1, 4);
    let band2 = PoolParams { band: 2, ..w.params(1, 4) };
    w.create_pool_with(POOL + 1, band2);
    for pool_id in [POOL, POOL + 1] {
        w.seat_party(pool_id, 1, 1);
        w.forge_party(pool_id, 1, |p| p.characters[0] = asset);
    }
    let attempt = Some((POOL, 1));

    // Level 1 is below band I.
    refused(w.begin_ix_sent(&asset, attempt, 1), NoonfallError::BelowBand);
    w.descend(&asset, 3, vec![essence(0, 1)]);
    assert_eq!(w.character(&asset).level, 2);

    // Not this party's character, a party of another pool, or a pool without its party.
    refused(w.begin_ix_sent(&stranger_asset, attempt, 2), NoonfallError::NotPartyCharacter);
    let mut i = w.begin_ix(&w.authority.pubkey(), &asset, attempt, 2);
    i.accounts[4].pubkey = party_pda(POOL + 1, 1);
    refused(w.send_as_authority(i), NoonfallError::NotPartyCharacter);
    let mut i = w.begin_ix(&w.authority.pubkey(), &asset, attempt, 2);
    i.accounts[4].pubkey = noonfall::id(); // the party left out
    refused(w.send_as_authority(i), NoonfallError::NotPartyCharacter);
    let mut i = w.begin_ix(&w.authority.pubkey(), &asset, attempt, 2);
    i.accounts[3].pubkey = noonfall::id(); // the pool left out
    refused(w.send_as_authority(i), NoonfallError::NotPartyCharacter);

    // Levels 2 and 3 play band I; band II wants level 4.
    refused(w.begin_ix_sent(&asset, Some((POOL + 1, 1)), 2), NoonfallError::BelowBand);
    let logs = w.begin_ix_sent(&asset, attempt, 2).unwrap();
    assert_eq!(events(&logs), 1, "DescentBegun");
    w.record(&asset, descent(2, 6, 3)).unwrap();
    w.begin_ix_sent(&asset, attempt, 3).unwrap();
    // Levelling past the cap between entry and an attempt: the attempt is refused.
    w.record(&asset, descent(3, 13, 4)).unwrap();
    refused(w.begin_ix_sent(&asset, attempt, 4), NoonfallError::AboveBand);
    w.begin_ix_sent(&asset, Some((POOL + 1, 1)), 4).unwrap();
    w.record(&asset, descent(4, 0, 4)).unwrap();

    // An essence rated better than the band's best grade (band I: 7; Hoarfang's rates 6).
    // (Set back to level 3 by the fixture, holding a warden essence rated 7: band I's best grade.)
    w.forge(&asset, |c| {
        c.level = 3;
        c.xp = 9;
        c.essences[2] = EssenceSlot { id: 5, grade: 8, rated: 7, colour: 13 };
    });
    w.begin_ix_sent(&asset, attempt, 5).unwrap();
    w.record(&asset, descent(5, 0, 3)).unwrap();
    w.forge(&asset, |c| c.essences[2].rated = 6);
    refused(w.begin_ix_sent(&asset, attempt, 6), NoonfallError::EssenceAboveBand);
    // Without a pool there is no band to check.
    w.begin(&asset, 6).unwrap();
}
