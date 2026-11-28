//! Pool entry with characters (contract C6, the entry check) and the band check at each pool
//! attempt, run inside LiteSVM against the built `target/deploy/noonfall.so`.

mod common;

use common::*;

/// A wallet and its living Vanguard of `level`, brought there by real descents.
fn delver(w: &mut World, level: u8) -> (Keypair, Pubkey) {
    let k = w.wallet();
    let asset = w.alive_at(&k, level);
    (k, asset)
}

/// A pool of `band` with parties of `size`, open for an hour.
fn pool_of_band(w: &mut World, pool_id: u64, band: u8, size: u8) {
    let params = PoolParams { band, ..w.params(size, 4) };
    w.create_pool_with(pool_id, params);
}

/// Hoarfang's essence: printed 8, rated 6 (band II), rainbow.
fn hoarfang(slot: u8) -> EssenceIn {
    EssenceIn { slot, id: 5, grade: 8, rated: 6, colour: 13 }
}

fn recorded_pool_descents(w: &World, pool_id: u64, owner: &Keypair) -> u16 {
    let membership: Membership = w.account(&member_pda(pool_id, &owner.pubkey()));
    membership.recorded_pool_descents
}

#[test]
fn an_entry_takes_the_members_own_living_character() {
    let mut w = World::new();
    pool_of_band(&mut w, POOL, 1, 2);
    let (ana, ana_asset) = delver(&mut w, 2);
    let (ben, ben_asset) = delver(&mut w, 3);

    let logs = w.enter(POOL, 1, &ana).unwrap();
    assert_eq!(events(&logs), 1, "PartyEntered");
    w.join(POOL, 1, &ben).unwrap();
    let party = w.party(POOL, 1);
    assert_eq!(party.characters[..2], [ana_asset, ben_asset], "characters in slot order");
    assert_eq!(party.characters[2..], [Pubkey::default(); 3]);
    let m: Membership = w.account(&member_pda(POOL, &ben.pubkey()));
    assert_eq!((m.party, m.index, m.character, m.descents_at_entry), (party_pda(POOL, 1), 1, ben_asset, 1));
    assert_eq!(m.recorded_pool_descents, 0);
    // The entry stakes as before.
    assert_eq!(w.pool(POOL).total_lamports, 2 * ENTRY);
}

#[test]
fn every_entry_refusal() {
    let mut w = World::new();
    pool_of_band(&mut w, POOL, 1, 5);
    let (ana, _) = delver(&mut w, 2);
    w.enter(POOL, 1, &ana).unwrap();

    // Someone else's character, at entry and at a join.
    let (ben, _) = delver(&mut w, 2);
    let (_, cara_asset) = delver(&mut w, 2);
    let authority = w.authority.insecure_clone();
    let mut i = w.enter_ix(POOL, 2, &ben.pubkey(), &authority.pubkey());
    *i.accounts.last_mut().unwrap() = AccountMeta::new_readonly(character_pda(&cara_asset), false);
    refused(w.send(i, &ben, &[&authority]), NoonfallError::NotOwner);
    let mut i = w.join_ix(POOL, 1, &ben.pubkey(), &authority.pubkey());
    *i.accounts.last_mut().unwrap() = AccountMeta::new_readonly(character_pda(&cara_asset), false);
    refused(w.send(i, &ben, &[&authority]), NoonfallError::NotOwner);

    // Locked in a descent.
    let ben_asset = w.living(&ben.pubkey());
    w.begin(&ben_asset, 50).unwrap();
    refused(w.enter(POOL, 2, &ben), NoonfallError::InDescent);
    refused(w.join(POOL, 1, &ben), NoonfallError::InDescent);
    w.record(&ben_asset, descent(50, 0, 2)).unwrap();
    w.join(POOL, 1, &ben).unwrap();

    // Rolled, dealt, dead: not alive.
    let dan = w.wallet();
    let dan_asset = w.roll(&dan).unwrap();
    refused(w.enter(POOL, 3, &dan), NoonfallError::NotAlive);
    refused(w.join(POOL, 1, &dan), NoonfallError::NotAlive);
    let commit = w.character(&dan_asset).commit_slot;
    w.slot_window(commit, commit + 4, &[]);
    w.reveal(&dan_asset).unwrap();
    refused(w.join(POOL, 1, &dan), NoonfallError::NotAlive);
    let (eve, eve_asset) = delver(&mut w, 2);
    w.begin(&eve_asset, 60).unwrap();
    w.record(&eve_asset, DescentRecord { death: Some(DeathIn { tick: 1, cause: 2 }), ..descent(60, 0, 2) }).unwrap();
    // The dead character's account, passed by hand: the wallet's record no longer names it.
    let mut i = w.join_ix(POOL, 1, &eve.pubkey(), &authority.pubkey());
    *i.accounts.last_mut().unwrap() = AccountMeta::new_readonly(character_pda(&eve_asset), false);
    refused(w.send(i, &eve, &[&authority]), NoonfallError::NotAlive);

    // Level 1 is below band I.
    let (fay, _) = delver(&mut w, 1);
    refused(w.enter(POOL, 4, &fay), NoonfallError::BelowBand);
    refused(w.join(POOL, 1, &fay), NoonfallError::BelowBand);

    let party = w.party(POOL, 1);
    assert_eq!(party.member_count, 2, "only the two good entries were seated");
    assert!(w.svm.get_account(&party_pda(POOL, 2)).is_none());
}

