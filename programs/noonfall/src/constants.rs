use anchor_lang::prelude::*;

#[constant]
pub const CONFIG_SEED: &[u8] = b"config";
#[constant]
pub const POOL_SEED: &[u8] = b"pool";
#[constant]
pub const PARTY_SEED: &[u8] = b"party";
#[constant]
pub const MEMBER_SEED: &[u8] = b"member";

/// A party holds one to five delvers; the pool fixes the exact size.
pub const MAX_PARTY_SIZE: usize = 5;

/// Rift classes: SPEC issues every party the same kits, OPEN uses your own character.
pub const CLASS_SPEC: u8 = 0;
pub const CLASS_OPEN: u8 = 1;

/// Bands run from 1 to 5.
pub const MAX_BAND: u8 = 5;

/// The house's share is capped at 20% by the program (the published rate is 1,000).
pub const MAX_RAKE_BPS: u16 = 2_000;
pub const BPS_DENOMINATOR: u128 = 10_000;

/// No pool may be ranked with fewer than four complete parties. Pools may ask for more.
/// It also keeps the 1.5 times floor reachable: four parties less a 20% rake leave 3.2 stakes.
pub const MIN_PARTIES: u8 = 4;

/// The smallest entry, above the 890,880 lamports a wallet needs to exist, so no payout can fail on rent.
pub const MIN_ENTRY_LAMPORTS: u64 = 1_000_000;

/// A party may make three attempts while the pool is open; at most three clears are posted for
/// it, each with its attempt number (1 to 3), and the best one counts.
pub const MAX_ATTEMPTS: u8 = 3;

/// Clears may still be posted this long after entries stop (a run that began just before the
/// closing time is verified after it), and never once payouts have begun. 600 s on devnet.
pub const CLEAR_WINDOW_SECONDS: i64 = 600;
