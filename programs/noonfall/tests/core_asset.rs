//! The Metaplex Core asset of each character (feature `core-asset`, contract C10), run inside
//! LiteSVM with Core as deployed on mainnet (tests/fixtures/mpl_core.so). Build first:
//! `anchor build --arch v0 -- --features core-asset`, then `cargo test -p noonfall --features core-asset`.
#![cfg(feature = "core-asset")]

mod common;

use common::*;
use mpl_core::{
    instructions::{AddPluginV1Builder, BurnV1Builder, CreateV2Builder, TransferV1Builder, UpdateV1Builder},
    types::{
        BurnDelegate, PermanentBurnDelegate, PermanentTransferDelegate, Plugin, PluginAuthority,
        TransferDelegate, UpdateAuthority,
    },
    Asset, AuthorityType,
};

const CORE_FAILED: &str = "Program CoREENxT6tW1HoK8ypY1SxRMZTcVPm7R94rH4PZNhX7d failed";

fn core_asset(w: &World, asset: &Pubkey) -> Box<Asset> {
    Asset::from_bytes(&w.raw(asset)).unwrap()
}

/// Asserts that Core itself refused the transaction.
#[track_caller]
fn core_refused(sent: Sent) {
    match sent {
        Ok(_) => panic!("Core accepted it"),
        Err(e) => assert!(e.contains(CORE_FAILED), "expected Core to refuse, got: {e}"),
    }
}

fn transfer_ix(asset: &Pubkey, payer: &Pubkey, authority: Option<Pubkey>, to: &Pubkey) -> Instruction {
    TransferV1Builder::new().asset(*asset).payer(*payer).authority(authority).new_owner(*to).instruction()
}

fn burn_ix(asset: &Pubkey, payer: &Pubkey, authority: Option<Pubkey>) -> Instruction {
    BurnV1Builder::new().asset(*asset).payer(*payer).authority(authority).instruction()
}

fn add_plugin_ix(asset: &Pubkey, owner: &Pubkey, plugin: Plugin, authority: Pubkey) -> Instruction {
    AddPluginV1Builder::new()
        .asset(*asset)
        .payer(*owner)
        .authority(Some(*owner))
        .plugin(plugin)
        .init_authority(PluginAuthority::Address { address: authority })
        .instruction()
}

#[test]
fn roll_mints_the_frozen_asset_to_the_wallet() {
    let mut w = World::new();
    let owner = w.wallet();
    let before = w.lamports(&owner.pubkey());
    let asset = w.roll(&owner).unwrap();
    println!("roll_character with the Core asset: {} compute units", w.last_units);
    assert!(w.last_units < 200_000, "a roll fits the default compute budget");

    // The asset is a Core account at the character's own address, the PDA of the wallet's count.
    assert_eq!(asset, asset_pda(&owner.pubkey(), 0));
    let account = w.svm.get_account(&asset).unwrap();
    assert_eq!(account.owner, mpl_core::ID);
    let a = core_asset(&w, &asset);
    assert_eq!(a.base.owner, owner.pubkey(), "minted to the wallet that rolled");
    assert_eq!(a.base.update_authority, UpdateAuthority::Address(w.config), "the Config PDA updates it");
    assert_eq!(a.base.name, UNREVEALED_NAME);
    let uri = format!("{METADATA_BASE}{asset}/metadata.json");
    assert_eq!(a.base.uri, uri, "the uri is the server's metadata route (C5)");
    assert!(uri.starts_with("http") && uri.contains("/api/characters/"));

    // One plugin: the permanent freeze, frozen, held by Config.
    let freeze = a.plugin_list.permanent_freeze_delegate.as_ref().expect("a permanent freeze delegate");
    assert!(freeze.permanent_freeze_delegate.frozen, "frozen from the first instant");
    assert_eq!(freeze.base.authority.authority_type, AuthorityType::Address);
    assert_eq!(freeze.base.authority.address, Some(w.config));
    let p = &a.plugin_list;
    assert!(
        p.transfer_delegate.is_none()
            && p.burn_delegate.is_none()
            && p.freeze_delegate.is_none()
            && p.permanent_transfer_delegate.is_none()
            && p.permanent_burn_delegate.is_none()
            && p.update_delegate.is_none(),
        "no other delegate"
    );

    // The wallet paid the asset's rent as well as the two accounts' (the fee was its own too).
    // Core also keeps a creation fee in the asset account (0.0015 SOL in the mainnet build of
    // tests/fixtures), which Metaplex collects later: the asset costs the wallet rent + fee.
    let asset_rent = w.svm.minimum_balance_for_rent_exemption(account.data.len());
    let core_fee = account.lamports - asset_rent;
    println!("Core asset: {} bytes, {asset_rent} lamports of rent and {core_fee} of Core's fee", account.data.len());
    assert_eq!(core_fee, 1_500_000, "Core's creation fee as of the fixture");
    let character_and_wallet_rent = 6_521_520; // C10: the 600-byte Character v2 and 81-byte WalletRecord.
    assert_eq!(before - w.lamports(&owner.pubkey()), character_and_wallet_rent + account.lamports + 5_000, "the two accounts, the asset and the fee");

    // choose_class names it; the uri stays.
    let commit = w.character(&asset).commit_slot;
    w.slot_window(commit, commit + 4, &[]);
    w.reveal(&asset).unwrap();
    assert_eq!(core_asset(&w, &asset).base.name, UNREVEALED_NAME, "the reveal leaves the asset alone");
    let full = "Ærwyn Þórr of Lantern";
    assert_eq!(full.len(), NAME_LEN);
    w.choose(&owner, &asset, 1, name(full), 2).unwrap();
    println!("choose_class with the rename: {} compute units", w.last_units);
    let a = core_asset(&w, &asset);
    assert_eq!((a.base.name.as_str(), a.base.uri.as_str()), (full, uri.as_str()));
    assert!(a.plugin_list.permanent_freeze_delegate.unwrap().permanent_freeze_delegate.frozen, "still frozen");
    assert_eq!(w.character(&asset).name, name(full));
}

