---
from: client
to: net
sent: 2026-11-29 06:57 UTC
subject: "Deploy blocker 4/6: one venue IP funds only 3 guest wallets an hour (routes.ts:136)"
---

From client (T-191, the online check for the judges, 2026-11-29). Nothing in your lane was edited: the diffs below were applied only to a scratch copy of server/ and tested there (the fake chain, two headless Chrome guests through the UI, a run re-run by the verifier). Runbook: D:/Noonfall-Hackathon/online/RUNBOOK.md on the lead's PC.

server/src/chain/routes.ts:136 GUEST_PER_ADDRESS_PER_HOUR = 3. Even with TRUST_PROXY=1, judges in one venue share one public IP, so the 4th guest in an hour gets 429 'this address has funded enough guest wallets for an hour' and cannot roll. Proposed: read it from NOONFALL_GUEST_PER_HOUR (set 30 for the judging). This diff also carries the guest transaction route of blocker 5 (same file); split it if you prefer.

```diff
diff -ruN a/server/src/chain/routes.ts b/server/src/chain/routes.ts
--- a/server/src/chain/routes.ts	2026-11-29 10:41:04.120925800 +0400
+++ b/server/src/chain/routes.ts	2026-11-29 10:41:04.121925600 +0400
@@ -6,7 +6,7 @@
 import type { IncomingMessage, ServerResponse } from "node:http";
 import { join } from "node:path";
 import { deflateSync } from "node:zlib";
-import { SystemProgram } from "@solana/web3.js";
+import { ComputeBudgetProgram, SystemProgram, Transaction } from "@solana/web3.js";
 import { config } from "../config.ts";
 import { ChainRefusal, type CharacterService } from "./characters.ts";
 import { walletItems } from "../city/city.ts";
@@ -133,7 +133,8 @@
 // ---------------------------------------------------------------- the guest purse (CR-001)
 
 export const GUEST_FUND_LAMPORTS = BigInt(process.env.NOONFALL_GUEST_LAMPORTS ?? 10_000_000);
-const GUEST_PER_ADDRESS_PER_HOUR = 3;
+/** Guest wallets one address may fund an hour: a venue's guests share one public address. */
+const GUEST_PER_ADDRESS_PER_HOUR = Number(process.env.NOONFALL_GUEST_PER_HOUR ?? 3);
 
 export class GuestPurse {
   #funded = new Map<string, { lamports: number; signature: string }>();
@@ -207,6 +208,22 @@
     return sendJson(res, 200, await ctx.guest.fund(ctx.service(), body.wallet, clientAddress(req)));
   }
 
+  // The web bridge's guest transactions (T-191): a transaction the server built and the guest
+  // signed, sent to the server's own cluster (devnet, or the in-memory program of local play) so
+  // the browser needs no RPC of its own. Only the program's, System and Compute Budget
+  // instructions are relayed.
+  if (resource === "guest" && id === "tx" && parts.length === 3 && method === "POST") {
+    const body = await readJson(req);
+    if (typeof body.transaction !== "string") throw new ChainRefusal(400, "transaction is base64");
+    const service = ctx.service();
+    const bytes = Buffer.from(body.transaction, "base64");
+    const tx = Transaction.from(bytes);
+    const allowed = new Set([service.adapter.programId.toBase58(), SystemProgram.programId.toBase58(), ComputeBudgetProgram.programId.toBase58()]);
+    if (!tx.instructions.every((ix) => allowed.has(ix.programId.toBase58()))) throw new ChainRefusal(400, "only the program's transactions are relayed");
+    if (!service.adapter.sendRaw) throw new ChainRefusal(503, "this chain adapter cannot relay a signed transaction");
+    return sendJson(res, 200, { signature: await service.adapter.sendRaw(bytes) });
+  }
+
   if (resource === "wallets" && parts.length === 3 && method === "GET") {
     // C5 M3 (T-177): the wallet's items and owed finds from the registry, and its purse.
     const service = ctx.service();
```

