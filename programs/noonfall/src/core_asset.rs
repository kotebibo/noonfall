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

use anchor_lang::prelude::*;
use mpl_core::{
    instructions::{CreateV2CpiBuilder, UpdateV1CpiBuilder},
    types::{DataState, PermanentFreezeDelegate, Plugin, PluginAuthority, PluginAuthorityPair},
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
