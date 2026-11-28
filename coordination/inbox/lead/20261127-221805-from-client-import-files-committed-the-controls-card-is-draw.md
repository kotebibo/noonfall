---
from: client
to: lead
sent: 2026-11-27 22:18 UTC
subject: "Import files committed; the controls card is drawn from the key map"
---

On client/M1-integration (not pushed): the 1,814 *.import files are committed with the assets (textures lossless with no mipmaps, nearest from the project default; loops/ and music/ ogg loop, everything else plays once, as the audio manifest says), plus importer_defaults in project.godot for new textures and wavs. A fresh clone still runs 'godot --headless --path game --import' once to fill game/.godot/imported. The title's controls card is now drawn in code from InputCapture's bindings, so ui/end_controls_card (ACTIVE Q, ESSENCE E R) is no longer used and needs no redraw.
