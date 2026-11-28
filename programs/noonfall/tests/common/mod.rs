//! The LiteSVM harness shared by the program's tests. Each test file compiles its own copy, so
//! helpers one file does not use are allowed to be dead there.
#![allow(dead_code, unused_imports)]

pub use {
    anchor_lang::{
        prelude::{Clock, Pubkey},
        solana_program::{
            instruction::{AccountMeta, Instruction},
            system_program,
        },
        AccountDeserialize, AccountSerialize, AnchorDeserialize, AnchorSerialize, InstructionData, Space, ToAccountMetas,
    },
    litesvm::LiteSVM,
    noonfall::{
        constants::*,
        error::NoonfallError,
        instruction as ix,
        state::{level_for, Bell, Character, CharacterV2, Config, EssenceSlot, Membership, PartyEntry, RiftPool, TrainPoint, WalletRecord},
        ClearParams, DeathIn, DescentRecord, EssenceIn, ItemOut, PoolParams,
    },
    solana_keypair::Keypair,
    solana_message::{Message, VersionedMessage},
    solana_signer::Signer,
    solana_transaction::versioned::VersionedTransaction,
};

pub const POOL: u64 = 7;
pub const ENTRY: u64 = 50_000_000; // 0.05 SOL per member, the Silver entry of "Payout Examples"
pub const RAKE_BPS: u16 = 1_000; // 10%
pub const SEED: [u8; 32] = [7; 32];
pub const RESULTS: [u8; 32] = [9; 32];
pub const OPEN_FOR: i64 = 3_600;
/// The simulation version the test pools are judged by.
pub const SIM_VERSION: u16 = 20;
/// Anchor's own error for an account that does not exist (a refunded pool, once closed).
pub const ACCOUNT_NOT_INITIALIZED: u32 = 3012;
/// Anchor's own error for an account that should have signed and did not.
pub const ACCOUNT_NOT_SIGNER: u32 = 3010;
/// Anchor's own error for an account whose address is not the PDA of its seeds.
pub const CONSTRAINT_SEEDS: u32 = 2006;
/// The SlotHashes sysvar.
pub const SLOT_HASHES_ID: Pubkey = Pubkey::from_str_const("SysvarS1otHashes111111111111111111111111111");
/// The compute units a reveal asks for (C6).
pub const REVEAL_UNITS: u32 = 400_000;

/// Ok carries the transaction's logs, Err the error followed by the logs.
pub type Sent = Result<Vec<String>, String>;

pub struct World {
    pub svm: LiteSVM,
    pub authority: Keypair,
    /// Pays the fees of the authority's transactions, so the authority's balance moves only by
    /// rent and a test can check it to the lamport.
    pub fees: Keypair,
    /// Config's treasury: it receives the rake and nothing else, and never signs.
    pub treasury: Pubkey,
    pub config: Pubkey,
    /// Compute units used by the last transaction that succeeded.
    pub last_units: u64,
    /// The next descent id `descend` uses.
    pub next_descent: u64,
}

pub fn pda(seeds: &[&[u8]]) -> Pubkey {
    Pubkey::find_program_address(seeds, &noonfall::id()).0
}
pub fn pool_pda(pool_id: u64) -> Pubkey {
    pda(&[POOL_SEED, &pool_id.to_le_bytes()])
}
pub fn party_pda(pool_id: u64, party_id: u64) -> Pubkey {
    pda(&[PARTY_SEED, pool_pda(pool_id).as_ref(), &party_id.to_le_bytes()])
}
pub fn member_pda(pool_id: u64, wallet: &Pubkey) -> Pubkey {
    pda(&[MEMBER_SEED, pool_pda(pool_id).as_ref(), wallet.as_ref()])
}
pub fn wallet_pda(wallet: &Pubkey) -> Pubkey {
    pda(&[WALLET_SEED, wallet.as_ref()])
}
pub fn asset_pda(wallet: &Pubkey, index: u32) -> Pubkey {
    pda(&[ASSET_SEED, wallet.as_ref(), &index.to_le_bytes()])
}
pub fn character_pda(asset: &Pubkey) -> Pubkey {
    pda(&[CHARACTER_SEED, asset.as_ref()])
}
/// An item asset: the finder's character asset, its descent number (from 1), the item's place.
pub fn item_pda(asset: &Pubkey, descent: u16, place: u8) -> Pubkey {
    pda(&[ITEM_SEED, asset.as_ref(), &descent.to_le_bytes(), &[place]])
}
pub fn bell_pda(bell_id: u32) -> Pubkey {
    pda(&[BELL_SEED, &bell_id.to_le_bytes()])
}
pub fn purse_pda(wallet: &Pubkey) -> Pubkey {
    pda(&[PURSE_SEED, wallet.as_ref()])
}
pub fn items_pda() -> Pubkey {
    pda(&[ITEMS_SEED])
}
pub fn commitment(seed: &[u8; 32]) -> [u8; 32] {
    solana_sha256_hasher::hash(seed).to_bytes()
}
/// The creation seed of C10: SHA-256("noonfall-create" ‖ asset ‖ slot hash).
pub fn creation_seed(asset: &Pubkey, slot_hash: &[u8; 32]) -> [u8; 32] {
    solana_sha256_hasher::hashv(&[CREATE_PREFIX, asset.as_ref(), slot_hash]).to_bytes()
}
/// A slot hash that is easy to tell apart in a test.
pub fn hash_of_slot(slot: u64) -> [u8; 32] {
    solana_sha256_hasher::hashv(&[b"test slot", &slot.to_le_bytes()]).to_bytes()
}
/// `SetComputeUnitLimit`, written out so the tests need no compute-budget crate.
pub fn compute_limit(units: u32) -> Instruction {
    let mut data = vec![2u8];
    data.extend_from_slice(&units.to_le_bytes());
    Instruction::new_with_bytes("ComputeBudget111111111111111111111111111111".parse().unwrap(), &data, vec![])
}

