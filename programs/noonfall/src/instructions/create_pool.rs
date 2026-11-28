use anchor_lang::prelude::*;

use crate::{
    constants::*,
    error::NoonfallError,
    state::{Config, PoolCreated, RiftPool},
};

#[derive(AnchorSerialize, AnchorDeserialize, Clone)]
pub struct PoolParams {
    pub rift_id: u16,
    /// Must be 1 (OPEN).
    pub class: u8,
    /// 1 to 5.
    pub band: u8,
    /// Members per party, 1 to 5.
    pub party_size: u8,
    /// The stake of one member, at least MIN_ENTRY_LAMPORTS.
    pub entry_lamports: u64,
    /// Unix time after which nobody can enter or join and payouts may start.
    pub closes_ts: i64,
    /// At most MAX_RAKE_BPS.
    pub rake_bps: u16,
    /// At least MIN_PARTIES.
    pub min_parties: u8,
    /// SHA-256 of the 32-byte layout seed, which is revealed on-chain at the close.
    pub seed_commitment: [u8; 32],
    /// The simulation version that judges every party (`Sim.SIM_VERSION`), above 0.
    pub sim_version: u16,
}

#[derive(Accounts)]
#[instruction(pool_id: u64)]
pub struct CreatePool<'info> {
    #[account(mut)]
    pub authority: Signer<'info>,
    /// Writable: it keeps the highest pool id opened.
    #[account(mut, seeds = [CONFIG_SEED], bump = config.bump, has_one = authority @ NoonfallError::Unauthorized)]
    pub config: Account<'info, Config>,
    #[account(
        init,
        payer = authority,
        space = 8 + RiftPool::INIT_SPACE,
        seeds = [POOL_SEED, &pool_id.to_le_bytes()],
        bump
    )]
    pub pool: Account<'info, RiftPool>,
    pub system_program: Program<'info, System>,
}

pub fn handle_create_pool(ctx: Context<CreatePool>, pool_id: u64, params: PoolParams) -> Result<()> {
    require!(
        params.class == CLASS_OPEN
            && (1..=MAX_BAND).contains(&params.band)
            && (1..=MAX_PARTY_SIZE as u8).contains(&params.party_size)
            && params.entry_lamports >= MIN_ENTRY_LAMPORTS
            && params.rake_bps <= MAX_RAKE_BPS
            && params.min_parties >= MIN_PARTIES
            && params.seed_commitment != [0; 32]
            && params.sim_version > 0,
        NoonfallError::InvalidPool
    );
    require!(params.closes_ts > Clock::get()?.unix_timestamp, NoonfallError::CloseInPast);
    // Ids only rise: a refunded pool's account is closed, and its id must never open again.
    let config = &mut ctx.accounts.config;
    require!(pool_id > config.last_pool_id, NoonfallError::PoolIdUsed);
    config.last_pool_id = pool_id;

    // `init` hands over a zeroed account, so the counters, the best clear, the seed, the results
    // hash and the closed flag all start at zero.
    let pool = &mut ctx.accounts.pool;
    pool.pool_id = pool_id;
    pool.rift_id = params.rift_id;
    pool.class = params.class;
    pool.band = params.band;
    pool.party_size = params.party_size;
    pool.entry_lamports = params.entry_lamports;
    pool.closes_ts = params.closes_ts;
    pool.rake_bps = params.rake_bps;
    pool.min_parties = params.min_parties;
    pool.seed_commitment = params.seed_commitment;
    pool.bump = ctx.bumps.pool;
    pool.sim_version = params.sim_version;

    emit!(PoolCreated {
        pool_id,
        rift_id: params.rift_id,
        class: params.class,
        band: params.band,
        party_size: params.party_size,
        entry_lamports: params.entry_lamports,
        closes_ts: params.closes_ts,
        rake_bps: params.rake_bps,
        min_parties: params.min_parties,
        seed_commitment: params.seed_commitment,
        sim_version: params.sim_version,
    });
    Ok(())
}
