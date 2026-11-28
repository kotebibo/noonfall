//! Item assets (T-037, contract C10 and C11): Hoarfang's relic minted by `record_descent` as a
//! tradeable Metaplex Core asset, run inside LiteSVM with Core as deployed on mainnet. Build
//! first: `anchor build --arch v0 -- --features core-asset`, then
//! `cargo test -p noonfall --features core-asset`. Without the feature, `descents.rs` checks
//! that every item is refused (`ItemsNotEnabled`) and `items_match_game_data` below still runs.

mod common;

use common::*;

/// Hoarfang's relic (items.json `rimeseal_ring`).
const RIMESEAL_RING: u16 = 9311;

#[test]
fn items_match_game_data() {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../game/data/items.json");
    let items: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap();
    let mut mintable: Vec<(u64, u64, String)> = items
        .as_object()
        .unwrap()
        .values()
        .filter(|item| item["asset"].as_u64() == Some(1))
        .map(|item| (item["number"].as_u64().unwrap(), item["tier"].as_u64().unwrap(), item["name"].as_str().unwrap().to_string()))
        .collect();
    mintable.sort();
    let ours: Vec<(u64, u64, String)> =
        MINTABLE_ITEMS.iter().map(|item| (item.number as u64, item.tier as u64, item.name.to_string())).collect();
    assert_eq!(ours, mintable, "MINTABLE_ITEMS must list every items.json item with asset 1");
    assert_eq!(mintable_item(RIMESEAL_RING).map(|item| item.name), Some("Rimeseal Ring"));
    assert!(mintable_item(1).is_none(), "a tier-1 weapon is never an asset");
}

#[cfg(feature = "core-asset")]
mod with_core {
    use super::*;
    use mpl_core::{
        instructions::TransferV1Builder,
        types::{RuleSet, UpdateAuthority},
        Asset, AuthorityType, Collection,
    };

    fn core_asset(w: &World, asset: &Pubkey) -> Box<Asset> {
        Asset::from_bytes(&w.raw(asset)).unwrap()
    }

    fn collection(w: &World) -> Box<Collection> {
        Collection::from_bytes(&w.raw(&items_pda())).unwrap()
    }

