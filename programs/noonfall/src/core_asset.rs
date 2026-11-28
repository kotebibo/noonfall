//! The Metaplex Core side of a character (feature `core-asset`, contract C10): the CPIs that
//! create the asset at the character's address and rename it. Without the feature none of this
//! is compiled, and the character is the program account only.
//!
//! The asset is soulbound by one plugin, a **Permanent Freeze Delegate** set to frozen whose
//! authority is the `Config` PDA. Core refuses every transfer and burn of a frozen asset, and a
//! permanent plugin can only be added when the asset is created, so nobody can ever add a
//! permanent transfer or burn delegate that would overrule the freeze. The program holds the
//! freeze authority and has no instruction that thaws it: alive or dead, the asset stays in the
//! wallet that rolled it, and a dead character's frozen asset is its epitaph.
//!
//! Item assets (T-037, C10) are the opposite: tradeable. `record_descent` mints each one a
//! living delver carries out into the Noonfall items collection, unfrozen, with permanent
//! freeze, burn and transfer delegates held by `Config` (so a later descent can lock an item and
//! its record can settle it), a royalty to the treasury and its attributes.

use anchor_lang::prelude::*;
use mpl_core::{
    instructions::{CreateCollectionV2CpiBuilder, CreateV2CpiBuilder, UpdateV1CpiBuilder},
    types::{
        Attribute, Attributes, Creator, DataState, PermanentBurnDelegate, PermanentFreezeDelegate,
        PermanentTransferDelegate, Plugin, PluginAuthority, PluginAuthorityPair, Royalties, RuleSet,
    },
};

use crate::constants::*;

/// The Core asset's `uri`: `METADATA_BASE` + the asset address + `/metadata.json` (C5, C10).
pub fn metadata_uri(asset: &Pubkey) -> String {
    let mut uri = String::with_capacity(METADATA_BASE.len() + 44 + METADATA_FILE.len());
    uri.push_str(METADATA_BASE);
    uri.push_str(&asset.to_string());
    uri.push_str(METADATA_FILE);
    uri
}

/// The accounts the character's Core CPIs need.
pub struct CoreAccounts<'a, 'info> {
    pub core_program: &'a AccountInfo<'info>,
    pub asset: &'a AccountInfo<'info>,
    /// The wallet: the asset's owner and the payer of its rent.
    pub owner: &'a AccountInfo<'info>,
    /// The `Config` PDA: update authority, and the authority of the freeze.
    pub config: &'a AccountInfo<'info>,
    pub system_program: &'a AccountInfo<'info>,
}

/// `roll_character`: creates the asset at the character's address, signed by that address (a
/// PDA of this program), owned by the wallet, its update authority and its permanent freeze
/// held by `Config`, frozen from the first instant.
pub fn create_character_asset(accounts: &CoreAccounts, asset_seeds: &[&[u8]]) -> Result<()> {
    let config = accounts.config.key();
    CreateV2CpiBuilder::new(accounts.core_program)
        .asset(accounts.asset)
        .payer(accounts.owner)
        .owner(Some(accounts.owner))
        .update_authority(Some(accounts.config))
        .system_program(accounts.system_program)
        .data_state(DataState::AccountState)
        .name(UNREVEALED_NAME.to_string())
        .uri(metadata_uri(&accounts.asset.key()))
        .plugins(vec![PluginAuthorityPair {
            plugin: Plugin::PermanentFreezeDelegate(PermanentFreezeDelegate { frozen: true }),
            authority: Some(PluginAuthority::Address { address: config }),
        }])
        .invoke_signed(&[asset_seeds])?;
    Ok(())
}

/// `choose_class`: the asset takes the chosen name, signed by `Config` as update authority. The
/// owner pays the few lamports of rent a longer name needs. The freeze does not bind an update.
pub fn rename_character_asset(accounts: &CoreAccounts, name: &str, config_seeds: &[&[u8]]) -> Result<()> {
    UpdateV1CpiBuilder::new(accounts.core_program)
        .asset(accounts.asset)
        .payer(accounts.owner)
        .authority(Some(accounts.config))
        .system_program(accounts.system_program)
        .new_name(name.to_string())
        .invoke_signed(&[config_seeds])?;
    Ok(())
}

// ------------------------------------------------------------------------------------------------
// Item assets (T-037)

/// An item asset's `uri`: `ITEM_METADATA_BASE` + the item's address + `/metadata.json`.
pub fn item_uri(item: &Pubkey) -> String {
    let mut uri = String::with_capacity(ITEM_METADATA_BASE.len() + 44 + METADATA_FILE.len());
    uri.push_str(ITEM_METADATA_BASE);
    uri.push_str(&item.to_string());
    uri.push_str(METADATA_FILE);
    uri
}