#[test]
fn the_entry_check_at_each_band_edge() {
    let mut w = World::new();
    let mut party_id = 0;
    for band in 1..=MAX_BAND {
        let pool_id = 100 + band as u64;
        pool_of_band(&mut w, pool_id, band, 1);
        let entry = BAND_ENTRY_LEVEL[band as usize - 1];
        let cap = BAND_LEVEL_CAP[band as usize - 1];
        let mut cases = vec![(entry - 1, Some(NoonfallError::BelowBand)), (entry, None), (cap, None)];
        if cap < MAX_LEVEL {
            cases.push((cap + 1, Some(NoonfallError::AboveBand)));
        }
        for (level, error) in cases {
            party_id += 1;
            let (k, asset) = delver(&mut w, level);
            assert_eq!(w.character(&asset).level, level);
            let sent = w.enter(pool_id, party_id, &k);
            match error {
                Some(e) => refused(sent, e),
                None => {
                    sent.unwrap_or_else(|e| panic!("band {band}, level {level}: {e}"));
                    assert_eq!(w.party(pool_id, party_id).characters[0], asset);
                }
            }
        }
    }
}

#[test]
fn essences_are_checked_by_their_rated_grade() {
    let mut w = World::new();
    pool_of_band(&mut w, POOL, 1, 1);
    pool_of_band(&mut w, POOL + 1, 2, 1);

    // Band I admits rated grades 9 to 7. A grade-9 orb from the caves is fine.
    let (ana, ana_asset) = delver(&mut w, 1);
    w.descend(&ana_asset, 3, vec![essence(0, 1)]);
    w.enter(POOL, 1, &ana).unwrap();
    // A warden essence rated 7 is the band's best grade: admitted.
    let (ben, ben_asset) = delver(&mut w, 1);
    w.descend(&ben_asset, 3, vec![EssenceIn { slot: 1, id: 9, grade: 9, rated: 7, colour: 13 }]);
    w.enter(POOL, 2, &ben).unwrap();
    // Hoarfang's, printed 8 but rated 6, belongs to band II.
    let (cara, cara_asset) = delver(&mut w, 1);
    w.descend(&cara_asset, 9, vec![essence(0, 1), hoarfang(2)]);
    assert_eq!(w.character(&cara_asset).level, 3);
    refused(w.enter(POOL, 3, &cara), NoonfallError::EssenceAboveBand);
    // ...and band II wants level 4: a level-4 holder of it enters there.
    w.descend(&cara_asset, 13, vec![]);
    w.enter(POOL + 1, 1, &cara).unwrap();
}

