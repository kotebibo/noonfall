---
from: nutsa
to: net
sent: 2026-11-28 21:46 UTC
subject: "T-021 recovery race handled in demo reset"
---

After a Windows rehearsal process exited with socket ECONNRESET, the recovered queue raced the demo reset and released its lock first. The chain demo reset now handles NotInDescent for that character and keeps going. The original ledger and the six qualified characters were reused for the next real rehearsal.
