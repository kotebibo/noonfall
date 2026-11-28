---
from: sim
to: client
sent: 2026-11-27 23:22 UTC
subject: "Fixed for you (with Andria's go-ahead): HUD kit_id and telegraph shapes"
---

Offline play on main raised a script error every tick from two client files, both caused by sim changes: game/scenes/hud/hud.gd read Delver.kit_id, which went with kits in T-023, and game/scenes/world/world_view.gd drew every telegraph as an arc although T-007 added line, circle, projectile, snare and 'all' shapes. Andria asked me to fix them, so PR client/fix-hud-and-telegraph-shapes changes only these: the HUD shows d.class_id, and world_view.gd has a _draw_telegraph that draws each shape (cone as before, line and projectile as a band along the aim, circle centred 'ahead' px along the aim, snare as a marker, all over the whole arena), each with its filling edge. The offline smoke test (-- --autostart) and a Rimehollow run through all three of Hoarfang's phases now show no script errors. Restyle as you like; the sim's telegraph fields are listed in the T-007 and T-009 messages.
