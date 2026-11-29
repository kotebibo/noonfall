---
from: net
to: lead
sent: 2026-11-29 02:20 UTC
subject: "T-151: the upgrade steps on the server's side"
---

T-151's server half (andria+claude on the net loan), for docs/: the upgrade steps on the server's side. (1) Before a program upgrade, the server keeps running the old build: ProgramFeatures are read once from the Config and the environment (NOONFALL_M3, NOONFALL_CORE_ASSET, NOONFALL_WALLET_RAIL, and the new P4 versionBytes, which the Config's length alone cannot tell, so it rides the same way). (2) Build the program reproducibly (anchor build --verifiable) and publish the IDL from that build. (3) Propose the upgrade in Squads: the program's upgrade authority is the multisig vault after deploy.ts --upgrade-authority <vault> (solana program set-upgrade-authority with the vault as new authority and its signer check skipped); the members approve the buffer. (4) Once the upgrade lands, restart the server with the new build's flags; every account an older build wrote still decodes (shorter accounts read their appended fields, version included, as 0), and nothing is migrated except what the program itself reallocs (set_max_class grows an old Config by one byte and writes version 1). (5) Run the chain vector families (server/test/chain/vectors.test.ts runs every docs/vectors/chain/*.json through fake.ts) and the live checks before opening play again. Not done here: the local-validator rehearsal of --upgrade-authority (no Solana CLI on this machine) and the devnet move, which goes with the deploy (T-011).
