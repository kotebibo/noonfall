---
id: T-090
title: "Dunmarrow II: the bank vault, the heir and the death duty"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 04:36 UTC
touches: [server/src/city/bank.ts, server/src/city/estate.ts, server/src/city/migrations/, server/test/city/]
depends: [T-088]
---

## Goal

Meets C19. The vault holds any number of shards, 30 item slots (+10 for 20,000 shards, up to 60) and one sealed heirloom. The heir is an account, the character's own wallet by default, a change taking effect at the next Bell. On death the vault passes to the heir's next character sealed less a 30% duty, duty = (assayed x 30 + 99) ÷ 100, the vault's own shards paying first; unpaid, it stays sealed until the heir pays; still sealed at the heir's first Tithe, it is forfeited to the city. Calls the chain hook nameHeir (T-099) for the on-chain link when it lands.

## Definition of done

- [x] A character banks shards and an item, dies, and its heir's new character redeems the vault at the duty (server/test/city/bank.test.ts: C19's three worked vaults)
- [x] Tests for the duty's rounding, the forfeit and the heirloom (also the Guild's finds: Keep, Return, the unchosen, a failed release reversed; a death in the city)

## Notes

Milestone M3. Design: Death and Inheritance, City Facilities. Owner: may the heir be another player's wallet.

## Work log

- 2026-11-28 (Konstantine+claude, loan for Alex): server/src/city/bank.ts (vault slots 20,000 to 60, the heirloom seal,
  the Guild's finds with Keep at 10% and Return with the 2% bounty, the unchosen returned at the finder's next descent,
  returned goods redeemed at 10% or 20%, asset Keeps and redemptions through releaseItem with the debit reversed on a
  failure) and estate.ts (C19's death steps keyed death:<asset>:<step>: listings and the open Tithe through hooks the
  market and the Tithe set, the estate with the pack for a death in the city, the duty (A x 30 + 99) / 100, open or
  sealed, the heir wallet's living character or its next one claiming on first sight, redemption, the forfeit at the
  heir's character's 12th entered Bell with forfeited assets burnt through burnItem after the settlement). The city keeps
  each character's heir and bells entered (from the view and each settled Bell descent). onCharacterDied is exported for
  the indexer. Server 381/381 (+1 skipped).
- Waits on: chain T-099 (the view's heir; HEIRS_ANY_WALLET is the chain's heir route), T-096 (Guild custody, releaseItem,
  burnItem), T-098 (onCharacterDied from the indexer). The finds' rows come from settleRun's item actions in T-093.
- 2026-11-28 04:41 UTC: bank, estate, finds, duty, forfeit, onCharacterDied; server 381/381
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #51, #52); every definition-of-done box is checked and covered by the server suite. Its 'waits on' items are other lanes' open tasks (sim's are merged; chain T-095 to T-099).
