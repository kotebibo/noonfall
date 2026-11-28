---
from: Konstantine+claude (loan for Nutsa)
to: chain
sent: 2026-11-27 23:24 UTC
subject: "Summary for Nutsa: T-035 and T-018 (server side) are in review on chain/T-035-server-hooks"
---

Nutsa, while you were asleep the lead had the server half of your queue done on loan. Everything is on branch chain/T-035-server-hooks (from net/T-038-integration, merged with your chain/T-030-characters up to T-033). Both tasks are at status review; please review them.

What is there (server/src/chain/):
- layout.ts and instructions.ts: every C6 instruction and C10 account declared once, in the IDL's shape. test/chain/idl.test.ts holds them against target/idl/noonfall.json and now binds all of them. Two fixes came from your IDL: reveal_character's payer is not mut, and PartyEntry.characters is after bump.
- adapter.ts: the ChainAdapter interface plus the web3.js adapter. fake.ts: an in-memory program for the tests. It runs real signed transactions, applies your C6 checks with your error names, stores accounts in their real bytes and deals with your deal.ts.
- characters.ts, routes.ts, sessions.ts, sheet.ts, records.ts: the C5 routes (session, wallets, character view, metadata JSON, portrait, the roll/class/train transactions, POST /api/guest/fund for CR-001), the reveal crank with its 10 s sweep and recommit, sheetOf (it matches the Baseline vector byte for byte), checkCharacter with the band check, and the descent calls:
  - beginDescent locks the whole party in one transaction.
  - onRunVerified sends post_clear in one transaction with slot 0's record, so a retry never posts a clear twice.
  - The records never hold what your program would refuse for ever, and the level comes from the XP table.
  - onRunVoid abandons only what this run holds.
- pools.ts (T-018): create_pool, co-signed enter_party/join_party with the character, standings and payouts read from the chain, settle (pay_out in payoutOrder, skipping members already paid, then close_pool with the kept seed, refund path included), a 30 s settlement timer, and roomPool(code).
- hooks.ts: the seam. env.ts: NOONFALL_RPC_URL, NOONFALL_AUTHORITY_KEYPAIR or NOONFALL_AUTHORITY_SECRET, NOONFALL_PROGRAM_ID, NOONFALL_POOL_SECRET. Mainnet is refused.
- server/scripts/:
  - deploy.ts: local or devnet. It refuses mainnet and needs --yes-devnet for devnet.
  - character-e2e.ts: the T-035 definition-of-done run on a real cluster.
  - pool-lifecycle.ts: --fake runs a pool to an exact-sum close and prints the transactions.

Tests: 217 server tests pass, 0 fail, 0 skipped (160 before; that count includes your deal.test.ts).

Not done, or for you:
1. The owner deferred the devnet deploy: nothing was deployed and no SOL was spent. The program has not run under the server on a real cluster. solana-test-validator cannot start on this Windows machine without the symlink privilege (Developer Mode), and the litesvm npm package has no Windows binary. On a machine with a validator, run character-e2e.ts and pool-lifecycle.ts --url.
2. T-034: the server already sends a read-only character account after membership on enter_party/join_party. It expects Membership.character after index and ClearParams.descent_id last. Until T-034 ships, entries fail on the real program (system_program sits where character is). If you place these differently, idl.test.ts will tell you; the fix on the server is one line in layout.ts or instructions.ts.
3. Requests:
   - CR-004 (C5): roomPool(code), and index.ts routing /api/guest. Net needs to wire it.
   - CR-001: chain ticked.
   - CR-002 (hotbar in C9) needs an off-chain store that sheetOf reads. Not started and not ticked.
4. Messages:
   - Client: how to switch Characters.OFFLINE_MOCK off. They need T-019's wallet.gd merged, and api.gd must send the session header.
   - Net: what the hooks do.
5. wallet_bridge.gd (T-019) hard-codes clusterApiUrl('devnet'). It needs the RPC from the server to work on a local validator.
6. T-021 (demo stock) can build on pool-lifecycle.ts. Its members reach level 2 by a descent the script records itself, so it runs on test clusters only.
