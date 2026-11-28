use anchor_lang::prelude::*;

// Numbered from 6000 in this order. New errors go at the end so the codes never move.
#[error_code]
pub enum NoonfallError {
    #[msg("Only the pool authority can do this")]
    Unauthorized,
    #[msg("Invalid pool parameters")]
    InvalidPool,
    #[msg("The closing time must be in the future")]
    CloseInPast,
    #[msg("Entries for this pool have closed")]
    EntriesClosed,
    #[msg("Entries for this pool are still open")]
    PoolStillOpen,
    #[msg("This pool has been closed")]
    PoolClosed,
    #[msg("This party is already full")]
    PartyFull,
    #[msg("This party never reached the pool's party size")]
    PartyNotFull,
    #[msg("Invalid clear: ticks must be above zero, the attempt 1 to 3, and a prize needs a posted clear")]
    InvalidClear,
    /// No longer raised: `pay_out` finds the member's slot itself. Kept so the codes after it stay put.
    #[msg("No member at that index in this party")]
    InvalidMember,
    #[msg("That wallet is not a member of this party")]
    WrongMember,
    #[msg("This member has already been paid")]
    AlreadyPaid,
    #[msg("A payout must be above zero")]
    InvalidAmount,
    #[msg("A refund (a refunded pool, or a party that never filled) is exactly the entry")]
    WrongAmount,
    #[msg("Payouts would exceed the stakes in the pool")]
    Overpaid,
    #[msg("The revealed seed does not match the commitment")]
    SeedMismatch,
    #[msg("Too few complete parties or no clear: this pool can only be closed as a refund")]
    RefundRequired,
    #[msg("Payouts plus the rake must equal the stakes exactly")]
    PayoutMismatch,
    #[msg("Arithmetic overflow")]
    MathOverflow,
    #[msg("This pool pays prizes: it cannot be closed as a refund")]
    NotARefund,
    #[msg("Clears can no longer be posted: the posting window has ended or payouts have begun")]
    ClearsClosed,
    #[msg("This party already has three clears posted")]
    TooManyClears,
    #[msg("A party is part paid, or a party that never filled has not had its stakes back")]
    NotSettled,
    #[msg("The first prize must go to the party with the pool's best clear")]
    NotBestParty,
    #[msg("More parties would be paid a prize than the pool's paid places")]
    TooManyPaid,
    #[msg("A prize must be at least 1.5 times the party's stake")]
    BelowFloor,
    #[msg("No prize may be above the first prize")]
    AboveFirstPrize,
    #[msg("A party's members are paid equal shares; only slot 0 may hold the lamports that do not divide")]
    UnevenSplit,
    // Characters (contract C6, amended 2026-11-27), from 6028.
    #[msg("Only the character's owner can do this")]
    NotOwner,
    #[msg("This wallet already has a living character")]
    HasLivingCharacter,
    #[msg("This character is not waiting to be revealed")]
    NotRolled,
    #[msg("The slot that seeds this character has not been reached yet")]
    RevealTooEarly,
    #[msg("The slot that seeds this character has left SlotHashes: it must be re-committed")]
    RevealExpired,
    #[msg("This roll can still be revealed")]
    NotExpired,
    #[msg("This character is not waiting for its class")]
    NotDealt,
    #[msg("That class is not available")]
    ClassNotAvailable,
    #[msg("A name is 1 to 24 bytes of UTF-8 without control characters, and a look is 0 to 3")]
    InvalidChoice,
    #[msg("This character is not alive")]
    NotAlive,
    #[msg("This character is in a descent")]
    InDescent,
    #[msg("This character is not in a descent")]
    NotInDescent,
    #[msg("This is not the character's descent")]
    WrongDescent,
    #[msg("Only the authority can abandon a descent this soon")]
    TooEarlyToAbandon,
    #[msg("Each training entry needs a sub-stat below 37 and points above zero")]
    InvalidStat,
    #[msg("Training would take a sub-stat above the race's ceiling")]
    AboveCeiling,
    #[msg("Not enough unspent training")]
    NotEnoughTraining,
    #[msg("The level does not match the experience")]
    LevelMismatch,
    #[msg("A first kill is not a monster number from 1 to 511, or it is already recorded")]
    AlreadyKilled,
    #[msg("An essence needs a slot below the level, an id, a grade from 1 to 9, a rated grade from 1 to its grade and a colour")]
    InvalidEssence,
    #[msg("That essence slot is already filled")]
    SlotTaken,
    #[msg("This character is below the band's entry level")]
    BelowBand,
    #[msg("This character is above the band's level cap")]
    AboveBand,
    #[msg("An essence of this character rates better than the band's best grade")]
    EssenceAboveBand,
    #[msg("This character is not in that party")]
    NotPartyCharacter,
    #[msg("Item assets are not enabled yet")]
    ItemsNotEnabled,
    // Program leftovers (T-022), from 6054.
    #[msg("A pool id must be above every pool id opened before")]
    PoolIdUsed,
    #[msg("The rake goes only to the treasury named in Config")]
    WrongTreasury,
    // Item assets (T-037), from 6056.
    #[msg("An item must be a mintable item carried out by a living delver, at most 8, each with its asset account in order")]
    InvalidItem,
    // Milestone 2 (contract C6 as amended), from 6057: the Bell (T-067), then Character v2 and
    // DescentRecord v2 (T-066). C6 calls 6060 `SeedMismatch`; that name is 6015's (the pool seed),
    // so the Bell's is BellSeedMismatch.
    #[msg("This Bell has rung: its commitment can no longer be posted")]
    BellStarted,
    #[msg("A Bell's seed is revealed only from the ring of the next Bell")]
    TooEarlyToReveal,
    #[msg("This Bell's seed is already revealed")]
    AlreadyRevealed,
    #[msg("SHA-256 of the seed is not the Bell's commitment")]
    BellSeedMismatch,
    #[msg("A Bell must be after the last Bell this character entered")]
    StaleBell,
    #[msg("A floor's first portal is recorded once")]
    PortalTwice,
    #[msg("Persistent curses are 0, or 15 to 30 stacks")]
    InvalidCurses,
    #[msg("Open rifts are 1 to 31, at most 8, and only in a Bell descent")]
    InvalidRift,
    #[msg("This character entered that rift fewer than 4 Bells ago")]
    RiftTooSoon,
    #[msg("This character account is v1: send migrate_character first")]
    NeedsMigration,
    #[msg("This character account is already v2")]
    AlreadyMigrated,
}