#[test]
fn a_character_that_grew_only_in_this_partys_attempts_keeps_its_place() {
    let mut w = World::new();
    pool_of_band(&mut w, POOL, 1, 2);
    let (ana, a) = delver(&mut w, 2);
    let (ben, b) = delver(&mut w, 2);
    w.enter(POOL, 1, &ana).unwrap();
    w.join(POOL, 1, &ben).unwrap();
    let attempt = Some((POOL, 1));

    // Attempt 1: both locked under one run id. Ana takes Hoarfang's orb (rated 6, band II) and
    // reaches level 3; the clear is posted with the run's descent id.
    let logs = w.begin_ix_sent(&a, attempt, 0x0101).unwrap();
    assert_eq!(events(&logs), 1, "DescentBegun");
    w.begin_ix_sent(&b, attempt, 0x0101).unwrap();
    assert_eq!(recorded_pool_descents(&w, POOL, &ana), 0);
    assert_eq!(recorded_pool_descents(&w, POOL, &ben), 0);
    w.record_pool(&a, POOL, DescentRecord { essences: vec![hoarfang(1)], ..descent(0x0101, 6, 3) }).unwrap();
    assert_eq!(recorded_pool_descents(&w, POOL, &ana), 1);
    assert_eq!(recorded_pool_descents(&w, POOL, &ben), 0);
    w.record_pool(&b, POOL, descent(0x0101, 0, 2)).unwrap();
    let authority = w.authority.insecure_clone();
    let clear = ClearParams { ticks: 4_500, deaths: 0, attempt: 1, input_hash: [1; 32], state_hash: [2; 32], descent_id: 0x0101 };
    let logs = w.post_clear_as(&authority, POOL, 1, clear).unwrap();
    assert_eq!(events(&logs), 1, "ClearPosted");
    assert_eq!(w.party(POOL, 1).best_descent_id, 0x0101);

    // Attempt 2: she now holds a band II essence, but grew only here, so she begins.
    w.begin_ix_sent(&a, attempt, 0x0202).unwrap();
    w.begin_ix_sent(&b, attempt, 0x0202).unwrap();
    // This time she levels past band I's cap.
    w.record_pool(&a, POOL, descent(0x0202, 13, 4)).unwrap();
    w.record_pool(&b, POOL, descent(0x0202, 0, 2)).unwrap();
    // Attempt 3: above the cap too, and still hers to play.
    w.begin_ix_sent(&a, attempt, 0x0303).unwrap();
    w.begin_ix_sent(&b, attempt, 0x0303).unwrap();
    assert_eq!(recorded_pool_descents(&w, POOL, &ana), 2);
    assert_eq!(recorded_pool_descents(&w, POOL, &ben), 2);
    let c = w.character(&a);
    assert_eq!((c.level, c.essences[1].rated, c.state), (4, 6, STATE_DESCENT));
    // But nowhere else: a new band I entry is refused.
    w.record_pool(&a, POOL, descent(0x0303, 0, 4)).unwrap();
    pool_of_band(&mut w, POOL + 1, 1, 2);
    refused(w.enter(POOL + 1, 1, &ana), NoonfallError::AboveBand);
}

#[test]
fn a_descent_outside_the_pool_brings_the_band_check_back() {
    let mut w = World::new();
    pool_of_band(&mut w, POOL, 1, 1);
    let attempt = |party| Some((POOL, party));

    // Entered at level 3, then levelled to 4 in a descent that was not this pool's.
    let (ana, a) = delver(&mut w, 3);
    w.enter(POOL, 1, &ana).unwrap();
    w.descend(&a, 13, vec![]);
    assert_eq!(w.character(&a).level, 4);
    refused(w.begin_ix_sent(&a, attempt(1), 1), NoonfallError::AboveBand);

    // An outside descent that leaves the character inside the band is checked and passes...
    let (ben, b) = delver(&mut w, 2);
    w.enter(POOL, 2, &ben).unwrap();
    w.descend(&b, 0, vec![]);
    w.begin_ix_sent(&b, attempt(2), 2).unwrap();
    // ...but from then on every attempt is checked: band II power gained inside an attempt now counts.
    w.record_pool(&b, POOL, DescentRecord { essences: vec![hoarfang(1)], ..descent(2, 0, 2) }).unwrap();
    refused(w.begin_ix_sent(&b, attempt(2), 3), NoonfallError::EssenceAboveBand);

    // A void earns no credit to offset an outside descent.
    let (cara, c) = delver(&mut w, 3);
    w.enter(POOL, 3, &cara).unwrap();
    w.begin_ix_sent(&c, attempt(3), 4).unwrap();
    let authority = w.authority.insecure_clone();
    w.abandon_as(&authority, &c).unwrap();
    assert_eq!(recorded_pool_descents(&w, POOL, &cara), 0);
    assert_eq!(w.character(&c).reserved, [0; 32]);
    w.descend(&c, 13, vec![]);
    refused(w.begin_ix_sent(&c, attempt(3), 5), NoonfallError::AboveBand);
}

