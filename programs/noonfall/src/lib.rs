pub mod constants;
#[cfg(feature = "core-asset")]
pub mod core_asset;
pub mod deal;
pub mod error;
pub mod instructions;
pub mod state;

use anchor_lang::prelude::*;

pub use constants::*;
pub use instructions::*;
pub use state::*;

declare_id!("7em2fD2i3AXCf7Ed3tPe4iKnNi8HvFgfKL6T4ZgyjJ46");

/// Noonfall: characters and the prize pools of sealed rifts (contracts C6 and C10).
///
/// Every character is a program account from its roll: dealt on chain from a slot hash nobody
/// could see when it was committed, then given a class, trained, locked for each descent and
/// written by the server's verified re-runs, until it dies for ever. Parties of one to five
/// characters stake an entry each in a pool, the server posts their verified clears, and the pool
/// pays the members out. The program holds the stakes and refuses to close unless paid + rake
/// equals them exactly.
#[program]
pub mod noonfall {
    use super::*;

    /// One-time setup: records the server key that may open pools and post results, and the
    /// treasury that receives the rake.
    pub fn initialize(ctx: Context<Initialize>, authority: Pubkey, treasury: Pubkey) -> Result<()> {
        instructions::initialize::handle_initialize(ctx, authority, treasury)
    }

    /// Opens a pool for one sealed rift, with the commitment (SHA-256) of its layout seed.
    pub fn create_pool(ctx: Context<CreatePool>, pool_id: u64, params: PoolParams) -> Result<()> {
        instructions::create_pool::handle_create_pool(ctx, pool_id, params)
    }

    /// Starts a new party and stakes the first member's entry. The authority co-signs.
    pub fn enter_party(ctx: Context<EnterParty>, party_id: u64) -> Result<()> {
        instructions::enter_party::handle_enter_party(ctx, party_id)
    }

    /// Joins a party that is not yet full and stakes the member's entry. The authority co-signs.
    pub fn join_party(ctx: Context<JoinParty>) -> Result<()> {
        instructions::join_party::handle_join_party(ctx)
    }

    /// Records a verified clear of a full party; the party's best and the pool's best are kept.
    pub fn post_clear(ctx: Context<PostClear>, clear: ClearParams) -> Result<()> {
        instructions::post_clear::handle_post_clear(ctx, clear)
    }

    /// Pays one member (a share of a prize, or a stake back) after entries have stopped. Anyone
    /// may give stakes back from a week after the closing time (the way out).
    pub fn pay_out(ctx: Context<PayOut>, amount: u64) -> Result<()> {
        instructions::pay_out::handle_pay_out(ctx, amount)
    }

    /// Reveals the seed and closes the pool, the rake to the treasury. Fails unless paid + rake
    /// equals the stakes, and unless `refund` is what the program derives from its own counters.
    /// A refunded pool's account is closed.
    pub fn close_pool(ctx: Context<ClosePool>, results_hash: [u8; 32], seed: [u8; 32], refund: bool) -> Result<()> {
        instructions::close_pool::handle_close_pool(ctx, results_hash, seed, refund)
    }

    /// Rolls a new character for the signing wallet, which must hold no living character.
    pub fn roll_character(ctx: Context<RollCharacter>) -> Result<()> {
        instructions::roll_character::handle_roll_character(ctx)
    }

    /// Deals a rolled character from the hash of the first slot at or after its commit slot + 2.
    /// Anyone may send it; ask for 400,000 compute units.
    pub fn reveal_character(ctx: Context<RevealCharacter>) -> Result<()> {
        instructions::reveal_character::handle_reveal_character(ctx)
    }

    /// Commits a roll again once its reveal window has passed. The authority's alone.
    pub fn recommit_character(ctx: Context<RecommitCharacter>) -> Result<()> {
        instructions::recommit_character::handle_recommit_character(ctx)
    }

    /// Sets the class gate: `choose_class` accepts 1 to `max_class` (3 to `MAX_CLASS`). The
    /// authority's alone; milestone 1 plays 3 classes, milestone 2 raises it to 5.
    pub fn set_max_class(ctx: Context<SetMaxClass>, max_class: u8) -> Result<()> {
        instructions::set_max_class::handle_set_max_class(ctx, max_class)
    }

    /// The owner chooses the class (once, 1 to `Config::max_class`), the name and the look of a
    /// dealt character.
    pub fn choose_class(ctx: Context<ChooseClass>, class: u8, name: [u8; 24], look: u8) -> Result<()> {
        instructions::choose_class::handle_choose_class(ctx, class, name, look)
    }

    /// The owner spends unspent training on sub-stats, within the race's ceilings.
    pub fn train(ctx: Context<Train>, spend: Vec<TrainPoint>) -> Result<()> {
        instructions::train::handle_train(ctx, spend)
    }

    /// Locks an alive character for a run; a pool attempt also names the pool and the party.
    pub fn begin_descent(ctx: Context<BeginDescent>, descent_id: u64) -> Result<()> {
        instructions::begin_descent::handle_begin_descent(ctx, descent_id)
    }

    /// Writes a verified run's result (C11) and unlocks the character, alive or dead for ever.
    /// With `core-asset`, mints each mintable item a living delver carried out, from its purse.
    pub fn record_descent<'info>(
        ctx: Context<'info, RecordDescent<'info>>,
        record: DescentRecord,
    ) -> Result<()> {
        instructions::record_descent::handle_record_descent(ctx, record)
    }

    /// Creates the Noonfall items collection, once (feature `core-asset`). The authority's alone.
    #[cfg(feature = "core-asset")]
    pub fn create_item_collection(ctx: Context<CreateItemCollection>) -> Result<()> {
        instructions::create_item_collection::handle_create_item_collection(ctx)
    }

    /// Unlocks a character with nothing changed: the authority at once, anyone after 7,200 s.
    pub fn abandon_descent(ctx: Context<AbandonDescent>) -> Result<()> {
        instructions::abandon_descent::handle_abandon_descent(ctx)
    }

    /// Grows a v1 character account (440 bytes) to v2 (600 bytes), in any state, the dead
    /// included (C10 M2). The authority's alone, and it pays the rent.
    pub fn migrate_character(ctx: Context<MigrateCharacter>) -> Result<()> {
        instructions::migrate_character::handle_migrate_character(ctx)
    }

    /// Posts SHA-256 of a Bell's seed before the Bell rings (C6 M2, C12). The authority's alone.
    pub fn commit_bell(ctx: Context<CommitBell>, bell_id: u32, commitment: [u8; 32]) -> Result<()> {
        instructions::commit_bell::handle_commit_bell(ctx, bell_id, commitment)
    }

    /// Publishes a Bell's seed from the ring of the next Bell, if it matches the commitment.
    /// Anyone may send it.
    pub fn reveal_bell(ctx: Context<RevealBell>, seed: [u8; 32]) -> Result<()> {
        instructions::reveal_bell::handle_reveal_bell(ctx, seed)
    }
}
