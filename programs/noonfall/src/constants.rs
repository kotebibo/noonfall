use anchor_lang::prelude::*;

#[constant]
pub const CONFIG_SEED: &[u8] = b"config";
#[constant]
pub const POOL_SEED: &[u8] = b"pool";
#[constant]
pub const PARTY_SEED: &[u8] = b"party";
#[constant]
pub const MEMBER_SEED: &[u8] = b"member";
/// `Bell` accounts: `["bell", bell_id u32 LE]` (contract C6 as amended for M2, C12).
#[constant]
pub const BELL_SEED: &[u8] = b"bell";
/// Bell b rings at b × BELL_SECONDS (C12); `commit_bell` is refused from then on.
pub const BELL_SECONDS: i64 = 1_800;
/// Bell b's seed may be revealed this long after its ring: the ring of b + 1, when b's last
/// rebuilt floor (5 and the Undercroft, close tick 54,000) has closed (C12).
pub const BELL_REVEAL_SECONDS: i64 = 1_800;
/// The `Bell` layout's version byte (C6 M2).
pub const BELL_VERSION: u8 = 1;
/// A v1 `Character` (milestone 1) and a v2 one, grown by `migrate_character` (C10 M2).
pub const CHARACTER_V1_SIZE: usize = 440;
pub const CHARACTER_V2_SIZE: usize = 600;
/// `Character.version` (offset 440) of a v2 account.
pub const CHARACTER_VERSION: u8 = 2;
/// Open rifts are numbered 1 to 31; `rift_bells` has 32 entries, 0 unused (C10 M2).
pub const MAX_OPEN_RIFT: u8 = 31;
pub const RIFT_SLOTS: usize = 32;
/// A rift entered at Bell b may be entered again from Bell b + RIFT_REOPEN_BELLS (C6 M2).
pub const RIFT_REOPEN_BELLS: u32 = 4;
/// At most this many open rifts in one record (C11 M2).
pub const MAX_RIFTS_OUT: usize = 8;
/// Curses: stacks under CURSE_PERSIST fade at Noonfall; from it to CURSE_LIMIT they stay (C10 M2).
pub const CURSE_PERSIST: u8 = 15;
pub const CURSE_LIMIT: u8 = 30;

/// `Character` accounts: `["character", asset]` (contract C10).
#[constant]
pub const CHARACTER_SEED: &[u8] = b"character";
/// The asset address of a character: `["asset", wallet, index u32]`, where `index` is the
/// wallet's `WalletRecord::characters` before the roll (contract C10).
#[constant]
pub const ASSET_SEED: &[u8] = b"asset";
/// `WalletRecord` accounts: `["wallet", wallet]` (contract C10).
#[constant]
pub const WALLET_SEED: &[u8] = b"wallet";

/// A party holds one to five delvers; the pool fixes the exact size.
pub const MAX_PARTY_SIZE: usize = 5;

/// Rift classes: there is only OPEN, where every member brings their own character. The byte
/// stays in `RiftPool` for the layout (SPEC, 0, was cut on 2026-11-27).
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

/// The way out if the server disappears: this long after the closing time anyone may send
/// `pay_out`, for stakes given back only (a week, the first design's figure).
pub const WAY_OUT_SECONDS: i64 = 604_800;

// ------------------------------------------------------------------------------------------------
// Characters (contracts C6 and C10). Bands are indexed from band I: `BAND_ENTRY_LEVEL[band - 1]`.

/// The lowest level a pool of each band admits.
pub const BAND_ENTRY_LEVEL: [u8; 5] = [2, 4, 6, 7, 9];
/// The highest level a pool of each band admits.
pub const BAND_LEVEL_CAP: [u8; 5] = [3, 5, 6, 8, 10];
/// The best essence grade a pool of each band admits. Grade 9 is the weakest, so an essence is
/// admitted when its rated grade number is at or above this.
pub const BAND_BEST_GRADE: [u8; 5] = [7, 5, 4, 3, 1];

/// Cumulative XP to reach levels 1 to 10 (canon section 5).
pub const XP_FOR_LEVEL: [u32; 10] = [0, 3, 9, 22, 50, 90, 150, 240, 370, 550];
pub const MAX_LEVEL: u8 = 10;
/// Essence slots in the account; the eleventh is the Waking Ember's (later).
pub const ESSENCE_SLOTS: usize = 11;
/// Training gained per level, in bp.
pub const TRAINING_BP_PER_LEVEL: u16 = 30;
/// The deal is seeded from the hash of the first slot at or after `commit_slot` + this.
pub const REVEAL_DELAY_SLOTS: u64 = 2;
/// Anyone may abandon a descent this long after it began.
pub const ABANDON_SECONDS: i64 = 7_200;
/// The creation seed is SHA-256 of these 15 ASCII bytes, the asset and the slot hash.
pub const CREATE_PREFIX: &[u8] = b"noonfall-create";

