//! The pool program, run inside LiteSVM against the built `target/deploy/noonfall.so`.
//! Build first, or these tests exercise a stale program: `anchor build --arch v0`.

mod common;

use common::*;

// ------------------------------------------------------------------------------------------------
// The published payout rule, written a second time. `computePayouts` in server/src/chain/payout.ts
// is the one the server runs; this copy lets a property test feed the program what the server
// would, for pools of every shape. Read from the `PartyEntry` accounts, as anyone could.

struct Standing {
    party_id: u64,
    members: Vec<Pubkey>,
    /// (ticks, deaths, sequence number) of the best clear.
    clear: Option<(u32, u8, u32)>,
}

struct Settlement {
    refund: bool,
    rake: u64,
    /// What each party receives, in the order given.
    totals: Vec<u64>,
    /// Party indexes in an order the program accepts: prizes by place, then the stakes given back.
    order: Vec<usize>,
}

fn standings(w: &World, pool_id: u64, party_ids: &[u64]) -> Vec<Standing> {
    party_ids
        .iter()
        .map(|&party_id| {
            let p = w.party(pool_id, party_id);
            Standing {
                party_id,
                members: p.members[..p.member_count as usize].to_vec(),
                clear: (p.clears > 0).then_some((p.best_ticks, p.best_deaths, p.best_seq)),
            }
        })
        .collect()
}

fn rule(pool: &RiftPool, parties: &[Standing]) -> Settlement {
    let size = pool.party_size as usize;
    let stake = pool.party_size as u64 * pool.entry_lamports;
    let full: Vec<usize> = (0..parties.len()).filter(|&i| parties[i].members.len() == size).collect();
    let mut ranked: Vec<usize> = full.iter().copied().filter(|&i| parties[i].clear.is_some()).collect();
    ranked.sort_by_key(|&i| (parties[i].clear.unwrap(), parties[i].party_id));
    let refund = full.len() < pool.min_parties as usize || ranked.is_empty();

    // Every stake back, unless prizes are paid; a party that never filled is always refunded.
    let mut totals: Vec<u64> = parties.iter().map(|p| p.members.len() as u64 * pool.entry_lamports).collect();
    let mut rake = 0;
    let mut paid_places = 0;
    if !refund {
        let stakes = full.len() as u64 * stake;
        rake = (stakes as u128 * pool.rake_bps as u128 / 10_000) as u64;
        let pot = stakes - rake;
        let base = (3 * stake + 1) / 2;
        let mut k = ranked.len().min(((full.len() + 2) / 5).max(1));
        while k > 1 && base * k as u64 > pot {
            k -= 1;
        }
        let prizes: Vec<u64> = if k <= 1 {
            vec![pot]
        } else {
            let rest = pot - base * k as u64;
            let weights: Vec<u64> = (1..=k as u64).map(|place| 10_000 / place).collect();
            let sum: u64 = weights.iter().sum();
            let mut prizes: Vec<u64> =
                weights.iter().map(|&w| base + (rest as u128 * w as u128 / sum as u128) as u64).collect();
            prizes[0] += pot - prizes.iter().sum::<u64>();
            prizes
        };
        for &i in &full {
            totals[i] = 0;
        }
        for (place, &i) in ranked.iter().take(prizes.len()).enumerate() {
            totals[i] = prizes[place];
        }
        paid_places = prizes.len();
    }
    let total: u64 = parties.iter().map(|p| p.members.len() as u64 * pool.entry_lamports).sum();
    assert_eq!(totals.iter().sum::<u64>() + rake, total, "the rule itself: paid + rake = stakes");

    let mut order: Vec<usize> = ranked.iter().copied().take(paid_places).collect();
    let refunds: Vec<usize> = (0..parties.len()).filter(|i| !order.contains(i) && totals[*i] > 0).collect();
    order.extend(refunds);
    Settlement { refund, rake, totals, order }
}

/// Pays out a settlement and closes the pool; returns the treasury's gain, which must be the rake.
fn settle(w: &mut World, pool_id: u64, parties: &[Standing], wallets: &[Vec<Keypair>], s: &Settlement) -> u64 {
    for &i in &s.order {
        for (slot, share) in split(s.totals[i], parties[i].members.len()).into_iter().enumerate() {
            assert_eq!(wallets[i][slot].pubkey(), parties[i].members[slot]);
            w.pay(pool_id, parties[i].party_id, &parties[i].members[slot], share).unwrap();
        }
    }
    w.close_and_count(pool_id, s.refund)
}

// ------------------------------------------------------------------------------------------------

#[test]
fn account_sizes() {
    // Discriminator included. Rent is (128 + bytes) × 6,960 lamports.
    // 41 and 227 before T-022: Config appends the treasury (32), the last pool id (8) and the
    // class gate (1, CR-003); RiftPool the sim version (2) and the way-out flag (1).
    assert_eq!(8 + Config::INIT_SPACE, 82);
    assert_eq!(8 + RiftPool::INIT_SPACE, 230);
    // 330 and 42 before the characters were added (C6): PartyEntry appends the characters
    // (5 × 32) and the best clear's descent id (8); Membership the character (32), its
    // descents at entry (2) and its recorded pool descents (2, CR-007).
    assert_eq!(8 + PartyEntry::INIT_SPACE, 498);
    assert_eq!(8 + Membership::INIT_SPACE, 78);
}

