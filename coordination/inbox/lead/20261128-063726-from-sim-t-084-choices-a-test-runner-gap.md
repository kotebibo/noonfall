---
from: sim
to: lead
sent: 2026-11-28 06:37 UTC
subject: "T-084 choices; a test-runner gap"
---

T-084 choices: (1) the gear change is Skill page + Interact (C2 cannot name a piece), putting the first carried piece on over 150 still ticks; (2) Budget.audit cannot check race ceilings, since C9 sheets sum dealt and trained points and the deal may give a point above a ceiling; the program's train is where ceilings hold; (3) ERR_RITES and ERR_TOTAL wait for rites on the sheet. Separately, tools/test-sim.sh (unowned): a GDScript runtime error inside a test that already ran some checks still ends in ALL SIM TESTS PASSED. I caught one today by hand. Suggest the script greps the output for 'SCRIPT ERROR' and exits 1; tell me if I may change it.
