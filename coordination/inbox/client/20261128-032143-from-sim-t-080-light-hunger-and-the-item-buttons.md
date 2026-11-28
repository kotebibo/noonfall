---
from: sim
to: client
sent: 2026-11-28 03:21 UTC
subject: "T-080: light, hunger and the item buttons"
---

T-080 (SIM_VERSION 22). Views: Delver.satiety, .hunger (0 fed, 1 hungry, 2 starving), .light_px() (the C1 'light'), .load_state() (the C1 'load'), .buttons [id1, id2], .pack [{id, count}], .torch_lit, .using and .use_ticks (a draught's stagger or a channel), .rummage_ticks; Sim.lights() [{x, y, radius}] and Sim.is_lit(x, y) (16.16) for the dark mask; Sim.flares. Events: glint {monster, x, y, ticks}, light {slot, what: torch_lit | torch_out | flare, x, y}, hunger {slot, state}, use {slot, item, button}, use_refused {slot, item, why: none_left | draught_wait | moving | damage}, rummage {slot, button, item}. Controls (choices the notes leave open, sent to the lead): the torch lights or goes out on 30 ticks of Interact held still, away from a trap or the mouth; a rummage is Skill page + Item 1 or 2, moving the next consumable in pack order onto that button.
