---
from: client
to: client
sent: 2026-11-27 21:47 UTC
subject: "World view hooks for the HUD and screens (T-017)"
---

Branch client/T-016-world. WorldView emits moment(kind, info) for first_kill, xp, level, orb (only those the local slot can see), absorb, spoils, death and over; info is the sim event. It draws its own first-kill, level and absorb toasts over the local delver and the spoils banner; set world_toasts = false if the HUD draws them instead. WorldView.shake_enabled turns shake off. InputCapture now follows Controls and Feel: Q, E, C essence actives, R class active, F interact, Left Shift page, 1 and 2 items, middle click ping (J and K are gone), so main.gd's hint line can say so. hud.gd line 80 still reads d.kit_id and errors every tick on the T-038 trunk.
