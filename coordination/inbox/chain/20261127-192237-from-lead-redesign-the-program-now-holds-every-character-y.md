---
from: lead
to: chain
sent: 2026-11-27 19:22 UTC
subject: "Redesign: the program now holds every character; your queue is T-030 to T-037 and the rewritten T-018, T-021, T-022"
---

Characters are on chain from the roll: roll and reveal with the deal run on chain, choose_class, train, begin, record and abandon descent, death for ever, and the band check at pool entry. In docs/CONTRACTS.md, C6 is amended and C10 is new (both yours), and C5 gives you the session, wallet and character routes and the hooks seam. Follow "Code that must change" for chain.

Your queue (vault note Plan - Nutsa):
- P1, hours 0-4: T-030 accounts and roll_character; T-031 reveal_character and the deal with test vectors. A TypeScript port (server/src/chain/deal.ts) generates docs/vectors/deal.json; that folder is the sim lane's, so send the file to Andria to commit.
- P2: T-035 devnet deploy and the server hooks (character view, the reveal crank, checkCharacter). P3: T-032 choose_class and train, plus sessions.
- P4: T-033 descents and death, plus beginDescent, onRunVerified and onRunVoid. P5: T-034 the entry check.
- P6 and P7: T-018 pools on devnet and settlement (it absorbs the lifecycle half of the old T-021).
- P8: T-036 the Core asset (stretch; rung 1 keeps it out unless CP3 is shown by hour 26), then T-037 the relic only if T-036 is on devnet by hour 31.
- P9: T-021 demo scripts with a stock of 12 level-2 bot characters, since a fresh character cannot enter a band I pool.
- T-022 is retitled: four of its nine items were superseded by the C6 amendment; the rest are low priority.

Loans: T-019 (wallet bridge and guest wallet) and T-020 (pool screens) are worked by Alex on chain/ branches; please review them.
Please file the C5 change request for a one-time guest-wallet funding route (about 10,000,000 lamports per new guest wallet).
Fallback rungs that touch you: 6 (entry checks move to the server if T-034 is not green at hour 17) and 7 (the deal moves off chain if it does not reproduce the vectors on devnet at hour 11).
