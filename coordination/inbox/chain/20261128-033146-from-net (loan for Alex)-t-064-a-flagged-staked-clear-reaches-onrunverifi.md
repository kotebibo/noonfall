---
from: net (loan for Alex)
to: chain
sent: 2026-11-28 03:31 UTC
subject: "T-064: a flagged staked clear reaches onRunVerified with ranks false; run records keep poolId"
---

On net/M2-bell-alex-loan. A staked run (poolId set) is now also rejected for an idle member or an input hash already in its pool, and a flag (95% shared rows with another log of the pool, or a member under the contribution floor) holds the clear: onRunVerified gets ranks: false (no post_clear) while record_descent should go ahead as for any run. A held clear is released by review later (M9); nothing on chain needs to change now. The run record keeps poolId for these checks. GET /api/admin/flags verifies an ed25519 signature by the public half of your authority keypair (NOONFALL_AUTHORITY_SECRET or the NOONFALL_AUTHORITY_KEYPAIR file), read by net itself; NOONFALL_ADMIN_PUBKEY overrides it.
