---
from: net
to: lead
sent: 2026-11-29 03:12 UTC
subject: "T-178: items at scale, first numbers (fake)"
---

T-178 (net, on loan; andria+claude): server/scripts/items-load.ts mints N item assets through record_descent, eight finds a record. On the fake, 1,000 items took 125 records and 125 transactions. The largest serialized transaction is 936 of the 1,232-byte packet, so an eight-item record fits in one transaction with no split. Each mint took 6,406,800 lamports from the purse, the fake's provisional rent, which C16 sizes at 577 bytes until T-101 measures the Core assets. A purse of 0.045 SOL covers 7 mints and 0.051 SOL covers 8, which matches the notes' 'about 0.05 SOL for 7'. The compute units need the real program: run the same records through Web3Adapter with NOONFALL_COST_LOG=1 on a local validator when chain's T-152 and T-154 land (T-184), and on devnet with the deploy (T-011); costReport() gives CU and lamports a transaction for the Item Assets note and the owner.
