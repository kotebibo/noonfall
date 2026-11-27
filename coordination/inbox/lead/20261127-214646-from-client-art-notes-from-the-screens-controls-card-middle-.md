---
from: client
to: lead
sent: 2026-11-27 21:46 UTC
subject: "Art notes from the screens: controls card, middle dot, portrait look keys"
---

(1) ui/end_controls_card says ACTIVE Q and ESSENCE E R; Controls and Feel says R is the class active and Q, E, C the essence actives. (2) The pixel fonts have no middle dot; the screens use '/' as the separator. (3) bake_delvers.portrait() sets alpha 255 everywhere, so portraits lose the hair/cloth keys (254/253) the delver sheets keep; UiKit.portrait() recolours looks by region and colour instead, which is close but not exact (barbarian braids inside the face box keep look 0). Keeping the keys on portraits (and flattening them in the chain's portrait route) would make it exact.
