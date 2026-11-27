use anchor_lang::prelude::*;

use crate::{constants::*, error::NoonfallError};

/// Who may open pools, co-sign entries, post verified clears and settle: the Noonfall server.
#[account]
#[derive(InitSpace)]
pub struct Config {
    pub authority: Pubkey,
    pub bump: u8,
}

/// The prize pool of one sealed rift. Every member of every party stakes
/// `entry_lamports` into this account, and the stakes stay here until they are paid out.
#[account]
#[derive(InitSpace)]
pub struct RiftPool {
    pub pool_id: u64,
    pub rift_id: u16,
    /// 0 = SPEC, 1 = OPEN.
    pub class: u8,
    /// 1 to 5.
    pub band: u8,
    /// Members per party, 1 to 5. A party only counts once it has exactly this many.
    pub party_size: u8,
    /// The stake of one member.
    pub entry_lamports: u64,
    /// Entries and joins stop here; payouts and the close start here.
    pub closes_ts: i64,
    /// The house's share of the complete parties' stakes, in basis points (at most MAX_RAKE_BPS).
    pub rake_bps: u16,
    /// With fewer complete parties than this (at least MIN_PARTIES), the pool can only be refunded.
    pub min_parties: u8,
    /// SHA-256 of the rift's layout seed, fixed when the pool opens.
    pub seed_commitment: [u8; 32],
    /// The seed itself, all zero until the pool closes.
    pub seed: [u8; 32],
    /// Parties created.
    pub parties: u32,
    /// Parties that reached `party_size`.
    pub full_parties: u32,
    /// Clears posted so far. Each clear's sequence number (its place in the order of verification)
    /// is this counter after it was posted, so the first clear is 1.
    pub clears_posted: u32,
    /// Parties whose prize has been paid in full.
    pub prize_parties: u32,
    /// Parties with some but not all members paid. The close needs this to be 0.
    pub parties_in_payment: u32,
    /// Stakes received from every member, including members of parties that never filled.
    pub total_lamports: u64,
    /// Paid out to members so far: prizes and refunds.
    pub paid_lamports: u64,
    /// The part of `paid_lamports` that was stakes given back exactly (every payout of a refunded
    /// pool, and the members of parties that never filled).
    pub refunded_lamports: u64,
    /// The first prize paid in full, which went to `best_party`. No later prize may be above it.
    pub top_payout: u64,
    /// The `PartyEntry` with the pool's best clear: fewest ticks, then fewer deaths, then the
    /// earlier one. Means nothing while `clears_posted` is 0.
    pub best_party: Pubkey,
    pub best_ticks: u32,
    pub best_deaths: u8,
    /// SHA-256 of the standings and payouts the server published, set at the close.
    pub results_hash: [u8; 32],
    pub closed: bool,
    pub bump: u8,
}

impl RiftPool {
    /// Entering and joining need the pool to be open for entries.
    pub fn require_open(&self, now: i64) -> Result<()> {
        require!(!self.closed, NoonfallError::PoolClosed);
        require!(now < self.closes_ts, NoonfallError::EntriesClosed);
        Ok(())
    }

    /// Payouts and the close need entries to have stopped and the pool not to be closed yet.
    pub fn require_settling(&self, now: i64) -> Result<()> {
        require!(!self.closed, NoonfallError::PoolClosed);
        require!(now >= self.closes_ts, NoonfallError::PoolStillOpen);
        Ok(())
    }

    /// Every payout is above zero, so anything paid means payouts have begun.
    pub fn payouts_started(&self) -> bool {
        self.paid_lamports > 0
    }

    /// A refunded pool gives every stake back and takes no rake. The program decides this from its
    /// own counters: too few complete parties, or no clear at all. Once entries have stopped
    /// `full_parties` is final, and once payouts begin no clear can be posted, so the answer
    /// cannot change between the first payout and the close.
    pub fn is_refund(&self) -> bool {
        self.full_parties < self.min_parties as u32 || self.clears_posted == 0
    }