    fn create_collection_ix(w: &World, signer: &Pubkey) -> Instruction {
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::CreateItemCollection {}.data(),
            noonfall::accounts::CreateItemCollection {
                authority: *signer,
                config: w.config,
                items: items_pda(),
                core_program: mpl_core::ID,
                system_program: system_program::ID,
            }
            .to_account_metas(None),
        )
    }

    fn create_collection(w: &mut World) {
        let authority = w.authority.insecure_clone();
        let i = create_collection_ix(w, &authority.pubkey());
        w.send(i, &authority, &[]).unwrap();
    }

    /// The owner funds their purse with a plain transfer (system program, instruction 2).
    fn fund_purse(w: &mut World, owner: &Keypair, lamports: u64) {
        let mut data = vec![2, 0, 0, 0];
        data.extend_from_slice(&lamports.to_le_bytes());
        let i = Instruction::new_with_bytes(
            system_program::ID,
            &data,
            vec![AccountMeta::new(owner.pubkey(), true), AccountMeta::new(purse_pda(&owner.pubkey()), false)],
        );
        w.send(i, owner, &[]).unwrap();
    }

    fn rimehollow_clear(descent_id: u64, items: Vec<ItemOut>) -> DescentRecord {
        DescentRecord { items, bells: 0, floor: 0, ..descent(descent_id, 0, 2) }
    }

    fn relic() -> ItemOut {
        ItemOut { id: RIMESEAL_RING, asset: None }
    }

    /// A level-2 character in a descent, its owner's purse funded with `purse` lamports.
    fn holder(w: &mut World, purse: u64) -> (Keypair, Pubkey) {
        let owner = w.member();
        let asset = w.living(&owner.pubkey());
        if purse > 0 {
            fund_purse(w, &owner, purse);
        }
        let id = w.next_descent;
        w.next_descent += 1;
        w.begin(&asset, id).unwrap();
        (owner, asset)
    }

    #[test]
    fn hoarfangs_relic_is_minted_to_the_holder_from_the_purse() {
        let mut w = World::new();
        create_collection(&mut w);
        let c = collection(&w);
        assert_eq!(c.base.update_authority, w.config, "the Config PDA is the collection's authority");
        assert_eq!(c.base.name, ITEMS_COLLECTION_NAME);
        assert_eq!(c.base.uri, format!("{ITEM_METADATA_BASE}{ITEMS_COLLECTION_FILE}"));

        let (owner, asset) = holder(&mut w, 10_000_000);
        let o = owner.pubkey();
        let descent_id = w.character(&asset).descent_id;
        let purse_before = w.lamports(&purse_pda(&o));
        let wallet_before = w.lamports(&o);
        let authority_before = w.authority_lamports();
        let logs = w.record(&asset, rimehollow_clear(descent_id, vec![relic()])).unwrap();
        println!("record_descent with the relic minted: {} compute units", w.last_units);
        assert!(w.last_units < 200_000, "a record with one item fits the default compute budget");
        assert_eq!(events(&logs), 2, "DescentRecorded and ItemMinted");

        // The record is written as without an item: descent 2 of this character.
        let ch = w.character(&asset);
        assert_eq!((ch.state, ch.descents, ch.descent_id), (STATE_ALIVE, 2, 0));

        // The relic, at the item address of the finder's character, its descent number and place 0.
        let item = item_pda(&asset, 2, 0);
        let account = w.svm.get_account(&item).unwrap();
        assert_eq!(account.owner, mpl_core::ID);
        assert!(account.data.len() <= ITEM_ASSET_MAX_BYTES, "the relic is {} bytes", account.data.len());
        let a = core_asset(&w, &item);
        assert_eq!(a.base.owner, o, "minted to the holder's wallet");
        assert_eq!(a.base.update_authority, UpdateAuthority::Collection(items_pda()), "in the Noonfall items collection");
        assert_eq!(a.base.name, "Rimeseal Ring");
        assert_eq!(a.base.uri, format!("{ITEM_METADATA_BASE}{item}/metadata.json"));
        assert_eq!(collection(&w).base.num_minted, 1);

        // Its plugins, every one held by Config: an unfrozen permanent freeze, permanent burn
        // and transfer, the royalty to the treasury, and the attributes.
        let p = &a.plugin_list;
        let held = |authority: &mpl_core::BaseAuthority| {
            authority.authority_type == AuthorityType::Address && authority.address == Some(w.config)
        };
        let freeze = p.permanent_freeze_delegate.as_ref().expect("a permanent freeze delegate");
        assert!(!freeze.permanent_freeze_delegate.frozen, "unfrozen at mint: free between descents");
        assert!(held(&freeze.base.authority));
        assert!(held(&p.permanent_burn_delegate.as_ref().expect("a permanent burn delegate").base.authority));
        assert!(held(&p.permanent_transfer_delegate.as_ref().expect("a permanent transfer delegate").base.authority));
        let royalties = p.royalties.as_ref().expect("royalties");
        assert!(held(&royalties.base.authority));
        assert_eq!(royalties.royalties.basis_points, 500);
        assert_eq!(royalties.royalties.creators.len(), 1);
        assert_eq!((royalties.royalties.creators[0].address, royalties.royalties.creators[0].percentage), (w.treasury, 100));
        assert_eq!(royalties.royalties.rule_set, RuleSet::None);
        let attributes = p.attributes.as_ref().expect("attributes");
        assert!(held(&attributes.base.authority));
        let list: Vec<(String, String)> =
            attributes.attributes.attribute_list.iter().map(|at| (at.key.clone(), at.value.clone())).collect();
        let want: Vec<(String, String)> = [
            ("number", "9311".to_string()),
            ("tier", "4".to_string()),
            ("wear", "0".to_string()),
            ("character", asset.to_string()),
            ("descent", "2".to_string()),
        ]
        .into_iter()
        .map(|(k, v)| (k.to_string(), v))
        .collect();
        assert_eq!(list, want);
        assert!(p.freeze_delegate.is_none() && p.transfer_delegate.is_none() && p.burn_delegate.is_none());

        // The purse paid it all: the asset's rent and Core's fee. Nobody else paid anything.
        let rent = w.svm.minimum_balance_for_rent_exemption(account.data.len());
        println!("relic asset: {} bytes, {rent} lamports of rent, {} of Core's fee", account.data.len(), account.lamports - rent);
        assert_eq!(purse_before - w.lamports(&purse_pda(&o)), account.lamports, "the purse paid the asset");
        assert_eq!(w.lamports(&o), wallet_before, "the wallet paid nothing");
        assert_eq!(w.authority_lamports(), authority_before, "the authority paid nothing");

        // Tradeable: the owner sells it on, and the buyer holds it.
        let buyer = w.wallet();
        let transfer = TransferV1Builder::new()
            .asset(item)
            .collection(Some(items_pda()))
            .payer(o)
            .authority(Some(o))
            .new_owner(buyer.pubkey())
            .instruction();
        w.send_as(transfer, &owner).unwrap();
        assert_eq!(core_asset(&w, &item).base.owner, buyer.pubkey());

        // A retried record cannot mint again: the descent is already recorded.
        refused(w.record(&asset, rimehollow_clear(descent_id, vec![relic()])), NoonfallError::NotInDescent);
        assert_eq!(collection(&w).base.num_minted, 1);
    }

    #[test]
    fn a_wipe_mints_nothing_and_a_fallen_holder_carries_nothing_out() {
        let mut w = World::new();
        create_collection(&mut w);
        let (_owner, asset) = holder(&mut w, 10_000_000);
        let id = w.character(&asset).descent_id;
        let death = Some(DeathIn { tick: 4_512, cause: 6 });
        // A fallen delver carries nothing out: its record may list no item.
        refused(w.record(&asset, DescentRecord { death, ..rimehollow_clear(id, vec![relic()]) }), NoonfallError::InvalidItem);
        // A wipe lists none (C11), and nothing is minted.
        let logs = w.record(&asset, DescentRecord { death, ..rimehollow_clear(id, vec![]) }).unwrap();
        assert_eq!(events(&logs), 2, "CharacterDied and DescentRecorded, no item");
        assert!(!w.exists(&item_pda(&asset, 2, 0)));
        assert_eq!(collection(&w).base.num_minted, 0);
        assert_eq!(w.character(&asset).state, STATE_DEAD);
    }

    #[test]
    fn a_purse_that_cannot_pay_owes_the_item() {
        let mut w = World::new();
        create_collection(&mut w);
        let (owner, asset) = holder(&mut w, 0);
        let id = w.character(&asset).descent_id;
        let logs = w.record(&asset, rimehollow_clear(id, vec![relic()])).unwrap();
        assert_eq!(events(&logs), 2, "DescentRecorded and ItemOwed");
        assert!(!w.exists(&item_pda(&asset, 2, 0)), "nothing minted");
        // The descent is written all the same.
        let c = w.character(&asset);
        assert_eq!((c.state, c.descents), (STATE_ALIVE, 2));

        // A purse a lamport short of the mint, its own rent included, owes it too.
        let cost = w.svm.minimum_balance_for_rent_exemption(ITEM_ASSET_MAX_BYTES)
            + CORE_CREATE_FEE
            + w.svm.minimum_balance_for_rent_exemption(0);
        fund_purse(&mut w, &owner, cost - 1);
        w.begin(&asset, 99).unwrap();
        w.record(&asset, rimehollow_clear(99, vec![relic()])).unwrap();
        assert!(!w.exists(&item_pda(&asset, 3, 0)));
        assert_eq!(w.lamports(&purse_pda(&owner.pubkey())), cost - 1, "the purse is untouched");
        // One more lamport and the next relic is minted, leaving the purse its rent.
        fund_purse(&mut w, &owner, 1);
        w.begin(&asset, 100).unwrap();
        w.record(&asset, rimehollow_clear(100, vec![relic()])).unwrap();
        assert!(w.exists(&item_pda(&asset, 4, 0)));
        assert!(w.lamports(&purse_pda(&owner.pubkey())) >= w.svm.minimum_balance_for_rent_exemption(0));
    }

    #[test]
    fn items_are_checked() {
        let mut w = World::new();
        create_collection(&mut w);
        let (_owner, asset) = holder(&mut w, 100_000_000);
        let id = w.character(&asset).descent_id;
        // Not a mintable item: a tier-1 weapon, or a number nobody uses.
        for number in [0, 1, 9_310, 65_535] {
            let item = ItemOut { id: number, asset: None };
            refused(w.record(&asset, rimehollow_clear(id, vec![item])), NoonfallError::InvalidItem);
        }
        // More than 8.
        refused(w.record(&asset, rimehollow_clear(id, vec![relic(); 9])), NoonfallError::InvalidItem);
        // An item asset carried in is not settled yet.
        let carried = ItemOut { id: RIMESEAL_RING, asset: Some(Pubkey::new_unique()) };
        refused(w.record(&asset, rimehollow_clear(id, vec![carried])), NoonfallError::ItemsNotEnabled);

        // The item account must be the item's own address, and present.
        let authority = w.authority.insecure_clone();
        let mut i = w.record_ix(&authority.pubkey(), &asset, rimehollow_clear(id, vec![relic()]), None);
        let last = i.accounts.len() - 1;
        i.accounts[last].pubkey = item_pda(&asset, 1, 0); // an earlier descent's address
        refused(w.send_as(i.clone(), &authority), NoonfallError::InvalidItem);
        i.accounts.pop();
        refused(w.send_as(i, &authority), NoonfallError::InvalidItem);
        // Another wallet's purse cannot pay.
        let stranger = w.wallet();
        let mut i = w.record_ix(&authority.pubkey(), &asset, rimehollow_clear(id, vec![relic()]), None);
        let purse_at = i.accounts.iter().position(|m| m.pubkey == purse_pda(&w.character(&asset).owner)).unwrap();
        i.accounts[purse_at].pubkey = purse_pda(&stranger.pubkey());
        refused_code(w.send_as(i, &authority), CONSTRAINT_SEEDS);

        // Two relics in one record: places 0 and 1.
        let logs = w.record(&asset, rimehollow_clear(id, vec![relic(), relic()])).unwrap();
        assert_eq!(events(&logs), 3, "DescentRecorded and two ItemMinted");
        assert!(w.exists(&item_pda(&asset, 2, 0)) && w.exists(&item_pda(&asset, 2, 1)));
        assert_eq!(collection(&w).base.num_minted, 2);
    }

    #[test]
    fn only_the_authority_creates_the_collection_once() {
        let mut w = World::new();
        let stranger = w.wallet();
        let i = create_collection_ix(&w, &stranger.pubkey());
        refused(w.send(i, &stranger, &[]), NoonfallError::Unauthorized);
        create_collection(&mut w);
        let authority = w.authority.insecure_clone();
        let again = create_collection_ix(&w, &authority.pubkey());
        assert!(w.send(again, &authority, &[]).is_err(), "the collection exists");
        // Nobody else can make a collection at its address: it is a PDA, so only the program
        // can sign for it (Core's create needs the new collection's signature).
        let c = collection(&w);
        assert_eq!((c.base.update_authority, c.base.num_minted), (w.config, 0));
        // A relic cannot be minted before the collection exists.
        let mut w = World::new();
        let (_owner, asset) = holder(&mut w, 10_000_000);
        let id = w.character(&asset).descent_id;
        assert!(w.record(&asset, rimehollow_clear(id, vec![relic()])).is_err());
    }
}
