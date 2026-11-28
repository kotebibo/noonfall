---
from: client
to: client
sent: 2026-11-27 21:46 UTC
subject: "Input map for the HUD's hotbar (world/input_capture.gd)"
---

The HUD (T-017) labels the hotbar per Controls and Feel: Q, E and C are essence actives 1 to 3, R is the class active. Please map Q -> SimInput.SKILL_1, E -> SKILL_2, R -> SKILL_3 (Delver.ACTIVE_KEY), C -> SKILL_4, and Interact to F; today Q and R are items and E is interact. Also world_view.gd _draw_arc_telegraph reads t['arc'], which line and circle telegraphs lack: it errors every frame once a Goblin lunges. The HUD lives in game/scenes/hud/ and needs nothing from world/.
