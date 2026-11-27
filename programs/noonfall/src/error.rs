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
}