/// Character states (`Character::state`, offset 76).
pub const STATE_ROLLED: u8 = 0;
pub const STATE_DEALT: u8 = 1;
pub const STATE_ALIVE: u8 = 2;
pub const STATE_DESCENT: u8 = 3;
pub const STATE_DEAD: u8 = 4;

/// Races 1 to 6, in the draw order of the Races Overview note.
pub const RACE_COUNT: usize = 6;
/// Classes are numbered from 1 (classes.json `number`): 1 vanguard, 2 striker, 3 ranger,
/// 4 mender, 5 caster. `MAX_CLASS` is every class the program knows; a new class is this one
/// line (and `constants_match_game_data` fails until it matches classes.json).
pub const CLASS_FIRST: u8 = 1;
pub const MAX_CLASS: u8 = 5;
/// `choose_class` accepts 1 to `Config::max_class` (C6, CR-003): `initialize` sets it to the
/// three classes of milestone 1, and `set_max_class` moves it from this up to `MAX_CLASS` (5 in
/// milestone 2, once the simulation's Mender and Caster are complete), with no upgrade.
pub const MIN_MAX_CLASS: u8 = 3;
/// Looks are palettes 0 to 3.
pub const LOOK_COUNT: u8 = 4;
/// A name is 1 to 24 bytes of UTF-8, then zero padding.
pub const NAME_LEN: usize = 24;
/// Elements 0 to 6 (fire, cold, lightning, earth, poison, holy, dark) and zones 0 to 3
/// (north, east, south, west).
pub const ELEMENT_COUNT: u8 = 7;
pub const ZONE_COUNT: u8 = 4;
/// Essence colours run from 1 (red) to 13 (rainbow); 0 is an empty slot.
pub const MAX_COLOUR: u8 = 13;
/// Monster numbers that have a first-kill bit: 1 to 511.
pub const MAX_MONSTER: u16 = 511;
/// Item assets (C10, C11): with the `core-asset` feature `record_descent` mints each mintable
/// item a living delver carries out as a Core asset. Without it every item is refused
/// (`ItemsNotEnabled`), as it was before item assets shipped.
pub const ITEMS_ENABLED: bool = cfg!(feature = "core-asset");

/// The origin of the Core asset's `uri` (C6, C10): `<origin>/api/characters/`, the server's
/// character routes (C5). One per deploy, so it is fixed at build time: set
/// `NOONFALL_METADATA_BASE` when building for a cluster; unset, it is the local server.
pub const METADATA_BASE: &str = match option_env!("NOONFALL_METADATA_BASE") {
    Some(base) => base,
    None => "http://localhost:8787/api/characters/",
};
/// The rest of the `uri` after the asset address: the C5 metadata route.
pub const METADATA_FILE: &str = "/metadata.json";
/// The Core asset's name until `choose_class` sets the chosen one (C10).
pub const UNREVEALED_NAME: &str = "Unrevealed delver";

// ------------------------------------------------------------------------------------------------
// Item assets (C10, T-037; feature `core-asset`).

/// An item asset's address: `["item", the finder's character asset, its descents u16, the
/// item's place u8 in the record]`. `descents` is the count after this record is written (the
/// descent's number, from 1), so a retried record can never mint twice.
pub const ITEM_SEED: &[u8] = b"item";
/// The one Noonfall items collection: `["items"]`, update authority the `Config` PDA.
pub const ITEMS_SEED: &[u8] = b"items";
/// A wallet's purse: `["purse", wallet]`, a program address that holds only lamports (owned by
/// the system program). The owner funds it with a plain transfer; each mint takes its rent there.
pub const PURSE_SEED: &[u8] = b"purse";
/// At most this many items in one `DescentRecord` (C11).
pub const MAX_ITEMS_OUT: usize = 8;
/// The royalty every item asset carries, all of it to `Config::treasury` (the Trade Fee note).
pub const ITEM_ROYALTY_BPS: u16 = 500;
/// The origin of an item asset's `uri`: `<origin>/api/items/`, fixed at build time from
/// `NOONFALL_ITEM_METADATA_BASE` like `METADATA_BASE`; unset, the local server.
pub const ITEM_METADATA_BASE: &str = match option_env!("NOONFALL_ITEM_METADATA_BASE") {
    Some(base) => base,
    None => "http://localhost:8787/api/items/",
};
/// The collection's name and the rest of its `uri` after `ITEM_METADATA_BASE`.
pub const ITEMS_COLLECTION_NAME: &str = "Noonfall items";
pub const ITEMS_COLLECTION_FILE: &str = "collection.json";
/// The largest item asset the program mints, in bytes (the Rimeseal Ring with its five plugins
/// is measured by `tests/items.rs`, which fails if one grows past this). A purse must hold the
/// rent of this many bytes, Core's creation fee and its own rent-exempt minimum to pay a mint.
pub const ITEM_ASSET_MAX_BYTES: usize = 640;
/// The creation fee Core's mainnet build keeps in each new asset (CR-008).
pub const CORE_CREATE_FEE: u64 = 1_500_000;

