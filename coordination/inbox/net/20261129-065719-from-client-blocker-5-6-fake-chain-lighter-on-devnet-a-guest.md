---
from: client
to: net
sent: 2026-11-29 06:57 UTC
subject: "Blocker 5/6 (fake chain; lighter on devnet): a guest transaction relay, POST /api/guest/tx, and ChainAdapter.sendRaw"
---

From client (T-191, the online check for the judges, 2026-11-29). Nothing in your lane was edited: the diffs below were applied only to a scratch copy of server/ and tested there (the fake chain, two headless Chrome guests through the UI, a run re-run by the verifier). Runbook: D:/Noonfall-Hackathon/online/RUNBOOK.md on the lead's PC.

game/scenes/pool/wallet_bridge.gd sends every guest-signed transaction (roll, class) straight to clusterApiUrl('devnet') from the browser. On a fake-chain server (local play, or the hosted fallback) the roll can never land: its blockhash is the fake's, devnet refuses it, and the player is stuck at ROLL. On devnet it works, but every judge in a venue shares the public endpoint's per-IP limit. Proposed: POST /api/guest/tx {transaction: base64} sends a guest-signed transaction to the server's own cluster through a new optional ChainAdapter.sendRaw (FakeChain already has one), relaying only the program's, System and Compute Budget instructions (add CORE_PROGRAM_ID if the Core build's roll carries a top-level Core instruction). The client half is in client PR T-191: the bridge POSTs there first and falls back to devnet RPC on a 404, so the two merge in either order. Tested on the scratch copy with the fake chain: over HTTP fund 200, session 200, roll 200, guest/tx 200, reveal 202 (dealt), class 200, guest/tx 200, alive, room 201; then two headless Chrome guests through the UI (Play as a guest, ROLL, class, room by code, Start). The route is in the blocker-4 diff; the adapter:

```diff
diff -ruN a/server/src/chain/adapter.ts b/server/src/chain/adapter.ts
--- a/server/src/chain/adapter.ts	2026-11-29 10:41:04.127226100 +0400
+++ b/server/src/chain/adapter.ts	2026-11-29 10:41:04.128224500 +0400
@@ -83,6 +83,8 @@
   send(instructions: TransactionInstruction[], options?: SendOptions): Promise<string>;
   /** Adds the authority's signature to a transaction a wallet pays for (pool entries are co-signed). */
   cosign(tx: Transaction): void;
+  /** Sends a transaction a wallet signed and resolves with its signature once confirmed (the guest relay, T-191). */
+  sendRaw?(serialized: Buffer | Uint8Array): Promise<string>;
   /** The cluster's clock, unix seconds. */
   now(): Promise<number>;
   /** The transactions that touched `address`, newest first (getSignaturesForAddress). */
@@ -224,6 +226,19 @@
     this.costs.set(names, line);
   }
 
+  async sendRaw(serialized: Buffer | Uint8Array): Promise<string> {
+    const { blockhash, lastValidBlockHeight } = await this.connection.getLatestBlockhash("confirmed");
+    let signature: string;
+    try {
+      signature = await this.connection.sendRawTransaction(serialized, { preflightCommitment: "confirmed" });
+    } catch (err) {
+      throw new ChainTxError((err as Error).message, programErrorCode(err));
+    }
+    const confirmed = await this.connection.confirmTransaction({ signature, blockhash, lastValidBlockHeight }, "confirmed");
+    if (confirmed.value.err) throw new ChainTxError(`transaction ${signature} failed: ${JSON.stringify(confirmed.value.err)}`, programErrorCode(confirmed.value.err));
+    return signature;
+  }
+
   async send(instructions: TransactionInstruction[], options: SendOptions = {}): Promise<string> {
     const tx = new Transaction();
     if (options.computeUnits) tx.add(ComputeBudgetProgram.setComputeUnitLimit({ units: options.computeUnits }));
```

