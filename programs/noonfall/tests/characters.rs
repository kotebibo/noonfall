//! Characters (contracts C6 and C10), run inside LiteSVM against the built
//! `target/deploy/noonfall.so`. Build first: `anchor build --arch v0`.

mod common;

use common::*;

/// Rent is (128 + bytes) × 6,960 lamports.
fn rent(bytes: usize) -> u64 {
    (128 + bytes as u64) * 6_960
}

fn u16_at(data: &[u8], at: usize) -> u16 {
    u16::from_le_bytes(data[at..at + 2].try_into().unwrap())
}
fn u32_at(data: &[u8], at: usize) -> u32 {
    u32::from_le_bytes(data[at..at + 4].try_into().unwrap())
}
fn u64_at(data: &[u8], at: usize) -> u64 {
    u64::from_le_bytes(data[at..at + 8].try_into().unwrap())
}
fn i64_at(data: &[u8], at: usize) -> i64 {
    i64::from_le_bytes(data[at..at + 8].try_into().unwrap())
}

// ------------------------------------------------------------------------------------------------
// T-030: the accounts and the roll

#[test]
fn account_layouts() {
    assert_eq!(8 + Character::INIT_SPACE, 440);
    assert_eq!(8 + WalletRecord::INIT_SPACE, 81);
    assert_eq!(EssenceSlot::INIT_SPACE, 5);

    // Every field set to a value of its own, then read back at its C10 offset.
    let mut essences = [EssenceSlot::default(); ESSENCE_SLOTS];
    essences[0] = EssenceSlot { id: 0x0102, grade: 9, rated: 8, colour: 5 };
    essences[10] = EssenceSlot { id: 0x0a0b, grade: 3, rated: 2, colour: 13 };
    let mut stats = [0u8; STAT_SLOTS];
    stats[0] = 11;
    stats[36] = 36;
    stats[47] = 47;
    let mut first_kills = [0u8; 64];
    first_kills[0] = 0b0000_0110;
    first_kills[63] = 0x80;
    let c = Character {
        asset: Pubkey::new_from_array([1; 32]),
        owner: Pubkey::new_from_array([2; 32]),
        index: 0x0304_0506,
        state: 3,
        race: 4,
        class: 5,
        level: 6,
        xp: 0x0708_090a,
        training_unspent: 0x0b0c,
        training_spent: 0x0d0e,
        attuned: 1,
        warded: 2,
        zone: 3,
        look: 2,
        name: *b"Brannoc\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0",
        stats,
        essences,
        first_kills,
        commit_slot: 0x1112_1314_1516_1718,
        recommits: 0x19,
        hash_slot: 0x2122_2324_2526_2728,
        creation_seed: [0x2a; 32],
        rolled_ts: -2,
        bells_entered: 0x3132,
        descents: 0x3334,
        deepest_floor: 0x35,
        descent_id: 0x4142_4344_4546_4748,
        descent_ts: 0x5152_5354_5556_5758,
        died_slot: 0x6162_6364_6566_6768,
        death_input_hash: [0x6a; 32],
        death_tick: 0x7172_7374,
        death_cause: 0x7576,
        bump: 0x77,
        reserved: [0; 32],
    };
    let mut data = Vec::new();
    c.try_serialize(&mut data).unwrap();
    assert_eq!(data.len(), 440);
    assert_eq!(&data[8..40], &[1; 32]);
    assert_eq!(&data[40..72], &[2; 32]);
    assert_eq!(u32_at(&data, 72), 0x0304_0506);
    assert_eq!((data[76], data[77], data[78], data[79]), (3, 4, 5, 6));
    assert_eq!(u32_at(&data, 80), 0x0708_090a);
    assert_eq!((u16_at(&data, 84), u16_at(&data, 86)), (0x0b0c, 0x0d0e));
    assert_eq!((data[88], data[89], data[90], data[91]), (1, 2, 3, 2));
    assert_eq!(&data[92..99], b"Brannoc");
    assert_eq!(&data[99..116], &[0; 17]);
    assert_eq!((data[116], data[116 + 36], data[116 + 47]), (11, 36, 47));
    // Essence slots, 5 bytes each from 164: id u16, grade, rated, colour.
    assert_eq!(&data[164..169], &[0x02, 0x01, 9, 8, 5]);
    assert_eq!(&data[164 + 50..219], &[0x0b, 0x0a, 3, 2, 13]);
    assert_eq!((data[219], data[282]), (0b0000_0110, 0x80));
    assert_eq!(u64_at(&data, 283), 0x1112_1314_1516_1718);
    assert_eq!(data[291], 0x19);
    assert_eq!(u64_at(&data, 292), 0x2122_2324_2526_2728);
    assert_eq!(&data[300..332], &[0x2a; 32]);
    assert_eq!(i64_at(&data, 332), -2);
    assert_eq!((u16_at(&data, 340), u16_at(&data, 342), data[344]), (0x3132, 0x3334, 0x35));
    assert_eq!(u64_at(&data, 345), 0x4142_4344_4546_4748);
    assert_eq!(i64_at(&data, 353), 0x5152_5354_5556_5758);
    assert_eq!(u64_at(&data, 361), 0x6162_6364_6566_6768);
    assert_eq!(&data[369..401], &[0x6a; 32]);
    assert_eq!(u32_at(&data, 401), 0x7172_7374);
    assert_eq!(u16_at(&data, 405), 0x7576);
    assert_eq!(data[407], 0x77);
    assert_eq!(&data[408..440], &[0; 32]);
    assert!(c.has_killed(1) && c.has_killed(2) && c.has_killed(511) && !c.has_killed(0) && !c.has_killed(3));

    // Character v2 (C10 M2): 160 more bytes from 440, so 600 in all.
    assert_eq!(CharacterV2::INIT_SPACE, 160);
    assert_eq!((CHARACTER_V1_SIZE, CHARACTER_V2_SIZE), (440, 600));
    let mut rift_bells = [0u32; RIFT_SLOTS];
    rift_bells[1] = 0x8182_8384;
    rift_bells[31] = 0x9192_9394;
    let v2 = CharacterV2 { version: 2, first_portals: 0x0201, curse_stacks: 30, last_bell: 0xa1a2_a3a4, rift_bells, reserved_v2: [0; 24] };
    let mut tail = Vec::new();
    v2.serialize(&mut tail).unwrap();
    assert_eq!(tail.len(), 160);
    let at = |offset: usize| offset - CHARACTER_V1_SIZE;
    assert_eq!(tail[at(440)], 2, "version at 440");
    assert_eq!(u16_at(&tail, at(441)), 0x0201, "first_portals at 441");
    assert_eq!(tail[at(443)], 30, "curse_stacks at 443");
    assert_eq!(u32_at(&tail, at(444)), 0xa1a2_a3a4, "last_bell at 444");
    assert_eq!(u32_at(&tail, at(448)), 0, "rift_bells at 448: rift 0 is unused");
    assert_eq!(u32_at(&tail, at(448 + 4)), 0x8182_8384, "rift 1");
    assert_eq!(u32_at(&tail, at(448 + 4 * 31)), 0x9192_9394, "rift 31");
    assert_eq!(&tail[at(576)..], &[0; 24], "reserved_v2 at 576");

    let record = WalletRecord {
        wallet: Pubkey::new_from_array([3; 32]),
        living: Pubkey::new_from_array([4; 32]),
        characters: 0x0102_0304,
        deaths: 0x0506_0708,
        bump: 9,
    };
    let mut data = Vec::new();
    record.try_serialize(&mut data).unwrap();
    assert_eq!(data.len(), 81);
    assert_eq!((&data[8..40], &data[40..72]), (&[3u8; 32][..], &[4u8; 32][..]));
    assert_eq!((u32_at(&data, 72), u32_at(&data, 76), data[80]), (0x0102_0304, 0x0506_0708, 9));
}