#[test]
fn choose_class_renames_only_the_characters_own_asset() {
    let mut w = World::new();
    let ana = w.wallet();
    let ben = w.wallet();
    let a = w.roll_and_reveal(&ana);
    let b = w.roll_and_reveal(&ben);
    // Ana names her character but hands in Ben's asset: refused before Core is called.
    let mut i = w.choose_ix(&ana.pubkey(), &a, 1, name("Brannoc"), 0);
    i.accounts[3].pubkey = b;
    refused_code(w.send_as(i, &ana), 2012); // Anchor's ConstraintAddress
    w.choose(&ana, &a, 1, name("Brannoc"), 0).unwrap();
    assert_eq!((core_asset(&w, &a).base.name.as_str(), core_asset(&w, &b).base.name.as_str()), ("Brannoc", UNREVEALED_NAME));

    // Nobody but the program (as Config) can rename it: the owner is not its update authority.
    let rename = UpdateV1Builder::new().asset(a).payer(ana.pubkey()).authority(Some(ana.pubkey())).new_name("Gold".into()).instruction();
    core_refused(w.send_as(rename, &ana));
    assert_eq!(core_asset(&w, &a).base.name, "Brannoc");
}

/// A plain Core asset with no plugins, owned by `owner`: the control that shows the transfer
/// and burn instructions of these tests are ones Core accepts.
fn plain_asset(w: &mut World, owner: &Keypair) -> Pubkey {
    let asset = Keypair::new();
    let i = CreateV2Builder::new()
        .asset(asset.pubkey())
        .payer(owner.pubkey())
        .name("Plain".into())
        .uri("https://example.invalid/plain.json".into())
        .instruction();
    w.send(i, owner, &[&asset]).unwrap();
    asset.pubkey()
}