#[test]
fn four_parties_of_three_are_paid_and_the_pool_closes_on_the_exact_sum() {
    let mut w = World::new();
    w.create_pool(POOL, 3, 4);

    // Four parties of three: one member enters, two join, and every one of them stakes.
    let mut parties: Vec<Vec<Keypair>> = Vec::new();
    for party_id in 1..=4u64 {
        let members: Vec<Keypair> = (0..3).map(|_| w.member()).collect();
        let before = w.lamports(&members[0].pubkey());
        assert_eq!(events(&w.enter(POOL, party_id, &members[0]).unwrap()), 1, "PartyEntered");
        assert!(before - w.lamports(&members[0].pubkey()) >= ENTRY, "the stake left the wallet");
        assert_eq!(events(&w.join(POOL, party_id, &members[1]).unwrap()), 1, "PartyJoined");
        assert_eq!(w.pool(POOL).full_parties, party_id as u32 - 1, "two of three is not a full party");
        w.join(POOL, party_id, &members[2]).unwrap();
        assert_eq!(w.pool(POOL).full_parties, party_id as u32);
        parties.push(members);
    }
    let total = 12 * ENTRY;
    let pool = w.pool(POOL);
    assert_eq!((pool.parties, pool.full_parties, pool.total_lamports, pool.paid_lamports), (4, 4, total, 0));
    assert_eq!(w.held(POOL), total, "the pool account holds every stake");

    let party = w.party(POOL, 2);
    assert_eq!(party.member_count, 3);
    for (index, member) in parties[1].iter().enumerate() {
        assert_eq!(party.members[index], member.pubkey(), "members are recorded in the order they staked");
        let membership: Membership = w.account(&member_pda(POOL, &member.pubkey()));
        assert_eq!((membership.party, membership.index), (party_pda(POOL, 2), index as u8));
    }

    // Verified clears: party 2 is fastest. Party 4 never clears.
    assert_eq!(events(&w.post_clear(POOL, 1, 5_400, 1, 1).unwrap()), 1, "ClearPosted");
    w.post_clear(POOL, 2, 5_000, 0, 1).unwrap();
    w.post_clear(POOL, 3, 6_000, 0, 2).unwrap();
    let pool = w.pool(POOL);
    assert_eq!((pool.clears_posted, pool.best_party, pool.best_ticks), (3, party_pda(POOL, 2), 5_000));

    w.advance(OPEN_FOR);

    // Example 2 of "Payout Examples": 10% of 0.6 SOL is the rake, and with four parties one place
    // is paid: 0.54 SOL, 0.18 SOL to each member.
    let rake = 60_000_000;
    let share = 180_000_000;
    refused(w.close(POOL, false), NoonfallError::PayoutMismatch);
    for (index, member) in parties[1].iter().enumerate() {
        let before = w.lamports(&member.pubkey());
        assert_eq!(events(&w.pay(POOL, 2, &member.pubkey(), share).unwrap()), 1, "MemberPaid");
        assert_eq!(w.lamports(&member.pubkey()) - before, share, "the wallet received exactly its share");
        if index < 2 {
            // A party that is part paid has not had its prize checked: the pool cannot close.
            refused(w.close(POOL, false), NoonfallError::NotSettled);
        }
    }
    assert_eq!(w.held(POOL), rake, "only the rake is left in the pool");
    let pool = w.pool(POOL);
    assert_eq!((pool.prize_parties, pool.top_payout, pool.parties_in_payment), (1, 540_000_000, 0));

    // The rake goes to the treasury, to the lamport, and the authority gains nothing (the fee
    // was paid by another key).
    let (treasury, authority) = (w.treasury_lamports(), w.authority_lamports());
    assert_eq!(events(&w.close(POOL, false).unwrap()), 1, "PoolSettled");
    assert_eq!(w.treasury_lamports() - treasury, rake);
    assert_eq!(w.authority_lamports(), authority);
    assert_eq!(w.held(POOL), 0, "nothing but rent is left in the pool account");

    let pool = w.pool(POOL);
    assert!(pool.closed);
    assert_eq!(pool.paid_lamports + rake, pool.total_lamports);
    assert_eq!((pool.seed, pool.results_hash), (SEED, RESULTS));
    let winners = w.party(POOL, 2);
    assert_eq!((&winners.paid[..3], &winners.payouts[..3]), (&[true; 3][..], &[share; 3][..]));
    let others = w.party(POOL, 1);
    assert_eq!((others.paid, others.payouts), ([false; 5], [0; 5]));

    // A closed pool is final.
    refused(w.close(POOL, false), NoonfallError::PoolClosed);
    refused(w.pay(POOL, 1, &parties[0][0].pubkey(), 1), NoonfallError::PoolClosed);
    refused(w.post_clear(POOL, 4, 4_000, 0, 1), NoonfallError::PoolClosed);
}

#[test]
fn close_is_refused_when_the_sum_is_off_by_one_lamport_either_way() {
    let mut w = World::new();
    // Two pools of four parties of three: 0.6 SOL staked, 0.06 SOL rake, 0.54 SOL to first place.
    let mut winners = Vec::new();
    for pool_id in [POOL, POOL + 1] {
        w.create_pool(pool_id, 3, 4);
        winners.push(w.seat_party(pool_id, 1, 3));
        for party_id in 2..=4 {
            w.seat_party(pool_id, party_id, 3);
        }
        w.post_clear(pool_id, 1, 5_000, 0, 1).unwrap();
    }
    w.advance(OPEN_FOR);

    // One lamport short, split as the rule splits it: 180,000,001 + 179,999,999 + 179,999,999.
    w.pay_party(POOL, 1, &winners[0], 539_999_999);
    refused(w.close(POOL, false), NoonfallError::PayoutMismatch);
    // One lamport over: 180,000,001 + 180,000,000 + 180,000,000. Nothing can take it back.
    w.pay_party(POOL + 1, 1, &winners[1], 540_000_001);
    refused(w.close(POOL + 1, false), NoonfallError::PayoutMismatch);

    // Calling either a refund does not help: these pools have four complete parties and a clear.
    refused(w.close(POOL, true), NoonfallError::NotARefund);
    refused(w.close(POOL + 1, true), NoonfallError::NotARefund);
    assert!(!w.pool(POOL).closed && !w.pool(POOL + 1).closed);
    assert_eq!((w.held(POOL), w.held(POOL + 1)), (60_000_001, 59_999_999));
}

#[test]
fn too_few_complete_parties_can_only_be_refunded() {
    let mut w = World::new();
    w.create_pool(POOL, 3, 4);
    // Example 1 in spirit: three complete parties and one that never filled, under the minimum of four.
    let mut parties: Vec<Vec<Keypair>> = (1..=3).map(|party_id| w.seat_party(POOL, party_id, 3)).collect();
    parties.push(w.seat_party(POOL, 4, 2));
    let pool = w.pool(POOL);
    assert_eq!((pool.parties, pool.full_parties, pool.total_lamports), (4, 3, 11 * ENTRY));
    // All three complete parties cleared. It makes no difference.
    for party_id in 1..=3 {
        w.post_clear(POOL, party_id, 5_000 + party_id as u32, 0, 1).unwrap();
    }
    w.advance(OPEN_FOR);
    refused(w.close(POOL, false), NoonfallError::RefundRequired);

    // Any amount but the stake is refused, a prize to the fastest party included.
    let first = parties[0][0].pubkey();
    for amount in [ENTRY - 1, ENTRY + 1, 165_000_000] {
        refused(w.pay(POOL, 1, &first, amount), NoonfallError::WrongAmount);
    }
    for (i, members) in parties.iter().enumerate() {
        for member in members {
            w.pay(POOL, i as u64 + 1, &member.pubkey(), ENTRY).unwrap();
        }
    }
    refused(w.close(POOL, false), NoonfallError::RefundRequired);
    let pool = w.pool(POOL);
    assert_eq!((pool.paid_lamports, pool.refunded_lamports), (pool.total_lamports, pool.total_lamports));
    assert_eq!(w.close_and_count(POOL, true), 0, "no rake: the treasury gains nothing");

    // A refunded pool has nothing to record: its account is closed and the authority has its
    // rent back (`close_and_count` checks both). Only PoolSettled remains, and a second close
    // finds no pool.
    assert!(!w.exists(&pool_pda(POOL)));
    assert_eq!(w.held(POOL), 0);
    refused_code(w.close(POOL, true), ACCOUNT_NOT_INITIALIZED);
    // Its id never opens again, or its old parties and memberships would come back with it.
    let authority = w.authority.insecure_clone();
    refused(w.create_pool_as(&authority, POOL, w.params(3, 4)), NoonfallError::PoolIdUsed);
    assert!(w.exists(&party_pda(POOL, 1)) && w.exists(&member_pda(POOL, &parties[0][0].pubkey())));
}

