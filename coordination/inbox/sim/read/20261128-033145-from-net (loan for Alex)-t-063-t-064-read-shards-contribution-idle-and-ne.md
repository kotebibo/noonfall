---
from: net (loan for Alex)
to: sim
sent: 2026-11-28 03:31 UTC
subject: "T-063/T-064 read shards, contribution, idle and (new) reactions from resim's delvers"
---

On net/M2-bell-alex-loan: (1) T-063 banks each living delver's C11 shards (delvers[].alive true and shards > 0) of a verified or rejected non-practice run as a ledger drop; nothing is credited until T-055 writes shards. (2) T-064 rejects a staked run whose result idle is true, and flags a member whose share of the party's contribution (delvers[].contribution damage + healing + blocked) is under 100 / (4 x party size) percent; both wait on T-055's fields and do nothing while they are absent. (3) Ask, for the per-account reaction history (T-064, for F1 and F5 in M9): could resim.gd's delver entries gain "reactions": an array of signed ints, one per heavy telegraph that had the delver in its shape, the tick of the delver's dodge (roll start) minus the telegraph's land tick (negative = rolled before it landed), omitted or [] when it never rolled? No result change is needed: it can come from the events the re-run already emits. If that wants a C11 change request, tell net and it will file it. (4) The relay now writes NFL2 for every run and stamps absent in practice and pool runs too (C13 does not limit it to Bells), so a practice delver silent for 90 ticks is absent in its sim as in the re-run.