/// `create_item_collection`: the one Noonfall items collection at its PDA, signed by that
/// address, its update authority `Config`, paid by the authority.
pub fn create_items_collection<'info>(
    core_program: &AccountInfo<'info>,
    collection: &AccountInfo<'info>,
    config: &AccountInfo<'info>,
    payer: &AccountInfo<'info>,
    system_program: &AccountInfo<'info>,
    collection_seeds: &[&[u8]],
) -> Result<()> {
    let mut uri = String::with_capacity(ITEM_METADATA_BASE.len() + ITEMS_COLLECTION_FILE.len());
    uri.push_str(ITEM_METADATA_BASE);
    uri.push_str(ITEMS_COLLECTION_FILE);
    CreateCollectionV2CpiBuilder::new(core_program)
        .collection(collection)
        .update_authority(Some(config))
        .payer(payer)
        .system_program(system_program)
        .name(ITEMS_COLLECTION_NAME.to_string())
        .uri(uri)
        .invoke_signed(&[collection_seeds])?;
    Ok(())
}

/// The accounts an item mint needs.
pub struct ItemAccounts<'a, 'info> {
    pub core_program: &'a AccountInfo<'info>,
    /// The items collection.
    pub collection: &'a AccountInfo<'info>,
    /// The `Config` PDA: the collection's update authority, and every permanent delegate's.
    pub config: &'a AccountInfo<'info>,
    /// The holder's wallet: the new asset's owner.
    pub owner: &'a AccountInfo<'info>,
    /// The holder's purse: pays the asset's rent and Core's fee.
    pub purse: &'a AccountInfo<'info>,
    pub system_program: &'a AccountInfo<'info>,
}

/// Where an item came from, written into its attributes.
pub struct ItemOrigin {
    pub character: Pubkey,
    /// The finder's descent count after this record: the descent's number, from 1.
    pub descent: u16,
}

/// What a purse must hold to pay one mint and keep its own rent-exempt minimum.
pub fn item_mint_cost() -> Result<u64> {
    let rent = Rent::get()?;
    Ok(rent.minimum_balance(ITEM_ASSET_MAX_BYTES) + CORE_CREATE_FEE + rent.minimum_balance(0))
}

/// Mints one item asset at `asset` (its PDA, which signs), owned by the holder, in the items
/// collection, unfrozen. `signers` are the asset's, the purse's and `Config`'s seeds.
pub fn mint_item_asset<'info>(
    accounts: &ItemAccounts<'_, 'info>,
    asset: &AccountInfo<'info>,
    item: &MintableItem,
    origin: &ItemOrigin,
    treasury: Pubkey,
    signers: &[&[&[u8]]],
) -> Result<()> {
    let config = accounts.config.key();
    let held_by_config = || Some(PluginAuthority::Address { address: config });
    let attributes = vec![
        Attribute { key: "number".to_string(), value: item.number.to_string() },
        Attribute { key: "tier".to_string(), value: item.tier.to_string() },
        Attribute { key: "wear".to_string(), value: "0".to_string() },
        Attribute { key: "character".to_string(), value: origin.character.to_string() },
        Attribute { key: "descent".to_string(), value: origin.descent.to_string() },
    ];
    CreateV2CpiBuilder::new(accounts.core_program)
        .asset(asset)
        .collection(Some(accounts.collection))
        .authority(Some(accounts.config))
        .payer(accounts.purse)
        .owner(Some(accounts.owner))
        .system_program(accounts.system_program)
        .data_state(DataState::AccountState)
        .name(item.name.to_string())
        .uri(item_uri(&asset.key()))
        .plugins(vec![
            PluginAuthorityPair {
                plugin: Plugin::PermanentFreezeDelegate(PermanentFreezeDelegate { frozen: false }),
                authority: held_by_config(),
            },
            PluginAuthorityPair { plugin: Plugin::PermanentBurnDelegate(PermanentBurnDelegate {}), authority: held_by_config() },
            PluginAuthorityPair {
                plugin: Plugin::PermanentTransferDelegate(PermanentTransferDelegate {}),
                authority: held_by_config(),
            },
            PluginAuthorityPair {
                plugin: Plugin::Royalties(Royalties {
                    basis_points: ITEM_ROYALTY_BPS,
                    creators: vec![Creator { address: treasury, percentage: 100 }],
                    rule_set: RuleSet::None,
                }),
                authority: held_by_config(),
            },
            PluginAuthorityPair { plugin: Plugin::Attributes(Attributes { attribute_list: attributes }), authority: held_by_config() },
        ])
        .invoke_signed(signers)?;
    Ok(())
}
