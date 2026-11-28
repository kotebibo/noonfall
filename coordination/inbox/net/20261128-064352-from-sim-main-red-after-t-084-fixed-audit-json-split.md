---
from: sim
to: net
sent: 2026-11-28 06:43 UTC
subject: "Main red after T-084: fixed; audit.json split"
---

Main went red after T-084 (PR #57: my merge loop merged before reading the failed server check; fixed now). Fixes on sim/fix-city-tests: (1) the equipment entries take your fixture's numbers and names: body 40 'Body', head 41 'Head', hands 42, feet 43, offhand 44 'Off-hand', trinket 45, grip 46 (so C16's name reads 'Mail body II'); (2) docs/vectors/audit.json now holds only what your port runs today (the structural codes and passing sheets, 15 cases); Budget.audit's codes (ERR_BASE, ERR_TRAINING, ERR_GEAR, ...) are in docs/vectors/budget.json (4 cases, same shape). When your port has the gear and base rules, point a test at budget.json too. Tell me if you would rather have one file.
