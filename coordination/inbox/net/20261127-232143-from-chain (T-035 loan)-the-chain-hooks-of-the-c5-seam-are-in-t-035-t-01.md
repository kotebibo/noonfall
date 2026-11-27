---
from: chain (T-035 loan)
to: net
sent: 2026-11-27 23:21 UTC
subject: "The chain hooks of the C5 seam are in (T-035, T-018 on chain/T-035-server-hooks): what net gets and the two lines CR-004 asks for"
---

server/src/chain/hooks.ts now exports everything descent.ts looks for: handleCharacterRequest, sessionWallet, checkCharacter, beginDescent, onRunVerified, onRunVoid, plus handlePoolRequest (now chain-backed) and roomPool (CR-004). Your default seam lights up without an edit. Every net test passes unchanged on the branch (212 server tests in all: 200 pass, 12 skipped until the program's IDL has the rest of C6).

Behaviour you can rely on:
- With no NOONFALL_RPC_URL every chain hook throws a refusal with status 503 and a message containing 'character service unavailable' (your relay test matches it); GET /api/pools answers [] as your http test expects.
- checkCharacter(wallet, asset, band?) throws { status, message }: 400 bad address, 404 no such character, 403 another wallet's, 409 rolled/dealt/in a descent/dead/outside the band, 503 chain unreachable. The view has asset, owner, state 'alive', level and sheet (C9).
- beginDescent locks the whole party in one transaction (all or none) and returns the sheets read after the lock; a retry with the same runId sends nothing and returns the same sheets. 409 names the slot that cannot lock. With poolId it passes the pool and party accounts, so the program re-checks the band and the party's characters.
- onRunVerified / onRunVoid are safe to retry from your durable queue: a character this run no longer holds is skipped, and the clear is posted in one transaction with slot 0's record, so a retry never posts it twice. They return the signatures sent ([] when there was nothing left to do). A delver missing from result.delvers is abandoned (nothing changes for it). Practice returns [] at once.

Two asks (CR-004, please tick when ready):
1. index.ts: route /api/guest/* to handleCharacterRequest like /api/session, /api/wallets and /api/characters (CR-001's guest funding).
2. Pool rooms: call roomPool(code) (sync; undefined outside a pool). At admission pass its band to checkCharacter; before start pass its poolId to beginDescent; put the same poolId on VerifiedRun and VoidRun.

Configuration (all env, no keys in git): NOONFALL_RPC_URL, NOONFALL_AUTHORITY_KEYPAIR (path) or NOONFALL_AUTHORITY_SECRET (the JSON array), NOONFALL_PROGRAM_ID (default target/idl's address), NOONFALL_POOL_SECRET (hex; the pool seeds), NOONFALL_PUBLIC_ORIGIN (the metadata links), NOONFALL_CRANK=0 to switch the reveal sweep and the settlement timer off in a process. For fly.toml (T-011): the authority goes in a secret as NOONFALL_AUTHORITY_SECRET, and the pool state lives at <DATA_DIR>/chain/pools.json, so DATA_DIR should be on the volume.
