//! Character v2 and DescentRecord v2 (contracts C6, C10 and C11 as amended for M2, T-066):
//! migrate_character on v1 accounts alive and dead, the readers that take either version, and
//! every new check of record_descent, inside LiteSVM against the built `target/deploy/noonfall.so`.

mod common;

use common::*;

fn u16_at(data: &[u8], at: usize) -> u16 {
    u16::from_le_bytes(data[at..at + 2].try_into().unwrap())
}
fn u32_at(data: &[u8], at: usize) -> u32 {
    u32::from_le_bytes(data[at..at + 4].try_into().unwrap())
}

/// The rent of a v2 account less that of a v1 one: 160 × 6,960 (C10 M2).
const MIGRATION_RENT: u64 = 1_113_600;

fn bell_record(descent_id: u64, bell_id: u32) -> DescentRecord {
    DescentRecord { bell_id, floor: 1, ..descent(descent_id, 0, 1) }
}

#[test]
fn a_v1_account_migrates_alive_with_every_v1_byte_kept() {
    let mut w = World::new();
    let owner = w.wallet();
    let stranger = w.wallet();
    let asset = w.alive_at(&owner, 2);
    w.downgrade(&asset);
    let key = character_pda(&asset);
    let v1 = w.raw(&key);
    assert_eq!(v1.len(), CHARACTER_V1_SIZE);

    refused(w.migrate_as(&stranger, &asset), NoonfallError::Unauthorized);
    let before = w.authority_lamports();
    let logs = w.migrate(&asset).unwrap();
    assert_eq!(events(&logs), 1, "CharacterMigrated");
    assert_eq!(before - w.authority_lamports(), MIGRATION_RENT, "the authority pays the 160 bytes' rent");
    assert_eq!(w.lamports(&key), w.svm.minimum_balance_for_rent_exemption(CHARACTER_V2_SIZE));
    let v2 = w.raw(&key);
    assert_eq!(v2.len(), CHARACTER_V2_SIZE);
    assert_eq!(&v2[..CHARACTER_V1_SIZE], &v1[..], "offsets 0 to 439 keep their bytes");
    assert_eq!(v2[440], CHARACTER_VERSION);
    assert_eq!(&v2[441..], &[0u8; 159][..], "every new field zero");
    assert_eq!(w.character_v2(&asset), CharacterV2 { version: 2, ..CharacterV2::default() });

    // Once.
    refused(w.migrate(&asset), NoonfallError::AlreadyMigrated);
    // A fresh roll is v2 already.
    let other = w.wallet();
    let fresh = w.roll(&other).unwrap();
    refused(w.migrate(&fresh), NoonfallError::AlreadyMigrated);

    // The migrated character descends as any v2 one.
    w.begin(&asset, 40).unwrap();
    w.record(&asset, DescentRecord { bell_id: 987_654, floor: 1, ..descent(40, 0, 2) }).unwrap();
    assert_eq!(w.character_v2(&asset).last_bell, 987_654);
}

#[test]
fn a_dead_v1_account_migrates_with_its_epitaph_intact() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive_at(&owner, 2);
    w.begin(&asset, 9).unwrap();
    let fatal = DescentRecord { input_hash: [0xab; 32], death: Some(DeathIn { tick: 4_512, cause: 32_768 + 2 }), ..descent(9, 0, 2) };
    w.record(&asset, fatal).unwrap();
    w.downgrade(&asset);
    let epitaph = w.raw(&character_pda(&asset));
    assert_eq!(epitaph[76], STATE_DEAD);

    w.migrate(&asset).unwrap();
    let after = w.raw(&character_pda(&asset));
    assert_eq!(&after[..CHARACTER_V1_SIZE], &epitaph[..], "the epitaph is kept byte for byte");
    let c = w.character(&asset);
    assert_eq!((c.state, c.death_tick, c.death_cause, c.death_input_hash), (STATE_DEAD, 4_512, 32_770, [0xab; 32]));
    assert_eq!(w.character_v2(&asset).version, CHARACTER_VERSION);
    // Still dead for ever: nothing locks it.
    refused(w.begin(&asset, 10), NoonfallError::NotAlive);
}

