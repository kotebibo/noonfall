use anchor_lang::prelude::*;

use crate::{constants::*, error::NoonfallError};

/// Who may open pools, co-sign entries, post verified clears and settle: the Noonfall server.
/// Also the update authority of every Core asset and the holder of their permanent delegates.
#[account]
#[derive(InitSpace)]
pub struct Config {
    pub authority: Pubkey,
    pub bump: u8,
    /// 41: receives the rake. A key that signs nothing here, so a leaked server key does not
    /// also hold the revenue (Program Accounts note). Appended after `bump` so the offsets
    /// above stay (CR-006).
    pub treasury: Pubkey,
    /// 73: the highest pool id opened so far. `create_pool` takes only a higher one, so the id
    /// of a refunded pool, whose account `close_pool` closes, can never open again over its old
    /// `PartyEntry` and `Membership` accounts (CR-006).
    pub last_pool_id: u64,
    /// 81: the highest class `choose_class` accepts (C6, CR-003): 3 from `initialize`, raised
    /// to `MAX_CLASS` by `set_max_class`. 82 bytes in all with the discriminator.
    pub max_class: u8,
}

/// The prize pool of one sealed rift. Every member of every party stakes
/// `entry_lamports` into this account, and the stakes stay here until they are paid out.
#[account]
#[derive(InitSpace)]
pub struct RiftPool {
    pub pool_id: u64,
    pub rift_id: u16,
    /// Always 1 (OPEN).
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
    /// The simulation version that judges every party of this pool (`Sim.SIM_VERSION`, the u16
    /// of the log header, C3), fixed when the pool opens. Appended after `bump`.
    pub sim_version: u16,
    /// Set by the first payout sent by someone other than the authority, which is allowed only
    /// WAY_OUT_SECONDS after the closing time and before any prize: from then on the pool is a
    /// refunded pool, every stake goes back and no rake is taken.
    pub way_out: bool,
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
    /// own counters: too few complete parties, or no clear at all, or the way out taken. Once
    /// entries have stopped `full_parties` is final, and once payouts begin no clear can be
    /// posted, so the answer cannot change between the first payout and the close. The way out
    /// is the one exception, and it opens only while every payout so far was a refund, so it can
    /// only turn a pool whose payouts were all stakes given back into a refunded pool.
    pub fn is_refund(&self) -> bool {
        self.full_parties < self.min_parties as u32 || self.clears_posted == 0 || self.way_out
    }