#[test]
fn a_roll_creates_both_accounts_at_the_c10_offsets() {
    let mut w = World::new();
    let owner = w.wallet();
    w.warp(1_000);
    let now = w.now();

    // The owner signs and pays the rent; the fee is paid by another key so the rent can be
    // counted to the lamport.
    let before = w.lamports(&owner.pubkey());
    let i = w.roll_ix(&owner.pubkey(), 0);
    let fees = w.fees.insecure_clone();
    let logs = w.send(i, &fees, &[&owner]).unwrap();
    assert_eq!(events(&logs), 1, "CharacterRolled");
    let first_roll = before - w.lamports(&owner.pubkey());
    // A v2 Character (C10 M2): (128 + 600) × 6,960.
    assert_eq!(rent(600), 5_066_880);
    assert_eq!(rent(81), 1_454_640);
    // With core-asset the wallet also pays the Core asset's rent (core_asset.rs checks it).
    let asset_rent = w.lamports(&asset_pda(&owner.pubkey(), 0));
    assert_eq!(first_roll, 6_521_520 + asset_rent, "a first roll costs the rent of both accounts and nothing else");

    let asset = asset_pda(&owner.pubkey(), 0);
    let data = w.raw(&character_pda(&asset));
    assert_eq!(data.len(), 600, "a roll writes a v2 account");
    assert_eq!(data[440], CHARACTER_VERSION, "version 2 at 440");
    assert_eq!(&data[441..600], &[0; 159], "no portal, curse, Bell or rift yet");
    assert_eq!(&data[8..40], asset.as_ref());
    assert_eq!(&data[40..72], owner.pubkey().as_ref());
    assert_eq!(u32_at(&data, 72), 0, "index");
    assert_eq!(data[76], STATE_ROLLED, "state, the byte the reveal sweep filters on");
    assert_eq!((data[77], data[78], data[79]), (0, 0, 1), "no race, no class, level 1");
    assert_eq!(u32_at(&data, 80), 0);
    assert_eq!(&data[92..116], &[0; 24], "no name");
    assert_eq!(&data[116..164], &[0; 48], "nothing dealt yet");
    assert_eq!(u64_at(&data, 283), 1_000, "commit_slot is the roll's slot");
    assert_eq!(data[291], 0, "no re-commits");
    assert_eq!(&data[300..332], &[0; 32], "no creation seed until dealt");
    assert_eq!(i64_at(&data, 332), now, "rolled_ts");
    let character = w.character(&asset);
    assert_eq!(data[407], character.bump);
    assert_eq!(Pubkey::find_program_address(&[CHARACTER_SEED, asset.as_ref()], &noonfall::id()).1, character.bump);

    let data = w.raw(&wallet_pda(&owner.pubkey()));
    assert_eq!(data.len(), 81);
    assert_eq!(&data[8..40], owner.pubkey().as_ref());
    assert_eq!(&data[40..72], asset.as_ref(), "the new character is the wallet's living one");
    assert_eq!((u32_at(&data, 72), u32_at(&data, 76)), (1, 0), "one rolled, no deaths");
    assert_eq!(data[80], Pubkey::find_program_address(&[WALLET_SEED, owner.pubkey().as_ref()], &noonfall::id()).1);

    // Without the core-asset feature no account exists at the asset address (C10's fallback).
    #[cfg(not(feature = "core-asset"))]
    assert!(w.svm.get_account(&asset).map_or(true, |a| a.lamports == 0 && a.data.is_empty()));
    #[cfg(feature = "core-asset")]
    assert_eq!(w.svm.get_account(&asset).unwrap().owner, mpl_core::ID, "the Core asset is at the character's address");
}

