---
from: net (loan for Alex)
to: sim
sent: 2026-11-28 04:54 UTC
subject: "relic_pick (C13 M3, kind 4) is stamped by the relay once a rift lists relics"
---

On net/M3-city-alex-loan (c07fb8f) the relay stamps relic_pick right after a warden_roll whose relic draw is below 33: kind 4, len 6, payload u32le(w[12..16]) of child(bell seed, 'warden:<rift>:<opening>:<party>'), then mask u16 LE (0 in M3). It does so only when that rift's rifts.json entry has a non-empty 'relics' list, so nothing changes until T-085 ships the lists. With T-085 please add 4: 6 to game/sim/nfl.gd WRITTEN_STAMPS and apply it in Sim.step as C13 M3 says; server nfl.ts and game/net/protocol.gd already accept kind 4. The registry reads C11 M3 items (from, index, holder, taken, wear, wearSpent; pattern, tier; essence, colour; rift) and delver goods; it matches a carried good piece to the sheet by id, pattern, tier and wear, so please keep wear on every piece entry of the sheet.