    /// True while nothing but stakes given back has left the pool: no prize has been paid.
    pub fn no_prize_paid(&self) -> bool {
        self.paid_lamports == self.refunded_lamports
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
    /// Each member's character (its asset), in slot order (C6). Appended after `bump` so the
    /// offsets of the fields above do not move.
    pub characters: [Pubkey; MAX_PARTY_SIZE],
    /// The descent id (the run id) of the best clear.
    pub best_descent_id: u64,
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

    /// The slot of a character in this party.
    pub fn slot_of_character(&self, asset: &Pubkey) -> Option<usize> {
        self.characters[..self.member_count as usize].iter().position(|character| character == asset)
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

    /// Seats a wallet and its character in the next free slot and books its stake in the pool.
    /// Shared by `enter_party` and `join_party`. Returns the member's index and whether this seat
    /// completed the party; a party is counted as full exactly once, on its last seat.
    pub fn seat(&mut self, wallet: Pubkey, character: Pubkey, pool: &mut RiftPool) -> Result<(u8, bool)> {
        require!(self.member_count < pool.party_size, NoonfallError::PartyFull);
        let index = self.member_count;
        self.members[index as usize] = wallet;
        self.characters[index as usize] = character;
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
    /// The character the wallet entered with (appended after `bump`).
    pub character: Pubkey,
    /// `Character::descents` when it entered.
    pub descents_at_entry: u16,
    /// Descents credited to this membership by a matching `record_descent` (C6, CR-007).
    pub recorded_pool_descents: u16,
}

/// One Bell's commitment and, after its last rebuilt floor has closed, its seed (C6 M2, C12).
/// 94 bytes with the discriminator; the authority pays the rent; never closed in M2.
#[account]
#[derive(InitSpace)]
pub struct Bell {
    /// 8: BELL_VERSION.
    pub version: u8,
    /// 9: floor(unix seconds ÷ 1,800) of its ring.
    pub bell_id: u32,
    /// 13: SHA-256 of the bell seed, posted before the ring.
    pub commitment: [u8; 32],
    /// 45: the bell seed, all zero until revealed.
    pub seed: [u8; 32],
    /// 77
    pub committed_ts: i64,
    /// 85: 0 until revealed (a reveal is never earlier than 1,800 s, so 0 means not yet).
    pub revealed_ts: i64,
    /// 93
    pub bump: u8,
}

#[event]
pub struct BellCommitted {
    pub bell_id: u32,
    pub commitment: [u8; 32],
}

#[event]
pub struct BellRevealed {
    pub bell_id: u32,
    pub seed: [u8; 32],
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
    pub sim_version: u16,
}

#[event]
pub struct PartyEntered {
    pub pool_id: u64,
    pub party_id: u64,
    pub member: Pubkey,
    pub parties: u32,
    pub total_lamports: u64,
    pub character: Pubkey,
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
    pub character: Pubkey,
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
    /// The run's descent id (`begin_descent`'s).
    pub descent_id: u64,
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

// ------------------------------------------------------------------------------------------------
// Characters (contract C10). Borsh, no padding: the field order below is the byte layout, and the
// offsets in the comments include Anchor's 8-byte discriminator. `account_layouts` in the tests
// checks every offset.

/// One essence slot, 5 bytes. `id` is an `essences.json` number (0 = empty).
#[derive(AnchorSerialize, AnchorDeserialize, Clone, Copy, Default, PartialEq, Eq, Debug, InitSpace)]
pub struct EssenceSlot {
    pub id: u16,
    /// The printed grade, 1 (best) to 9.
    pub grade: u8,
    /// The rated grade the pool checks read: written by the authority from `essences.json`.
    pub rated: u8,
    /// Colour 1 to 13 (13 = rainbow, a warden essence).
    pub colour: u8,
}

/// A character's first 440 bytes with the discriminator: the whole of a v1 account (milestone
/// 1), and offsets 0 to 439 of a v2 account (600 bytes, C10 M2), whose remaining 160 bytes are
/// `CharacterV2`. Every instruction reads this part from either; `begin_descent` and
/// `record_descent` also read and write the v2 part and refuse a v1 account (`NeedsMigration`).
/// Never closed: a dead account is its epitaph.
#[account]
#[derive(InitSpace, Debug)]
pub struct Character {
    /// 8: the character's id, the PDA `["asset", owner, index]`.
    pub asset: Pubkey,
    /// 40: the wallet that rolled it; never changes.
    pub owner: Pubkey,
    /// 72: the wallet's n-th character, from 0.
    pub index: u32,
    /// 76: 0 rolled, 1 dealt, 2 alive, 3 in descent, 4 dead. The server's sweep filters on this byte.
    pub state: u8,
    /// 77: 1 to 6; 0 until dealt.
    pub race: u8,
    /// 78: 1 to 5; 0 until chosen.
    pub class: u8,
    /// 79: 1 to 10.
    pub level: u8,
    /// 80: cumulative.
    pub xp: u32,
    /// 84: bp; carries over.
    pub training_unspent: u16,
    /// 86: bp; unspent + spent = 30 × (level − 1).
    pub training_spent: u16,
    /// 88: element; meaningless until dealt.
    pub attuned: u8,
    /// 89: element.
    pub warded: u8,
    /// 90: zone.
    pub zone: u8,
    /// 91: 0 to 3.
    pub look: u8,
    /// 92: UTF-8, zero padded.
    pub name: [u8; NAME_LEN],
    /// 116: points per sub-stat, dealt plus trained, by C10 index; 37 used.
    pub stats: [u8; STAT_SLOTS],
    /// 164: slot order.
    pub essences: [EssenceSlot; ESSENCE_SLOTS],
    /// 219: bit n (byte n ÷ 8, bit n mod 8) set = monster `number` n killed.
    pub first_kills: [u8; 64],
    /// 283: set by the roll and any re-commit.
    pub commit_slot: u64,
    /// 291: public count of re-commits.
    pub recommits: u8,
    /// 292: the slot whose hash seeded the deal.
    pub hash_slot: u64,
    /// 300: zero until dealt; anyone can re-deal from it.
    pub creation_seed: [u8; 32],
    /// 332
    pub rolled_ts: i64,
    /// 340: the character's age: 12 are a year.
    pub bells_entered: u16,
    /// 342: descents recorded.
    pub descents: u16,
    /// 344
    pub deepest_floor: u8,
    /// 345: the run id while locked, else 0.
    pub descent_id: u64,
    /// 353: when the lock began.
    pub descent_ts: i64,
    /// 361: 0 while alive.
    pub died_slot: u64,
    /// 369: the input hash of the run it died in (C3).
    pub death_input_hash: [u8; 32],
    /// 401
    pub death_tick: u32,
    /// 405: a monster number; 32,768 + n for hazard n (later); 0 unknown.
    pub death_cause: u16,
    /// 407
    pub bump: u8,
    /// 408: the active pool membership address (C6, CR-007), or zero without a pool lock.
    /// Uses the reserved bytes so existing character offsets and rent stay the same.
    pub reserved: [u8; 32],
}

impl Character {
    /// Alive and not in a descent: what training, entering a pool and beginning a descent need.
    pub fn require_alive(&self) -> Result<()> {
        require!(self.state != STATE_DESCENT, NoonfallError::InDescent);
        require!(self.state == STATE_ALIVE, NoonfallError::NotAlive);
        Ok(())
    }

    /// The entry check of C6 for `member` entering a pool of `band`: their own character, alive
    /// and not in a descent, inside the band.
    pub fn require_entry(&self, member: &Pubkey, band: u8) -> Result<()> {
        require!(self.owner == *member, NoonfallError::NotOwner);
        self.require_alive()?;
        self.require_in_band(band)
    }

    /// Checks 3 and 4 of the entry check (C6): the level inside the band, and every filled
    /// essence slot rated at or below the band's best grade.
    pub fn require_in_band(&self, band: u8) -> Result<()> {
        require!((1..=MAX_BAND).contains(&band), NoonfallError::InvalidPool);
        let b = band as usize - 1;
        require!(self.level >= BAND_ENTRY_LEVEL[b], NoonfallError::BelowBand);
        require!(self.level <= BAND_LEVEL_CAP[b], NoonfallError::AboveBand);
        require!(
            self.essences.iter().all(|slot| slot.id == 0 || slot.rated >= BAND_BEST_GRADE[b]),
            NoonfallError::EssenceAboveBand
        );
        Ok(())
    }

    pub fn has_killed(&self, monster: u16) -> bool {
        self.first_kills[monster as usize / 8] & (1 << (monster % 8)) != 0
    }

    pub fn set_killed(&mut self, monster: u16) {
        self.first_kills[monster as usize / 8] |= 1 << (monster % 8);
    }
}

/// The level that cumulative XP reaches (canon section 5): 1 to 10.
pub fn level_for(xp: u32) -> u8 {
    XP_FOR_LEVEL.iter().rposition(|&need| xp >= need).map_or(1, |i| i as u8 + 1)
}

impl Character {
    /// Binds the run id to the checked pool membership, or zero for an ordinary descent.
    pub fn lock(&mut self, descent_id: u64, timestamp: i64, membership: Pubkey) {
        self.state = STATE_DESCENT;
        self.descent_id = descent_id;
        self.descent_ts = timestamp;
        self.reserved = membership.to_bytes();
    }

    pub fn descent_membership(&self) -> Pubkey {
        Pubkey::new_from_array(self.reserved)
    }

    /// Clears the descent lock.
    pub fn unlock(&mut self) {
        self.descent_id = 0;
        self.reserved = [0; 32];
    }
}

/// The v2 part of a `Character` (C10 M2): bytes 440 to 599, after the v1 fields, written by
/// `roll_character` and `migrate_character`. Read and written by offset rather than through the
/// `Character` account type, so a v1 account (440 bytes) still loads in every instruction that
/// does not need these fields.
#[derive(AnchorSerialize, AnchorDeserialize, InitSpace, Clone, Copy, PartialEq, Eq, Debug)]
pub struct CharacterV2 {
    /// 440: CHARACTER_VERSION.
    pub version: u8,
    /// 441: bit n - 1 set: floor n's portal opened (floors 1 to 10; bit 10 is the Undercroft's door).
    pub first_portals: u16,
    /// 443: persistent curse stacks, 0 or 15 to 30.
    pub curse_stacks: u8,
    /// 444: the last Bell recorded, so `bells_entered` counts each Bell once.
    pub last_bell: u32,
    /// 448: by open-rift number 1 to 31 (0 unused): the Bell of the last entry, 0 for never.
    pub rift_bells: [u32; RIFT_SLOTS],
    /// 576: zero (the M3 fields of C10 live here).
    pub reserved_v2: [u8; 24],
}

impl Default for CharacterV2 {
    fn default() -> Self {
        Self { version: 0, first_portals: 0, curse_stacks: 0, last_bell: 0, rift_bells: [0; RIFT_SLOTS], reserved_v2: [0; 24] }
    }
}

impl CharacterV2 {
    /// The v2 part of a character account, or `NeedsMigration` for a v1 account.
    pub fn load(info: &AccountInfo) -> Result<Self> {
        let data = info.try_borrow_data()?;
        require!(data.len() >= CHARACTER_V2_SIZE, NoonfallError::NeedsMigration);
        let v2 = Self::deserialize(&mut &data[CHARACTER_V1_SIZE..CHARACTER_V2_SIZE])?;
        require!(v2.version >= CHARACTER_VERSION, NoonfallError::NeedsMigration);
        Ok(v2)
    }

    /// Writes the v2 part back at offset 440.
    pub fn store(&self, info: &AccountInfo) -> Result<()> {
        let mut data = info.try_borrow_mut_data()?;
        require!(data.len() >= CHARACTER_V2_SIZE, NoonfallError::NeedsMigration);
        let mut dst: &mut [u8] = &mut data[CHARACTER_V1_SIZE..CHARACTER_V2_SIZE];
        self.serialize(&mut dst)?;
        Ok(())
    }
}

/// One per wallet, from its first roll; never closed. 81 bytes with the discriminator.
#[account]
#[derive(InitSpace, Debug)]
pub struct WalletRecord {
    /// 8
    pub wallet: Pubkey,
    /// 40: the asset of the wallet's living character (rolled, dealt, alive or in a descent),
    /// all zero when none. Only a recorded death empties it.
    pub living: Pubkey,
    /// 72: characters rolled so far; the next one's index.
    pub characters: u32,
    /// 76
    pub deaths: u32,
    /// 80
    pub bump: u8,
}

#[event]
pub struct CharacterRolled {
    pub asset: Pubkey,
    pub owner: Pubkey,
    pub index: u32,
    pub commit_slot: u64,
}

#[event]
pub struct CharacterDealt {
    pub asset: Pubkey,
    pub race: u8,
    pub attuned: u8,
    pub warded: u8,
    pub zone: u8,
    pub hash_slot: u64,
    pub creation_seed: [u8; 32],
}

#[event]
pub struct CharacterRecommitted {
    pub asset: Pubkey,
    pub commit_slot: u64,
    pub recommits: u8,
}

/// Points of training for one sub-stat (`train`).
#[derive(AnchorSerialize, AnchorDeserialize, Clone, Copy, PartialEq, Eq, Debug)]
pub struct TrainPoint {
    /// The C10 index, below 37.
    pub stat: u8,
    /// Whole points, above 0; each costs the sub-stat's bp per point.
    pub points: u8,
}

#[event]
pub struct ClassChosen {
    pub asset: Pubkey,
    pub class: u8,
    pub name: [u8; NAME_LEN],
    pub look: u8,
}

#[event]
pub struct Trained {
    pub asset: Pubkey,
    pub spend: Vec<TrainPoint>,
    pub training_unspent: u16,
}

#[event]
pub struct DescentBegun {
    pub asset: Pubkey,
    pub descent_id: u64,
    /// The pool of a pool attempt; the default key when none.
    pub pool: Pubkey,
    pub level: u8,
}

#[event]
pub struct DescentRecorded {
    pub asset: Pubkey,
    pub descent_id: u64,
    pub input_hash: [u8; 32],
    pub xp: u32,
    pub level: u8,
    pub died: bool,
    /// The Bell entered (C6 M2), 0 for a rift run.
    pub bell_id: u32,
}

/// A v1 character grown to v2 by `migrate_character` (C10 M2), in whatever state it was.
#[event]
pub struct CharacterMigrated {
    pub asset: Pubkey,
    pub state: u8,
}

#[event]
pub struct CharacterDied {
    pub asset: Pubkey,
    pub slot: u64,
    pub input_hash: [u8; 32],
    pub tick: u32,
    pub cause: u16,
    pub level: u8,
}

#[event]
pub struct DescentAbandoned {
    pub asset: Pubkey,
    pub descent_id: u64,
    pub by: Pubkey,
}

/// An item asset minted by `record_descent` (T-037, feature `core-asset`).
#[cfg(feature = "core-asset")]
#[event]
pub struct ItemMinted {
    /// The item asset's address.
    pub item: Pubkey,
    /// The finder's character, its descent number and the item's place in the record.
    pub character: Pubkey,
    pub descent: u16,
    pub place: u8,
    /// The `items.json` number.
    pub number: u16,
    /// The holder's wallet.
    pub owner: Pubkey,
}

/// A mintable item carried out while the holder's purse could not pay its mint: nothing is
/// minted, and the item is owed off chain until the purse is funded (C10).
#[cfg(feature = "core-asset")]
#[event]
pub struct ItemOwed {
    pub item: Pubkey,
    pub character: Pubkey,
    pub descent: u16,
    pub place: u8,
    pub number: u16,
    pub owner: Pubkey,
    /// What the purse must hold to pay one mint.
    pub needed: u64,
    /// What it held.
    pub purse: u64,
}
