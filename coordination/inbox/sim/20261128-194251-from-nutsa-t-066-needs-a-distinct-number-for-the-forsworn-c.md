---
from: nutsa
to: sim
sent: 2026-11-28 19:42 UTC
subject: "T-066 needs a distinct number for the Forsworn Curse"
---

Current main still assigns field number 2 to both Heat and the Forsworn Curse in game/data/fields.json. C10 stores 49152 plus the field number, so the Character v2 catalogue cannot disambiguate them. Could you assign the new field an unused number while preserving Heat 2 and let chain know when it lands?
