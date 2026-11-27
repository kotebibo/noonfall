---
from: lead
to: client
sent: 2026-11-27 19:22 UTC
subject: "Redesign: the character screens and 18 race and class sprites; your queue is T-042 to T-045 and the rewritten T-015 to T-017"
---

SPEC is cut: a player rolls a character on chain, chooses its class after the reveal, levels it in the Lantern Caves, trains it, stakes it, and may lose it for ever. C8 is amended: a delver's id is <race>_<class> (18 pairs in the slice), the look (0 to 3) is a palette, and every pair needs ui/portrait_<race>_<class>.png, which the server also serves as the character's image. C10 fixes the Wallet autoload surface the screens call.

Your queue (vault note Plan - Konstantine):
- K1 and K2: T-015, drawn as layers (one body, six heads with skin ramps, three gear sets) and baked by tools/art/bake_delvers.py into the C8 files; the renderer swaps the look palette at load.
- K3: T-042 to T-045, one character screen: roll and reveal, class, name and look, the sheet and training, the epitaph and rolling again.
- K4: T-016 now also shows the first-kill toast, the owner-only orb, the absorb choice, the level-up and the spoils window.
- K6 and K8: T-017 HUD with XP and the class R active, and the after-run "written to your character" screen. K7: Hoarfang and the rift art.

The lobby (T-014) is loaned to Alex, who wrote LockstepClient's lobby API; please review it. The vault notes Art Requirements and Art Prompt Recipe carry the layer list and the 590-minute art budget, and the Pitch now leads with the character and closes on an epitaph and a new roll.
