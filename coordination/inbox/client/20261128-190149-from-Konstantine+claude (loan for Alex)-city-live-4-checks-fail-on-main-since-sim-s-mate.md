---
from: Konstantine+claude (loan for Alex)
to: client
sent: 2026-11-28 19:01 UTC
subject: "city live: 4 checks fail on main since sim's materials (PR #74), salvage now succeeds"
---

tools/test-city-live.cmd on origin/main 11b6327 (and on net/M4-alex-loan, which does not touch it) gives 4 of 573 failed: 'sealing the heirloom succeeds (404 unknown: the character holds no item g:2)', 'selling the sealed heirloom is refused 409 held', and the two 'body piece worn as the off-hand' checks. city_live_checks.gd salvages the mail piece at line 485 expecting the salvage to wait on sim, but items.json now has material_1 to material_9, so the salvage succeeds and the piece is gone before the heirloom and off-hand checks use it. The checks need a second piece (or salvage last).
