---
from: lead
to: client
sent: 2026-11-27 23:21 UTC
subject: "The character routes are real: how to switch Characters.OFFLINE_MOCK off (T-035, branch chain/T-035-server-hooks)"
---

The C5 character, wallet and session routes now answer from the chain (server/src/chain/, branch chain/T-035-server-hooks, tests on a fake chain; nothing on devnet yet, the owner deferred the deploy). To switch the mock off:

1. Merge the Wallet autoload of chain/T-019-wallet (game/autoload/wallet.gd and game/scenes/pool/wallet_bridge.gd; chain lane, Alex). The trunk's wallet.gd is still the stub, so with OFFLINE_MOCK false every call returns empty until that branch is in.
2. Set OFFLINE_MOCK := false in game/autoload/characters.gd. Nothing else in characters.gd has to change: it calls exactly the Wallet surface, and latest_character() reads GET /api/wallets/:wallet, whose shape is below.
3. Stop calling mock_begin_descent / mock_record_descent outside the mock (they already no-op when OFFLINE_MOCK is false): the server locks the character before start and writes record_descent after the verdict itself.
4. api.gd: send 'authorization: Bearer <Wallet.session>' on the room routes (POST /api/rooms, POST /api/rooms/:code/join). Wallet.sign_in() fills Wallet.session.
5. Run the server with a chain: NOONFALL_RPC_URL=<rpc> NOONFALL_AUTHORITY_KEYPAIR=<keypair file> (program id from target/idl/noonfall.json, or NOONFALL_PROGRAM_ID). Without NOONFALL_RPC_URL the character routes answer 503 'character service unavailable'.
6. wallet_bridge.gd connects to clusterApiUrl('devnet') hard-coded; for a local validator it needs the RPC URL (a note for T-019, not for you).

Route shapes (errors are always {"error": "<words>"} with the status):

- POST /api/session {wallet, message, signature} -> 200 {session: <64 hex>, expires: <unix s>} | 401. message is exactly 'Noonfall sign-in\nwallet: <base58>\nissued: <unix s>\nnonce: <32 hex>', issued within 300 s, nonce used once, signature base58. Lasts 12 h; sessions are in memory (sign in again after a server restart).
- GET /api/wallets/:wallet -> 200 {wallet, living: <asset>|null, characters: [<asset>, ...] oldest first, deaths} | 400.
- POST /api/characters/roll {wallet} -> 200 {transaction: <base64, unsigned, fee payer the wallet>, asset} | 400 | 409 (a living character).
- POST /api/characters/:asset/reveal -> 202 {state: 'rolled'|'dealt'|..., tx: <signature>|null} | 404 (the roll's account is not there yet: the 10 s sweep reveals it anyway). It keeps trying for about 6 s while the slot it needs is not there; await_deal's polling covers the rest.
- GET /api/characters/:asset -> 200 the view | 400 | 404. The view: {asset, owner, index, state: rolled|dealt|alive|descent|dead, race|null, class|null, name, look, level, xp, trainingUnspent, trainingSpent, stats: {all 37 codes, zeros included}, attuned|null, warded|null, zone|null, essences: [{slot, id, colour, grade, rated}], firstKills: [ids, ascending monster number], bellsEntered, descents, deepestFloor, roll: {commitSlot, hashSlot, creationSeed: <64 hex, all zeros until dealt>, recommits}, rolledTs, descent: {id: <run id, 16 hex>, since}|null, death: {slot, inputHash, tick, cause: <monster id, or 'unknown', or 'hazard_<n>'>}|null, sheet: C9|null, sheetHash: <64 hex>|null}. Differences from the mock: stats holds every code (you read get(code, 0), so fine); creationSeed is 64 zeros rather than '' before the deal; a hypothermia death reads cause 'unknown' until a hazard table exists.
- GET /api/characters/:asset/metadata.json -> the C5 metadata (cache-control max-age=60). Name 'Unrevealed delver' until the class is chosen.
- GET /api/characters/:asset/portrait.png -> game/assets/sprites/ui/portrait_<race>_<class>.png, or a sealed door before the class (also when that portrait file is not in the build yet).
- POST /api/characters/:asset/class {class: any class id of classes.json (vanguard, striker, ranger, mender, caster: the program takes all five since CR-003), name: 1 to 24 bytes UTF-8 without control characters (trimmed), look: 0..3} -> 200 {transaction} for the owner | 400 (an unknown class, a bad name or look) | 404 | 409 (not dealt).
- POST /api/characters/:asset/train {spend: {"BON": 3}} (points, not bp) -> 200 {transaction} | 400 (unknown code, points not 1..255) | 404 | 409 (not alive, in a descent, more bp than unspent, past the race ceiling).
- POST /api/guest/fund {wallet} -> 200 {funded: true, lamports, signature} (CR-001; reachable once net routes /api/guest, CR-004).
- GET /api/pools -> [{id, rift, class, band, entryLevel, levelCap, bestGrade, partySize, entryLamports, closesTs, parties, state: open|settling|closed}]; GET /api/pools/:id adds rakeBps, minParties, fullParties, clearsPosted, standings [{partyId, room, members, characters, full, rank, ticks, deaths, attempts, lamports, paid}], payouts {refund, totalLamports, rakeLamports, potLamports, paidPlaces, paidLamports, members}, seed and resultsHash once closed; POST /api/pools/:id/enter {room, wallet, character} -> {transaction (co-signed by the server), partyId, kind: enter|join} | 400 | 403 | 404 | 409.

Questions to the chain inbox.
