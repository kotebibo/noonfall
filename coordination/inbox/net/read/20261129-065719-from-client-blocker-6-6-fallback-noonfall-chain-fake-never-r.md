---
from: client
to: net
sent: 2026-11-29 06:57 UTC
subject: "Blocker 6/6 (fallback): NOONFALL_CHAIN=fake never reached main"
---

From client (T-191, the online check for the judges, 2026-11-29). Nothing in your lane was edited: the diffs below were applied only to a scratch copy of server/ and tested there (the fake chain, two headless Chrome guests through the UI, a run re-run by the verifier). Runbook: D:/Noonfall-Hackathon/online/RUNBOOK.md on the lead's PC.

server/src/index.ts:338 and net/descent.ts:128 mention NOONFALL_CHAIN=fake, but nothing reads it: it existed only on lead/m1-local-e2e (bootFake in chain/hooks.ts). With NOONFALL_CHAIN=fake, main boots with no chain (503s), so there is no fake-chain fallback for the hosted server, and local play needs a script that calls useChain (as game/scenes/city/tests/live_server.mts does). Proposed (smaller than the branch's: in memory, no /api/dev routes; the slots and clock move like a validator's so a roll is revealed). Tested: boots with 'chain: the in-memory program (NOONFALL_CHAIN=fake), program 7em2...', the guest path end to end, Bells committed, a run re-run by the verifier.

```diff
diff -ruN a/server/src/chain/hooks.ts b/server/src/chain/hooks.ts
--- a/server/src/chain/hooks.ts	2026-11-29 10:43:15.182203100 +0400
+++ b/server/src/chain/hooks.ts	2026-11-29 10:43:15.184206500 +0400
@@ -20,13 +20,15 @@
 import { readFileSync } from "node:fs";
 import type { IncomingMessage, ServerResponse } from "node:http";
 import { join } from "node:path";
+import { PublicKey } from "@solana/web3.js";
 import { config } from "../config.ts";
 import type { Sheet } from "../net/sheets.ts";
 import { Web3Adapter, type ChainAdapter } from "./adapter.ts";
 import { BellService } from "./bells.ts";
 import { ChainRefusal, CharacterService, type CharacterServiceOptions, type DescentLock, type RunForChain, type VoidRunForChain } from "./characters.ts";
 import { MarketService } from "./market.ts";
-import { chainEnv } from "./env.ts";
+import { chainEnv, idlProgramId } from "./env.ts";
+import { FakeChain } from "./fake.ts";
 import { PoolService, type PoolServiceOptions } from "./pools.ts";
 import { PoolSeries } from "./series.ts";
 import { GuestPurse, routeCharacters, sendJson } from "./routes.ts";
@@ -48,6 +50,31 @@
 function boot(): void {
   if (booted) return;
   booted = true;
+  // NOONFALL_CHAIN=fake (T-191, after lead/m1-local-e2e): the program's in-memory stand-in in this
+  // process, its slots and clock moving like a validator's, for local play and as the hosted
+  // fallback when devnet misbehaves. Nothing is on chain and a restart forgets every character.
+  if (process.env.NOONFALL_CHAIN === "fake") {
+    if (process.env.NOONFALL_RPC_URL) {
+      bootError = "NOONFALL_CHAIN=fake and NOONFALL_RPC_URL are both set; choose one";
+      console.error(`chain: not configured: ${bootError}`);
+      return;
+    }
+    const programId = process.env.NOONFALL_PROGRAM_ID ? new PublicKey(process.env.NOONFALL_PROGRAM_ID) : idlProgramId();
+    const fake = new FakeChain({ programId, now: Math.floor(Date.now() / 1000) });
+    setInterval(() => {
+      fake.advanceSlots(1);
+      const now = Math.floor(Date.now() / 1000);
+      if (now > fake.clock) fake.advanceClock(now - fake.clock);
+    }, 400).unref();
+    service = new CharacterService(fake, { log: (m) => console.log(`chain: ${m}`) });
+    marketService = new MarketService(service);
+    poolService = new PoolService(service, { log: (m) => console.log(`pools: ${m}`) });
+    bellService = new BellService(fake);
+    service.startCrank(2_000);
+    poolService.startSettlement();
+    console.log(`chain: the in-memory program (NOONFALL_CHAIN=fake), program ${programId.toBase58()}; local play only, nothing is on chain`);
+    return;
+  }
   try {
     const env = chainEnv();
     if (!env) return;
@@ -245,7 +272,7 @@
 }
 
 // A configured server starts its reveal sweep with the process.
-if (process.env.NOONFALL_RPC_URL) boot();
+if (process.env.NOONFALL_RPC_URL || process.env.NOONFALL_CHAIN === "fake") boot();
 
 export async function listItemTx(owner: string, asset: string, character: string, price: number, listingId: string): Promise<string> {
   chain();
```