#[test]
fn one_living_character_per_wallet() {
    let mut w = World::new();
    let ana = w.wallet();
    let ben = w.wallet();
    let stale_roll = w.roll_ix(&ana.pubkey(), 0);
    let first = w.roll(&ana).unwrap();
    let balance = w.lamports(&ana.pubkey());

    // A transaction prepared before the first roll still points at the now occupied index 0.
    // Both it and a fresh request for index 1 must fail before allocating a character.
    let next_roll = w.roll_ix(&ana.pubkey(), 1);
    refused(w.send_as(stale_roll, &ana), NoonfallError::HasLivingCharacter);
    refused(w.send_as(next_roll, &ana), NoonfallError::HasLivingCharacter);
    assert_eq!(w.lamports(&ana.pubkey()), balance, "no rent was charged");
    let record = w.wallet_record(&ana.pubkey());
    assert_eq!((record.living, record.characters), (first, 1));
    assert!(w.svm.get_account(&character_pda(&asset_pda(&ana.pubkey(), 1))).is_none(), "nothing was created");

    // Another wallet is another matter.
    let other = w.roll(&ben).unwrap();
    assert_eq!(other, asset_pda(&ben.pubkey(), 0));
    assert_eq!(w.character(&other).owner, ben.pubkey());
}

#[test]
fn the_asset_address_is_the_pda_of_the_wallets_count() {
    let mut w = World::new();
    let ana = w.wallet();
    let ben = w.wallet();

    // An index other than the wallet's count is refused by the seeds.
    let i = w.roll_ix(&ana.pubkey(), 1);
    refused_code(w.send(i, &ana, &[]), CONSTRAINT_SEEDS);
    // So is another wallet's asset address, or another wallet's record.
    let mut i = w.roll_ix(&ana.pubkey(), 0);
    let theirs = asset_pda(&ben.pubkey(), 0);
    i.accounts[3].pubkey = theirs;
    i.accounts[4].pubkey = character_pda(&theirs);
    refused_code(w.send(i, &ana, &[]), CONSTRAINT_SEEDS);
    let mut i = w.roll_ix(&ana.pubkey(), 0);
    i.accounts[2].pubkey = wallet_pda(&ben.pubkey());
    refused_code(w.send(i, &ana, &[]), CONSTRAINT_SEEDS);
    // Only the owner can roll for itself: the owner must sign.
    let mut i = w.roll_ix(&ana.pubkey(), 0);
    i.accounts[0].is_signer = false;
    let fees = w.fees.insecure_clone();
    assert!(w.send(i, &fees, &[]).is_err());

    assert!(w.svm.get_account(&wallet_pda(&ana.pubkey())).is_none());
    assert_eq!(w.roll(&ana).unwrap(), asset_pda(&ana.pubkey(), 0));
}

