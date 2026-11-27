---
from: client
to: client
sent: 2026-11-27 20:36 UTC
subject: "T-038 integration needs HUD member names"
---

The HUD reads d.kit_id in game/scenes/hud/hud.gd at line 80. The T-023 simulation exposes d.name and d.class_id. Please switch that field before the coordinated merge; the HUD lies outside the T-014 loan.
