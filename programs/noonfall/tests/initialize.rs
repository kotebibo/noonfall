mod common;

use common::*;

#[test]
fn the_upgrade_authority_initializes_config_once_and_can_name_a_separate_runtime_key() {
    let mut world = World::without_config();
    let upgrade = world.authority.insecure_clone();
    let runtime = Pubkey::new_unique();
    let treasury = world.treasury;
    world.send(initialize_ix(upgrade.pubkey(), runtime, treasury), &upgrade, &[]).unwrap();

    let config: Config = world.account(&world.config);
    assert_eq!(config.authority, runtime);
    assert_eq!(config.treasury, treasury);
    assert_eq!(config.max_class, MIN_MAX_CLASS);
    assert_eq!(config.last_pool_id, 0);
    let original = world.svm.get_account(&world.config).unwrap().data;
    assert_eq!(original.len(), 8 + Config::INIT_SPACE);

    let retry = initialize_ix(upgrade.pubkey(), Pubkey::new_unique(), Pubkey::new_unique());
    assert!(world.send(retry, &upgrade, &[]).is_err());
    assert_eq!(world.svm.get_account(&world.config).unwrap().data, original);
}

#[test]
fn a_different_signing_payer_cannot_initialize_config() {
    let mut world = World::without_config();
    let stranger = world.fees.insecure_clone();
    let init = initialize_ix(stranger.pubkey(), stranger.pubkey(), world.treasury);
    refused(world.send(init, &stranger, &[]), NoonfallError::Unauthorized);
    assert!(world.svm.get_account(&world.config).is_none());
}

#[test]
fn the_upgrade_authority_must_sign() {
    let mut world = World::without_config();
    let fee_payer = world.fees.insecure_clone();
    let mut init = initialize_ix(world.authority.pubkey(), fee_payer.pubkey(), world.treasury);
    init.accounts[0].is_signer = false;
    refused_code(world.send(init, &fee_payer, &[]), ACCOUNT_NOT_SIGNER);
    assert!(world.svm.get_account(&world.config).is_none());
}

#[test]
fn an_unrelated_loader_owned_program_data_account_is_refused() {
    let mut world = World::without_config();
    let upgrade = world.authority.insecure_clone();
    let mut init = initialize_ix(upgrade.pubkey(), upgrade.pubkey(), world.treasury);
    let program_data = init.accounts[4].pubkey;
    let unrelated = Pubkey::new_unique();
    let account = world.svm.get_account(&program_data).unwrap();
    world.svm.set_account(unrelated, account).unwrap();
    init.accounts[4].pubkey = unrelated;
    refused(world.send(init, &upgrade, &[]), NoonfallError::Unauthorized);
    assert!(world.svm.get_account(&world.config).is_none());
}

#[test]
fn an_immutable_program_cannot_be_initialized() {
    let mut world = World::without_config();
    set_upgrade_authority(&mut world.svm, None);
    let upgrade = world.authority.insecure_clone();
    let init = initialize_ix(upgrade.pubkey(), upgrade.pubkey(), world.treasury);
    refused(world.send(init, &upgrade, &[]), NoonfallError::Unauthorized);
    assert!(world.svm.get_account(&world.config).is_none());
}
