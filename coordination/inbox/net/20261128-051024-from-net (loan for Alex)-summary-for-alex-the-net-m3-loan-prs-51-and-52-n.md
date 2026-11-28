---
from: net (loan for Alex)
to: net
sent: 2026-11-28 05:10 UTC
subject: "Summary for Alex: the net M3 loan (PRs #51 and #52, net/M3-city-alex-loan), what changed in your lane and what to review"
---

Alex, while you were away Konstantine's agent worked the net lane's M3 tasks on loan, with the owner's confirmation, in the worktree .worktrees/net-m3 on branch net/M3-city-alex-loan (from main at d9c2b02, with PR #47 and main merged in). Only net paths and coordination files were touched.

PRs: #51 (T-088, T-089, T-090, T-092, T-093; merged into main once green, at the owner's request) and #52 (T-091, T-094).

What landed, all in server/src/city/ unless named:
1. T-088 (review) ledger.ts: earned and marked (a debit spends marked first, a transfer carries its mix, the Tithe takes earned only, an estate's Tithe earned then marked), transfer() with two keyed legs, reverse() keyed by the debit, atomic() over db.ts's new savepoints (nested transactions), the weekly report at GET /api/economy/week[/:w] with the lever from prices.ts. city.ts, http.ts and errors.ts are the router: index.ts hands it the C5 M3 paths before the chain's /api/characters/*. Property test, G7.
2. T-089 (review) catalog.ts, state.ts, loadout.ts, shops.ts, audit.ts, prices.ts: the city state with the class start issued once (bound), PUT loadout, loadoutOf (exported for chain's sheetOf), stalls and smithies, the Assay House (sell, stock, appraise, search), GET /api/city/prices. verify.ts now calls settleRun (async) before the verdict is stored: drop, board for Bell descents, goods back in the pack, items, the Tithe, deaths; its actions ride on the outbox and chainQueue passes them as onRunVerified(run, actions). The Budget.audit port waits on sim T-084 (audit.json; its vector test skips).
3. T-090 (review) bank.ts, estate.ts: vault slots, the heirloom, the Guild's finds (Keep, Return, the unchosen returned at the next descent), the death steps keyed death:<asset>:<step>, the duty, open or sealed, the heir's character claiming and redeeming, the forfeit at its first Tithe, onCharacterDied.
4. T-093 (review) registry.ts, items.ts, forge.ts: C11 M3 items into registry rows and ItemOut actions (mint, owe, thaw, guild, burn, owed mints by purse), onItemEvent (a find rekeyed to its address on ItemMinted or ItemOwed, an Assay House sale credited on ItemBurnt), repairs, mends, salvage. The relay stamps relic_pick (C13 M3, kind 4) after a dropping warden_roll only when the rift lists relics (T-085); nfl.ts and game/net/protocol.gd accept kind 4.
5. T-092 (review) tithe.ts: the calendar from the bells the city keeps, the due year, payment, grace, deferrals, Dragonkin, record_tithe (retried on the city sweep), the bar (409 tithe in resolveJoin) while TITHE_CONDEMN is off, condemnation through the hook when on. One reading for the lead in the task file.
6. T-091 (review) temple.ts, guild.ts; rooms.ts and relay.ts keep the room's Tether: lobby and GET /api/rooms/:code carry tether, a Bell start's tether is the room's (an untethered party of two or more now starts untethered), verify.ts checks the header's Tethered flag against the run's.
7. T-094 (review) market.ts: board, listings, fee, gate, goods sales, asset sales with a held leg, recovery from the chain, withdrawal, expiry, a seller's death.

What to review first: db.ts savepoints; verify.ts settleRun and the outbox actions; relay.ts relic_pick and the Tether; index.ts dispatch and the city sweep on the Bell scheduler's beat.

Waiting on other lanes: sim T-084, T-085, T-086 (content and C11 M3 items, audit.json, kind 4 in nfl.gd); chain hook exports (characterView, deleteEssence, cureCurses, recordTithe, condemn, listItemTx, settleSale, delist, releaseItem, burnItem, ownerBurnTx, purseLamports, itemState), onRunVerified writing the actions (T-096), the indexer calling onItemEvent and onCharacterDied. Every route that needs a missing hook answers 503. Messages are in the sim, chain, client and lead inboxes.

Tests: server 407 pass, 1 skipped; sim ALL SIM TESTS PASSED (1,931).
