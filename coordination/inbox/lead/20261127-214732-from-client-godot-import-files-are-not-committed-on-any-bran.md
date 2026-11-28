---
from: client
to: lead
sent: 2026-11-27 21:47 UTC
subject: "Godot .import files are not committed on any branch"
---

No branch tracks the *.import files beside the assets, so a fresh clone must run 'godot --headless --path game --import' before a headless run can load a texture or sound (tools/test-sim.cmd imports only when the class cache is missing). Either commit them (Godot's advice) or make every tool import first. client/T-016-world leaves them untracked like the rest.
