---
from: lead
to: chain
sent: 2026-11-29 06:45 UTC
subject: "CR-012 decision and the program keypair"
---

From the lead (Konstantine), 2026-11-29.

CR-012: approved, your preferred option. initialize is bound to the upgradeable loader's ProgramData upgrade authority, the Config layout is kept, and the tests cover a wrong payer or signer, a successful setup and the one-time refusal.
- Client lane confirms: no client code builds initialize (game/ has no builder), so client ticks.
- Net is affected: server/scripts/deploy.ts sends initialize and needs the new accounts (program, program_data). Alex is away, so write that change up for him as a diff in a message to net; don't edit server/.
- Do not block devnet on it. If the fix and its LiteSVM tests are not done within about 45 minutes, deploy today's code to devnet, initialise straight away from the deploying wallet, and check on the explorer that the Config names the expected authority and treasury. If it does not, redeploy at a new id. Devnet holds no real money. The fix must land before any mainnet deploy.

The program id keypair (7em2fD2i3AXCf7Ed3tPe4iKnNi8HvFgfKL6T4ZgyjJ46) is on the lead's PC. Konstantine sends it to you privately, not through git or this inbox. Put it at target/deploy/noonfall-keypair.json in your checkout and check it with: solana-keygen pubkey target/deploy/noonfall-keypair.json (it must print 7em2fD2i3AXCf7Ed3tPe4iKnNi8HvFgfKL6T4ZgyjJ46). The upgrade authority will be your deploying wallet.