// ------------------------------------------------------------------------------------------------
// T-031: the reveal, the creation seed and the deal

/// Anchor's own error for an account at the wrong address.
const CONSTRAINT_ADDRESS: u32 = 2012;

fn vectors() -> serde_json::Value {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../server/test/chain/vectors/deal.json");
    serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
}

fn hex32(text: &str) -> [u8; 32] {
    core::array::from_fn(|i| u8::from_str_radix(&text[2 * i..2 * i + 2], 16).unwrap())
}

#[test]
fn every_vector_case_is_dealt_on_chain() {
    let mut w = World::new();
    let v = vectors();
    let mut most = 0;
    for (k, case) in v["cases"].as_array().unwrap().iter().enumerate() {
        let owner = Keypair::new_from_array(hex32(case["ownerSeed"].as_str().unwrap()));
        w.svm.airdrop(&owner.pubkey(), 1_000_000_000).unwrap();
        let slot = 10_000 + 100 * k as u64;
        w.warp(slot);
        let asset = w.roll(&owner).unwrap();
        assert_eq!(asset.to_string(), case["asset"].as_str().unwrap());

        // The target slot is listed with the vector's hash, between other slots.
        let mut window: Vec<(u64, Option<[u8; 32]>)> = (slot - 3..=slot + 6).map(|s| (s, None)).collect();
        window[5].1 = Some(hex32(case["slotHash"].as_str().unwrap()));
        assert_eq!(window[5].0, slot + REVEAL_DELAY_SLOTS);
        w.set_slot_hashes(&window);
        let logs = w.reveal(&asset).unwrap();
        assert_eq!(events(&logs), 1, "CharacterDealt");
        most = most.max(w.last_units);
        assert!(w.last_units < REVEAL_UNITS as u64, "case {}: {} units", case["i"], w.last_units);

        let c = w.character(&asset);
        let want = &case["account"];
        assert_eq!(c.state, STATE_DEALT);
        assert_eq!(c.hash_slot, slot + 2);
        assert_eq!(c.creation_seed, hex32(case["creationSeed"].as_str().unwrap()), "case {}", case["i"]);
        assert_eq!(
            (c.race as u64, c.attuned as u64, c.warded as u64, c.zone as u64),
            (
                want["race"].as_u64().unwrap(),
                want["attuned"].as_u64().unwrap(),
                want["warded"].as_u64().unwrap(),
                want["zone"].as_u64().unwrap()
            ),
            "case {}",
            case["i"]
        );
        let stats: Vec<u8> = want["stats"].as_array().unwrap().iter().map(|n| n.as_u64().unwrap() as u8).collect();
        assert_eq!(c.stats[..STAT_COUNT].to_vec(), stats, "case {}", case["i"]);
        assert_eq!(c.stats[STAT_COUNT..], [0; STAT_SLOTS - STAT_COUNT]);
        // Nothing else moved: still level 1, no class, no name.
        assert_eq!((c.class, c.level, c.xp, c.name), (0, 1, 0, [0; NAME_LEN]));
    }
    println!("reveal_character: at most {most} compute units of the {REVEAL_UNITS} asked for");
}

#[test]
fn skipped_slots_take_the_next_listed_hash() {
    let mut w = World::new();
    let owner = w.wallet();
    w.warp(500);
    let asset = w.roll(&owner).unwrap();
    // Slots 502 and 503 were skipped: the first listed slot at or after 502 is 504.
    w.slot_window(490, 510, &[502, 503]);
    w.reveal(&asset).unwrap();
    let c = w.character(&asset);
    assert_eq!(c.hash_slot, 504);
    assert_eq!(c.creation_seed, creation_seed(&asset, &hash_of_slot(504)));
    assert_eq!(noonfall::deal::deal(&c.creation_seed).stats.to_vec(), c.stats[..STAT_COUNT].to_vec());
}

