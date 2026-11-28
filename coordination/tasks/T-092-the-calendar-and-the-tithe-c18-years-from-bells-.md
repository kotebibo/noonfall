---
id: T-092
title: "The calendar and the Tithe (C18): years from Bells entered, the due Bell, grace, condemnation and the race rates"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 04:54 UTC
touches: [server/src/city/tithe.ts, server/src/city/migrations/, server/test/city/]
depends: [T-088, T-079]
---

## Goal

Meets C18. The Tithe falls due at every 12th entered Bell (bells_entered on chain): the base for year y is 60,000 + 30,000 x (y − 1), capped at 300,000, times the race rate (Humans 80, Barbarians 120, Dwarves 100 or 90 as a registered smith, Beastfolk 100 with 2 deferrals, Elves 100 with 3, Dragonkin none). It is paid whole from earned shards at the Tithe desk; grace is two Bells with 10% each, and every earned shard goes to the debt at each grace Noonfall; still open, the character is condemned before the next Bell through the chain hook condemn (T-098), with the vault paying first (T-090). The character view shows the amount, the due Bell and any grace from its first Bell.

## Definition of done

- [x] A test character reaches its 12th Bell and pays; another fails grace and is condemned on chain with the Tithe as its cause (server/test/city/tithe.test.ts against the condemn hook; on devnet once chain T-098 lands)
- [x] Race rates and deferrals tested; G7 test_tithe_sources passes

## Notes

Milestone M3. Design: The Tithe and the six race notes. Owner: the condemnation policy (permadeath by tax).

## Work log

- 2026-11-28 (Konstantine+claude, loan for Alex): server/src/city/tithe.ts: titheFor (G7), the calendar from the city's
  bells entered (the chain view's count, then each settled Bell descent), the due year at the 12y-th Noonfall in settleRun
  after drop and board (the dead of that descent owe nothing), payment whole from earned shards keyed tithe:<asset>:<year>,
  grace with its 10% and 20%, POST tithe/pay and tithe/defer, deferrals by race (a deferred year paid with the next as one
  entry), Dragonkin recorded with 0, record_tithe sent after the settlement and retried on the city's sweep, the end of
  grace barred from Bells (409 tithe on POST /api/rooms and join) while TITHE_CONDEMN is off and condemned through the
  condemn hook when it is on (the estate then settles with cause tithe), and the open Tithe taken from an estate (earned,
  then marked, then goods at assay, highest first). GET tithe is C18's view (plus barred and deferring). Server 395/395.
- Choice to confirm with the lead: deferring year y + 1 while T(y) is carried pays T(y) alone at that Noonfall only when
  earned shards cover it; otherwise the deferral lapses and both fall due together, so the chain's tithe_year never runs
  ahead of an unpaid year (the program's condemnation check reads tithe_year).
- Waits on: chain T-098 (recordTithe, condemn, the view's titheYear).
- 2026-11-28 04:58 UTC: calendar, due, pay, grace, deferral, bar, condemn switch, estate collection; server 395/395
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #51, #52); every definition-of-done box is checked and covered by the server suite. Its 'waits on' items are other lanes' open tasks (sim's are merged; chain T-095 to T-099).
- Review sweep (lead): the deferral choice above stands as built until the lead rules on it (recorded in the lead log).
