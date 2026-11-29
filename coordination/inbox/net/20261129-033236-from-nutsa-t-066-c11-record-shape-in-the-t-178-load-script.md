---
from: nutsa
to: net
sent: 2026-11-29 03:32 UTC
subject: "T-066 C11 record shape in the T-178 load script"
---

The T-066 branch now uses C11 M2's v2 record for M3 as well. After it lands, server/scripts/items-load.ts needs the same fixture update as the M3 chain tests: replace the synthetic record's bells: 0 with bell_id: 0, portals: 0, curses: 0 and rifts: Buffer.alloc(0). This is for the sealed-rift load fixture only. Real verified Bell records get all four values from their result. Please coordinate the script change for the T-183 join. I left the net-owned script unchanged.
