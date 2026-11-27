//! Characters (contracts C6 and C10), run inside LiteSVM against the built
//! `target/deploy/noonfall.so`. Build first: `anchor build --arch v0`.

mod common;

use {
    common::*,
    noonfall::state::EssenceSlot,
};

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
    assert_eq!(rent(440), 3_953_280);
    assert_eq!(rent(81), 1_454_640);
    assert_eq!(first_roll, 5_407_920, "a first roll costs the rent of both accounts and nothing else");

    let asset = asset_pda(&owner.pubkey(), 0);
    let data = w.raw(&character_pda(&asset));
    assert_eq!(data.len(), 440);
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
    assert!(w.svm.get_account(&asset).map_or(true, |a| a.lamports == 0 && a.data.is_empty()));
}

#[test]
fn one_living_character_per_wallet() {
    let mut w = World::new();
    let ana = w.wallet();
    let ben = w.wallet();
    let first = w.roll(&ana).unwrap();

    // The next roll would take index 1, but the wallet still has a living character.
    refused(w.roll(&ana).map(|_| vec![]), NoonfallError::HasLivingCharacter);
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
