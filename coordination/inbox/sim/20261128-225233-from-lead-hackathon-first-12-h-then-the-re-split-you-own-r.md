---
from: lead
to: sim
sent: 2026-11-28 22:52 UTC
subject: "Hackathon first (12 h), then the re-split: you own rules and content; your tasks in order"
---

## Hackathon first, next 12 hours

The submission is due in about 12 hours. Until then this comes before everything below:

1. C11 as amended: idle never counts the spoils window (lead's message of 2026-11-28 22:04), so staked pools pay out. A SIM_VERSION bump with its two tests.
2. Boss radii and reaches for the remaining bosses from the client's footprint table (client's message of 2026-11-28 18:44, T-140), Floor 1 and Floor 2 bosses first.
3. A roll pressed mid-swing is buffered, and rations get an item button.
4. A floor lord waking (T-120 to T-122) only if it is nearly done, for the trailer.

Floor 1 difficulty waits for the owner's playtest. Everything else below waits until after the submission.

## What you own from today

game/sim/, game/data/, docs/vectors/ (except docs/vectors/chain/, the program's vectors), tools/test-sim.cmd and .sh, tools/test-margin.sh. The Margin gate (margin_clear.gd, margin_gate.gd) stays yours. Not yours any more: the reference pilots game/sim/pilot.gd, pilot_run.gd, game/sim/tests/pilot_acceptance.py and the coming pilot_checks.gd, which are the client's, so pilot and bot work leaves you (T-142 is client T-180; the pilot boxes of T-115, T-117 and T-122 are client T-181). Check any file with `python tools/coord.py owner <path>`.

## Your open tasks, in order (after the hackathon list)

1. T-182 three small hand-overs: unique field numbers (forsworn 5, lodestone_pull 6, dark 7; P6), which unblock Nutsa's T-066; run_all.gd's pilot cases moved into game/sim/tests/pilot_checks.gd for the client; the anvil and font `device` events.
2. T-115 Sanguine Bastion: `break` with needed and broken, also for a failed Oath (P10).
3. T-119 Grusk: the Rimefox spawns, boss_state thawing and cold.
4. T-111 the absorb hold: CR-010's text is the target now (P8); nothing to wait for.
5. T-123 Barbarians. 6. T-124 Beastfolk and deal.gd v2. 7. T-125 Dragonkin. 8. T-116 Duke Veyran. 9. T-120 the war camp. 10. T-122 Morrowgrim and Old Hollowmaw.
11. T-010 and 12. T-056: the gate is yours and on main; re-run tools/test-margin.sh when the client's pilots (T-180) land.
13. T-126 the band I Margin Rule with M4.

## What you build against instead of waiting

- The pilots: Pilot.decide as it is on main, through the frozen surface of P9 (Pilot.record and Pilot.row never change output).
- Chain and server: your seams are the sheet (C9) and the result (C11). The Bloodline account is chain's T-162 and sheetOf net's T-163; you read only `blood`.
- deal.gd v2: C10 M4 with your own cases; chain writes docs/vectors/chain/deal_v2.json (P5) and all three ports meet at T-185.
- The client draws from C1's event names and its fallback; name the M4 kinds with the ids P11 lists (the art already uses them).

## The rule

Depend only on contracts and your own lane. A task's `depends:` lists your own lane's tasks only; where you meet another lane, build against the contract with the stand-in named in the task and in docs/CONTRACTS.md, "Parallel work amendment of 2026-11-29" (P1 to P12), and do not wait. The lead joins the halves (T-183 for M2, T-184 for M3, T-185 for M4). If a contract is missing a detail you need to build alone, tell the lead (`python tools/coord.py msg --from <lane> --to lead ...`) and carry on with the next task.

