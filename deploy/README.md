# Fly deployment

Use an app in the team Fly organisation with a single machine and a volume named `noonfall_data` in its primary region. Rooms and sockets live on that machine. The volume holds run evidence across restarts.

## Checklist for the hackathon deploy (T-011)

Before the first deploy, from Nutsa (chain): the devnet **program id**, its **authority keypair** (the key `deploy.ts` named in `Config`), and which build is deployed (core-asset or not, M3 or not). From the owner: access to the team's Fly organisation.

Secrets (`fly secrets set --app <app> ...`; never committed):

| Secret | What |
|---|---|
| `AUTHORITY_KEYPAIR_JSON` | The devnet authority keypair, as its 64-byte JSON array. At boot the container writes it to `/run/noonfall/authority.json` (mode 0600, off the volume) and exports `NOONFALL_AUTHORITY_KEYPAIR`, which the chain adapter reads |
| `SEED_SECRET` | Hex; seeds every Bell (C12). Without it descents are refused |
| `NOONFALL_POOL_SECRET` | Hex; seeds the pools (HMAC of the pool id). Without it pool seeds are random and cannot be re-derived after a restart |

Environment (`fly.toml` has the fixed ones; set the rest with `fly deploy --env KEY=value` or in `[env]`):

| Variable | Value |
|---|---|
| `NOONFALL_RPC_URL` | `https://api.devnet.solana.com` (in `fly.toml`; a paid devnet RPC is better under load) |
| `NOONFALL_PROGRAM_ID` | Nutsa's devnet program id (without it the server takes the committed IDL's address) |
| `NOONFALL_CORE_ASSET` | `1` when the deployed program is the core-asset build |
| `NOONFALL_M3` | `1` when it has the M3 instructions (temple, heirs, items); leave unset otherwise, and the city shows those as "not yet available" |
| `NOONFALL_PUBLIC_ORIGIN` | `https://<app>.fly.dev`, so metadata and portraits link to the public host |
| `VERIFY_WORKERS`, `TRUST_PROXY` | `4` and `1` (in `fly.toml`) |

Leave off for the submission: `NOONFALL_WALLET_RAIL`, `NOONFALL_POOL_SERIES`, `NOONFALL_INDEXER`, `NOONFALL_PRIORITY_FEES` and `NOONFALL_COST_LOG`.

The machine is `performance-cpu-4x` with 8 GB (T-061: a full five-player Bell is about 68 core-minutes every 30 minutes).

After the deploy: `/version.json` equals the commit; `/api/health` answers; `/api/characters/<a devnet character>` reads the account; a room is played to its end and `/api/runs/<runId>` shows the verified result; then the whole loop of the lead's list (roll, class, play, stake, verified result, payout or epitaph).

## Secrets

Set the app secrets `SEED_SECRET`, `NOONFALL_POOL_SECRET` and `AUTHORITY_KEYPAIR_JSON` with Fly secret management. The last holds the devnet authority keypair JSON. At boot the container materialises it at `/run/noonfall/authority.json` with mode 0600 and exports the file path as `NOONFALL_AUTHORITY_KEYPAIR`, the name the chain adapter reads.

From a checkout of the desired commit, run:

```
python deploy/fly.py YOUR_FLY_APP
```

The launcher builds from the committed source. Compare `/version.json` with the commit and check `/api/health`. For public acceptance, play a room to its end and confirm that `/api/runs/<runId>` returns the verified result.

## The database and backups

The server keeps one SQLite database, `noonfall.db`, on the volume (`DATA_DIR`, `/data` on Fly), beside the run logs in `runs/`. It is opened with node:sqlite and its migrations (`server/src/db/migrations/`, `server/src/chain/migrations/`, `server/src/city/migrations/`) are applied at every start. Runs and verdicts, the chain queue, the Bell record, lobby rooms and accounts live in it.

The nightly backup writes a snapshot of the database and a copy of every log to `BACKUP_DIR` at `BACKUP_HOUR` UTC (default 3), then runs `BACKUP_COMMAND` with `BACKUP_DIR` set, for example `rclone sync "$BACKUP_DIR" store:noonfall`. Which object storage takes it is the owner's decision; without `BACKUP_DIR` there is no backup. By hand:

```
node server/src/db/backup.ts backup --data /data --to /backups/noonfall
node server/src/db/backup.ts restore --from /backups/noonfall --data /data
```

A restore only writes into a data directory that has no `noonfall.db` yet, and checks the snapshot against its `backup.json` first.
