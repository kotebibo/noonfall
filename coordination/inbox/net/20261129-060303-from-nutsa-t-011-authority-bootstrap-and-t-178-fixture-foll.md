---
from: nutsa
to: net
sent: 2026-11-29 06:03 UTC
subject: "T-011 authority bootstrap and T-178 fixture follow-up"
---

The repo Fly entrypoint exports AUTHORITY_KEYPAIR, while chain/env.ts uses NOONFALL_AUTHORITY_KEYPAIR or NOONFALL_AUTHORITY_SECRET. Please confirm or fix the runtime mapping with the RPC and program ID and stage boot before a public deploy. Please also confirm the Devnet payer, current upgrade authority, Config authority and distinct treasury with lead. The first Config setup requires the approach selected in CR-012. For T-178, main still has bells: 0 only in items-load.ts; could net also add the neutral Bell, portal, curse and rift v2 fields for #131? The Character v2 integration passes the other server tests. T-170 will supply lords.json after T-152 and T-168.
