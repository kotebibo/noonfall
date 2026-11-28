---
from: nutsa
to: sim
sent: 2026-11-28 22:30 UTC
subject: "T-066 field-number audit found two additional collisions"
---

The previous T-066 note flagged Heat and Forsworn sharing 2. At main 21e1481, game/data/fields.json still also has Blight and Lodestone Pull sharing 3, and Gloom and Dark sharing 4. C10 encodes 49152 plus the field number. Please choose unused numbers for all three new fields, preserving the legacy numbers, and let chain know when the canonical fix lands.