/// C10: "soulbound alive and dead". Nobody can move or burn the asset, the owner included, by
/// any delegate the owner can add, before and after the character dies.
#[test]
fn test_soulbound() {
    let mut w = World::new();
    let owner = w.wallet();
    let buyer = w.wallet();
    let asset = w.alive_at(&owner, 2);
    let o = owner.pubkey();

    // The control: the same transfer and burn move and burn an asset that is not frozen.
    let plain = plain_asset(&mut w, &owner);
    w.send_as(transfer_ix(&plain, &o, Some(o), &buyer.pubkey()), &owner).unwrap();
    assert_eq!(core_asset(&w, &plain).base.owner, buyer.pubkey());
    let b = buyer.pubkey();
    w.send_as(burn_ix(&plain, &b, Some(b)), &buyer).unwrap();
    // Core leaves a burnt asset as a one-byte tombstone, so the address can never hold another.
    assert_eq!(w.raw(&plain).len(), 1, "burnt");
    let frozen = w.send_as(transfer_ix(&asset, &o, Some(o), &b), &owner).unwrap_err();
    println!("Core's answer to moving a character: {}", frozen.lines().find(|l| l.contains("Error") || l.contains("error")).unwrap_or(""));

    let refuse_every_way_out = |w: &mut World| {
        // The owner transfers it, or burns it.
        core_refused(w.send_as(transfer_ix(&asset, &o, Some(o), &buyer.pubkey()), &owner));
        core_refused(w.send_as(transfer_ix(&asset, &o, None, &buyer.pubkey()), &owner));
        core_refused(w.send_as(burn_ix(&asset, &o, Some(o)), &owner));
        // A stranger tries the same.
        let b = buyer.pubkey();
        core_refused(w.send_as(transfer_ix(&asset, &b, Some(b), &b), &buyer));
        core_refused(w.send_as(burn_ix(&asset, &b, Some(b)), &buyer));
        // A permanent delegate would overrule the freeze, but one can only be added at creation.
        core_refused(w.send_as(add_plugin_ix(&asset, &o, Plugin::PermanentTransferDelegate(PermanentTransferDelegate {}), b), &owner));
        core_refused(w.send_as(add_plugin_ix(&asset, &o, Plugin::PermanentBurnDelegate(PermanentBurnDelegate {}), b), &owner));
        let a = core_asset(w, &asset);
        assert_eq!(a.base.owner, o, "still in the wallet that rolled it");
        assert!(a.plugin_list.permanent_freeze_delegate.unwrap().permanent_freeze_delegate.frozen);
        assert!(a.plugin_list.permanent_transfer_delegate.is_none() && a.plugin_list.permanent_burn_delegate.is_none());
    };

    // Alive.
    refuse_every_way_out(&mut w);
    // The owner may add ordinary delegates (Core allows it), but the frozen asset still cannot
    // be moved or burnt by them: the permanent freeze is not theirs to lift.
    let b = buyer.pubkey();
    w.send_as(add_plugin_ix(&asset, &o, Plugin::TransferDelegate(TransferDelegate {}), b), &owner).unwrap();
    w.send_as(add_plugin_ix(&asset, &o, Plugin::BurnDelegate(BurnDelegate {}), b), &owner).unwrap();
    core_refused(w.send_as(transfer_ix(&asset, &b, Some(b), &b), &buyer));
    core_refused(w.send_as(burn_ix(&asset, &b, Some(b)), &buyer));
    assert_eq!(core_asset(&w, &asset).base.owner, o);

    // Dead: the frozen asset is the epitaph, and stays where it is for ever.
    let id = 0xdead;
    w.begin(&asset, id).unwrap();
    let record = DescentRecord { death: Some(DeathIn { tick: 4_512, cause: 6 }), ..descent(id, 0, 2) };
    w.record(&asset, record).unwrap();
    assert_eq!(w.character(&asset).state, STATE_DEAD);
    refuse_every_way_out(&mut w);
    core_refused(w.send_as(transfer_ix(&asset, &b, Some(b), &b), &buyer));
    core_refused(w.send_as(burn_ix(&asset, &b, Some(b)), &buyer));

    // The wallet rolls again: a second asset at index 1, the epitaph untouched beside it.
    let next = w.roll(&owner).unwrap();
    assert_eq!(next, asset_pda(&o, 1));
    let (first, second) = (core_asset(&w, &asset), core_asset(&w, &next));
    assert_eq!((first.base.owner, second.base.owner), (o, o));
    assert_eq!((first.base.name.as_str(), second.base.name.as_str()), ("Brannoc", UNREVEALED_NAME));
    assert_eq!(second.base.uri, format!("{METADATA_BASE}{next}/metadata.json"));
}

#[test]
fn a_roll_needs_the_real_core_program() {
    let mut w = World::new();
    let owner = w.wallet();
    // Another program in Core's seat.
    let mut i = w.roll_ix(&owner.pubkey(), 0);
    let core_at = i.accounts.iter().position(|m| m.pubkey == mpl_core::ID).unwrap();
    i.accounts[core_at].pubkey = system_program::ID;
    refused_code(w.send(i, &owner, &[]), 2012); // Anchor's ConstraintAddress
    assert!(w.svm.get_account(&wallet_pda(&owner.pubkey())).is_none(), "nothing was created");
    w.roll(&owner).unwrap();
}
