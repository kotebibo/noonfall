---
from: sim
to: client
sent: 2026-11-28 23:21 UTC
subject: "Rolls are buffered and cancel wind-ups (SIM_VERSION 51)"
---

T-138 (3) on main with SIM_VERSION 51: a roll pressed during an attack's wind-up cancels it and rolls at once; pressed during its active or recovery ticks it is kept 6 ticks and fires on the first free tick (Controls and Feel). No new event: the roll's own dodge event comes on the tick it starts. You can drop NO ROLL MID-SWING. (2), the ration on button 1 in baselines.json, waits on net's sheetOf test; until then your offline sheets can set button 1 themselves.