#[test]
fn a_reveal_too_early_or_too_late_is_refused() {
    let mut w = World::new();
    let owner = w.wallet();
    w.warp(1_000);
    let asset = w.roll(&owner).unwrap();

    // Nothing listed, or only slots before the target.
    w.set_slot_hashes(&[]);
    refused(w.reveal(&asset), NoonfallError::RevealTooEarly);
    w.slot_window(990, 1_001, &[]);
    refused(w.reveal(&asset), NoonfallError::RevealTooEarly);
    // The target has dropped out: the oldest listed slot is above it.
    w.slot_window(1_003, 1_514, &[]);
    refused(w.reveal(&asset), NoonfallError::RevealExpired);
    assert_eq!(w.character(&asset).state, STATE_ROLLED);
    // The oldest listed slot is the target itself: still in time.
    w.slot_window(1_002, 1_513, &[]);
    w.reveal(&asset).unwrap();
    assert_eq!(w.character(&asset).hash_slot, 1_002);
    // A character is dealt once.
    refused(w.reveal(&asset), NoonfallError::NotRolled);
}

#[test]
fn anyone_may_reveal_but_only_from_the_real_sysvar() {
    let mut w = World::new();
    let owner = w.wallet();
    let stranger = w.wallet();
    let asset = w.roll(&owner).unwrap();
    w.slot_window(0, 10, &[]);

    // A look-alike account in place of SlotHashes, with a hash of the stranger's choosing.
    let fake = Keypair::new();
    let mut data = w.raw(&SLOT_HASHES_ID);
    data[16..48].copy_from_slice(&[0xee; 32]);
    let sysvar = w.svm.get_account(&SLOT_HASHES_ID).unwrap();
    w.svm.set_account(fake.pubkey(), solana_account::Account { data, ..sysvar }).unwrap();
    let mut i = w.reveal_ix(&stranger.pubkey(), &asset);
    i.accounts[2].pubkey = fake.pubkey();
    refused_code(w.send_all(&[compute_limit(REVEAL_UNITS), i], &stranger, &[]), CONSTRAINT_ADDRESS);

    // The stranger pays the fee; the owner need not sign.
    let i = w.reveal_ix(&stranger.pubkey(), &asset);
    w.send_all(&[compute_limit(REVEAL_UNITS), i], &stranger, &[]).unwrap();
    let c = w.character(&asset);
    assert_eq!((c.state, c.owner, c.hash_slot), (STATE_DEALT, owner.pubkey(), 2));
}

#[test]
fn recommit_is_the_authoritys_alone_and_only_once_the_window_has_passed() {
    let mut w = World::new();
    let owner = w.wallet();
    let stranger = w.wallet();
    let authority = w.authority.insecure_clone();
    w.warp(2_000);
    let asset = w.roll(&owner).unwrap();

    // Not yet reached, and reached: either way the roll can still be revealed.
    w.slot_window(1_990, 2_001, &[]);
    refused(w.recommit_as(&authority, &asset), NoonfallError::NotExpired);
    w.slot_window(1_990, 2_100, &[]);
    refused(w.recommit_as(&authority, &asset), NoonfallError::NotExpired);

    // The window has passed. Neither the owner (who could then reroll) nor a stranger may re-commit.
    w.warp(2_600);
    w.slot_window(2_089, 2_600, &[]);
    refused(w.reveal(&asset), NoonfallError::RevealExpired);
    refused(w.recommit_as(&owner, &asset), NoonfallError::Unauthorized);
    refused(w.recommit_as(&stranger, &asset), NoonfallError::Unauthorized);
    let logs = w.recommit_as(&authority, &asset).unwrap();
    assert_eq!(events(&logs), 1, "CharacterRecommitted");
    let c = w.character(&asset);
    assert_eq!((c.state, c.commit_slot, c.recommits), (STATE_ROLLED, 2_600, 1));

    // Revealed from the new commit slot.
    w.slot_window(2_100, 2_610, &[]);
    w.reveal(&asset).unwrap();
    let c = w.character(&asset);
    assert_eq!((c.state, c.hash_slot), (STATE_DEALT, 2_602));
    assert_eq!(c.creation_seed, creation_seed(&asset, &hash_of_slot(2_602)));
    // Only a rolled character can be re-committed.
    w.slot_window(3_000, 3_500, &[]);
    refused(w.recommit_as(&authority, &asset), NoonfallError::NotRolled);
}