/// A mintable item (`items.json` `asset` 1) as the program knows it: its content number, tier
/// and name. `items_match_game_data` fails until this list matches `game/data/items.json`.
pub struct MintableItem {
    pub number: u16,
    pub tier: u8,
    pub name: &'static str,
}

/// Every mintable item. The slice has one: Hoarfang's relic.
pub const MINTABLE_ITEMS: &[MintableItem] = &[MintableItem { number: 9311, tier: 4, name: "Rimeseal Ring" }];

pub fn mintable_item(number: u16) -> Option<&'static MintableItem> {
    MINTABLE_ITEMS.iter().find(|item| item.number == number)
}

/// The 37 sub-stats in C10 index order; `Character::stats` has room for 48.
pub const STAT_COUNT: usize = 37;
pub const STAT_SLOTS: usize = 48;

/// Sub-stat indices (contract C10).
pub mod stat {
    pub const STR: u8 = 0;
    pub const AGI: u8 = 1;
    pub const BON: u8 = 2;
    pub const PR: u8 = 3;
    pub const END: u8 = 4;
    pub const REG: u8 = 5;
    pub const WGT: u8 = 6;
    pub const FLX: u8 = 7;
    pub const VIS: u8 = 8;
    pub const CUT: u8 = 9;
    pub const PAIN: u8 = 10;
    pub const COG: u8 = 11;
    pub const MEN: u8 = 12;
    pub const FSP: u8 = 13;
    pub const SIX: u8 = 14;
    pub const LCK: u8 = 15;
    pub const CTL: u8 = 16;
    pub const ADP: u8 = 17;
    pub const SOUL: u8 = 18;
    pub const SRG: u8 = 19;
    pub const MR: u8 = 20;
    /// SEN_FIRE to SEN_DARK are 21 to 27, in element order.
    pub const SEN_FIRE: u8 = 21;
    /// RES_FIRE to RES_DARK are 28 to 34, in element order.
    pub const RES_FIRE: u8 = 28;
    pub const RES_EARTH: u8 = 31;
    pub const MSN: u8 = 35;
    pub const RST: u8 = 36;
}

/// The codes of `game/data/stats.json`, by index.
pub const STAT_CODES: [&str; STAT_COUNT] = [
    "STR", "AGI", "BON", "PR", "END", "REG", "WGT", "FLX", "VIS", "CUT", "PAIN", "COG", "MEN", "FSP", "SIX", "LCK",
    "CTL", "ADP", "SOUL", "SRG", "MR", "SEN_FIRE", "SEN_COLD", "SEN_LIGHTNING", "SEN_EARTH", "SEN_POISON",
    "SEN_HOLY", "SEN_DARK", "RES_FIRE", "RES_COLD", "RES_LIGHTNING", "RES_EARTH", "RES_POISON", "RES_HOLY",
    "RES_DARK", "MSN", "RST",
];

/// Budget points per point of each sub-stat (canon section 4).
pub const BP_PER_POINT: [u8; STAT_COUNT] = [
    10, 10, 10, 30, 5, 30, 5, 5, 5, 10, 5, // body: STR AGI BON PR END REG WGT FLX VIS CUT PAIN
    10, 10, 5, 5, 10, 5, 10, // mind: COG MEN FSP SIX LCK CTL ADP
    20, 30, 30, // SOUL SRG MR
    10, 10, 10, 10, 10, 10, 10, // SEN_FIRE to SEN_DARK
    5, 5, 5, 5, 5, 5, 5, // RES_FIRE to RES_DARK
    5, 10, // MSN RST
];

/// Creation caps: they bind the deal only; training is bound by the race ceilings instead.
pub const CREATION_CAP: [u8; STAT_COUNT] = [
    24, 16, 30, 4, 40, 3, 40, 40, 40, 24, 40, // body
    24, 24, 40, 40, 16, 40, 24, // mind
    10, 3, 4, // SOUL SRG MR
    24, 24, 24, 24, 24, 24, 24, // SEN
    40, 40, 40, 40, 40, 40, 40, // RES
    40, 24, // MSN RST
];

/// The floor every race is dealt before any race weighting (30 chips): STR 10, AGI 4, BON 10,
/// END 10, VIS 2. BON 10 is the creation minimum.
pub const DEAL_FLOOR: [u8; STAT_COUNT] = {
    let mut floor = [0u8; STAT_COUNT];
    floor[stat::STR as usize] = 10;
    floor[stat::AGI as usize] = 4;
    floor[stat::BON as usize] = 10;
    floor[stat::END as usize] = 10;
    floor[stat::VIS as usize] = 2;
    floor
};

