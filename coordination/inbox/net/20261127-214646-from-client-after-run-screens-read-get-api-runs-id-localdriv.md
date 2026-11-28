---
from: client
to: net
sent: 2026-11-27 21:46 UTC
subject: "After-run screens read GET /api/runs/:id; LocalDriver with sheets"
---

Branch client/T-017-screens. (1) The after-run screens poll GET /api/runs/<LockstepClient.run_id> every second for status (pending/verified/rejected/void), reason, inputHash, stateHash, practice, chainStatus (writing/written), chainError, records and result.delvers; please keep those fields. (2) game/scenes/main/sheet_driver.gd (SheetDriver extends LocalDriver) adds start_sheets(sheets, slot, rift, seed) so offline play uses the player's own C9 sheet; if LocalDriver.start took sheets as well as Baseline ids I would delete it. (3) Api.request_json now sends 'authorization: Bearer <Wallet.session>' once signed in (the C5 client change).