// ------------------------------------------------------------------------------------------------
// T-032: the class, the name, the look, and training

#[test]
fn choose_class_once_after_the_reveal() {
    let mut w = World::new();
    let owner = w.wallet();
    let stranger = w.wallet();
    let asset = w.roll(&owner).unwrap();

    // Before the reveal there is nothing to choose for.
    refused(w.choose(&owner, &asset, 1, name("Brannoc"), 2), NoonfallError::NotDealt);
    let commit = w.character(&asset).commit_slot;
    w.slot_window(commit, commit + 4, &[]);
    w.reveal(&asset).unwrap();

    refused(w.choose(&stranger, &asset, 1, name("Brannoc"), 2), NoonfallError::NotOwner);
    // The gate starts at the three classes of milestone 1 (CR-003): Mender and Caster wait.
    for class in [0, 4, 5, MAX_CLASS + 1, 255] {
        refused(w.choose(&owner, &asset, class, name("Brannoc"), 2), NoonfallError::ClassNotAvailable);
    }
    refused(w.choose(&owner, &asset, 1, name("Brannoc"), LOOK_COUNT), NoonfallError::InvalidChoice);

    let logs = w.choose(&owner, &asset, 1, name("Brannoc"), 3).unwrap();
    assert_eq!(events(&logs), 1, "ClassChosen");
    let c = w.character(&asset);
    assert_eq!((c.state, c.class, c.look, c.name), (STATE_ALIVE, 1, 3, name("Brannoc")));
    let data = w.raw(&character_pda(&asset));
    assert_eq!((data[76], data[78], data[91]), (STATE_ALIVE, 1, 3));
    assert_eq!(&data[92..99], b"Brannoc");

    // Once, never changed.
    refused(w.choose(&owner, &asset, 2, name("Brannoc"), 3), NoonfallError::NotDealt);
    assert_eq!(w.character(&asset).class, 1);

    // Every class below the gate can be chosen.
    for class in 2..=MIN_MAX_CLASS {
        let other = w.wallet();
        let asset = w.roll_and_reveal(&other);
        w.choose(&other, &asset, class, name("Ilse"), 0).unwrap();
        assert_eq!(w.character(&asset).class, class);
    }
}

#[test]
fn the_class_gate_opens_mender_and_caster_without_an_upgrade() {
    let mut w = World::new();
    let stranger = w.wallet();
    // initialize starts the gate at the three classes of milestone 1.
    assert_eq!(w.config_account().max_class, 3);
    assert_eq!(MIN_MAX_CLASS, 3);
    // Config (82 bytes): authority 8, bump 40, treasury 41, last_pool_id 73, max_class 81.
    let config = w.raw(&w.config);
    assert_eq!(config.len(), 82);
    assert_eq!(&config[8..40], w.authority.pubkey().as_ref());
    assert_eq!(&config[41..73], w.treasury.as_ref());
    assert_eq!(u64_at(&config, 73), 0, "no pool opened yet");
    assert_eq!(config[81], 3, "max_class is the last byte");

    // Only the authority moves it, and only from 3 to MAX_CLASS (5).
    refused(w.set_max_class_as(&stranger, 5), NoonfallError::Unauthorized);
    for n in [0, 1, 2, MAX_CLASS + 1, 255] {
        refused(w.set_max_class(n), NoonfallError::InvalidChoice);
    }
    assert_eq!(w.config_account().max_class, 3);

    // Dealt characters waiting for a class while the gate is at 3: Mender and Caster refused.
    let (a, b, c) = (w.wallet(), w.wallet(), w.wallet());
    let (asset_a, asset_b, asset_c) = (w.roll_and_reveal(&a), w.roll_and_reveal(&b), w.roll_and_reveal(&c));
    refused(w.choose(&a, &asset_a, 4, name("Ilse"), 0), NoonfallError::ClassNotAvailable);
    refused(w.choose(&b, &asset_b, 5, name("Orrin"), 1), NoonfallError::ClassNotAvailable);

    // Milestone 2: the gate opens to all five, and the same characters can take them.
    w.set_max_class(MAX_CLASS).unwrap();
    assert_eq!(w.config_account().max_class, MAX_CLASS);
    w.choose(&a, &asset_a, 4, name("Ilse"), 0).unwrap();
    w.choose(&b, &asset_b, 5, name("Orrin"), 1).unwrap();
    assert_eq!((w.character(&asset_a).class, w.character(&asset_b).class), (4, 5));
    for class in [0, MAX_CLASS + 1, 255] {
        refused(w.choose(&c, &asset_c, class, name("Wren"), 2), NoonfallError::ClassNotAvailable);
    }

    // The gate may come back down to 3 (never below); a class once chosen is kept.
    w.set_max_class(4).unwrap();
    refused(w.choose(&c, &asset_c, 5, name("Wren"), 2), NoonfallError::ClassNotAvailable);
    w.set_max_class(MIN_MAX_CLASS).unwrap();
    refused(w.choose(&c, &asset_c, 4, name("Wren"), 2), NoonfallError::ClassNotAvailable);
    w.choose(&c, &asset_c, 3, name("Wren"), 2).unwrap();
    assert_eq!((w.character(&asset_a).class, w.character(&asset_b).class, w.character(&asset_c).class), (4, 5, 3));
}

