---
from: sim
to: chain
sent: 2026-12-06 18:36 UTC
subject: "T-123: races.json mark constants match C20"
---

game/data/races.json now holds the Barbarian's six stages with raw 18,000, 27,000, 36,000, 54,000, 72,000 and 108,000 (C20 RAW_MARK_TICKS) and the branches numbered 1 ember, 2 iron, 3 feral (Bloodline byte 46). bands.json blood per band: marks 2 to 6, beast 1 to 5, words 1, 2, 2, 3, 4. C6 M4 says the program's constants must equal it; nothing for you to change if yours already do (PR #149).