#[test]
fn v1_accounts_still_play_every_instruction_but_a_descent() {
    let mut w = World::new();
    w.set_max_class(MAX_CLASS).unwrap();
    // Dealt in v1: the class is chosen on a v1 account.
    let owner = w.wallet();
    let asset = w.roll_and_reveal(&owner);
    w.downgrade(&asset);
    w.choose(&owner, &asset, 4, name("Ilse"), 1).unwrap();
    assert_eq!(w.raw(&character_pda(&asset)).len(), CHARACTER_V1_SIZE, "choose_class does not migrate");

    // A descent needs v2: begin_descent and record_descent refuse a v1 account.
    refused(w.begin(&asset, 1), NoonfallError::NeedsMigration);
    w.migrate(&asset).unwrap();
    w.begin(&asset, 1).unwrap();
    w.downgrade(&asset); // locked by milestone 1's program, before the upgrade
    refused(w.record(&asset, descent(1, 3, 2)), NoonfallError::NeedsMigration);
    // The authority may abandon a v1 lock, and the server migrates first in one transaction.
    let authority = w.authority.insecure_clone();
    let both = [w.migrate_ix(&authority.pubkey(), &asset), w.record_ix(&authority.pubkey(), &asset, descent(1, 3, 2), None)];
    let fees = w.fees.insecure_clone();
    w.send_all(&both, &fees, &[&authority]).unwrap();
    let c = w.character(&asset);
    assert_eq!((c.state, c.level, c.descents), (STATE_ALIVE, 2, 1));

    // Training, entering a pool and abandoning take a v1 account too.
    w.downgrade(&asset);
    w.train(&owner, &asset, &[(4, 1)]).unwrap(); // END: no race caps it
    w.create_pool(POOL, 1, MIN_PARTIES);
    w.enter(POOL, 1, &owner).unwrap();
    assert_eq!(w.party(POOL, 1).characters[0], asset);
    w.migrate(&asset).unwrap();
    w.begin(&asset, 2).unwrap();
    w.downgrade(&asset);
    let abandon = w.abandon_as(&authority, &asset);
    abandon.unwrap();
    assert_eq!(w.character(&asset).state, STATE_ALIVE);
}

#[test]
fn bells_count_once_and_never_go_back() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive(&owner);
    let b = 987_654;
    w.begin(&asset, 1).unwrap();
    let logs = w.record(&asset, bell_record(1, b)).unwrap();
    assert_eq!(events(&logs), 1, "DescentRecorded, with the bell_id");
    let c = w.character(&asset);
    assert_eq!((c.bells_entered, c.deepest_floor), (1, 1));
    assert_eq!(w.character_v2(&asset).last_bell, b);
    let data = w.raw(&character_pda(&asset));
    assert_eq!((u16_at(&data, 340), u32_at(&data, 444)), (1, b));

    // The same Bell again, or an older one, is stale.
    for stale in [b, b - 1, 1] {
        w.begin(&asset, 2).unwrap();
        refused(w.record(&asset, bell_record(2, stale)), NoonfallError::StaleBell);
        w.abandon_as(&w.authority.insecure_clone(), &asset).unwrap();
    }
    // A rift run (Bell 0) is no Bell at all: the age does not move and last_bell stays.
    w.begin(&asset, 3).unwrap();
    w.record(&asset, DescentRecord { floor: 0, ..descent(3, 0, 1) }).unwrap();
    assert_eq!((w.character(&asset).bells_entered, w.character_v2(&asset).last_bell), (1, b));
    // A later Bell counts, even one that skips some.
    w.begin(&asset, 4).unwrap();
    w.record(&asset, bell_record(4, b + 5)).unwrap();
    assert_eq!((w.character(&asset).bells_entered, w.character_v2(&asset).last_bell), (2, b + 5));
}

#[test]
fn a_floors_first_portal_is_recorded_once() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive(&owner);
    // Floor 1's portal (bit 0) opened in Bell b: +2 XP is in xp_gained (the sim adds it).
    w.begin(&asset, 1).unwrap();
    w.record(&asset, DescentRecord { portals: 0b1, ..bell_record(1, 100) }).unwrap();
    assert_eq!(w.character_v2(&asset).first_portals, 0b1);
    // Floor 1 again is refused, alone or with floor 2's.
    for portals in [0b1, 0b11] {
        w.begin(&asset, 2).unwrap();
        refused(w.record(&asset, DescentRecord { portals, ..bell_record(2, 101) }), NoonfallError::PortalTwice);
        w.abandon_as(&w.authority.insecure_clone(), &asset).unwrap();
    }
    // Floor 2 and the Undercroft's door (bit 10) are new.
    w.begin(&asset, 3).unwrap();
    w.record(&asset, DescentRecord { portals: 0b100_0000_0010, ..bell_record(3, 102) }).unwrap();
    assert_eq!(w.character_v2(&asset).first_portals, 0b100_0000_0011);
    assert_eq!(u16_at(&w.raw(&character_pda(&asset)), 441), 0b100_0000_0011);
}