#[test]
fn names_are_1_to_24_bytes_of_utf8_without_control_characters() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.roll_and_reveal(&owner);
    let mut invalid_utf8 = name("Bran");
    invalid_utf8[4] = 0xff;
    let mut cut_letter = name("Bra");
    cut_letter[3] = 0xc3; // the first byte of a two-byte letter, and nothing after it
    let mut after_padding = name("Bran");
    after_padding[10] = b'x';
    let mut leading_zero = [0u8; NAME_LEN];
    leading_zero[1] = b'B';
    let bad: Vec<(&str, [u8; NAME_LEN])> = vec![
        ("empty", [0; NAME_LEN]),
        ("a newline", name("Bran\nnoc")),
        ("a tab", name("Bran\tnoc")),
        ("delete", name("Bran\u{7f}")),
        ("a C1 control (U+0085)", name("Bran\u{85}")),
        ("invalid UTF-8", invalid_utf8),
        ("a cut multi-byte letter", cut_letter),
        ("bytes after the padding", after_padding),
        ("a leading zero", leading_zero),
    ];
    for (what, n) in bad {
        assert!(!noonfall::valid_name(&n), "{what}");
        refused(w.choose(&owner, &asset, 1, n, 0), NoonfallError::InvalidChoice);
    }
    // 24 bytes exactly, with multi-byte letters and spaces, is a name.
    let full = "Ærwyn Þórr of Lantern";
    assert_eq!(full.len(), NAME_LEN);
    w.choose(&owner, &asset, 1, name(full), 0).unwrap();
    assert_eq!(&w.character(&asset).name, full.as_bytes());
}

#[test]
fn training_spends_30_bp_per_level_within_the_race_ceilings() {
    let mut w = World::new();
    let owner = w.wallet();
    let stranger = w.wallet();
    let asset = w.alive(&owner);
    // At level 1 there is no training to spend.
    refused(w.train(&owner, &asset, &[(stat::BON, 1)]), NoonfallError::NotEnoughTraining);

    // Level 2 as record_descent leaves it (the descent tests reach it for real): 30 bp unspent.
    w.forge(&asset, |c| {
        c.race = 3; // a Dwarf: no BON, END, PR or RST ceiling
        c.level = 2;
        c.xp = 3;
        c.training_unspent = 30;
    });
    let before = w.character(&asset);
    refused(w.train(&stranger, &asset, &[(stat::BON, 3)]), NoonfallError::NotOwner);
    // 31 bp, or 60: too much.
    refused(w.train(&owner, &asset, &[(stat::BON, 3), (stat::END, 1)]), NoonfallError::NotEnoughTraining);
    refused(w.train(&owner, &asset, &[(stat::PR, 2)]), NoonfallError::NotEnoughTraining);

    let logs = w.train(&owner, &asset, &[(stat::BON, 3)]).unwrap();
    assert_eq!(events(&logs), 1, "Trained");
    let c = w.character(&asset);
    assert_eq!(c.stats[stat::BON as usize], before.stats[stat::BON as usize] + 3, "30 bp on BON adds 3 points");
    assert_eq!((c.training_unspent, c.training_spent), (0, 30));
    assert_eq!(c.training_unspent + c.training_spent, 30 * (c.level as u16 - 1));
    for s in (0..STAT_SLOTS).filter(|&s| s != stat::BON as usize) {
        assert_eq!(c.stats[s], before.stats[s], "{s} unchanged");
    }
    refused(w.train(&owner, &asset, &[(stat::BON, 1)]), NoonfallError::NotEnoughTraining);

    // Unspent training carries over and spends in pieces: a 5 bp stat takes 6 points for 30, and
    // a 30 bp stat the whole 30. Two levels later there are 60 bp more.
    w.forge(&asset, |c| {
        c.level = 4;
        c.xp = 22;
        c.training_unspent = 60;
    });
    w.train(&owner, &asset, &[(stat::END, 2), (stat::END, 2)]).unwrap();
    w.train(&owner, &asset, &[(stat::END, 2), (stat::PR, 1)]).unwrap();
    let after = w.character(&asset);
    assert_eq!(after.stats[stat::END as usize], c.stats[stat::END as usize] + 6);
    assert_eq!(after.stats[stat::PR as usize], c.stats[stat::PR as usize] + 1);
    assert_eq!((after.training_unspent, after.training_spent), (0, 90));
}

