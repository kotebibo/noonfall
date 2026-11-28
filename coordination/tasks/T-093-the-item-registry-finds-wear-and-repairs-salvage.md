---
id: T-093
title: "The item registry: finds, wear and repairs, salvage and owed mints"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 04:41 UTC
touches: [server/src/city/items.ts, server/src/city/forge.ts, server/src/city/migrations/, server/test/city/]
depends: [T-060, T-086]
---

## Goal

Meets C16 (its off-chain half). Every mintable find in a verified C11 result gets a registry row keyed by its asset address (pattern, tier, number, wear, repairs, origin); tier-1 finds are sold to the city on return. Repair at a forge between Bells costs missing points x list ÷ (2 x maximum), rounded up, at most 3 repairs (Barbarians 125%); relics are mended at the Assay House; a final break or a salvage (one material per two units) asks the chain to burn the asset. A find whose holder's purse cannot pay the rent stays owed and mints when the purse is funded.

## Definition of done

- [x] A Rimehollow relic goes from result.json to a registry row to a minted asset; a repair and a final break work, and the break burns (server/test/city/items.test.ts, against C11 M3's shapes; a real result waits on sim T-085/T-086)
- [x] The wear read from C11 matches the sim's counters (the registry takes C11 `wear` per item with a history row; re-check on a real log once T-086 lands)

## Notes

Milestone M3. Design: Wear and Repair, Item Assets, Equipment Tiers.

## Work log

- 2026-11-28 (Konstantine+claude, loan for Alex): server/src/city/items.ts (C11 M3's table into registry rows and each
  delver's ItemOut actions: mint or owe a find, a tier-1 find into the pack, thaw, guild for the finder or for the heir
  after a death in a sealed rift, burn when lost or at the final break; owed finds minted as action 6 once purseLamports
  can pay, at most eight mints a record; ItemRef and names by C16; onItemEvent rekeys a find to its address on ItemMinted
  or ItemOwed and credits an Assay House sale or a salvage on ItemBurnt), forge.ts (repair at missing x list / (2 x max)
  with the Barbarian modifier and the repair_share lever, the relic mend with assay, three repairs at most, salvage into
  the tier's material; an asset's salvage is the owner's burn), the relay's relic_pick stamp (C13 M3: kind 4 after a
  warden_roll whose relic draw is below 33, only for a rift whose rifts.json lists `relics`, mask from the registry, 0 in
  M3), nfl.ts and game/net/protocol.gd accept kind 4. settleRun is async now (it reads purses first). Server 388/388
  (+1 skipped), sim 1,931 checks passed.
- Waits on: sim T-085 (relics.json, rifts.json relics, Sim and nfl.gd accepting kind 4), T-086 (C11 M3 items and goods);
  chain T-095/T-096 (ItemOut in record_descent, the events from the indexer, purseLamports, ownerBurnTx).
- 2026-11-28 04:54 UTC: registry, item actions, owed mints, repairs, salvage, onItemEvent, relic_pick; server 388/388, sim passed
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #51, #52); every definition-of-done box is checked and covered by the server suite. Its 'waits on' items are other lanes' open tasks (sim's are merged; chain T-095 to T-099).
