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