/// Asserts that a transaction failed with exactly this error code.
#[track_caller]
pub fn refused_code(sent: Sent, code: u32) {
    let wanted = format!("Custom({code})");
    match sent {
        Ok(_) => panic!("expected {wanted}, but the transaction succeeded"),
        Err(e) => assert!(e.contains(&wanted), "expected {wanted}, got: {e}"),
    }
}

/// Asserts that a transaction failed with exactly this program error.
#[track_caller]
pub fn refused(sent: Sent, error: NoonfallError) {
    refused_code(sent, u32::from(error));
}

/// Events are written to the log as "Program data: <base64>".
pub fn events(logs: &[String]) -> usize {
    logs.iter().filter(|line| line.starts_with("Program data: ")).count()
}

/// A party's payout split as the published rule splits it: equal shares, the rest to slot 0.
pub fn split(total: u64, members: usize) -> Vec<u64> {
    let n = members as u64;
    let mut shares = vec![total / n; members];
    shares[0] += total % n;
    shares
}

/// The program as `anchor build --arch v0` left it.
pub const PROGRAM_SO: &[u8] = include_bytes!(concat!(env!("CARGO_MANIFEST_DIR"), "/../../target/deploy/noonfall.so"));
/// Metaplex Core as deployed on mainnet, dumped with
/// `solana program dump -u m CoREENxT6tW1HoK8ypY1SxRMZTcVPm7R94rH4PZNhX7d tests/fixtures/mpl_core.so`.
#[cfg(feature = "core-asset")]
pub const MPL_CORE_SO: &[u8] = include_bytes!(concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/mpl_core.so"));

/// The tests and the built program must agree on the `core-asset` feature, or every roll fails
/// on its accounts. `anchor build` writes the IDL of the same build beside the program, and only
/// a build with the feature names Core's program among `roll_character`'s accounts.
fn check_build_features() {
    let idl = std::fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/../../target/idl/noonfall.json"))
        .expect("target/idl/noonfall.json: run anchor build first");
    let built_with_core = idl.contains("\"core_program\"");
    let tests_with_core = cfg!(feature = "core-asset");
    let build = if tests_with_core { "anchor build --arch v0 -- --features core-asset" } else { "anchor build --arch v0" };
    assert_eq!(
        built_with_core,
        tests_with_core,
        "the program was built {} the core-asset feature and the tests {}: run `{build}` first",
        if built_with_core { "with" } else { "without" },
        if tests_with_core { "use it" } else { "do not" },
    );
}

impl World {
    pub fn new() -> Self {
        check_build_features();
        let mut svm = LiteSVM::new();
        svm.add_program(noonfall::id(), PROGRAM_SO).unwrap();
        #[cfg(feature = "core-asset")]
        svm.add_program(mpl_core::ID, MPL_CORE_SO).unwrap();
        let authority = Keypair::new();
        let fees = Keypair::new();
        svm.airdrop(&authority.pubkey(), 10_000_000_000).unwrap();
        svm.airdrop(&fees.pubkey(), 10_000_000_000).unwrap();
        let config = pda(&[CONFIG_SEED]);
        let treasury = Pubkey::new_unique();
        let mut w = World { svm, authority, fees, treasury, config, last_units: 0, next_descent: 1 };
        let init = Instruction::new_with_bytes(
            noonfall::id(),
            &ix::Initialize { authority: w.authority.pubkey(), treasury }.data(),
            noonfall::accounts::Initialize { payer: w.authority.pubkey(), config, system_program: system_program::ID }
                .to_account_metas(None),
        );
        let authority = w.authority.insecure_clone();
        w.send(init, &authority, &[]).unwrap();
        w
    }

    /// Sends one instruction; `payer` pays the fee and signs, and so does everyone in `others`.
    pub fn send(&mut self, instruction: Instruction, payer: &Keypair, others: &[&Keypair]) -> Sent {
        self.send_all(&[instruction], payer, others)
    }

    /// Sends several instructions in one transaction.
    pub fn send_all(&mut self, instructions: &[Instruction], payer: &Keypair, others: &[&Keypair]) -> Sent {
        // A fresh blockhash per transaction, so two identical instructions are not one duplicate.
        self.svm.expire_blockhash();
        let msg = Message::new_with_blockhash(instructions, Some(&payer.pubkey()), &self.svm.latest_blockhash());
        let mut signers: Vec<&Keypair> = vec![payer];
        signers.extend_from_slice(others);
        let tx = VersionedTransaction::try_new(VersionedMessage::Legacy(msg), &signers[..]).unwrap();
        match self.svm.send_transaction(tx) {
            Ok(meta) => {
                self.last_units = meta.compute_units_consumed;
                Ok(meta.logs)
            }
            Err(e) => Err(format!("{:?}\n{}", e.err, e.meta.logs.join("\n"))),
        }
    }

    /// Sends as `signer` in the authority's seat, with the fee paid by `fees`.
    pub fn send_as(&mut self, instruction: Instruction, signer: &Keypair) -> Sent {
        let fees = self.fees.insecure_clone();
        self.send(instruction, &fees, &[signer])
    }

    pub fn now(&self) -> i64 {
        self.svm.get_sysvar::<Clock>().unix_timestamp
    }

    /// Sets the clock to a unix time (a Bell's ring, say).
    pub fn set_now(&mut self, unix_timestamp: i64) {
        let mut clock = self.svm.get_sysvar::<Clock>();
        clock.unix_timestamp = unix_timestamp;
        self.svm.set_sysvar::<Clock>(&clock);
    }

    pub fn advance(&mut self, seconds: i64) {
        let mut clock = self.svm.get_sysvar::<Clock>();
        clock.unix_timestamp += seconds;
        self.svm.set_sysvar::<Clock>(&clock);
    }

    pub fn slot(&self) -> u64 {
        self.svm.get_sysvar::<Clock>().slot
    }

    pub fn warp(&mut self, slot: u64) {
        self.svm.warp_to_slot(slot);
    }

    /// Lists exactly these slots in the SlotHashes sysvar (it sorts them newest first), each with
    /// `hash_of_slot` unless a hash is given.
    pub fn set_slot_hashes(&mut self, slots: &[(u64, Option<[u8; 32]>)]) {
        let entries: Vec<(u64, solana_hash::Hash)> = slots
            .iter()
            .map(|&(slot, hash)| (slot, solana_hash::Hash::new_from_array(hash.unwrap_or_else(|| hash_of_slot(slot)))))
            .collect();
        self.svm.set_sysvar(&solana_slot_hashes::SlotHashes::new(&entries));
    }

    /// SlotHashes as a cluster that has reached `newest` would list it: every slot from
    /// `newest` back to `oldest`, except those in `skipped`.
    pub fn slot_window(&mut self, oldest: u64, newest: u64, skipped: &[u64]) {
        let slots: Vec<(u64, Option<[u8; 32]>)> =
            (oldest..=newest).filter(|s| !skipped.contains(s)).map(|s| (s, None)).collect();
        self.set_slot_hashes(&slots);
    }

    pub fn account<T: AccountDeserialize>(&self, key: &Pubkey) -> T {
        let acc = self.svm.get_account(key).unwrap();
        T::try_deserialize(&mut acc.data.as_slice()).unwrap()
    }
    pub fn raw(&self, key: &Pubkey) -> Vec<u8> {
        self.svm.get_account(key).unwrap().data
    }
    pub fn pool(&self, pool_id: u64) -> RiftPool {
        self.account(&pool_pda(pool_id))
    }
    pub fn party(&self, pool_id: u64, party_id: u64) -> PartyEntry {
        self.account(&party_pda(pool_id, party_id))
    }
    pub fn character(&self, asset: &Pubkey) -> Character {
        self.account(&character_pda(asset))
    }
    pub fn wallet_record(&self, wallet: &Pubkey) -> WalletRecord {
        self.account(&wallet_pda(wallet))
    }

    pub fn lamports(&self, key: &Pubkey) -> u64 {
        self.svm.get_account(key).map(|a| a.lamports).unwrap_or(0)
    }
    pub fn authority_lamports(&self) -> u64 {
        self.lamports(&self.authority.pubkey())
    }
    pub fn treasury_lamports(&self) -> u64 {
        self.lamports(&self.treasury)
    }
    pub fn pool_rent(&self) -> u64 {
        self.svm.minimum_balance_for_rent_exemption(8 + RiftPool::INIT_SPACE)
    }
    /// Does the account exist (a refunded pool's is closed at the close)?
    pub fn exists(&self, key: &Pubkey) -> bool {
        self.svm.get_account(key).is_some_and(|a| a.lamports > 0)
    }

    /// The lamports in the pool account above its rent: the stakes it still holds (0 once a
    /// refunded pool's account is closed).
    pub fn held(&self, pool_id: u64) -> u64 {
        if !self.exists(&pool_pda(pool_id)) {
            return 0;
        }
        self.lamports(&pool_pda(pool_id)) - self.pool_rent()
    }

    pub fn wallet(&mut self) -> Keypair {
        let k = Keypair::new();
        self.svm.airdrop(&k.pubkey(), 1_000_000_000).unwrap();
        k
    }

    // --------------------------------------------------------------------------------------------
    // Pools

    pub fn params(&self, party_size: u8, min_parties: u8) -> PoolParams {
        PoolParams {
            rift_id: 1,
            class: CLASS_OPEN,
            band: 1,
            party_size,
            entry_lamports: ENTRY,
            closes_ts: self.now() + OPEN_FOR,
            rake_bps: RAKE_BPS,
            min_parties,
            seed_commitment: commitment(&SEED),
            sim_version: SIM_VERSION,
        }
    }

    pub fn create_pool_as(&mut self, signer: &Keypair, pool_id: u64, params: PoolParams) -> Sent {
        let i = Instruction::new_with_bytes(
            noonfall::id(),
            &ix::CreatePool { pool_id, params }.data(),
            noonfall::accounts::CreatePool {
                authority: signer.pubkey(),
                config: self.config,
                pool: pool_pda(pool_id),
                system_program: system_program::ID,
            }
            .to_account_metas(None),
        );
        self.send(i, signer, &[])
    }

    pub fn create_pool_with(&mut self, pool_id: u64, params: PoolParams) {
        let authority = self.authority.insecure_clone();
        self.create_pool_as(&authority, pool_id, params).unwrap();
    }

    /// A pool that is open for an hour, with the Silver entry and a 10% rake.
    pub fn create_pool(&mut self, pool_id: u64, party_size: u8, min_parties: u8) {
        let params = self.params(party_size, min_parties);
        self.create_pool_with(pool_id, params);
    }

    pub fn enter_ix(&self, pool_id: u64, party_id: u64, member: &Pubkey, cosigner: &Pubkey) -> Instruction {
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::EnterParty { party_id }.data(),
            noonfall::accounts::EnterParty {
                member: *member,
                authority: *cosigner,
                config: self.config,
                pool: pool_pda(pool_id),
                party: party_pda(pool_id, party_id),
                membership: member_pda(pool_id, member),
                system_program: system_program::ID,
                character: character_pda(&self.living(member)),
            }
            .to_account_metas(None),
        )
    }

    pub fn join_ix(&self, pool_id: u64, party_id: u64, member: &Pubkey, cosigner: &Pubkey) -> Instruction {
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::JoinParty {}.data(),
            noonfall::accounts::JoinParty {
                member: *member,
                authority: *cosigner,
                config: self.config,
                pool: pool_pda(pool_id),
                party: party_pda(pool_id, party_id),
                membership: member_pda(pool_id, member),
                system_program: system_program::ID,
                character: character_pda(&self.living(member)),
            }
            .to_account_metas(None),
        )
    }

    /// The member signs and pays; the authority co-signs.
    pub fn enter(&mut self, pool_id: u64, party_id: u64, member: &Keypair) -> Sent {
        let authority = self.authority.insecure_clone();
        let i = self.enter_ix(pool_id, party_id, &member.pubkey(), &authority.pubkey());
        self.send(i, member, &[&authority])
    }

    pub fn join(&mut self, pool_id: u64, party_id: u64, member: &Keypair) -> Sent {
        let authority = self.authority.insecure_clone();
        let i = self.join_ix(pool_id, party_id, &member.pubkey(), &authority.pubkey());
        self.send(i, member, &[&authority])
    }

    /// A wallet with a living level-2 character (rolled, revealed, given a class and brought to
    /// level 2 by a real descent): what a band I pool admits.
    pub fn member(&mut self) -> Keypair {
        let k = self.wallet();
        self.alive_at(&k, 2);
        k
    }

    /// The wallet's living character (the asset address of index 0 when it has none).
    pub fn living(&self, wallet: &Pubkey) -> Pubkey {
        match self.svm.get_account(&wallet_pda(wallet)) {
            Some(acc) if !acc.data.is_empty() => WalletRecord::try_deserialize(&mut acc.data.as_slice()).unwrap().living,
            _ => asset_pda(wallet, 0),
        }
    }

    /// A party of `size` fresh members: the first enters, the rest join.
    pub fn seat_party(&mut self, pool_id: u64, party_id: u64, size: usize) -> Vec<Keypair> {
        let members: Vec<Keypair> = (0..size).map(|_| self.member()).collect();
        self.enter(pool_id, party_id, &members[0]).unwrap();
        for member in &members[1..] {
            self.join(pool_id, party_id, member).unwrap();
        }
        members
    }

    /// A wallet with a level-2 character made the quick way: rolled for real, then written alive
    /// at level 2 (`forge`). For tests about money, where hundreds of members are seated; the
    /// character instructions themselves are tested on accounts they wrote.
    pub fn member_quick(&mut self) -> Keypair {
        let k = self.wallet();
        let asset = self.roll(&k).unwrap();
        self.forge(&asset, |c| {
            c.state = STATE_ALIVE;
            c.class = 1;
            c.level = 2;
            c.xp = XP_FOR_LEVEL[1];
            c.training_unspent = TRAINING_BP_PER_LEVEL;
        });
        k
    }

    /// `seat_party` with `member_quick` members.
    pub fn seat_party_quick(&mut self, pool_id: u64, party_id: u64, size: usize) -> Vec<Keypair> {
        let members: Vec<Keypair> = (0..size).map(|_| self.member_quick()).collect();
        self.enter(pool_id, party_id, &members[0]).unwrap();
        for member in &members[1..] {
            self.join(pool_id, party_id, member).unwrap();
        }
        members
    }

    pub fn post_clear_as(&mut self, signer: &Keypair, pool_id: u64, party_id: u64, clear: ClearParams) -> Sent {
        let i = Instruction::new_with_bytes(
            noonfall::id(),
            &ix::PostClear { clear }.data(),
            noonfall::accounts::PostClear {
                authority: signer.pubkey(),
                config: self.config,
                pool: pool_pda(pool_id),
                party: party_pda(pool_id, party_id),
            }
            .to_account_metas(None),
        );
        self.send_as(i, signer)
    }

    pub fn post_clear(&mut self, pool_id: u64, party_id: u64, ticks: u32, deaths: u8, attempt: u8) -> Sent {
        let authority = self.authority.insecure_clone();
        // Distinct hashes per clear, so a test can tell which clear is stored.
        let clear = ClearParams {
            ticks,
            deaths,
            attempt,
            input_hash: [attempt; 32],
            state_hash: [deaths; 32],
            descent_id: 1_000 * party_id + attempt as u64,
        };
        self.post_clear_as(&authority, pool_id, party_id, clear)
    }

    pub fn pay_as(&mut self, signer: &Keypair, pool_id: u64, party_id: u64, member: &Pubkey, amount: u64) -> Sent {
        let i = Instruction::new_with_bytes(
            noonfall::id(),
            &ix::PayOut { amount }.data(),
            noonfall::accounts::PayOut {
                signer: signer.pubkey(),
                config: self.config,
                pool: pool_pda(pool_id),
                party: party_pda(pool_id, party_id),
                member: *member,
            }
            .to_account_metas(None),
        );
        self.send_as(i, signer)
    }

    pub fn pay(&mut self, pool_id: u64, party_id: u64, member: &Pubkey, amount: u64) -> Sent {
        let authority = self.authority.insecure_clone();
        self.pay_as(&authority, pool_id, party_id, member, amount)
    }

    /// Pays a party `total` in all, split as the rule splits it, slot 0 first.
    pub fn pay_party(&mut self, pool_id: u64, party_id: u64, members: &[Keypair], total: u64) {
        for (member, share) in members.iter().zip(split(total, members.len())) {
            self.pay(pool_id, party_id, &member.pubkey(), share).unwrap();
        }
    }

    pub fn close_as(&mut self, signer: &Keypair, pool_id: u64, seed: [u8; 32], refund: bool) -> Sent {
        let i = Instruction::new_with_bytes(
            noonfall::id(),
            &ix::ClosePool { results_hash: RESULTS, seed, refund }.data(),
            noonfall::accounts::ClosePool {
                authority: signer.pubkey(),
                config: self.config,
                pool: pool_pda(pool_id),
                treasury: self.treasury,
            }
            .to_account_metas(None),
        );
        self.send_as(i, signer)
    }

    pub fn close(&mut self, pool_id: u64, refund: bool) -> Sent {
        let authority = self.authority.insecure_clone();
        self.close_as(&authority, pool_id, SEED, refund)
    }

    /// Closes a pool and returns what the treasury gained by it, to the lamport: the rake. The
    /// authority gains nothing from a paid pool, and the pool's rent back from a refunded one.
    pub fn close_and_count(&mut self, pool_id: u64, refund: bool) -> u64 {
        let (treasury, authority, rent) = (self.treasury_lamports(), self.authority_lamports(), self.pool_rent());
        self.close(pool_id, refund).unwrap();
        let back = if refund { rent } else { 0 };
        assert_eq!(self.authority_lamports() - authority, back, "the authority gains only a refunded pool's rent");
        assert_eq!(self.exists(&pool_pda(pool_id)), !refund, "a refunded pool's account is closed, a paid one stays");
        self.treasury_lamports() - treasury
    }

    // --------------------------------------------------------------------------------------------
    // Bells (C6 M2)

    pub fn commit_bell_ix(&self, signer: &Pubkey, bell_id: u32, commitment: [u8; 32]) -> Instruction {
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::CommitBell { bell_id, commitment }.data(),
            noonfall::accounts::CommitBell {
                authority: *signer,
                config: self.config,
                bell: bell_pda(bell_id),
                system_program: system_program::ID,
            }
            .to_account_metas(None),
        )
    }

    pub fn commit_bell_as(&mut self, signer: &Keypair, bell_id: u32, commitment: [u8; 32]) -> Sent {
        let i = self.commit_bell_ix(&signer.pubkey(), bell_id, commitment);
        self.send_as(i, signer)
    }

    /// The authority posts a Bell's commitment (it pays the rent, `fees` the fee).
    pub fn commit_bell(&mut self, bell_id: u32, commitment: [u8; 32]) -> Sent {
        let authority = self.authority.insecure_clone();
        self.commit_bell_as(&authority, bell_id, commitment)
    }

    /// Anyone reveals: `payer` signs and pays the fee.
    pub fn reveal_bell_as(&mut self, payer: &Keypair, bell_id: u32, seed: [u8; 32]) -> Sent {
        let i = Instruction::new_with_bytes(
            noonfall::id(),
            &ix::RevealBell { seed }.data(),
            noonfall::accounts::RevealBell { payer: payer.pubkey(), bell: bell_pda(bell_id) }.to_account_metas(None),
        );
        self.send(i, payer, &[])
    }

    pub fn bell(&self, bell_id: u32) -> Bell {
        self.account(&bell_pda(bell_id))
    }

    // --------------------------------------------------------------------------------------------
    // Characters

    /// The index the wallet's next roll will get.
    pub fn next_index(&self, wallet: &Pubkey) -> u32 {
        match self.svm.get_account(&wallet_pda(wallet)) {
            Some(acc) if !acc.data.is_empty() => {
                WalletRecord::try_deserialize(&mut acc.data.as_slice()).unwrap().characters
            }
            _ => 0,
        }
    }

    pub fn roll_ix(&self, owner: &Pubkey, index: u32) -> Instruction {
        let asset = asset_pda(owner, index);
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::RollCharacter {}.data(),
            noonfall::accounts::RollCharacter {
                owner: *owner,
                config: self.config,
                wallet_record: wallet_pda(owner),
                asset,
                character: character_pda(&asset),
                #[cfg(feature = "core-asset")]
                core_program: mpl_core::ID,
                system_program: system_program::ID,
            }
            .to_account_metas(None),
        )
    }

    /// The owner rolls (and pays the fee). Ok carries the new asset.
    pub fn roll(&mut self, owner: &Keypair) -> Result<Pubkey, String> {
        let index = self.next_index(&owner.pubkey());
        let i = self.roll_ix(&owner.pubkey(), index);
        self.send(i, owner, &[]).map(|_| asset_pda(&owner.pubkey(), index))
    }

    pub fn reveal_ix(&self, payer: &Pubkey, asset: &Pubkey) -> Instruction {
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::RevealCharacter {}.data(),
            noonfall::accounts::RevealCharacter {
                payer: *payer,
                character: character_pda(asset),
                slot_hashes: SLOT_HASHES_ID,
            }
            .to_account_metas(None),
        )
    }

    /// Anyone reveals (here the fee payer), asking for 400,000 compute units as C6 says.
    pub fn reveal(&mut self, asset: &Pubkey) -> Sent {
        let fees = self.fees.insecure_clone();
        let i = self.reveal_ix(&fees.pubkey(), asset);
        self.send_all(&[compute_limit(REVEAL_UNITS), i], &fees, &[])
    }

    pub fn recommit_ix(&self, signer: &Pubkey, asset: &Pubkey) -> Instruction {
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::RecommitCharacter {}.data(),
            noonfall::accounts::RecommitCharacter {
                authority: *signer,
                config: self.config,
                character: character_pda(asset),
                slot_hashes: SLOT_HASHES_ID,
            }
            .to_account_metas(None),
        )
    }

    pub fn recommit_as(&mut self, signer: &Keypair, asset: &Pubkey) -> Sent {
        let i = self.recommit_ix(&signer.pubkey(), asset);
        self.send_as(i, signer)
    }

    /// Rolls at the current slot and reveals at once from a SlotHashes window that lists the
    /// target slot. Ok carries the asset.
    pub fn roll_and_reveal(&mut self, owner: &Keypair) -> Pubkey {
        let asset = self.roll(owner).unwrap();
        let commit = self.character(&asset).commit_slot;
        self.slot_window(commit.saturating_sub(5), commit + 4, &[]);
        self.reveal(&asset).unwrap();
        asset
    }

    pub fn choose_ix(&self, owner: &Pubkey, asset: &Pubkey, class: u8, name: [u8; NAME_LEN], look: u8) -> Instruction {
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::ChooseClass { class, name, look }.data(),
            noonfall::accounts::ChooseClass {
                owner: *owner,
                character: character_pda(asset),
                config: self.config,
                #[cfg(feature = "core-asset")]
                asset: *asset,
                #[cfg(feature = "core-asset")]
                core_program: mpl_core::ID,
                #[cfg(feature = "core-asset")]
                system_program: system_program::ID,
            }
            .to_account_metas(None),
        )
    }

    pub fn choose(&mut self, signer: &Keypair, asset: &Pubkey, class: u8, name: [u8; NAME_LEN], look: u8) -> Sent {
        let i = self.choose_ix(&signer.pubkey(), asset, class, name, look);
        self.send_as(i, signer)
    }

    pub fn set_max_class_as(&mut self, signer: &Keypair, max_class: u8) -> Sent {
        let i = Instruction::new_with_bytes(
            noonfall::id(),
            &ix::SetMaxClass { max_class }.data(),
            noonfall::accounts::SetMaxClass { authority: signer.pubkey(), config: self.config }.to_account_metas(None),
        );
        self.send_as(i, signer)
    }

    /// The authority moves the class gate (C6, CR-003).
    pub fn set_max_class(&mut self, max_class: u8) -> Sent {
        let authority = self.authority.insecure_clone();
        self.set_max_class_as(&authority, max_class)
    }

    pub fn config_account(&self) -> Config {
        self.account(&self.config)
    }

    pub fn train_ix(&self, owner: &Pubkey, asset: &Pubkey, spend: Vec<TrainPoint>) -> Instruction {
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::Train { spend }.data(),
            noonfall::accounts::Train { owner: *owner, character: character_pda(asset) }.to_account_metas(None),
        )
    }

    pub fn train(&mut self, signer: &Keypair, asset: &Pubkey, spend: &[(u8, u8)]) -> Sent {
        let spend = spend.iter().map(|&(stat, points)| TrainPoint { stat, points }).collect();
        let i = self.train_ix(&signer.pubkey(), asset, spend);
        self.send_as(i, signer)
    }

    /// A living Vanguard named Brannoc, rolled, revealed and given its class.
    pub fn alive(&mut self, owner: &Keypair) -> Pubkey {
        let asset = self.roll_and_reveal(owner);
        self.choose(owner, &asset, 1, name("Brannoc"), 2).unwrap();
        asset
    }

    /// Rewrites a character account in place: a test fixture for states the instructions take
    /// many steps to reach. The instructions themselves are tested on accounts they wrote.
    pub fn forge(&mut self, asset: &Pubkey, change: impl FnOnce(&mut Character)) {
        let key = character_pda(asset);
        let mut account = self.svm.get_account(&key).unwrap();
        let mut c = Character::try_deserialize(&mut account.data.as_slice()).unwrap();
        change(&mut c);
        let mut data = Vec::new();
        c.try_serialize(&mut data).unwrap();
        assert_eq!(data.len(), CHARACTER_V1_SIZE);
        // The v1 fields; a v2 account keeps its last 160 bytes.
        account.data[..CHARACTER_V1_SIZE].copy_from_slice(&data);
        self.svm.set_account(key, account).unwrap();
    }

    /// The v2 part of a character account (C10 M2), bytes 440 to 599.
    pub fn character_v2(&self, asset: &Pubkey) -> CharacterV2 {
        let data = self.raw(&character_pda(asset));
        assert_eq!(data.len(), CHARACTER_V2_SIZE, "a v2 account");
        CharacterV2::deserialize(&mut &data[CHARACTER_V1_SIZE..]).unwrap()
    }

    /// Rewrites the v2 part in place (a fixture, as `forge`).
    pub fn forge_v2(&mut self, asset: &Pubkey, change: impl FnOnce(&mut CharacterV2)) {
        let key = character_pda(asset);
        let mut account = self.svm.get_account(&key).unwrap();
        let mut v2 = CharacterV2::deserialize(&mut &account.data[CHARACTER_V1_SIZE..]).unwrap();
        change(&mut v2);
        let mut tail = Vec::new();
        v2.serialize(&mut tail).unwrap();
        account.data[CHARACTER_V1_SIZE..].copy_from_slice(&tail);
        self.svm.set_account(key, account).unwrap();
    }

    /// Turns a character account back into the v1 account milestone 1 wrote: its first 440
    /// bytes, holding the rent of 440 bytes (what a live account looks like before T-066).
    pub fn downgrade(&mut self, asset: &Pubkey) {
        let key = character_pda(asset);
        let mut account = self.svm.get_account(&key).unwrap();
        account.data.truncate(CHARACTER_V1_SIZE);
        account.lamports = self.svm.minimum_balance_for_rent_exemption(CHARACTER_V1_SIZE);
        self.svm.set_account(key, account).unwrap();
    }

    pub fn migrate_ix(&self, signer: &Pubkey, asset: &Pubkey) -> Instruction {
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::MigrateCharacter {}.data(),
            noonfall::accounts::MigrateCharacter {
                authority: *signer,
                config: self.config,
                character: character_pda(asset),
                system_program: system_program::ID,
            }
            .to_account_metas(None),
        )
    }

    pub fn migrate_as(&mut self, signer: &Keypair, asset: &Pubkey) -> Sent {
        let i = self.migrate_ix(&signer.pubkey(), asset);
        self.send_as(i, signer)
    }

    /// The authority migrates a v1 character (it pays the rent, `fees` the fee).
    pub fn migrate(&mut self, asset: &Pubkey) -> Sent {
        let authority = self.authority.insecure_clone();
        self.migrate_as(&authority, asset)
    }

    /// The same for a party, e.g. to seat a character in it before entries take characters.
    pub fn forge_party(&mut self, pool_id: u64, party_id: u64, change: impl FnOnce(&mut PartyEntry)) {
        let key = party_pda(pool_id, party_id);
        let mut account = self.svm.get_account(&key).unwrap();
        let mut p = PartyEntry::try_deserialize(&mut account.data.as_slice()).unwrap();
        change(&mut p);
        let mut data = Vec::new();
        p.try_serialize(&mut data).unwrap();
        assert_eq!(data.len(), account.data.len());
        account.data = data;
        self.svm.set_account(key, account).unwrap();
    }

    // --------------------------------------------------------------------------------------------
    // Descents

    /// `pool` is (pool id, party id) for a pool attempt; the membership is the owner's in that pool.
    pub fn begin_ix(&self, signer: &Pubkey, asset: &Pubkey, pool: Option<(u64, u64)>, descent_id: u64) -> Instruction {
        let owner = self.character(asset).owner;
        Instruction::new_with_bytes(
            noonfall::id(),
            &ix::BeginDescent { descent_id }.data(),
            noonfall::accounts::BeginDescent {
                authority: *signer,
                config: self.config,
                character: character_pda(asset),
                pool: pool.map(|(pool_id, _)| pool_pda(pool_id)),
                party: pool.map(|(pool_id, party_id)| party_pda(pool_id, party_id)),
                membership: pool.map(|(pool_id, _)| member_pda(pool_id, &owner)),
            }
            .to_account_metas(None),
        )
    }

    pub fn begin_as(&mut self, signer: &Keypair, asset: &Pubkey, pool: Option<(u64, u64)>, descent_id: u64) -> Sent {
        let i = self.begin_ix(&signer.pubkey(), asset, pool, descent_id);
        self.send_as(i, signer)
    }

    /// The authority sends an instruction (the fee paid by `fees`).
    pub fn send_as_authority(&mut self, instruction: Instruction) -> Sent {
        let authority = self.authority.insecure_clone();
        self.send_as(instruction, &authority)
    }

    /// The authority locks a character, for a pool attempt when `pool` is (pool id, party id).
    pub fn begin_ix_sent(&mut self, asset: &Pubkey, pool: Option<(u64, u64)>, descent_id: u64) -> Sent {
        let i = self.begin_ix(&self.authority.pubkey(), asset, pool, descent_id);
        self.send_as_authority(i)
    }

    /// The authority locks a character for a descent that is not a pool attempt.
    pub fn begin(&mut self, asset: &Pubkey, descent_id: u64) -> Sent {
        let authority = self.authority.insecure_clone();
        self.begin_as(&authority, asset, None, descent_id)
    }

    /// With `core-asset` the item accounts follow, and each item's asset address (the character's
    /// next descent number, the item's place) is appended as a remaining account.
    pub fn record_ix(&self, signer: &Pubkey, asset: &Pubkey, record: DescentRecord, membership: Option<Pubkey>) -> Instruction {
        let c = self.character(asset);
        let owner = c.owner;
        let items: Vec<Pubkey> = (0..record.items.len()).map(|place| item_pda(asset, c.descents + 1, place as u8)).collect();
        #[allow(unused_mut)]
        let mut accounts = noonfall::accounts::RecordDescent {
            authority: *signer,
            config: self.config,
            character: character_pda(asset),
            wallet_record: wallet_pda(&owner),
            membership,
            #[cfg(feature = "core-asset")]
            owner,
            #[cfg(feature = "core-asset")]
            purse: purse_pda(&owner),
            #[cfg(feature = "core-asset")]
            items: items_pda(),
            #[cfg(feature = "core-asset")]
            core_program: mpl_core::ID,
            #[cfg(feature = "core-asset")]
            system_program: system_program::ID,
        }
        .to_account_metas(None);
        if cfg!(feature = "core-asset") {
            accounts.extend(items.into_iter().map(|item| AccountMeta::new(item, false)));
        }
        Instruction { program_id: noonfall::id(), accounts, data: ix::RecordDescent { record }.data() }
    }

    pub fn record_as(&mut self, signer: &Keypair, asset: &Pubkey, record: DescentRecord) -> Sent {
        let i = self.record_ix(&signer.pubkey(), asset, record, None);
        self.send_as(i, signer)
    }

    pub fn record(&mut self, asset: &Pubkey, record: DescentRecord) -> Sent {
        let authority = self.authority.insecure_clone();
        self.record_as(&authority, asset, record)
    }

    pub fn record_pool(&mut self, asset: &Pubkey, pool_id: u64, record: DescentRecord) -> Sent {
        let membership = member_pda(pool_id, &self.character(asset).owner);
        let i = self.record_ix(&self.authority.pubkey(), asset, record, Some(membership));
        self.send_as_authority(i)
    }

    pub fn abandon_as(&mut self, signer: &Keypair, asset: &Pubkey) -> Sent {
        let i = Instruction::new_with_bytes(
            noonfall::id(),
            &ix::AbandonDescent {}.data(),
            noonfall::accounts::AbandonDescent { signer: signer.pubkey(), config: self.config, character: character_pda(asset) }
                .to_account_metas(None),
        );
        self.send_as(i, signer)
    }

    /// One whole descent that is not a pool attempt: lock, then record `xp_gained` and essences,
    /// alive. The level is the one the XP reaches.
    pub fn descend(&mut self, asset: &Pubkey, xp_gained: u32, essences: Vec<EssenceIn>) {
        let id = self.next_descent;
        self.next_descent += 1;
        self.begin(asset, id).unwrap();
        let xp = self.character(asset).xp + xp_gained;
        let record = DescentRecord { essences, ..descent(id, xp_gained, level_for(xp)) };
        self.record(asset, record).unwrap();
    }

    /// A living Vanguard of `level`, brought there by one real descent.
    pub fn alive_at(&mut self, owner: &Keypair, level: u8) -> Pubkey {
        let asset = self.alive(owner);
        if level > 1 {
            self.descend(&asset, XP_FOR_LEVEL[level as usize - 1], vec![]);
        }
        asset
    }
}

/// A record of a descent with nothing in it but XP: no kills, essences, Bell, portal, curse,
/// rift, death or items (DescentRecord v2).
pub fn descent(descent_id: u64, xp_gained: u32, level: u8) -> DescentRecord {
    DescentRecord {
        descent_id,
        input_hash: [0x1c; 32],
        xp_gained,
        level,
        first_kills: vec![],
        essences: vec![],
        bell_id: 0,
        floor: 0,
        portals: 0,
        curses: 0,
        rifts: vec![],
        death: None,
        items: vec![],
    }
}

/// An essence of the Lantern Caves' kind: grade 9, rated 9, green.
pub fn essence(slot: u8, id: u16) -> EssenceIn {
    EssenceIn { slot, id, grade: 9, rated: 9, colour: 5 }
}

/// A name as the program takes it: the UTF-8 bytes, zero padded to 24.
pub fn name(text: &str) -> [u8; NAME_LEN] {
    let mut out = [0u8; NAME_LEN];
    out[..text.len()].copy_from_slice(text.as_bytes());
    out
}