#[test]
fn a_pool_where_nobody_cleared_is_refunded() {
    let mut w = World::new();
    w.create_pool(POOL, 3, 4);
    let parties: Vec<Vec<Keypair>> = (1..=4).map(|party_id| w.seat_party(POOL, party_id, 3)).collect();
    w.advance(OPEN_FOR);

    // Four complete parties are enough to be ranked, but nobody cleared.
    refused(w.pay(POOL, 1, &parties[0][0].pubkey(), 540_000_000), NoonfallError::WrongAmount);
    for (i, members) in parties.iter().enumerate() {
        w.pay_party(POOL, i as u64 + 1, members, 3 * ENTRY);
    }
    refused(w.close(POOL, false), NoonfallError::RefundRequired);
    assert_eq!(w.close_and_count(POOL, true), 0);
    assert_eq!(w.held(POOL), 0);
}

#[test]
fn a_party_that_never_filled_is_refunded_and_sits_outside_the_rake() {
    let mut w = World::new();
    // Two identical pools: four parties of two and one lone member.
    let mut fours = Vec::new();
    let mut lones = Vec::new();
    for pool_id in [POOL, POOL + 1] {
        w.create_pool(pool_id, 2, 4);
        fours.push((1..=4).map(|party_id| w.seat_party(pool_id, party_id, 2)).collect::<Vec<_>>());
        lones.push(w.seat_party(pool_id, 5, 1).remove(0));
        let pool = w.pool(pool_id);
        assert_eq!((pool.parties, pool.full_parties, pool.total_lamports), (5, 4, 9 * ENTRY));
        // Only a full party can have played, so only a full party can have a clear.
        refused(w.post_clear(pool_id, 5, 4_000, 0, 1), NoonfallError::PartyNotFull);
        w.post_clear(pool_id, 3, 5_000, 0, 1).unwrap();
    }
    w.advance(OPEN_FOR);

    // The rake is 10% of the eight complete-party stakes (0.04 SOL), not of all nine (0.045 SOL).
    let rake = 8 * ENTRY / 10;
    let pot = 8 * ENTRY - rake;
    // The lone member gets the entry back: no more, no less.
    refused(w.pay(POOL, 5, &lones[0].pubkey(), ENTRY + 1), NoonfallError::WrongAmount);
    refused(w.pay(POOL, 5, &lones[0].pubkey(), ENTRY - 1), NoonfallError::WrongAmount);
    w.pay_party(POOL, 3, &fours[0][2], pot);
    // The prizes are paid, but the lone member is still owed a stake.
    refused(w.close(POOL, false), NoonfallError::NotSettled);
    w.pay(POOL, 5, &lones[0].pubkey(), ENTRY).unwrap();
    assert_eq!(w.held(POOL), rake);
    assert_eq!(w.close_and_count(POOL, false), rake);
    assert_eq!(w.held(POOL), 0);

    // In the second pool the server tries to hand the lone member's stake to the winner instead.
    // The sum would balance, but the close sees that the refund was never made.
    w.pay_party(POOL + 1, 3, &fours[1][2], pot + ENTRY);
    refused(w.close(POOL + 1, false), NoonfallError::NotSettled);
    refused(w.pay(POOL + 1, 5, &lones[1].pubkey(), ENTRY), NoonfallError::Overpaid);
}

#[test]
fn one_wallet_is_in_one_party_per_pool() {
    let mut w = World::new();
    w.create_pool(POOL, 3, 4);
    w.create_pool(POOL + 1, 3, 4);
    let ana = w.member();
    let ben = w.member();
    w.enter(POOL, 1, &ana).unwrap();
    w.enter(POOL, 2, &ben).unwrap();

    // The membership account already exists at the address derived from (pool, wallet), so the
    // system program refuses to create it again. The refusal is the system program's own error
    // and its wording depends on the cluster version, so the test looks at who refused, not how.
    // (LiteSVM 0.10 answers "invalid instruction data": Anchor 1.2 creates an account that
    // already holds lamports with an instruction this system program does not know yet.)
    let system_refused = "Program 11111111111111111111111111111111 failed";
    let again = w.enter(POOL, 3, &ana).unwrap_err();
    assert!(again.contains(system_refused), "{again}");
    // Creating party 3 itself went through first; it was the membership that failed.
    assert!(again.contains("Program 11111111111111111111111111111111 success"), "{again}");
    // Joining another party, or the wallet's own party a second time.
    let again = w.join(POOL, 2, &ana).unwrap_err();
    assert!(again.contains(system_refused), "{again}");
    let again = w.join(POOL, 1, &ana).unwrap_err();
    assert!(again.contains(system_refused), "{again}");

    let pool = w.pool(POOL);
    assert_eq!((pool.parties, pool.total_lamports), (2, 2 * ENTRY), "the refused entries staked nothing");
    assert_eq!((w.party(POOL, 1).member_count, w.party(POOL, 2).member_count), (1, 1));
    assert!(w.svm.get_account(&party_pda(POOL, 3)).is_none(), "the refused party was not created");

    // Another pool is another matter.
    w.enter(POOL + 1, 1, &ana).unwrap();
}

#[test]
fn joining_a_full_party_is_refused() {
    let mut w = World::new();
    w.create_pool(POOL, 2, 4);
    w.seat_party(POOL, 1, 2);
    let late = w.member();
    refused(w.join(POOL, 1, &late), NoonfallError::PartyFull);
    let pool = w.pool(POOL);
    assert_eq!((pool.full_parties, pool.total_lamports), (1, 2 * ENTRY));
    assert!(w.svm.get_account(&member_pda(POOL, &late.pubkey())).is_none());

    // In a pool of solo parties the one who enters is the whole party.
    w.create_pool(POOL + 1, 1, 4);
    w.seat_party(POOL + 1, 1, 1);
    assert_eq!(w.pool(POOL + 1).full_parties, 1);
    refused(w.join(POOL + 1, 1, &late), NoonfallError::PartyFull);
}

#[test]
fn entering_or_joining_after_the_closing_time_or_the_close_is_refused() {
    let mut w = World::new();
    w.create_pool(POOL, 3, 4);
    w.seat_party(POOL, 1, 1);
    w.advance(OPEN_FOR);
    let late = w.member();
    refused(w.enter(POOL, 2, &late), NoonfallError::EntriesClosed);
    refused(w.join(POOL, 1, &late), NoonfallError::EntriesClosed);
    assert_eq!(w.pool(POOL).total_lamports, ENTRY);

    // One stake, never filled: refunded and closed, account and all. After the close there is
    // no pool to enter.
    let first = w.party(POOL, 1).members[0];
    w.pay(POOL, 1, &first, ENTRY).unwrap();
    w.close(POOL, true).unwrap();
    refused_code(w.enter(POOL, 2, &late), ACCOUNT_NOT_INITIALIZED);
    refused_code(w.join(POOL, 1, &late), ACCOUNT_NOT_INITIALIZED);
    // A paid pool's account stays, and entry is refused because it is closed.
    w.create_pool(POOL + 1, 1, 4);
    let solo: Vec<Keypair> = (1..=4).map(|party_id| w.seat_party(POOL + 1, party_id, 1).remove(0)).collect();
    w.post_clear(POOL + 1, 1, 5_000, 0, 1).unwrap();
    w.advance(OPEN_FOR);
    w.pay(POOL + 1, 1, &solo[0].pubkey(), 4 * ENTRY - 4 * ENTRY / 10).unwrap();
    w.close(POOL + 1, false).unwrap();
    refused(w.enter(POOL + 1, 5, &late), NoonfallError::PoolClosed);
    refused(w.join(POOL + 1, 1, &late), NoonfallError::PoolClosed);
}

