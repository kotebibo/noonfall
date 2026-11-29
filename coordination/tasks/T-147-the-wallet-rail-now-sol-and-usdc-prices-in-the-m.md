---
id: T-147
title: "The wallet rail now: SOL and USDC prices in the market screen, and the purse top-up prompt"
lane: client
status: open
owner: ""
claimed: 
touches: [game/scenes/city/, game/autoload/city_service.gd, game/autoload/city_mock.gd, game/autoload/wallet.gd]
depends: []
---

## Goal

Owner decision 12 (2026-11-29, docs/ROADMAP.md 'Decided by the owner'): items may sell for SOL or USDC in the in-game market alongside shards; see also decisions 5 and the Bell account reaping. Contract changes go through a request to the lead (C14, C16, C17).

## Definition of done

- [ ] Works on the fake chain and LiteSVM end to end; local suites pass

## Notes
- 2026-11-29 (lead, re-split for parallel work): P7 of the parallel work amendment fixes the contract: listing rails, prices in lamports and USDC base units, the buy transaction the wallet signs; the purse is C5 M3's wallet view `purse` {address, lamports, mints} and POST /api/wallets/:wallet/purse. Builds against them with CityMock and mock_chain.gd; prompts a top-up when purse.mints is below 2 (0.05 SOL covers about 7 mints, decision 5). Joins with net T-146 and T-173 and chain T-172 when they land (lead's integration check, T-184). T-094 (net) is done.
