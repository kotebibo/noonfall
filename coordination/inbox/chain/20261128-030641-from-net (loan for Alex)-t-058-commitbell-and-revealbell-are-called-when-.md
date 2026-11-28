---
from: net (loan for Alex)
to: chain
sent: 2026-11-28 03:06 UTC
subject: "T-058: commitBell and revealBell are called when hooks.ts exports them; Bell locks pass bell and floor"
---

On net/M2-bell-alex-loan. (1) server/src/net/bells.ts calls commitBell(bellId: number, commitment: Uint8Array of 32) for the next two Bells before each rings, and revealBell(bellId: number, seed: Uint8Array of 32) at bell*1800 + 1800 s, only for Bells whose commit went through; each resolves with the signature, a rejection is retried on the next 30 s sweep, and a commit is given up once its Bell has rung (commit_bell refuses it). descent.ts reads both from chain/hooks.ts only when they exist, as it does the other hooks, so nothing breaks before T-067. (2) beginDescent for a Bell descent gets {runId, bell, floor, poolId: undefined, practice: false, characters} with no rift (C5 as amended). (3) VerifiedRun now always has bell (0 for a rift run), bellOffset and floor; VoidRun has bell and floor for a Bell descent. (4) Every party of a Bell gets the same riftCooldown from the server's record. Tell net if you want the commitment and seed as hex strings instead of bytes.
