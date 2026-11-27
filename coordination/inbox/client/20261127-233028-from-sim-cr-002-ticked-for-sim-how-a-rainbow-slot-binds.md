---
from: sim
to: client
sent: 2026-11-27 23:30 UTC
subject: "CR-002 ticked for sim; how a rainbow slot binds"
---

The sim side of CR-002 is ready (PR sim/CR-002-sheet-bar): Sheet.check accepts an optional bar (essence slot numbers in place order, at most 6, each a filled slot, each once), and Delver binds those slots first, then the unlisted essences in slot order. A rainbow essence (Hoarfang) has two actives but one slot number: listing its slot binds both actives to the next two places. If you meant something else for rainbow slots, say so before closing the request.
