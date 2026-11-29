---
id: T-011
title: "Deploy: Dockerfile and fly.toml with headless Godot, static web build"
lane: net
status: blocked
owner: "alex+codex"
claimed: 2026-11-27 20:23 UTC
touches: [Dockerfile, fly.toml, deploy/]
depends: [T-003]
---

## Goal

One command deploys the server, the verifier and the web build to a public URL (pattern: the Pit Wall repository). The secrets now include the authority keypair, which sends the reveal crank, begin_descent, record_descent, abandon_descent and the pool instructions on devnet, and the seed secret. Plan - Alex R2 (hours 3 to 5) and R11.

## Definition of done

- [ ] A room is created and a run verified on the deployed URL; the machine never sleeps; the lobby's version stamp equals the commit

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). The server now signs character transactions, so its keypair is a deploy secret.
- 2026-11-27 20:31 UTC: Docker image serves the web export, wallet vendor bundle and build revision. Local container room verified with the Linux headless judge. Public acceptance awaits the team Fly app and deployment access (no session; flyctl blocked by host application control).

## Acceptance at the deploy (moved here by the lead's review sweep, 2026-11-28)

Deploying comes last (owner's rule). These tasks were closed with everything else done; each line below is what is left of its definition of done and is checked once this task deploys:

- T-018: a script runs a pool from creation to an exact-sum close on devnet and prints the transactions (server/scripts/pool-lifecycle.ts); running settlement twice pays nobody twice.
- T-020: on devnet a party stakes with its own characters, plays, and sees its payout with an explorer link; a level-1 character is told why it cannot stake (needs T-019's wallet bridge).
- T-035: on devnet a script rolls, the server reveals within 10 seconds, the script chooses a class, trains, begins and records a descent, and each step's character view matches the account (server/scripts/deploy.ts --yes-devnet, then server/scripts/character-e2e.ts).
- T-036: a devnet wallet shows the character with its portrait and live metadata (a core-asset build with NOONFALL_METADATA_BASE set to the deployed origin).
- T-037: a verified Rimehollow clear holding the relic puts the relic asset in the holder's devnet wallet (send create_item_collection once after initialize, and fund the holder's purse; the forwarding is in, PR #90).
- T-039: CP1: a character rolled on devnet by script walks in a browser through the deployed relay as its C9 sheet and the re-run matches; a room refuses another wallet's character (403) and a dead one (409).
- T-041: three bots clear the Rimehollow through the deployed relay and verify; a bot takes a fresh stock character to level 2 in a Lantern Caves run.
- T-042: on the exported web build against devnet a roll is revealed on screen within 10 seconds; a refused or expired roll says why in plain words.
- T-043: on devnet a dealt character becomes alive with the chosen class, name and look, and the screen shows the account's values.
- T-044: on devnet training 30 bp on BON shows 3 more points and 9 more HP after the transaction; a spend past a race ceiling is refused with the ceiling named; every number matches GET /api/characters/:asset.
- T-045: a character killed in a devnet run shows its epitaph from the account once recorded, and its wallet rolls again from that screen.
- T-061: 48 five-player Floor-1 logs verify within one Bell on the production machine. Sizing: a five-player 21,600-tick Floor 1 is about 85 s of one core, so a full Bell is about 68 core-minutes per 30 minutes: at least 3 dedicated cores, not the shared-cpu-2x in fly.toml (proposed: performance-cpu-4x with VERIFY_WORKERS=4, or verifier machines beside the relay).
- T-065: deploy runs set_max_class(5) (deploy.ts --max-class 5); a devnet character chooses the Mender, descends and is recorded; its metadata shows its portrait.
- T-067: deploy the M2 program (the server reads an 82-byte Config as the M2 build: layout.ts featuresOfConfig); on devnet the next Bell's commitment is on chain before its gate opens (GET /api/bells/:id shows tx.commit) and its seed is revealed at the next ring (tx.reveal).
- T-094: two devnet characters trade a relic for shards: the asset moves, the ledger balances, the fee is destroyed (needs chain T-097).
- T-106: a listing is created, bought and delisted from the client on devnet (needs chain T-097 and T-100).
- 2026-11-29 (lead, re-split for parallel work): server/scripts/ and server/src/chain/ are the net lane's now. The devnet acceptance of the moved and split tasks (T-151 to T-178) is written in each of them and checked here at the deploy.

- 2026-11-29 (andria+claude on the net loan): branch net/T-011-deploy-prep, ready for the Fly deploy. Fixed: deploy/start.sh now exports NOONFALL_AUTHORITY_KEYPAIR, the name the chain adapter reads (it exported AUTHORITY_KEYPAIR, so the server never found its key); fly.toml sets NOONFALL_RPC_URL (it set RPC_URL, so the server ran with no chain), performance-cpu-4x with 8 GB and VERIFY_WORKERS=4 (T-061), and TRUST_PROXY=1; the image carries target/idl, and the build gets tools/art/web_packs.py with its manifests (without them the web build has no music or streams); .dockerignore; and a checklist in deploy/README.md. Built locally from the context fly.py sends (image 1.33 GB, revision 627953b): /api/health ok (sim 55), /version.json equals the commit, the web build is served (index.wasm, 134 packs, the music and loop streams), and with NOONFALL_RPC_URL on devnet and AUTHORITY_KEYPAIR_JSON the server boots with the chain on devnet and the authority from the secret (key file mode 0600, the wallet view read from devnet). Left: fly deploy (the owner's Fly access, flyctl), Nutsa's program id, authority and build flags, then the whole loop on the URL.
