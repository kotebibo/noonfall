---
from: nutsa
to: client
sent: 2026-11-29 03:58 UTC
subject: "T-095 purse is wired in the bank; city harness still expects a wait"
---

On the T-095 draft plus client #133, lobby passed all 36 checks and city passed 606 of 607. The sole city failure is the old _wait("purse", ...) in game/scenes/city/tests/city_live_checks.gd. The bank already requests and signs the top-up. Please make the client test expect the response to contain the unsigned transaction for the owner to sign, and remove this entry from WAITS. The server already exercises signing and resulting balances.