#[test]
fn the_authority_co_signs_every_entry_and_join() {
    let mut w = World::new();
    w.create_pool(POOL, 2, 4);
    let ana = w.member();
    let ben = w.member();
    let stranger = w.wallet();
    let authority = w.authority.pubkey();

    // A stranger in the authority's seat.
    let i = w.enter_ix(POOL, 1, &ana.pubkey(), &stranger.pubkey());
    refused(w.send(i, &ana, &[&stranger]), NoonfallError::Unauthorized);
    // The real authority's key, but without its signature.
    let mut i = w.enter_ix(POOL, 1, &ana.pubkey(), &authority);
    i.accounts.iter_mut().find(|meta| meta.pubkey == authority).unwrap().is_signer = false;
    refused_code(w.send(i, &ana, &[]), ACCOUNT_NOT_SIGNER);
    assert!(w.svm.get_account(&party_pda(POOL, 1)).is_none());

    w.enter(POOL, 1, &ana).unwrap();
    let i = w.join_ix(POOL, 1, &ben.pubkey(), &stranger.pubkey());
    refused(w.send(i, &ben, &[&stranger]), NoonfallError::Unauthorized);
    let mut i = w.join_ix(POOL, 1, &ben.pubkey(), &authority);
    i.accounts.iter_mut().find(|meta| meta.pubkey == authority).unwrap().is_signer = false;
    refused_code(w.send(i, &ben, &[]), ACCOUNT_NOT_SIGNER);
    assert_eq!(w.party(POOL, 1).member_count, 1);
    w.join(POOL, 1, &ben).unwrap();
    assert_eq!(w.pool(POOL).total_lamports, 2 * ENTRY);
}

#[test]
fn only_the_authority_runs_a_pool() {
    let mut w = World::new();
    w.create_pool(POOL, 1, 4);
    let members: Vec<Keypair> = (1..=4).map(|party_id| w.seat_party(POOL, party_id, 1).remove(0)).collect();
    let stranger = w.wallet();

    let params = w.params(3, 4);
    refused(w.create_pool_as(&stranger, 99, params), NoonfallError::Unauthorized);
    let clear = ClearParams { ticks: 1, deaths: 0, attempt: 1, input_hash: [0; 32], state_hash: [0; 32], descent_id: 1 };
    refused(w.post_clear_as(&stranger, POOL, 1, clear), NoonfallError::Unauthorized);
    w.post_clear(POOL, 1, 5_000, 0, 1).unwrap();
    w.advance(OPEN_FOR);
    refused(w.pay_as(&stranger, POOL, 1, &members[0].pubkey(), 180_000_000), NoonfallError::Unauthorized);
    // Not even the winner can pay themselves.
    refused(w.pay_as(&members[0], POOL, 1, &members[0].pubkey(), 180_000_000), NoonfallError::Unauthorized);
    refused(w.close_as(&stranger, POOL, SEED, false), NoonfallError::Unauthorized);

    let pool = w.pool(POOL);
    assert_eq!((pool.paid_lamports, pool.closed, pool.clears_posted), (0, false, 1));
}

#[test]
fn a_member_is_paid_once_and_only_at_a_recorded_wallet() {
    let mut w = World::new();
    w.create_pool(POOL, 2, 4);
    let members = w.seat_party(POOL, 1, 2);
    let stranger = w.wallet();
    w.advance(OPEN_FOR);

    refused(w.pay(POOL, 1, &stranger.pubkey(), ENTRY), NoonfallError::WrongMember);
    refused(w.pay(POOL, 1, &members[0].pubkey(), 0), NoonfallError::InvalidAmount);

    w.pay(POOL, 1, &members[0].pubkey(), ENTRY).unwrap();
    refused(w.pay(POOL, 1, &members[0].pubkey(), ENTRY), NoonfallError::AlreadyPaid);
    refused(w.pay(POOL, 1, &members[0].pubkey(), 1), NoonfallError::AlreadyPaid);
    let party = w.party(POOL, 1);
    assert_eq!((party.paid, party.payouts[0]), ([true, false, false, false, false], ENTRY));
    assert_eq!(w.pool(POOL).paid_lamports, ENTRY);
}

#[test]
fn payouts_can_never_exceed_the_stakes() {
    let mut w = World::new();
    w.create_pool(POOL, 1, 4);
    let members: Vec<Keypair> = (1..=4).map(|party_id| w.seat_party(POOL, party_id, 1).remove(0)).collect();
    w.post_clear(POOL, 1, 5_000, 0, 1).unwrap();
    w.advance(OPEN_FOR);

    let winner = members[0].pubkey();
    refused(w.pay(POOL, 1, &winner, 4 * ENTRY + 1), NoonfallError::Overpaid);
    refused(w.pay(POOL, 1, &winner, u64::MAX), NoonfallError::Overpaid);
    // Every stake to the winner: allowed one at a time, but then no rake is left, and a pool with
    // four complete parties and a clear cannot close as a refund.
    w.pay(POOL, 1, &winner, 4 * ENTRY).unwrap();
    assert_eq!(w.held(POOL), 0);
    refused(w.close(POOL, false), NoonfallError::PayoutMismatch);
    refused(w.close(POOL, true), NoonfallError::NotARefund);
}

#[test]
fn nothing_is_paid_or_closed_before_the_closing_time() {
    let mut w = World::new();
    w.create_pool(POOL, 1, 4);
    let member = w.seat_party(POOL, 1, 1).remove(0);
    w.advance(OPEN_FOR - 1);
    refused(w.pay(POOL, 1, &member.pubkey(), ENTRY), NoonfallError::PoolStillOpen);
    refused(w.close(POOL, true), NoonfallError::PoolStillOpen);
    w.advance(1);
    w.pay(POOL, 1, &member.pubkey(), ENTRY).unwrap();
    w.close(POOL, true).unwrap();
}

#[test]
fn a_wrong_seed_is_refused() {
    let mut w = World::new();
    w.create_pool(POOL, 1, 4);
    let member = w.seat_party(POOL, 1, 1).remove(0);
    w.advance(OPEN_FOR);
    w.pay(POOL, 1, &member.pubkey(), ENTRY).unwrap();

    let authority = w.authority.insecure_clone();
    let mut wrong = SEED;
    wrong[31] ^= 1;
    refused(w.close_as(&authority, POOL, wrong, true), NoonfallError::SeedMismatch);
    // The commitment itself is not the seed.
    refused(w.close_as(&authority, POOL, commitment(&SEED), true), NoonfallError::SeedMismatch);
    assert_eq!(w.pool(POOL).seed, [0; 32], "no seed is revealed until the close");

    // The seed is revealed in PoolSettled (this refunded pool's account is closed with it).
    let logs = w.close_as(&authority, POOL, SEED, true).unwrap();
    assert_eq!(events(&logs), 1, "PoolSettled");
    assert!(!w.exists(&pool_pda(POOL)));
}

