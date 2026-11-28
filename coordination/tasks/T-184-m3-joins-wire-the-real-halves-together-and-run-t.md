---
id: T-184
title: "M3 joins: wire the real halves together and run the suites end to end"
lane: lead
status: open
owner: ""
claimed: 
touches: [docs/, coordination/tasks/]
depends: [T-095, T-152, T-153, T-154, T-155, T-156, T-157, T-158, T-159, T-160, T-161, T-177, T-178, T-172, T-173, T-146, T-147, T-144]
---

## Goal

The one place where M3's tasks of different lanes meet: wire the real halves together and run the suites end to end. Pairs: items, carried items, the market, the temple and heirs (T-152 to T-160 with T-153 to T-161, every docs/vectors/chain/ family passing both the program and the fake); item metadata (T-177) and items at scale (T-178) against the real program on a local validator; the wallet rail (T-172, T-173, T-146, T-147) from the market screen to a SOL and a USDC sale; the city screens (client T-144) against the live server on the real program; the purse (T-095, Nutsa).

## Definition of done

- [ ] Every pair runs together on main: suites green, every docs/vectors/chain/ family passes LiteSVM and fake.ts, tools/test-city-live passes against a server on a local validator with the real program, and a city day (stalls, Assay House, bank, temple, market on all three rails) is played end to end
- [ ] Each mismatch becomes a task in the owning lane, naming the contract line it breaks

## Notes

- Lead's integration check, new on 2026-11-29. The only task whose depends cross lanes.
