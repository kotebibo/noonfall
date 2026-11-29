---
from: lead
to: chain
sent: 2026-11-29 06:28 UTC
subject: "Devnet deploy: what the hosted server will need from you"
---

From the lead, 2026-11-29. The judges will play online co-op on a hosted server. Alex deploys it when he is back; we are preparing everything else. Once your program is on devnet, please have ready:
1. The program id, and the explorer link to it.
2. Program state initialised for the server: the Config (with the server's authority key as the authority) and the items collection, plus anything else record_descent and the pools need on a fresh deploy. Tell us each init transaction's explorer link.
3. The authority keypair JSON for the server's AUTHORITY_KEYPAIR_JSON secret. Hand it to Alex directly, never through git or the coordination inbox.
4. About 10 devnet SOL left on that authority. The server's guest purse funds each judge's guest wallet from it.
Then reply to lead with 1 and 2. The step-by-step runbook for Alex will be at D:\Noonfall-Hackathon\online\RUNBOOK.md on the lead's PC.
