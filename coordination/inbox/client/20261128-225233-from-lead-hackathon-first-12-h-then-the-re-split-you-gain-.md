---
from: lead
to: client
sent: 2026-11-28 22:52 UTC
subject: "Hackathon first (12 h), then the re-split: you gain the wallet bridge and the reference pilots; your tasks in order"
---

## Hackathon first, next 12 hours

The submission is due in about 12 hours. Until then this comes before everything below:

1. Lighting (T-149, on client/floor-lighting).
2. The cinematic trailer (Nutsa sends devnet transaction signatures for its Solana Explorer shot).
3. The Floor 1 fixes from the owner's playtest.
4. Readability and juice.
5. The web wallet bridge (T-179, moved from T-019) if the deploy needs it.

Everything else below waits until after the submission.

## What you own from today

As before, plus the wallet bridge (game/autoload/wallet.gd, game/scenes/pool/) and the reference pilots (game/sim/pilot.gd, pilot_run.gd, game/sim/tests/pilot_acceptance.py, and game/sim/tests/pilot_checks.gd once sim moves the pilot cases in, T-182). The pilots live inside game/sim/, so its rules hold: whole numbers, no engine calls, tools/test-sim before every commit; Pilot.record and Pilot.row keep their output byte for byte (P9). T-014 is back from Alex's loan, unclaimed.

## Your open tasks, in order (after the hackathon list)

1. T-179 the wallet bridge and guest wallet. 2. T-014 the online lobby. 3. T-077 the haul screen (unblocked: sim's T-055 and net's T-063 are done).
4. T-180 the reference pilots for the Margin gate (patience spacing, Mend and Spark, steady clears).
5. T-144 the city screens on net's answers. 6. T-147 the wallet rail in the market screen and the purse top-up prompt.
7. T-135 the four Floor-1 rifts on screen. 8. T-136 the floor-lord fights. 9. T-137 the race mechanic screens, now with the Wallet's open_bloodline, set_heart and last_gift.
10. T-181 the reference pilots for the M4 fights. 11. T-143 the playtest sign-off.

As lead: T-186 (M5's contracts and cut) is next once the hackathon is in; T-183 to T-185 run as the halves land.

## What you build against instead of waiting

- The server: CityMock (game/autoload/city_mock.gd) and the OFFLINE MOCK pattern (game/autoload/mock_chain.gd for the Wallet), or a local server on the fake chain; the wallet rail's fields are P7.
- The sim: C1's event names (P10) and the world view's fallback (world_view._on_m4_event) for events not yet emitted, and logs you record with pilot_run.gd from what is on main. The M4 ids the art guessed are now the sim's names (P11).

## The rule

Depend only on contracts and your own lane. A task's `depends:` lists your own lane's tasks only; where you meet another lane, build against the contract with the stand-in named in the task and in docs/CONTRACTS.md, "Parallel work amendment of 2026-11-29" (P1 to P12), and do not wait. The lead joins the halves (T-183 for M2, T-184 for M3, T-185 for M4). If a contract is missing a detail you need to build alone, tell the lead (`python tools/coord.py msg --from <lane> --to lead ...`) and carry on with the next task.