    /// What one complete party has staked: party size × entry.
    pub fn party_stake(&self) -> Result<u64> {
        Ok((self.party_size as u64).checked_mul(self.entry_lamports).ok_or(NoonfallError::MathOverflow)?)
    }

    /// The stakes of the parties that filled. This is the only money the rake is taken from:
    /// members of a party that never filled could not play, so they get their stake back whole.
    pub fn full_stakes(&self) -> Result<u64> {
        Ok((self.full_parties as u64).checked_mul(self.party_stake()?).ok_or(NoonfallError::MathOverflow)?)
    }

    /// floor(complete parties' stakes × rake_bps ÷ 10,000), or nothing at all for a refunded pool.
    pub fn rake(&self) -> Result<u64> {
        if self.is_refund() {
            return Ok(0);
        }
        let rake = (self.full_stakes()? as u128)
            .checked_mul(self.rake_bps as u128)
            .map(|scaled| scaled / BPS_DENOMINATOR)
            .and_then(|rake| u64::try_from(rake).ok())
            .ok_or(NoonfallError::MathOverflow)?;
        Ok(rake)
    }

    /// How many parties may be paid a prize: the top 20% of complete parties, rounded to nearest,
    /// and at least one. (N + 2) ÷ 5 in whole numbers is N ÷ 5 rounded to nearest.
    pub fn max_prizes(&self) -> u32 {
        ((self.full_parties as u64 + 2) / 5).max(1) as u32
    }
}

/// One party in one pool: its members, what each was paid, and its best verified clear.
#[account]
#[derive(InitSpace)]
pub struct PartyEntry {
    pub pool: Pubkey,
    pub party_id: u64,
    /// Wallets in the order they staked. Only the first `member_count` are set.
    /// The index here is the member's slot (leftover lamports of a split go to slot 0).
    pub members: [Pubkey; MAX_PARTY_SIZE],
    pub member_count: u8,
    /// Per member: paid already? Each member is paid at most once.
    pub paid: [bool; MAX_PARTY_SIZE],
    /// Per member: lamports received (0 until paid).
    pub payouts: [u64; MAX_PARTY_SIZE],
    /// Clears posted for this party, at most MAX_ATTEMPTS. The fields below mean nothing while it is 0.
    pub clears: u8,
    pub best_ticks: u32,
    pub best_deaths: u8,
    /// Which of the party's attempts (1 to 3) produced the best clear.
    pub best_attempt: u8,
    /// The best clear's sequence number in the pool (`RiftPool::clears_posted` when it was posted).
    /// Lower is earlier: this breaks a tie on ticks and deaths.
    pub best_seq: u32,
    /// The input hash of the merged input log (contract C3).
    pub best_input_hash: [u8; 32],
    /// The final state hash of the server's re-run.
    pub best_state_hash: [u8; 32],
    pub bump: u8,
}

impl PartyEntry {
    pub fn is_full(&self, pool: &RiftPool) -> bool {
        self.member_count == pool.party_size
    }

    pub fn has_clear(&self) -> bool {
        self.clears > 0
    }

    /// The slot of a wallet in this party. A wallet is in at most one party per pool (`Membership`),
    /// so it appears here at most once.
    pub fn slot_of(&self, wallet: &Pubkey) -> Option<usize> {
        self.members[..self.member_count as usize].iter().position(|member| member == wallet)
    }

    pub fn paid_count(&self) -> u8 {
        self.paid[..self.member_count as usize].iter().filter(|&&paid| paid).count() as u8
    }

    /// What the party has received so far.
    pub fn paid_total(&self) -> Result<u64> {
        let total = self.payouts[..self.member_count as usize]
            .iter()
            .try_fold(0u64, |total, &amount| total.checked_add(amount))
            .ok_or(NoonfallError::MathOverflow)?;
        Ok(total)
    }

