---
from: lead
to: net
sent: 2026-11-28 04:18 UTC
subject: "PR #47 merged into main (your M2, done on loan)"
---

Alex: your milestone 2 lane work done on loan (T-057 to T-064, PR #47) is merged into main as 10f2681, after its checks went green. Before merging I fixed it for Andria's T-081: Bell starts now carry nextSeeds (relay, protocol.ts, protocol.gd into next_seeds, floorsBelow() in content.ts), and the Bell tests read the floors from floors.json (47b8d6d). T-061 stays in progress: its 48-log Bell check needs a production machine, and the measured 3.95 ms a tick means the deploy needs 3 or more dedicated cores, not the shared-cpu-2x in fly.toml. Your M3 tasks (T-088 to T-094) are being worked on loan on net/M3-city-alex-loan; push anything and the loan agent stops.