#[test]
fn a_better_clear_replaces_a_worse_one_and_a_worse_one_does_not() {
    let mut w = World::new();
    w.create_pool(POOL, 2, 4);
    for party_id in 1..=4 {
        w.seat_party(POOL, party_id, 2);
    }
    let best = |w: &World, party_id: u64| {
        let p = w.party(POOL, party_id);
        (p.best_ticks, p.best_deaths, p.best_attempt, p.best_seq)
    };
    let pool_best = |w: &World| {
        let p = w.pool(POOL);
        (p.best_party, p.best_ticks, p.best_deaths)
    };

    assert_eq!(w.party(POOL, 1).clears, 0);
    w.post_clear(POOL, 1, 6_000, 2, 1).unwrap();
    let first = w.party(POOL, 1);
    assert_eq!((first.clears, first.best_input_hash, first.best_state_hash), (1, [1; 32], [2; 32]));
    assert_eq!(best(&w, 1), (6_000, 2, 1, 1));
    assert_eq!(pool_best(&w), (party_pda(POOL, 1), 6_000, 2));

    // Slower, even without a death: not better. Exactly the same again: not better either, so
    // the earlier verification keeps its place.
    w.post_clear(POOL, 1, 6_500, 0, 2).unwrap();
    w.post_clear(POOL, 1, 6_000, 2, 3).unwrap();
    assert_eq!(best(&w, 1), (6_000, 2, 1, 1));
    // Three clears is the most a party can have posted.
    refused(w.post_clear(POOL, 1, 1_000, 0, 3), NoonfallError::TooManyClears);
    assert_eq!(w.party(POOL, 1).clears, 3);

    // Another party: the same ticks with more deaths does not take the pool's best...
    w.post_clear(POOL, 2, 6_000, 3, 1).unwrap();
    assert_eq!(best(&w, 2), (6_000, 3, 1, 4));
    assert_eq!(pool_best(&w).0, party_pda(POOL, 1));
    // ...the same ticks with fewer deaths improves the party and takes the pool's best.
    w.post_clear(POOL, 2, 6_000, 1, 2).unwrap();
    assert_eq!(best(&w, 2), (6_000, 1, 2, 5));
    assert_eq!(pool_best(&w), (party_pda(POOL, 2), 6_000, 1));
    // A third party ties it exactly: the earlier clear stays the pool's best.
    w.post_clear(POOL, 3, 6_000, 1, 1).unwrap();
    assert_eq!(pool_best(&w).0, party_pda(POOL, 2));
    // Fewer ticks beats fewer deaths, and the hashes follow the best clear.
    w.post_clear(POOL, 3, 5_900, 4, 3).unwrap();
    assert_eq!(best(&w, 3), (5_900, 4, 3, 7));
    let third = w.party(POOL, 3);
    assert_eq!((third.best_input_hash, third.best_state_hash), ([3; 32], [4; 32]));
    assert_eq!(pool_best(&w), (party_pda(POOL, 3), 5_900, 4));

    refused(w.post_clear(POOL, 4, 0, 0, 1), NoonfallError::InvalidClear);
    refused(w.post_clear(POOL, 4, 5_000, 0, 0), NoonfallError::InvalidClear);
    refused(w.post_clear(POOL, 4, 5_000, 0, MAX_ATTEMPTS + 1), NoonfallError::InvalidClear);
    assert_eq!((w.party(POOL, 4).clears, w.pool(POOL).clears_posted), (0, 7), "refused clears are not counted");
}

#[test]
fn clears_stop_at_the_end_of_the_window_or_at_the_first_payout() {
    let mut w = World::new();
    w.create_pool(POOL, 1, 4);
    w.create_pool(POOL + 1, 1, 4);
    let mut solo = Vec::new();
    for pool_id in [POOL, POOL + 1] {
        solo.push((1..=4).map(|party_id| w.seat_party(pool_id, party_id, 1).remove(0)).collect::<Vec<_>>());
    }

    // A run that started before the closing time can still be posted after it, for a while.
    w.advance(OPEN_FOR + CLEAR_WINDOW_SECONDS - 1);
    w.post_clear(POOL, 1, 5_000, 0, 1).unwrap();
    w.post_clear(POOL + 1, 1, 5_000, 0, 1).unwrap();
    // Once payouts have begun the field is fixed, even inside the window.
    w.pay(POOL + 1, 1, &solo[1][0].pubkey(), 180_000_000).unwrap();
    refused(w.post_clear(POOL + 1, 2, 4_000, 0, 1), NoonfallError::ClearsClosed);
    w.advance(1);
    refused(w.post_clear(POOL, 2, 4_000, 0, 1), NoonfallError::ClearsClosed);
    assert_eq!((w.pool(POOL).clears_posted, w.pool(POOL + 1).clears_posted), (1, 1));
}

#[test]
fn prizes_are_held_to_the_floor_the_paid_places_and_first_place() {
    let mut w = World::new();
    // Eight solo parties: 0.4 SOL staked, 0.04 SOL rake, two places paid, a floor of 75,000,000.
    w.create_pool(POOL, 1, 4);
    let solo: Vec<Keypair> = (1..=8).map(|party_id| w.seat_party(POOL, party_id, 1).remove(0)).collect();
    w.post_clear(POOL, 1, 5_000, 0, 1).unwrap();
    w.post_clear(POOL, 2, 5_100, 0, 1).unwrap();
    w.post_clear(POOL, 3, 5_200, 0, 1).unwrap();
    w.advance(OPEN_FOR);
    assert_eq!(w.pool(POOL).max_prizes(), 2);
    let key = |i: usize| solo[i].pubkey();

    // No prize without a clear.
    refused(w.pay(POOL, 4, &key(3), 145_000_000), NoonfallError::InvalidClear);
    // The first prize must go to the pool's best clear.
    refused(w.pay(POOL, 2, &key(1), 145_000_000), NoonfallError::NotBestParty);
    // 1.5 times 50,000,000 is 75,000,000; one lamport less is refused.
    refused(w.pay(POOL, 1, &key(0), 74_999_999), NoonfallError::BelowFloor);
    w.pay(POOL, 1, &key(0), 80_000_000).unwrap();
    // No later prize above the first; an equal one is fine.
    refused(w.pay(POOL, 2, &key(1), 80_000_001), NoonfallError::AboveFirstPrize);
    refused(w.pay(POOL, 2, &key(1), 74_999_999), NoonfallError::BelowFloor);
    w.pay(POOL, 2, &key(1), 80_000_000).unwrap();
    // Eight parties pay two places: a third prize is one too many.
    refused(w.pay(POOL, 3, &key(2), 75_000_000), NoonfallError::TooManyPaid);
    let pool = w.pool(POOL);
    assert_eq!((pool.prize_parties, pool.top_payout, pool.paid_lamports), (2, 80_000_000, 160_000_000));
}

