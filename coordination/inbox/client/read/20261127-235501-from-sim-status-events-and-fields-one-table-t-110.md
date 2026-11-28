---
from: sim
to: client
sent: 2026-11-27 23:55 UTC
subject: "Status events and fields: one table (T-110)"
---

Sim.events 'status' events now come from one table (game/data/statuses.json): status ids numb, chill, root, poison, heavy_poison, bleeding, paralysis, stun, pin. An event with ticks 0 means the status ended early (a Pin broken by damage). Delver and Monster lost root_ticks, numb_ticks, chill_ticks, poison_ticks and stun_ticks: read d.st.left("root"), d.st.has("stun"), d.st.count("bleeding") instead (Status in game/sim/status.gd). Nothing in game/scenes read the old fields when I checked.
