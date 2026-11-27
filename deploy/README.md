# Fly deployment

Use an app in the team Fly organisation with a single machine and a volume named `noonfall_data` in its primary region. Rooms and sockets live on that machine. The volume holds run evidence across restarts.

Set the app secrets `SEED_SECRET` and `AUTHORITY_KEYPAIR_JSON` with Fly secret management. The latter holds the devnet authority keypair JSON. At boot the container materialises it at `/run/noonfall/authority.json` with mode 0600 and exports the file path as `AUTHORITY_KEYPAIR`.

From a checkout of the desired commit, run:

```
python deploy/fly.py YOUR_FLY_APP
```

The launcher builds from the committed source. Compare `/version.json` with the commit and check `/api/health`. For public acceptance, play a room to its end and confirm that `/api/runs/<runId>` returns the verified result.
