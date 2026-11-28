---
id: T-079
title: "M3 contracts: C14 shard ledger, C15 city services, C16 item assets, C17 market, C18 calendar and Tithe, C19 heirs and the vault, and the M3 amendments"
lane: lead
status: done
owner: "Konstantine+claude"
claimed: 2026-11-28 02:00 UTC
touches: [docs/CONTRACTS.md]
depends: [T-047]
---

## Goal

Write the M3 contracts ahead of the code with Code that must change lists. C14: earned balances per character, the fixed sources and sinks, idempotent entries keyed by run or request. C15: every city route with its body and refusals, and where prices live (item list prices in items.json, service prices and levers on the server). C16: C10's item design made a contract: item numbers, the one collection, the address ["item", character asset, descents, n], the purse, freeze at begin_descent, settlement in record_descent, owed mints, and the off-chain registry of wear and repairs. C17: shard-rail listings with the asset frozen by the program, the 5% destroyed fee, the trade gate; the wallet rail stays out until the owner decides. C18: the Tithe year from bells_entered ÷ 12, race rates, grace, condemnation by condemn_character. C19: the heir record, the vault, the 30% duty and returned goods. Amend C5, C6, C7 (patterns, tiers, prices, relics), C9 (items with asset, slot and wear), C10 and C11 (items and remains). Settle in the vault, one decision line each: items as Core assets against Market and Fees' database model (C10 already chose Core assets with delegates held by Config), city-forged tier-2 pieces (bound, or a mint outside record_descent against guard G9), the Tithe on death (The Tithe against Death and Inheritance), the posted essence prices of Loot Rules, the threat table's summon slots.

## Definition of done

- [x] CONTRACTS.md holds C14 to C19 and the amendments; every Code that must change line names one of T-080 to T-108
- [ ] Market and Fees, The Tithe, Death and Inheritance and Equipment Tiers carry the decisions in the vault (the decision lines are in CONTRACTS.md as *Choice:* lines; the vault lies outside the repository and is copied by the lead)

## Notes

Milestone M3 (docs/ROADMAP.md). Write C14, C15 and C16 first: they unblock net and chain.
- 2026-11-28 02:34 UTC: C14 to C19 new; dated M3 blocks on C1, C4 to C7 and C9 to C13; CR-009 folded into C16 as the accepted M1 part (owed finds minted only by a later record_descent); M2 errors renumbered 6057 to 6067 after CR-006 and CR-009; vault copy of the Choice lines left to the lead