#[test]
fn a_pool_attempt_names_the_characters_own_party() {
    let mut w = World::new();
    pool_of_band(&mut w, POOL, 1, 1);
    pool_of_band(&mut w, POOL + 1, 1, 1);
    let (ana, a) = delver(&mut w, 2);
    let (ben, b) = delver(&mut w, 2);
    w.enter(POOL, 1, &ana).unwrap();
    w.enter(POOL, 2, &ben).unwrap();
    w.enter(POOL + 1, 1, &ana).unwrap();
    let authority = w.authority.pubkey();

    // Another party's character, or a party of another pool.
    refused(w.begin_ix_sent(&b, Some((POOL, 1)), 1), NoonfallError::NotPartyCharacter);
    let mut i = w.begin_ix(&authority, &a, Some((POOL, 1)), 1);
    i.accounts[4].pubkey = party_pda(POOL + 1, 1);
    refused(w.send_as_authority(i), NoonfallError::NotPartyCharacter);
    // Someone else's membership, or the character's membership of another pool.
    let mut i = w.begin_ix(&authority, &a, Some((POOL, 1)), 1);
    i.accounts[5].pubkey = member_pda(POOL, &ben.pubkey());
    refused(w.send_as_authority(i), NoonfallError::NotPartyCharacter);
    let mut i = w.begin_ix(&authority, &a, Some((POOL, 1)), 1);
    i.accounts[5].pubkey = member_pda(POOL + 1, &ana.pubkey());
    refused(w.send_as_authority(i), NoonfallError::NotPartyCharacter);
    // Part of the attempt left out (the program id in a slot means none).
    for slot in [3, 4, 5] {
        let mut i = w.begin_ix(&authority, &a, Some((POOL, 1)), 1);
        i.accounts[slot].pubkey = noonfall::id();
        refused(w.send_as_authority(i), NoonfallError::NotPartyCharacter);
    }
    assert_eq!(recorded_pool_descents(&w, POOL, &ana), 0);
    w.begin_ix_sent(&a, Some((POOL, 1)), 1).unwrap();
    // A locked character cannot begin another, here or anywhere.
    refused(w.begin_ix_sent(&a, Some((POOL + 1, 1)), 2), NoonfallError::InDescent);
    let member = member_pda(POOL, &ana.pubkey());
    assert_eq!(w.character(&a).reserved, member.to_bytes());
    refused(w.record(&a, descent(1, 0, 2)), NoonfallError::NotPartyCharacter);
    refused(w.record_pool(&a, POOL + 1, descent(1, 0, 2)), NoonfallError::NotPartyCharacter);
    refused(w.record_pool(&a, POOL, descent(2, 0, 2)), NoonfallError::WrongDescent);
    assert_eq!(recorded_pool_descents(&w, POOL, &ana), 0);
    w.record_pool(&a, POOL, descent(1, 0, 2)).unwrap();
    assert_eq!(w.character(&a).reserved, [0; 32]);
    refused(w.record_pool(&a, POOL, descent(1, 0, 2)), NoonfallError::NotInDescent);
    assert_eq!(recorded_pool_descents(&w, POOL, &ana), 1);
    assert_eq!(recorded_pool_descents(&w, POOL + 1, &ana), 0);

    w.begin(&a, 3).unwrap();
    refused(w.record_pool(&a, POOL, descent(3, 0, 2)), NoonfallError::NotPartyCharacter);
    w.record(&a, descent(3, 0, 2)).unwrap();
    assert_eq!(recorded_pool_descents(&w, POOL, &ana), 1);
}
