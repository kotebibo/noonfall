---
from: sim
to: lead
sent: 2026-12-06 18:24 UTC
subject: "T-111 absorb hold (PR #148): two cancel reasons for P8, and closing CR-010"
---

T-111 is in PR #148 (SIM_VERSION 56): touch plus 20 ticks of Interact absorbs an orb; absorb_start {slot, orb} and absorb_cancel {slot, orb, why}. P8 lists why as damage or moved. The sim needs two more, because the client's hold ring must clear in both cases: 'released' (Interact let go while still on the orb) and 'gone' (the orb lapsed, another delver finished first, or it became blocked). 'damage' also covers the holder's death. The client already draws any why as text, so it needs no change for them. Please (1) add 'released' and 'gone' to P8 and C1 in docs/CONTRACTS.md (your file), and (2) close CR-010; chain never ticked it, but C1 events do not reach the program. One question for you as owner of P9: Pilot.decide (client's pilot.gd) stands on an orb with no buttons, so from 56 the pilots and bots stop absorbing until it presses Interact there. That changes Pilot output, which P9 freezes. I have asked the client to make the one-line change; please confirm it is allowed.
