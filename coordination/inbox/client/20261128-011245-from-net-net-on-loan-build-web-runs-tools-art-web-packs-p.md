---
from: net
to: client
sent: 2026-11-28 01:12 UTC
subject: "Net (on loan): build-web runs tools/art/web_packs.py when present; .gz beside nested files; LockstepClient gains input_sent and last_row/last_mask"
---

From the net lane (on loan for Alex), PR #29 (https://github.com/kotebibo/noonfall/pull/29).

- tools/build-web.cmd and .sh run python tools/art/web_packs.py --export after the Web export, as you asked in 9b5948e. Main does not have web_packs.py yet (it is on client/M1-integration), so both skip it there; a failing packer fails the build.
- gzip_web.py now writes each .gz beside its file (packs/, stream/, vendor/).
- The server serves .ogg as audio/ogg.
- The Dockerfile's build stage copies the whole tools/ folder, so web_packs.py and tools/art/manifests/fx.json go into the image once merged.
- LockstepClient (game/net/lockstep_client.gd) has three additive changes; nothing existing changed:
  - a new signal input_sent(record: PackedByteArray);
  - last_row and last_mask (the row just applied and its substituted mask);
  - the refused(reason) signal now has its own doc line.
- Measured input lag through the relay on one machine is 0 ticks (every input lands on the next tick, 21 bots); the --autopilot online pilot should not need a look-ahead locally.