#[test]
fn members_of_a_party_are_paid_equal_shares_with_the_rest_to_slot_0() {
    let mut w = World::new();
    // An entry that does not divide: stakes 100,000,002 per party, 400,000,008 in all, a rake of
    // 40,000,000 and a pot of 360,000,008 = 3 × 120,000,002 + 2.
    let params = PoolParams { entry_lamports: 33_333_334, ..w.params(3, 4) };
    w.create_pool_with(POOL, params);
    let winners = w.seat_party(POOL, 1, 3);
    for party_id in 2..=4 {
        w.seat_party(POOL, party_id, 3);
    }
    w.post_clear(POOL, 1, 5_000, 0, 1).unwrap();
    w.advance(OPEN_FOR);
    let key = |i: usize| winners[i].pubkey();

    w.pay(POOL, 1, &key(1), 120_000_002).unwrap();
    // Slots 1 and up are paid the same; slot 0 the same plus less than one lamport per member.
    refused(w.pay(POOL, 1, &key(2), 120_000_003), NoonfallError::UnevenSplit);
    refused(w.pay(POOL, 1, &key(2), 120_000_001), NoonfallError::UnevenSplit);
    refused(w.pay(POOL, 1, &key(0), 120_000_001), NoonfallError::UnevenSplit);
    refused(w.pay(POOL, 1, &key(0), 120_000_005), NoonfallError::UnevenSplit);
    refused(w.close(POOL, false), NoonfallError::NotSettled);
    w.pay(POOL, 1, &key(0), 120_000_004).unwrap();
    w.pay(POOL, 1, &key(2), 120_000_002).unwrap();
    assert_eq!(w.party(POOL, 1).payouts[..3], [120_000_004, 120_000_002, 120_000_002]);
    assert_eq!(w.close_and_count(POOL, false), 40_000_000);
    assert_eq!(w.held(POOL), 0);
}

/// Examples 3 and 4 of the design note "Payout Examples", to the lamport. The same figures are
/// tested against `computePayouts` in server/test/chain/payout.test.ts.
#[test]
fn the_payout_examples_close_their_pools() {
    let mut w = World::new();

    // Example 3: ten parties of five, seven clear, and an eleventh that has three members at the close.
    w.create_pool(POOL, 5, 4);
    let mut wallets: Vec<Vec<Keypair>> = (1..=10).map(|party_id| w.seat_party(POOL, party_id, 5)).collect();
    wallets.push(w.seat_party(POOL, 11, 3));
    for party_id in 1..=7u32 {
        w.post_clear(POOL, party_id as u64, 9_000 - (party_id - 1) * 100, ((party_id - 1) % 3) as u8, 1).unwrap();
    }
    // Example 4: twenty-five parties of three, nineteen clear. The top six are posted in the order
    // the note verifies them (sequence 9, 12, 31, 40, 44, 52), then thirteen slower clears.
    w.create_pool(POOL + 1, 3, 4);
    let threes: Vec<Vec<Keypair>> = (1..=25).map(|party_id| w.seat_party(POOL + 1, party_id, 3)).collect();
    for (party_id, ticks, deaths) in [(1, 8_120, 2), (3, 7_214, 0), (21, 7_902, 1), (8, 7_390, 1), (5, 7_902, 1), (17, 8_120, 0)] {
        w.post_clear(POOL + 1, party_id, ticks, deaths, 1).unwrap();
    }
    let slower: Vec<u64> = (1..=25).filter(|id| ![1, 3, 5, 8, 17, 21].contains(id)).take(13).collect();
    for (i, &party_id) in slower.iter().enumerate() {
        w.post_clear(POOL + 1, party_id, 8_200 + i as u32, 0, 1).unwrap();
    }
    w.advance(OPEN_FOR);

    // Example 3. The unfilled party gets 150,000,000 back and is outside the 250,000,000 rake.
    let ids: Vec<u64> = (1..=11).collect();
    let parties = standings(&w, POOL, &ids);
    let s = rule(&w.pool(POOL), &parties);
    assert_eq!((s.refund, s.rake), (false, 250_000_000));
    assert_eq!(w.pool(POOL).total_lamports, 2_650_000_000);
    let mut expected = vec![0; 11];
    expected[6] = 1_375_000_000; // party 7: 275,000,000 to each member, 5.5 times the entry
    expected[5] = 875_000_000; // party 6: 175,000,000 each, 3.5 times
    expected[10] = 150_000_000;
    assert_eq!(s.totals, expected);
    assert_eq!(settle(&mut w, POOL, &parties, &wallets, &s), 250_000_000, "the rake reached the treasury");
    assert_eq!(w.held(POOL), 0);
    assert_eq!(w.party(POOL, 7).payouts, [275_000_000; 5]);

    // Example 4, place by place.
    let ids: Vec<u64> = (1..=25).collect();
    let parties = standings(&w, POOL + 1, &ids);
    let s = rule(&w.pool(POOL + 1), &parties);
    assert_eq!((s.refund, s.rake), (false, 375_000_000));
    let places: [(u64, u64, [u64; 3]); 5] = [
        (3, 1_210_415_847, [403_471_949; 3]),
        (8, 717_707_922, [239_235_974; 3]),
        (21, 553_439_101, [184_479_701, 184_479_700, 184_479_700]),
        (5, 471_353_961, [157_117_987; 3]),
        (17, 422_083_169, [140_694_391, 140_694_389, 140_694_389]),
    ];
    for (party_id, total, _) in places {
        assert_eq!(s.totals[party_id as usize - 1], total, "party {party_id}");
    }
    assert_eq!(s.totals.iter().filter(|&&t| t > 0).count(), 5, "rank 6, party 1, is paid nothing");
    assert_eq!(s.order[..5], [2, 7, 20, 4, 16], "paid in order of place");
    assert_eq!(settle(&mut w, POOL + 1, &parties, &threes, &s), 375_000_000);
    assert_eq!(w.held(POOL + 1), 0);
    for (party_id, _, shares) in places {
        assert_eq!(w.party(POOL + 1, party_id).payouts[..3], shares, "party {party_id}");
    }
}