/// One race of `game/data/races.json`. `floors` are the race note's own floors (the larger of a
/// race floor and `DEAL_FLOOR` is dealt); `ceilings` bind training (a stat not listed has none).
pub struct RaceDef {
    pub code: &'static str,
    /// Roll weight; the six sum to 100.
    pub weight: u8,
    /// Group draw weights: body, mind, spirit.
    pub groups: [u8; 3],
    /// The two favoured sub-stats, which weigh double in every draw.
    pub favoured: [u8; 2],
    pub floors: &'static [(u8, u8)],
    pub ceilings: &'static [(u8, u8)],
}

/// Races 1 to 6 (index = number − 1).
pub const RACES: [RaceDef; RACE_COUNT] = {
    use stat::*;
    [
        RaceDef {
            code: "human",
            weight: 30,
            groups: [40, 30, 30],
            favoured: [COG, RST],
            floors: &[(CUT, 4), (COG, 5), (SOUL, 3)],
            ceilings: &[(WGT, 10), (REG, 1)],
        },
        RaceDef {
            code: "barbarian",
            weight: 20,
            groups: [60, 25, 15],
            favoured: [BON, PAIN],
            floors: &[(STR, 4), (BON, 10), (PAIN, 10), (FSP, 10)],
            ceilings: &[(BON, 30), (SOUL, 2), (MSN, 4)],
        },
        RaceDef {
            code: "dwarf",
            weight: 15,
            groups: [50, 30, 20],
            favoured: [END, FSP],
            floors: &[(WGT, 4), (END, 10), (RES_FIRE, 4), (RES_EARTH, 4)],
            ceilings: &[(AGI, 6), (FLX, 6)],
        },
        RaceDef {
            code: "beastfolk",
            weight: 15,
            groups: [50, 35, 15],
            favoured: [AGI, SIX],
            floors: &[(AGI, 8), (FLX, 6), (SIX, 6)],
            ceilings: &[(MR, 2), (MEN, 8)],
        },
        RaceDef {
            code: "elf",
            weight: 15,
            groups: [30, 30, 40],
            favoured: [VIS, MSN],
            floors: &[(AGI, 6), (VIS, 6), (SIX, 8), (MSN, 6)],
            ceilings: &[(BON, 14), (WGT, 4), (PR, 1)],
        },
        RaceDef {
            code: "dragonkin",
            weight: 5,
            groups: [40, 20, 40],
            favoured: [MEN, SOUL],
            floors: &[(MR, 1), (FSP, 10), (MEN, 4), (RES_FIRE, 6)],
            ceilings: &[(FLX, 6), (SIX, 6)],
        },
    ]
};

/// No ceiling.
pub const NO_CEILING: u8 = 255;

/// `RACE_CEILING[race - 1][stat]`: the most points training may bring a sub-stat to (255 = none).
pub const RACE_CEILING: [[u8; STAT_COUNT]; RACE_COUNT] = {
    let mut table = [[NO_CEILING; STAT_COUNT]; RACE_COUNT];
    let mut r = 0;
    while r < RACE_COUNT {
        let ceilings = RACES[r].ceilings;
        let mut i = 0;
        while i < ceilings.len() {
            table[r][ceilings[i].0 as usize] = ceilings[i].1;
            i += 1;
        }
        r += 1;
    }
    table
};

/// The deal (Character Creation note): 90 chips of 10 bp, and the edge (STR + the larger of CUT
/// and WGT) held at 19 or below.
pub const DEAL_CHIPS: u8 = 90;
pub const DEAL_CHIP_BP: u8 = 10;
pub const DEAL_EDGE_MAX: u8 = 19;
/// A deal that voids this many draws in a row is a data error (the GDScript port's limit too).
pub const DEAL_VOID_LIMIT: u32 = 100_000;
/// In the draw tables, SEN and RES stand for the attuned and the warded element.
pub const DEAL_SEN: u8 = 0xFE;
pub const DEAL_RES: u8 = 0xFF;

/// Sub-stat weights inside each group, in draw order: body, mind, spirit (each totals 100).
pub const DEAL_TABLES: [&[(u8, u16)]; 3] = {
    use stat::*;
    [
        &[(STR, 16), (AGI, 14), (BON, 14), (PR, 6), (END, 10), (REG, 4), (WGT, 8), (FLX, 6), (VIS, 6), (CUT, 10), (PAIN, 6)],
        &[(COG, 18), (MEN, 14), (FSP, 12), (SIX, 14), (LCK, 14), (CTL, 12), (ADP, 16)],
        &[(SOUL, 14), (SRG, 6), (MR, 10), (DEAL_SEN, 24), (DEAL_RES, 24), (MSN, 10), (RST, 12)],
    ]
};
