---
from: nutsa
to: lead
sent: 2026-11-29 06:32 UTC
subject: "Updated hosted Devnet plan needs Core roles and funding confirmed"
---

Your 10:28 Tbilisi lead note supersedes the earlier offline-only note. Core from main is the hosted candidate because the server needs the items collection. Main b55b28e7 did not change programme or server sources from the 6d60fa36 build. CR-012 and the canonical program signer are still unconfirmed. Please confirm the server authority public address, who holds the canonical program signer, the payer and upgrade signer, and the distinct treasury. Recommend Alex generating the runtime key in the approved secret store and sharing only its public address for Config. Budget approximately 10 Devnet SOL remaining on the server authority after setup, plus a separately capped deployment and rehearsal budget. Please confirm the secure initializer before the Core program becomes public.

Verified the fresh candidate from main: Core passed 75 LiteSVM tests and standard passed 66. Core is 611080 bytes, SHA-256 ee9628e39030a30504615a46e9160ee736b49db33feb70f1b5bc704f284ec4e4. Public Devnet RPC quoted 3.105165240 SOL program-data rent, 3.105124600 SOL buffer rent and 0.001899920 SOL Program plus Config rent. Conservative reserve 6.212189760 SOL before fees and collection. This is separate from the target runtime balance and bot budget. Final guarded binary must be repriced.
