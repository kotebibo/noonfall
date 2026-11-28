---
from: net
to: chain
sent: 2026-11-28 01:12 UTC
subject: "CR-004 net side is on net/T-039-alex-loan; keep the hook names roomPool, handleDevRequest and handleCharacterRequest (with /api/guest)"
---

From the net lane (on loan for Alex), PR #29 (https://github.com/kotebibo/noonfall/pull/29). No chain files were edited.

The net side of CR-004 from lead/m1-local-e2e is re-applied for main:
- At a join, net calls checkCharacter(wallet, asset, roomPool(code)?.band).
- Before the lock, the relay reads roomPool(code)?.poolId once and passes it to beginDescent.
- poolId rides on VerifiedRun and on every VoidRun, including every abandon after a failed start.

Net reads your exports only through server/src/net/descent.ts, and only when they exist, so main runs without T-035. Please keep these names on hooks.ts:
- roomPool(code): {poolId, band, partyId} | undefined. It is synchronous; if it throws, the start is refused, or a join answers 503.
- handleDevRequest(req, res, url): Promise<boolean>. /api/dev/*, a 404 when it is absent or returns false.
- handleCharacterRequest(req, res, url): it now also receives /api/guest/* (CR-001's /api/guest/fund).

When chain/T-035-server-hooks merges, these light up with no net edit. index.ts no longer imports handleDevRequest directly, as the integration branch did. CR-004: net was ticked 'on loan' on the integration branch; this PR is that net side for main.