    /// Would paying `amount` to `slot` keep the party's split equal? A payout T split among n
    /// members gives every slot but 0 the same Y = T ÷ n, and slot 0 gets Y + T mod n. Conversely,
    /// shares where slots 1 and up are all Y and slot 0 is X with 0 ≤ X − Y < n are exactly the
    /// split of T = X + (n − 1) × Y. So it is enough to compare each payment with those already made.
    pub fn fits_split(&self, slot: usize, amount: u64) -> bool {
        let n = self.member_count as u64;
        (0..self.member_count as usize).filter(|&other| other != slot && self.paid[other]).all(|other| {
            let theirs = self.payouts[other];
            if slot == 0 {
                amount >= theirs && amount - theirs < n
            } else if other == 0 {
                theirs >= amount && theirs - amount < n
            } else {
                amount == theirs
            }
        })
    }

    /// Seats a wallet in the next free slot and books its stake in the pool. Shared by
    /// `enter_party` and `join_party`. Returns the member's index and whether this seat
    /// completed the party; a party is counted as full exactly once, on its last seat.
    pub fn seat(&mut self, wallet: Pubkey, pool: &mut RiftPool) -> Result<(u8, bool)> {
        require!(self.member_count < pool.party_size, NoonfallError::PartyFull);
        let index = self.member_count;
        self.members[index as usize] = wallet;
        self.member_count = index.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
        pool.total_lamports =
            pool.total_lamports.checked_add(pool.entry_lamports).ok_or(NoonfallError::MathOverflow)?;
        let full = self.is_full(pool);
        if full {
            pool.full_parties = pool.full_parties.checked_add(1).ok_or(NoonfallError::MathOverflow)?;
        }
        Ok((index, full))
    }
}

/// Exists once a wallet is in a party of a pool. Its address is derived from the pool and the
/// wallet alone, so creating it a second time fails: one wallet, one party per pool.
#[account]
#[derive(InitSpace)]
pub struct Membership {
    pub party: Pubkey,
    /// The wallet's index in `PartyEntry::members`.
    pub index: u8,
    pub bump: u8,
}

#[event]
pub struct PoolCreated {
    pub pool_id: u64,
    pub rift_id: u16,
    pub class: u8,
    pub band: u8,
    pub party_size: u8,
    pub entry_lamports: u64,
    pub closes_ts: i64,
    pub rake_bps: u16,
    pub min_parties: u8,
    pub seed_commitment: [u8; 32],
}

#[event]
pub struct PartyEntered {
    pub pool_id: u64,
    pub party_id: u64,
    pub member: Pubkey,
    pub parties: u32,
    pub total_lamports: u64,
}

#[event]
pub struct PartyJoined {
    pub pool_id: u64,
    pub party_id: u64,
    pub member: Pubkey,
    pub member_index: u8,
    /// True when this member completed the party.
    pub full: bool,
    pub total_lamports: u64,
}

#[event]
pub struct ClearPosted {
    pub pool_id: u64,
    pub party_id: u64,
    /// The clear's place in the pool's order of verification, from 1.
    pub seq: u32,
    pub ticks: u32,
    pub deaths: u8,
    pub attempt: u8,
    pub input_hash: [u8; 32],
    pub state_hash: [u8; 32],
    /// True when this clear became the party's best.
    pub best: bool,
    /// True when this clear became the pool's best.
    pub pool_best: bool,
}

#[event]
pub struct MemberPaid {
    pub pool_id: u64,
    pub party_id: u64,
    pub member: Pubkey,
    pub member_index: u8,
    pub amount: u64,
    /// True for a stake given back exactly, false for a share of a prize.
    pub refund: bool,
}

#[event]
pub struct PoolSettled {
    pub pool_id: u64,
    pub seed: [u8; 32],
    pub results_hash: [u8; 32],
    pub rake: u64,
    pub refunded: bool,
}
