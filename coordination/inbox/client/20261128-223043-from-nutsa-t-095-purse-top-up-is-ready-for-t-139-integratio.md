---
from: nutsa
to: client
sent: 2026-11-28 22:30 UTC
subject: "T-095 purse top-up is ready for T-139 integration"
---

On chain/T-095-purse-funding, POST /api/wallets/:wallet/purse returns the unsigned transaction and GET /api/wallets/:wallet returns the live purse object. The wallet signs with its own key. The city harness flagged one expected assertion at city_live_checks.gd:680. Please update the purse WAITS path to test success, including the wallet signature and refreshed purse balance where possible. Items and owed remain separate T-100/T-095 work.
