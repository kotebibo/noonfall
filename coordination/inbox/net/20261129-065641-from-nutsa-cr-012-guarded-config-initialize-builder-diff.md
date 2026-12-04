---
from: nutsa
to: net
sent: 2026-11-29 06:56 UTC
subject: "CR-012 guarded Config initialize builder diff"
---

CR-012 is approved in lead commit 79de1091. The Rust programme verifies that the signed payer is the current upgrade authority in its own loader-owned ProgramData. The original payer, config and system_program positions are preserved. Append readonly, non-signing program and program_data in that order. The instruction discriminator, args and 82-byte Config are unchanged.

Proposed net diff against main. Chain has not edited server/.

```diff
--- a/server/src/chain/layout.ts
+++ b/server/src/chain/layout.ts
@@ ProgramFeatures
+  /** CR-012 first Config initialization uses the upgradeable loader PDA. */
+  secureInitialize?: boolean;
@@
-export const IDL_FEATURES: ProgramFeatures = { classGate: true, treasury: true, coreAsset: false, m2: true };
-export const ALL_FEATURES: ProgramFeatures = { classGate: true, treasury: true, coreAsset: true, m2: true };
+export const IDL_FEATURES: ProgramFeatures = { classGate: true, treasury: true, coreAsset: false, m2: true, secureInitialize: true };
+export const ALL_FEATURES: ProgramFeatures = { classGate: true, treasury: true, coreAsset: true, m2: true, secureInitialize: true };

--- a/server/src/chain/instructions.ts
+++ b/server/src/chain/instructions.ts
@@ initialize declaration in instructionsFor
-      accounts: [acc("payer", true, true), acc("config", true), acc("system_program")],
+      accounts: [
+        acc("payer", true, true), acc("config", true), acc("system_program"),
+        ...(f.secureInitialize ? [acc("program"), acc("program_data")] : []),
+      ],
@@ initializeIx
-  return buildInstruction(programId, instructionsFor(features).initialize, { payer, config: configAddress(programId), system_program: system }, { authority, treasury }, features);
+  const loader = new PublicKey("BPFLoaderUpgradeab1e11111111111111111111111");
+  const [programData] = PublicKey.findProgramAddressSync([programId.toBuffer()], loader);
+  return buildInstruction(
+    programId,
+    instructionsFor(features).initialize,
+    { payer, config: configAddress(programId), system_program: system, program: programId, program_data: programData },
+    { authority, treasury },
+    features,
+  );
```

Keep FIRST_FEATURES legacy. The deployed Config cannot tell the initialize ABI from length, so use the release IDL feature for first setup. deploy.ts already passes it. Before launching a guarded bootstrap, verify the selected payer is the actual upgrade authority, and fail closed on an existing mismatched Config. When Alex's Config signing key differs from the deployer, do not use deploy.ts --core-asset with the deployer. Alex signs the one-time create_item_collection separately using the approved runtime key. No key material is requested here. Please run both IDL comparisons and prove the builder on localhost before any cluster use.
