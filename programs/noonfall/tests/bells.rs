//! The Bell's commitment and seed on chain (contracts C6 as amended for M2 and C12, T-067):
//! commit_bell before the ring, reveal_bell from the ring of the next Bell, inside LiteSVM against
//! the built `target/deploy/noonfall.so`. The vector is docs/vectors/bell.json (T-048).

mod common;

use common::*;

fn u32_at(data: &[u8], at: usize) -> u32 {
    u32::from_le_bytes(data[at..at + 4].try_into().unwrap())
}
fn i64_at(data: &[u8], at: usize) -> i64 {
    i64::from_le_bytes(data[at..at + 8].try_into().unwrap())
}

fn hex32(text: &str) -> [u8; 32] {
    let mut out = [0u8; 32];
    for (i, byte) in out.iter_mut().enumerate() {
        *byte = u8::from_str_radix(&text[2 * i..2 * i + 2], 16).unwrap();
    }
    out
}

/// Bell 987,654 of docs/vectors/bell.json, its seed and its commitment SHA-256(seed).
fn vector() -> (u32, [u8; 32], [u8; 32]) {
    let text = std::fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/../../docs/vectors/bell.json")).unwrap();
    let v: serde_json::Value = serde_json::from_str(&text).unwrap();
    let bell = v["bell"].as_u64().unwrap() as u32;
    (bell, hex32(v["bellSeed"].as_str().unwrap()), hex32(v["commitment"].as_str().unwrap()))
}

fn ring(bell: u32) -> i64 {
    i64::from(bell) * BELL_SECONDS
}

#[test]
fn the_vectors_commitment_is_sha256_of_its_seed() {
    let (_, seed, hash) = vector();
    assert_eq!(commitment(&seed), hash);
}

#[test]
fn commit_before_the_ring_writes_the_94_byte_bell() {
    let mut w = World::new();
    let (b, _, hash) = vector();
    assert_eq!(8 + Bell::INIT_SPACE, 94);
    // C12: no later than the ring of the Bell before.
    w.set_now(ring(b) - BELL_SECONDS);
    let before = w.authority_lamports();
    let logs = w.commit_bell(b, hash).unwrap();
    assert_eq!(events(&logs), 1, "BellCommitted");
    // The authority pays the rent, (128 + 94) × 6,960 = 1,545,120 lamports; `fees` pays the fee.
    assert_eq!(before - w.authority_lamports(), 1_545_120);
    assert_eq!(w.lamports(&bell_pda(b)), 1_545_120);

    // C6's layout: version 8, bell_id 9, commitment 13, seed 45, committed_ts 77, revealed_ts 85, bump 93.
    let data = w.raw(&bell_pda(b));
    assert_eq!(data.len(), 94);
    assert_eq!(data[8], BELL_VERSION);
    assert_eq!(u32_at(&data, 9), b);
    assert_eq!(&data[13..45], &hash);
    assert_eq!(&data[45..77], &[0u8; 32]);
    assert_eq!(i64_at(&data, 77), ring(b) - BELL_SECONDS);
    assert_eq!(i64_at(&data, 85), 0);
    let bell = w.bell(b);
    assert_eq!((bell.version, bell.bell_id, bell.commitment, bell.revealed_ts), (1, b, hash, 0));
    assert_eq!(data[93], bell.bump);
    assert_eq!(bell_pda(b), Pubkey::find_program_address(&[BELL_SEED, &b.to_le_bytes()], &noonfall::id()).0);
}

#[test]
fn a_late_commit_a_second_commit_and_a_strangers_commit_are_refused() {
    let mut w = World::new();
    let (b, _, hash) = vector();
    let stranger = w.wallet();
    // From the ring on, never: the parties of the Bell have already started from its seed.
    w.set_now(ring(b));
    refused(w.commit_bell(b, hash), NoonfallError::BellStarted);
    w.set_now(ring(b) + 600);
    refused(w.commit_bell(b, hash), NoonfallError::BellStarted);
    assert!(!w.exists(&bell_pda(b)));
    // Only the authority.
    w.set_now(ring(b) - 1);
    refused(w.commit_bell_as(&stranger, b, hash), NoonfallError::Unauthorized);
    w.commit_bell(b, hash).unwrap();
    // One commitment per Bell: the account exists, so neither the same nor another can follow.
    assert!(w.commit_bell(b, hash).is_err());
    assert!(w.commit_bell(b, [1; 32]).is_err());
    assert_eq!(w.bell(b).commitment, hash);
    // The next Bell is its own account.
    w.commit_bell(b + 1, [2; 32]).unwrap();
}

#[test]
fn the_seed_is_revealed_by_anyone_from_the_next_ring_and_only_if_it_matches() {
    let mut w = World::new();
    let (b, seed, hash) = vector();
    let anyone = w.wallet();
    w.set_now(ring(b) - 100);
    w.commit_bell(b, hash).unwrap();

    // Too early: before b × 1,800 + 1,800, the ring of b + 1, and not a second sooner.
    refused(w.reveal_bell_as(&anyone, b, seed), NoonfallError::TooEarlyToReveal);
    w.set_now(ring(b) + BELL_REVEAL_SECONDS - 1);
    refused(w.reveal_bell_as(&anyone, b, seed), NoonfallError::TooEarlyToReveal);
    w.set_now(ring(b) + BELL_REVEAL_SECONDS);
    // A wrong seed, including the commitment itself, zero, or one bit off.
    refused(w.reveal_bell_as(&anyone, b, [0; 32]), NoonfallError::BellSeedMismatch);
    refused(w.reveal_bell_as(&anyone, b, hash), NoonfallError::BellSeedMismatch);
    let mut off_by_one = seed;
    off_by_one[31] ^= 1;
    refused(w.reveal_bell_as(&anyone, b, off_by_one), NoonfallError::BellSeedMismatch);
    let logs = w.reveal_bell_as(&anyone, b, seed).unwrap();
    assert_eq!(events(&logs), 1, "BellRevealed");
    let bell = w.bell(b);
    assert_eq!((bell.seed, bell.revealed_ts, bell.commitment), (seed, ring(b) + BELL_REVEAL_SECONDS, hash));
    assert_eq!(&w.raw(&bell_pda(b))[45..77], &seed);
    // Once.
    w.advance(60);
    refused(w.reveal_bell_as(&anyone, b, seed), NoonfallError::AlreadyRevealed);
    assert_eq!(w.bell(b).revealed_ts, ring(b) + BELL_REVEAL_SECONDS);
    // A Bell that was never committed has no account to reveal into.
    assert!(w.reveal_bell_as(&anyone, b + 7, seed).is_err());
}

#[test]
fn the_m2_errors_take_6057_to_6067_in_c6s_order() {
    let code = |e: NoonfallError| u32::from(e);
    assert_eq!(code(NoonfallError::InvalidItem), 6056);
    let m2 = [
        NoonfallError::BellStarted,
        NoonfallError::TooEarlyToReveal,
        NoonfallError::AlreadyRevealed,
        NoonfallError::BellSeedMismatch,
        NoonfallError::StaleBell,
        NoonfallError::PortalTwice,
        NoonfallError::InvalidCurses,
        NoonfallError::InvalidRift,
        NoonfallError::RiftTooSoon,
        NoonfallError::NeedsMigration,
        NoonfallError::AlreadyMigrated,
    ];
    for (i, e) in m2.into_iter().enumerate() {
        assert_eq!(code(e), 6057 + i as u32);
    }
}