/// Pools of many shapes, settled with what the published rule says, always close; and the
/// authority gains exactly the rake. Deterministic, so a failure can be replayed.
#[test]
fn pools_of_every_shape_close_when_fed_the_rule() {
    struct Lcg(u64);
    impl Lcg {
        fn below(&mut self, n: u64) -> u64 {
            self.0 = self.0.wrapping_mul(6_364_136_223_846_793_005).wrapping_add(1_442_695_040_888_963_407);
            (self.0 >> 33) % n
        }
    }
    let mut rng = Lcg(2026);
    let mut w = World::new();
    let (mut paid_pools, mut refunded_pools) = (0, 0);
    for n in 0..10u64 {
        let pool_id = 100 + n;
        let party_size = 1 + (n % 5) as u8;
        let full = 4 + rng.below(15) as usize;
        let unfilled = if party_size > 1 { rng.below(3) as usize } else { 0 };
        let params = PoolParams {
            entry_lamports: MIN_ENTRY_LAMPORTS + rng.below(60_000_000),
            rake_bps: [0, 1, 999, 1_000, 2_000][rng.below(5) as usize],
            min_parties: MIN_PARTIES + rng.below(3) as u8,
            ..w.params(party_size, MIN_PARTIES)
        };
        w.create_pool_with(pool_id, params);

        let mut wallets = Vec::new();
        for party_id in 1..=(full + unfilled) as u64 {
            let size = if party_id as usize <= full { party_size as usize } else { 1 + rng.below(party_size as u64 - 1) as usize };
            wallets.push(w.seat_party(pool_id, party_id, size));
        }
        // Two in three complete parties clear (none at all in the first pool), one to three times,
        // with ticks close enough together that ties on ticks and on ticks and deaths happen.
        for party_id in 1..=full as u64 {
            if n == 0 || rng.below(3) == 0 {
                continue;
            }
            for attempt in 1..=1 + rng.below(3) as u8 {
                w.post_clear(pool_id, party_id, 5_000 + rng.below(6) as u32, rng.below(3) as u8, attempt).unwrap();
            }
        }
        w.advance(OPEN_FOR);

        let ids: Vec<u64> = (1..=(full + unfilled) as u64).collect();
        let parties = standings(&w, pool_id, &ids);
        let pool = w.pool(pool_id);
        let s = rule(&pool, &parties);
        assert_eq!(s.refund, pool.is_refund(), "pool {pool_id}: the program derives the same refund");
        let rake = settle(&mut w, pool_id, &parties, &wallets, &s);
        assert_eq!(rake, s.rake, "pool {pool_id}");
        assert_eq!(w.held(pool_id), 0, "pool {pool_id}");
        if s.refund {
            refunded_pools += 1;
        } else {
            paid_pools += 1;
        }
    }
    println!("paid {paid_pools}, refunded {refunded_pools}");
    assert!(paid_pools >= 5 && refunded_pools >= 1, "paid {paid_pools}, refunded {refunded_pools}");
}

#[test]
fn pool_parameters_are_checked() {
    let mut w = World::new();
    let authority = w.authority.insecure_clone();
    let good = w.params(3, 4);
    let bad: Vec<(&str, PoolParams)> = vec![
        ("no members", PoolParams { party_size: 0, ..good.clone() }),
        ("six members", PoolParams { party_size: 6, ..good.clone() }),
        ("an entry below 1,000,000", PoolParams { entry_lamports: MIN_ENTRY_LAMPORTS - 1, ..good.clone() }),
        ("rake above the cap", PoolParams { rake_bps: MAX_RAKE_BPS + 1, ..good.clone() }),
        ("a minimum of three", PoolParams { min_parties: MIN_PARTIES - 1, ..good.clone() }),
        ("class 0 (SPEC, cut)", PoolParams { class: 0, ..good.clone() }),
        ("unknown class", PoolParams { class: 2, ..good.clone() }),
        ("band 0", PoolParams { band: 0, ..good.clone() }),
        ("band 6", PoolParams { band: MAX_BAND + 1, ..good.clone() }),
        ("no commitment", PoolParams { seed_commitment: [0; 32], ..good.clone() }),
        ("no sim version", PoolParams { sim_version: 0, ..good.clone() }),
    ];
    for (i, (what, params)) in bad.into_iter().enumerate() {
        let sent = w.create_pool_as(&authority, 100 + i as u64, params);
        assert!(matches!(&sent, Err(e) if e.contains(&format!("Custom({})", u32::from(NoonfallError::InvalidPool)))), "{what}: {sent:?}");
    }
    let now = w.now();
    refused(w.create_pool_as(&authority, 200, PoolParams { closes_ts: now, ..good.clone() }), NoonfallError::CloseInPast);

    // The edges themselves are all fine.
    let edge = PoolParams {
        party_size: 5,
        rake_bps: MAX_RAKE_BPS,
        class: CLASS_OPEN,
        band: MAX_BAND,
        min_parties: MIN_PARTIES,
        entry_lamports: MIN_ENTRY_LAMPORTS,
        ..good
    };
    assert_eq!(events(&w.create_pool_as(&authority, 201, edge).unwrap()), 1, "PoolCreated");
    let pool = w.pool(201);
    assert_eq!((pool.pool_id, pool.rift_id, pool.class, pool.band, pool.party_size), (201, 1, CLASS_OPEN, MAX_BAND, 5));
    assert_eq!((pool.entry_lamports, pool.rake_bps, pool.min_parties), (MIN_ENTRY_LAMPORTS, MAX_RAKE_BPS, MIN_PARTIES));
    assert_eq!((pool.seed_commitment, pool.seed, pool.closed), (commitment(&SEED), [0; 32], false));
    assert_eq!((pool.sim_version, pool.way_out), (SIM_VERSION, false));
    // A pool id is used once (the account exists, so the system program refuses to create it),
    // and ids only rise: none below the highest opened so far either, so the id of a refunded
    // pool, whose account the close removes, never opens again.
    assert_eq!(w.account::<Config>(&w.config).last_pool_id, 201);
    assert!(w.create_pool_as(&authority, 201, w.params(3, 4)).is_err());
    for id in [200, 1] {
        refused(w.create_pool_as(&authority, id, w.params(3, 4)), NoonfallError::PoolIdUsed);
    }
    w.create_pool_as(&authority, 1_000, w.params(3, 4)).unwrap();
    assert_eq!(w.account::<Config>(&w.config).last_pool_id, 1_000);
}

// ------------------------------------------------------------------------------------------------
// T-022: the treasury, the way out, closing refunded pools, and pools of up to 60 parties.

#[test]
fn the_rake_goes_only_to_the_treasury() {
    let mut w = World::new();
    w.create_pool(POOL, 1, 4);
    let solo: Vec<Keypair> = (1..=4).map(|party_id| w.seat_party(POOL, party_id, 1).remove(0)).collect();
    w.post_clear(POOL, 1, 5_000, 0, 1).unwrap();
    w.advance(OPEN_FOR);
    w.pay(POOL, 1, &solo[0].pubkey(), 180_000_000).unwrap();

    // Naming any other account for the rake, the authority's own included, is refused.
    let authority = w.authority.insecure_clone();
    for wrong in [authority.pubkey(), solo[0].pubkey(), Pubkey::new_unique()] {
        let i = Instruction::new_with_bytes(
            noonfall::id(),
            &ix::ClosePool { results_hash: RESULTS, seed: SEED, refund: false }.data(),
            noonfall::accounts::ClosePool { authority: authority.pubkey(), config: w.config, pool: pool_pda(POOL), treasury: wrong }
                .to_account_metas(None),
        );
        refused(w.send_as(i, &authority), NoonfallError::WrongTreasury);
    }
    assert_eq!(w.account::<Config>(&w.config).treasury, w.treasury);
    assert_eq!(w.close_and_count(POOL, false), 20_000_000);
}

