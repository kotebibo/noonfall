---
id: T-035
title: "Server chain hooks for characters: devnet deploy, sessions, the character view, transactions, the reveal crank, the descent calls"
lane: chain
status: open
owner: ""
claimed: 
touches: [server/src/chain/, server/test/chain/, server/scripts/]
depends: [T-031]
---

## Goal

Meets C5 (the chain routes and the hooks seam), C9 (sheetOf) and C10. Devnet deploy with a committed IDL. In server/src/chain/: sessions (the sign-in text, 12 hours), the /api/wallets and /api/characters routes, the metadata JSON and the portrait route, unsigned transactions for roll, class, train and pool entry, the reveal crank with its 10-second sweep and recommit, checkCharacter, beginDescent (returns the sheets read after the lock), onRunVerified (post_clear first when the run ranks, then record_descent per delver) and onRunVoid. Also a one-time guest-wallet funding route, which needs a C5 request before it is added. Plan - Nutsa P2 (hours 5 to 6), P3 and P4.

## Definition of done

- [ ] On devnet a script rolls, the server reveals within 10 seconds, the script chooses a class, trains, begins and records a descent, and each step's character view matches the account; the server chain tests pass with a fake chain

## Notes

