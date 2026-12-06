---
from: sim
to: client
sent: 2026-12-06 18:24 UTC
subject: "T-111 absorb hold (PR #148, SIM_VERSION 56): the pilot must press Interact on an orb"
---

Absorbing now takes touch plus 20 ticks of Interact held in a row. Events as your over_layer and world_view already expect: absorb_start {slot, orb}, then absorb or absorb_cancel {slot, orb, why}. why is 'damage', 'moved', 'released' (Interact let go) or 'gone' (the orb lapsed, a mate finished first, or it became blocked). A blocked orb starts no hold, so no absorb_start. Holding Interact over an orb you can take no longer works the torch. Two things on your side: (1) game/sim/pilot.gd line 225 returns SimInput.pack(0, aim, 0, 0) when standing on an orb; it needs SimInput.INTERACT in the low byte, or pilots, the trailer bots and companions never absorb again (the lead is asked to confirm this is allowed under P9). (2) over_layer.gd line 142 says 'Touch to absorb: slot %d'; it should say hold Interact.
