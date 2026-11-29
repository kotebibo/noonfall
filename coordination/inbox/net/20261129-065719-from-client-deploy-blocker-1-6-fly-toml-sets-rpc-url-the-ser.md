---
from: client
to: net
sent: 2026-11-29 06:57 UTC
subject: "Deploy blocker 1/6: fly.toml sets RPC_URL, the server reads NOONFALL_RPC_URL (and has no TRUST_PROXY)"
---

From client (T-191, the online check for the judges, 2026-11-29). Nothing in your lane was edited: the diffs below were applied only to a scratch copy of server/ and tested there (the fake chain, two headless Chrome guests through the UI, a run re-run by the verifier). Runbook: D:/Noonfall-Hackathon/online/RUNBOOK.md on the lead's PC.

fly.toml [env] line 9 sets RPC_URL, but server/src/chain/env.ts:43 reads NOONFALL_RPC_URL. Effect: the hosted server boots with no chain, so every /api/wallets, /api/characters, /api/guest/fund and room route answers 503 'character service unavailable: no chain is configured (set NOONFALL_RPC_URL)' (seen locally with plain `pnpm server`). The same diff also: gives NOONFALL_PROGRAM_ID (the final image has no target/idl/, so idlProgramId() at env.ts:29 throws ENOENT and the chain stays off); sets TRUST_PROXY=1 (behind Fly's proxy every client is the proxy's address, so the guest purse's 3-an-hour limit at routes.ts:136 and the room limit are shared by every judge); and moves to performance-2x 4 GB with VERIFY_WORKERS=1 (measured: a 2-player 5,400-tick descent verified in 3.2 s; one dedicated core keeps up with about 10 concurrent 5-player rooms; shared CPUs throttle the verifier's bursts into the relay). Use the program id Nutsa actually deploys.

```diff
diff -ruN a/fly.toml b/fly.toml
--- a/fly.toml	2026-11-29 10:41:04.093673900 +0400
+++ b/fly.toml	2026-11-29 10:41:04.095183000 +0400
@@ -6,9 +6,15 @@
 [env]
   PORT = "8787"
   DATA_DIR = "/data"
-  RPC_URL = "https://api.devnet.solana.com"
-  # One persistent headless verifier per core (T-061); each is a Godot process of about 150 MB.
-  VERIFY_WORKERS = "2"
+  # The names server/src/chain/env.ts reads (RPC_URL was never read: the chain stayed off).
+  NOONFALL_RPC_URL = "https://api.devnet.solana.com"
+  # The image has no target/idl/, so the program id is given (Nutsa's devnet deploy).
+  NOONFALL_PROGRAM_ID = "7em2fD2i3AXCf7Ed3tPe4iKnNi8HvFgfKL6T4ZgyjJ46"
+  # Behind Fly's proxy: the guest purse and room limits count the client, not the proxy.
+  TRUST_PROXY = "1"
+  # One persistent headless verifier (T-061), a Godot process of about 150 MB; the other core
+  # keeps the relay's 30 ticks a second.
+  VERIFY_WORKERS = "1"
 
 [[mounts]]
   source = "noonfall_data"
@@ -30,5 +36,5 @@
     path = "/api/health"
 
 [[vm]]
-  size = "shared-cpu-2x"
-  memory = "1gb"
+  size = "performance-2x"
+  memory = "4gb"
```

