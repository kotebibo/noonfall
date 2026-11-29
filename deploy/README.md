# Fly deployment

Use an app in the team Fly organisation with a single machine and a volume named `noonfall_data` in its primary region. Rooms and sockets live on that machine. The volume holds run evidence across restarts.

Set the app secrets `SEED_SECRET` and `AUTHORITY_KEYPAIR_JSON` with Fly secret management. The latter holds the devnet authority keypair JSON. At boot the container materialises it at `/run/noonfall/authority.json` with mode 0600 and exports the file path as `NOONFALL_AUTHORITY_KEYPAIR`, the name `server/src/chain/env.ts` reads. `fly.toml` sets the cluster (`NOONFALL_RPC_URL`, devnet) and the program (`NOONFALL_PROGRAM_ID`); a provider RPC URL that carries a key goes in a secret of the same name instead.

With `NOONFALL_CHAIN=fake` (and no `NOONFALL_RPC_URL`) the server runs the program's in-memory stand-in instead of a cluster: the fallback for the judges if devnet misbehaves. Nothing is on chain and a restart forgets every character.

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
