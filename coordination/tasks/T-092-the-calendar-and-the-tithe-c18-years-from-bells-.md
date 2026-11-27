---
id: T-092
title: "The calendar and the Tithe (C18): years from Bells entered, the due Bell, grace, condemnation and the race rates"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/city/tithe.ts, server/src/city/migrations/, server/test/city/]
depends: [T-088, T-079]
---

## Goal

Meets C18. The Tithe falls due at every 12th entered Bell (bells_entered on chain): the base for year y is 60,000 + 30,000 x (y − 1), capped at 300,000, times the race rate (Humans 80, Barbarians 120, Dwarves 100 or 90 as a registered smith, Beastfolk 100 with 2 deferrals, Elves 100 with 3, Dragonkin none). It is paid whole from earned shards at the Tithe desk; grace is two Bells with 10% each, and every earned shard goes to the debt at each grace Noonfall; still open, the character is condemned before the next Bell through the chain hook condemn (T-098), with the vault paying first (T-090). The character view shows the amount, the due Bell and any grace from its first Bell.

## Definition of done

- [ ] A test character reaches its 12th Bell and pays; another fails grace and is condemned on chain with the Tithe as its cause
- [ ] Race rates and deferrals tested; G7 test_tithe_sources passes

## Notes

Milestone M3. Design: The Tithe and the six race notes. Owner: the condemnation policy (permadeath by tax).
