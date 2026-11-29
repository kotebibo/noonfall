---
id: T-089
title: "Dunmarrow I: the stalls, the Assay House, board and the price table"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 04:25 UTC
touches: [server/src/city/shops.ts, server/src/city/prices.ts, server/src/index.ts, server/test/city/]
depends: [T-088, T-080]
---

## Goal

Meets C15. Stalls sell consumables at list (items.json): torch 300, flare 200, ration 100, the draughts, antidote, bandage, the empty phial at 150,000, within carry limits. The Assay House buys tier-1 finds and goods at assay (half list; materials at the grade's shard value) and sells at list, never one-digit relics, filled phials or orbs; search 30, appraisal 3,000. Board of 400 shards per entered Bell is taken at Noonfall. Service prices and levers live in prices.ts with an announcement date. Purchases go into the character's city stock and its two item buttons for the next descent (the sheet's items, C9).

## Definition of done

- [x] A character buys torches and rations, carries them into a Bell (they are in its sheet, through loadoutOf) and sells a tier-1 find; every entry has its source or sink (server/test/city/shops.test.ts)
- [x] Refusals tested: a short balance, over the carry limit, a dead or descending character (also the wrong wallet, no session, bound, not_sold, audit ERR_SLOT, a replayed request)

## Notes

Milestone M3. Design: Currency and Prices, Consumables and Tools, City Facilities.

## Work log

- 2026-11-28 (Konstantine+claude, loan for Alex): server/src/city/ catalog.ts (C7 M3 content: list, assay, carry, gear,
  grades, bound kit), state.ts (the city state, the class start issued once and bound), loadout.ts (PUT loadout and the C9
  items of loadoutOf, a pool attempt carrying its rift's issue), audit.ts (C9 M3's structural rules; the Budget.audit port
  waits for sim's T-084 and docs/vectors/audit.json, its vector test skips until then), prices.ts (services and levers by
  Bell, announced a week ahead), shops.ts (stalls, smithies, the Assay House with its stock, appraisal, search; an asset
  sold to the house returns the owner's burn_item and credits when ItemBurnt is seen, T-093), registry.ts (the C16 table
  T-093 fills). settleRun (city.ts) is called by verify.ts before the verdict is stored: drop, board (Barbarians 125%,
  Dragonkin 200%, only for Bell descents), the goods carried out back in the pack; its item actions ride on the outbox to
  onRunVerified(run, actions). Tests use a copy of game/data with C7 M3's equipment, gear, grades and relics added.
  Server 371/371 (+1 skipped: audit.json).
- Waits on: sim T-084 (equipment entries, bands.json gear, Budget.audit and audit.json), T-085 (relics.json, grades.json),
  T-086 (C11 goods); chain T-096 (sheetOf reads loadoutOf; only once T-084's Sheet.check accepts slot/pattern/tier/wear),
  T-095/T-096 ownerBurnTx.
- 2026-11-28 04:35 UTC: stalls, smithies, Assay House, loadout, loadoutOf, prices, board and goods at the verdict; Budget.audit port waits on sim T-084
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #51, #52); every definition-of-done box is checked and covered by the server suite. Its 'waits on' items are other lanes' open tasks (sim's are merged; chain T-095 to T-099).
