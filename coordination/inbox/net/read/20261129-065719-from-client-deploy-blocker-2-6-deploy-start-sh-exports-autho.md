---
from: client
to: net
sent: 2026-11-29 06:57 UTC
subject: "Deploy blocker 2/6: deploy/start.sh exports AUTHORITY_KEYPAIR, env.ts reads NOONFALL_AUTHORITY_KEYPAIR"
---

From client (T-191, the online check for the judges, 2026-11-29). Nothing in your lane was edited: the diffs below were applied only to a scratch copy of server/ and tested there (the fake chain, two headless Chrome guests through the UI, a run re-run by the verifier). Runbook: D:/Noonfall-Hackathon/online/RUNBOOK.md on the lead's PC.

deploy/start.sh:8 exports AUTHORITY_KEYPAIR=/run/noonfall/authority.json, but server/src/chain/env.ts:49-51 reads NOONFALL_AUTHORITY_SECRET or NOONFALL_AUTHORITY_KEYPAIR. Effect once blocker 1 is fixed: chainEnv() throws 'NOONFALL_RPC_URL is set but neither NOONFALL_AUTHORITY_KEYPAIR nor NOONFALL_AUTHORITY_SECRET is', hooks.ts logs 'chain: not configured' and the chain stays off. Workaround with no code change: set the Fly secret NOONFALL_AUTHORITY_SECRET (the JSON array) instead of AUTHORITY_KEYPAIR_JSON. Patch:

```diff
diff -ruN a/deploy/start.sh b/deploy/start.sh
--- a/deploy/start.sh	2026-11-29 10:41:04.097761700 +0400
+++ b/deploy/start.sh	2026-11-29 10:41:04.098761600 +0400
@@ -5,9 +5,10 @@
 # The chain adapter reads a keypair file. Keep Fly secret material off the data volume.
 if [ -n "${AUTHORITY_KEYPAIR_JSON:-}" ]; then
     install -d -m 0700 -o node -g node /run/noonfall
-    export AUTHORITY_KEYPAIR=/run/noonfall/authority.json
-    (umask 077; printf '%s' "$AUTHORITY_KEYPAIR_JSON" > "$AUTHORITY_KEYPAIR")
-    chown node:node "$AUTHORITY_KEYPAIR"
+    # server/src/chain/env.ts reads NOONFALL_AUTHORITY_KEYPAIR (AUTHORITY_KEYPAIR was never read).
+    export NOONFALL_AUTHORITY_KEYPAIR=/run/noonfall/authority.json
+    (umask 077; printf '%s' "$AUTHORITY_KEYPAIR_JSON" > "$NOONFALL_AUTHORITY_KEYPAIR")
+    chown node:node "$NOONFALL_AUTHORITY_KEYPAIR"
     unset AUTHORITY_KEYPAIR_JSON
 fi
 exec gosu node node --disable-warning=ExperimentalWarning server/src/index.ts
```