#[test]
fn curses_are_0_or_15_to_30_and_the_record_sets_them() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive(&owner);
    let mut id = 1;
    for curses in [1u8, 14, 31, 255] {
        w.begin(&asset, id).unwrap();
        refused(w.record(&asset, DescentRecord { curses, ..descent(id, 0, 1) }), NoonfallError::InvalidCurses);
        w.abandon_as(&w.authority.insecure_clone(), &asset).unwrap();
        id += 1;
    }
    for curses in [15u8, 30, 22, 0] {
        w.begin(&asset, id).unwrap();
        w.record(&asset, DescentRecord { curses, ..descent(id, 0, 1) }).unwrap();
        assert_eq!(w.character_v2(&asset).curse_stacks, curses, "the record's stacks replace the account's");
        assert_eq!(w.raw(&character_pda(&asset))[443], curses);
        id += 1;
    }
    // The dead keep the stacks they died with, on the epitaph.
    w.begin(&asset, id).unwrap();
    w.record(&asset, DescentRecord { curses: 18, death: Some(DeathIn { tick: 99, cause: 49_152 + 1 }), ..descent(id, 0, 1) }).unwrap();
    assert_eq!((w.character(&asset).state, w.character_v2(&asset).curse_stacks), (STATE_DEAD, 18));
}

#[test]
fn open_rifts_are_1_to_31_in_a_bell_and_reopen_after_4_bells() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive(&owner);
    let b = 5_000;
    let mut id = 1;
    let refuse = |w: &mut World, record: DescentRecord, error: NoonfallError| {
        w.begin(&asset, record.descent_id).unwrap();
        refused(w.record(&asset, record), error);
        w.abandon_as(&w.authority.insecure_clone(), &asset).unwrap();
    };
    // Not in a rift run (Bell 0), not 0 or above 31, at most 8 in a record.
    refuse(&mut w, DescentRecord { rifts: vec![1], ..descent(id, 0, 1) }, NoonfallError::InvalidRift);
    for rift in [0u8, 32, 255] {
        refuse(&mut w, DescentRecord { rifts: vec![rift], ..bell_record(id, b) }, NoonfallError::InvalidRift);
    }
    refuse(&mut w, DescentRecord { rifts: (1..=9).collect(), ..bell_record(id, b) }, NoonfallError::InvalidRift);
    // The Rimehollow (open rift 1) and rift 31 entered at Bell b.
    w.begin(&asset, id).unwrap();
    w.record(&asset, DescentRecord { rifts: vec![1, 31], ..bell_record(id, b) }).unwrap();
    id += 1;
    let v2 = w.character_v2(&asset);
    assert_eq!((v2.rift_bells[1], v2.rift_bells[31], v2.rift_bells[2]), (b, b, 0));
    let data = w.raw(&character_pda(&asset));
    assert_eq!((u32_at(&data, 448 + 4), u32_at(&data, 448 + 4 * 31)), (b, b));
    // Bells b + 1 to b + 3: too soon for rift 1, while rift 2 is open to it.
    for later in 1..RIFT_REOPEN_BELLS {
        refuse(&mut w, DescentRecord { rifts: vec![2, 1], ..bell_record(id, b + later) }, NoonfallError::RiftTooSoon);
    }
    // The same rift twice in one record is too soon too.
    refuse(&mut w, DescentRecord { rifts: vec![3, 3], ..bell_record(id, b + 1) }, NoonfallError::RiftTooSoon);
    // From b + 4 it opens again, and the entry moves to the new Bell.
    w.begin(&asset, id).unwrap();
    w.record(&asset, DescentRecord { rifts: vec![1, 2], ..bell_record(id, b + RIFT_REOPEN_BELLS) }).unwrap();
    let v2 = w.character_v2(&asset);
    assert_eq!((v2.rift_bells[1], v2.rift_bells[2], v2.rift_bells[31]), (b + 4, b + 4, b));
    assert_eq!(w.character(&asset).bells_entered, 2);
    let _ = id;
}

#[test]
fn a_bell_descent_writes_every_v2_field_with_a_death() {
    // The DoD's descent, here in LiteSVM: Floor 1 of a Bell, a first portal, a curse, a rift,
    // and everything gained written with the death (C6: the epitaph shows the final state).
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive(&owner);
    w.begin(&asset, 77).unwrap();
    let record = DescentRecord {
        first_kills: vec![2],
        bell_id: 987_654,
        floor: 1,
        portals: 0b1,
        curses: 16,
        rifts: vec![1],
        death: Some(DeathIn { tick: 12_000, cause: 32_768 + 3 }),
        ..descent(77, 3 + 2, 2)
    };
    let logs = w.record(&asset, record).unwrap();
    assert_eq!(events(&logs), 2, "CharacterDied and DescentRecorded");
    let c = w.character(&asset);
    assert_eq!((c.state, c.level, c.bells_entered, c.deepest_floor, c.death_cause), (STATE_DEAD, 2, 1, 1, 32_771));
    let v2 = w.character_v2(&asset);
    assert_eq!((v2.version, v2.first_portals, v2.curse_stacks, v2.last_bell, v2.rift_bells[1]), (2, 1, 16, 987_654, 987_654));
}