#[test]
fn after_a_week_anyone_may_give_the_stakes_back() {
    let mut w = World::new();
    // A pool that would pay a prize: four solo parties and a clear. Then the server goes.
    w.create_pool(POOL, 1, 4);
    let solo: Vec<Keypair> = (1..=4).map(|party_id| w.seat_party(POOL, party_id, 1).remove(0)).collect();
    w.post_clear(POOL, 1, 5_000, 0, 1).unwrap();
    let key = |i: usize| solo[i].pubkey();
    let stranger = w.wallet();

    // Before the closing time nobody pays; after it, only the authority, for a week.
    w.advance(OPEN_FOR);
    refused(w.pay_as(&stranger, POOL, 2, &key(1), ENTRY), NoonfallError::Unauthorized);
    w.advance(WAY_OUT_SECONDS - 1);
    refused(w.pay_as(&stranger, POOL, 2, &key(1), ENTRY), NoonfallError::Unauthorized);
    refused(w.pay_as(&solo[1], POOL, 2, &key(1), ENTRY), NoonfallError::Unauthorized);
    assert!(!w.pool(POOL).way_out);

    // A week after the closing time the way out opens: stakes back, exactly, and nothing else.
    w.advance(1);
    refused(w.pay_as(&stranger, POOL, 1, &key(0), 180_000_000), NoonfallError::WrongAmount);
    refused(w.pay_as(&stranger, POOL, 1, &key(0), ENTRY + 1), NoonfallError::WrongAmount);
    refused(w.pay_as(&stranger, POOL, 1, &stranger.pubkey(), ENTRY), NoonfallError::WrongMember);
    let before = w.lamports(&key(1));
    let logs = w.pay_as(&stranger, POOL, 2, &key(1), ENTRY).unwrap();
    assert_eq!(events(&logs), 1, "MemberPaid");
    assert_eq!(w.lamports(&key(1)) - before, ENTRY);
    let pool = w.pool(POOL);
    assert!(pool.way_out && pool.is_refund(), "the way out makes the pool a refunded pool");
    assert_eq!((pool.paid_lamports, pool.refunded_lamports), (ENTRY, ENTRY));

    // A member may take their own stake back; the authority, if it returns, can only refund too.
    w.pay_as(&solo[2], POOL, 3, &key(2), ENTRY).unwrap();
    refused(w.pay(POOL, 1, &key(0), 180_000_000), NoonfallError::WrongAmount);
    w.pay(POOL, 1, &key(0), ENTRY).unwrap();
    refused(w.close(POOL, true), NoonfallError::PayoutMismatch);
    w.pay_as(&stranger, POOL, 4, &key(3), ENTRY).unwrap();
    refused(w.pay_as(&stranger, POOL, 4, &key(3), ENTRY), NoonfallError::AlreadyPaid);

    // Every stake is back. The close (the authority's, with the seed) is a refund: no rake.
    refused(w.close(POOL, false), NoonfallError::RefundRequired);
    assert_eq!(w.close_and_count(POOL, true), 0);
}

#[test]
fn the_way_out_stays_shut_once_a_prize_is_paid() {
    let mut w = World::new();
    // Eight solo parties: two places. The authority pays first place, then goes.
    w.create_pool(POOL, 1, 4);
    let solo: Vec<Keypair> = (1..=8).map(|party_id| w.seat_party(POOL, party_id, 1).remove(0)).collect();
    w.post_clear(POOL, 1, 5_000, 0, 1).unwrap();
    w.post_clear(POOL, 2, 5_100, 0, 1).unwrap();
    w.advance(OPEN_FOR);
    w.pay(POOL, 1, &solo[0].pubkey(), 200_000_000).unwrap();
    w.advance(WAY_OUT_SECONDS);
    let stranger = w.wallet();
    // The stakes are prize money now: only the authority can finish paying them.
    refused(w.pay_as(&stranger, POOL, 3, &solo[2].pubkey(), ENTRY), NoonfallError::NotARefund);
    assert!(!w.pool(POOL).way_out);
    w.pay(POOL, 2, &solo[1].pubkey(), 160_000_000).unwrap();
    assert_eq!(w.close_and_count(POOL, false), 40_000_000);
}

/// The property test of T-022: pools of up to 60 parties, of every party size, with unfilled
/// parties, ties and a pool nobody cleared, settled with what the published rule says. Every
/// pool closes on the exact sum, the treasury gains exactly the rake, the authority only the
/// rent of a refunded pool (`close_and_count`), and nothing is left behind. Deterministic, so a
/// failure can be replayed.
#[test]
fn pools_of_up_to_60_parties_close_on_the_exact_sum() {
    struct Lcg(u64);
    impl Lcg {
        fn below(&mut self, n: u64) -> u64 {
            self.0 = self.0.wrapping_mul(6_364_136_223_846_793_005).wrapping_add(1_442_695_040_888_963_407);
            (self.0 >> 33) % n
        }
    }
    let mut rng = Lcg(60);
    let mut w = World::new();
    // (complete parties, party size): the edge of 60 at sizes 1, 2 and 5, and random shapes.
    let mut shapes: Vec<(usize, u8)> = vec![(60, 1), (60, 2), (60, 5)];
    for _ in 0..3 {
        shapes.push((4 + rng.below(57) as usize, 1 + rng.below(5) as u8));
    }
    let mut most_places = 0;
    for (n, &(full, party_size)) in shapes.iter().enumerate() {
        let pool_id = 300 + n as u64;
        let unfilled = if party_size > 1 { rng.below(3) as usize } else { 0 };
        let params = PoolParams {
            entry_lamports: MIN_ENTRY_LAMPORTS + rng.below(30_000_000),
            rake_bps: [0, 1, 999, 1_000, 2_000][rng.below(5) as usize],
            min_parties: MIN_PARTIES + rng.below(3) as u8,
            ..w.params(party_size, MIN_PARTIES)
        };
        w.create_pool_with(pool_id, params);
        let mut wallets = Vec::new();
        for party_id in 1..=(full + unfilled) as u64 {
            let size = if party_id as usize <= full { party_size as usize } else { 1 + rng.below(party_size as u64 - 1) as usize };
            wallets.push(w.seat_party_quick(pool_id, party_id, size));
        }
        // Most pools: about half the complete parties clear, up to three times, with ticks close
        // enough for ties. The last pool: nobody clears, so it is refunded.
        let nobody = n == shapes.len() - 1;
        for party_id in 1..=full as u64 {
            if nobody || rng.below(2) == 0 {
                continue;
            }
            for attempt in 1..=1 + rng.below(3) as u8 {
                w.post_clear(pool_id, party_id, 5_000 + rng.below(8) as u32, rng.below(3) as u8, attempt).unwrap();
            }
        }
        w.advance(OPEN_FOR);

        let ids: Vec<u64> = (1..=(full + unfilled) as u64).collect();
        let parties = standings(&w, pool_id, &ids);
        let pool = w.pool(pool_id);
        assert_eq!(pool.full_parties as usize, full);
        let s = rule(&pool, &parties);
        assert_eq!(s.refund, pool.is_refund(), "pool {pool_id}: the program derives the same refund");
        if !s.refund {
            let places = s.order.iter().filter(|&&i| parties[i].members.len() == party_size as usize).count();
            most_places = most_places.max(places);
        }
        let rake = settle(&mut w, pool_id, &parties, &wallets, &s);
        assert_eq!(rake, s.rake, "pool {pool_id}");
        assert_eq!(w.held(pool_id), 0, "pool {pool_id}");
    }
    // Sixty complete parties pay (60 + 2) ÷ 5 = 12 places when enough of them cleared and the
    // floor allows it.
    assert!(most_places >= 10, "most paid places {most_places}");
}