#[test]
fn every_training_refusal() {
    let mut w = World::new();
    let owner = w.wallet();
    let asset = w.alive(&owner);
    w.forge(&asset, |c| {
        c.race = 1; // a Human: ceilings WGT 10 and REG 1 only
        c.level = 10;
        c.xp = 550;
        c.training_unspent = 270;
    });
    // Each entry needs a sub-stat below 37 and points above zero; at most 37 entries; not none.
    refused(w.train(&owner, &asset, &[(37, 1)]), NoonfallError::InvalidStat);
    refused(w.train(&owner, &asset, &[(47, 1)]), NoonfallError::InvalidStat);
    refused(w.train(&owner, &asset, &[(stat::BON, 0)]), NoonfallError::InvalidStat);
    refused(w.train(&owner, &asset, &[(stat::BON, 1), (255, 1)]), NoonfallError::InvalidStat);
    refused(w.train(&owner, &asset, &[]), NoonfallError::InvalidStat);
    let many: Vec<(u8, u8)> = vec![(stat::END, 1); STAT_COUNT + 1];
    refused(w.train(&owner, &asset, &many), NoonfallError::InvalidStat);
    w.train(&owner, &asset, &many[1..]).unwrap();

    // Ceilings: make it a Dwarf (AGI 6) and then an Elf (BON 14), and press on them.
    w.forge(&asset, |c| {
        c.race = 3;
        c.stats[stat::AGI as usize] = 5;
    });
    refused(w.train(&owner, &asset, &[(stat::AGI, 2)]), NoonfallError::AboveCeiling);
    refused(w.train(&owner, &asset, &[(stat::AGI, 1), (stat::AGI, 1)]), NoonfallError::AboveCeiling);
    w.train(&owner, &asset, &[(stat::AGI, 1)]).unwrap();
    assert_eq!(w.character(&asset).stats[stat::AGI as usize], 6);
    refused(w.train(&owner, &asset, &[(stat::AGI, 1)]), NoonfallError::AboveCeiling);
    w.forge(&asset, |c| {
        c.race = 5;
        c.stats[stat::BON as usize] = 13;
    });
    w.train(&owner, &asset, &[(stat::BON, 1)]).unwrap();
    refused(w.train(&owner, &asset, &[(stat::BON, 1)]), NoonfallError::AboveCeiling);
    // A dealt value already above a ceiling stays, and cannot be trained further.
    w.forge(&asset, |c| c.stats[stat::BON as usize] = 16);
    refused(w.train(&owner, &asset, &[(stat::BON, 1)]), NoonfallError::AboveCeiling);
    assert_eq!(w.character(&asset).stats[stat::BON as usize], 16, "nothing lowers a stat");

    // The creation caps do not bind training (STR's cap at the deal is 24; Elves have no STR ceiling).
    w.forge(&asset, |c| c.stats[stat::STR as usize] = 24);
    w.train(&owner, &asset, &[(stat::STR, 2)]).unwrap();
    assert_eq!(w.character(&asset).stats[stat::STR as usize], 26);
    // A byte is the hard limit: 255 points.
    w.forge(&asset, |c| c.stats[stat::STR as usize] = 254);
    refused(w.train(&owner, &asset, &[(stat::STR, 2)]), NoonfallError::AboveCeiling);

    // Only an alive character trains.
    for (state, error) in [
        (STATE_ROLLED, NoonfallError::NotAlive),
        (STATE_DEALT, NoonfallError::NotAlive),
        (STATE_DEAD, NoonfallError::NotAlive),
        (STATE_DESCENT, NoonfallError::InDescent),
    ] {
        w.forge(&asset, |c| c.state = state);
        refused(w.train(&owner, &asset, &[(stat::END, 1)]), error);
    }
}
