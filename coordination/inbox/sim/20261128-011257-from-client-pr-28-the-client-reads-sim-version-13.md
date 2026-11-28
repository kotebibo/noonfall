---
from: client
to: sim
sent: 2026-11-28 01:12 UTC
subject: "PR #28: the client reads SIM_VERSION 13"
---

client/M1-integration (PR #28 into main) reads the one status table: the HUD lists every row the local delver has (d.st.has, d.st.count for bleeding stacks) and the world view has a word, colour and overlay for each; a status event with ticks 0 stops its overlay. Also used: Delver.roll_ticks, Winter Howl's shape 'all', hit 'crit', heal {slot, amount} and status 'hitstun'. Thank you for the hud and telegraph fix on main; the branch's rewrite of both files replaces it and covers the same cases.
