"""Hazards and rifts (Hazards, Rift Rules; T-073, T-076): one icon per trap in traps.json, id trap_<id>, the
pitfall's 'fallen' status, and the warden's three rolls (an essence orb, the relic, the riftkey). The riftkey is
also the item's icon (C5 serves icons/riftkey.png). Traps are drawn as what a careful delver would spot: a
plate, a slot, a crack, a wire, a rune."""

from __future__ import annotations

from .kit import reg

G = "hazards"
L = ("s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD k=SHADE h=BRASS z=IRONR t=SLAB "
     "l=LAMP e=@ink x=@white n=!STONE p=!SOULR")

reg(G, "trap_goblin_snare", [     # a noose of cord on a peg
    "....ww......",
    "...w..w.....",
    "..w....w....",
    "..w....w....",
    "...w..w.....",
    "....ww......",
    ".....w......",
    ".....w......",
    "...zzzzz....",
], L)
reg(G, "trap_spike_plate", [      # a pressure plate with spikes up through it
    "..s..s..s...",
    "..s..s..s...",
    ".sss.sss.ss.",
    "zzzzzzzzzzz.",
    "znnnnnnnnnz.",
    "zzzzzzzzzzz.",
], L, oy=5)
reg(G, "trap_dart_wall", [        # a wall slot with a dart flying from it
    "tttt........",
    "tnnt........",
    "tttt...s....",
    "tnnt.sssss..",
    "tttt...s....",
    "tnnt........",
    "tttt........",
], L, oy=4)
reg(G, "trap_pitfall", [          # a dark pit with a broken rim
    "..tttttt....",
    ".tteeeeett..",
    "tteeeeeeett.",
    "teeeeeeeeet.",
    "tteeeeeeett.",
    ".tteeeeett..",
    "..tttttt....",
], L, oy=4)
reg(G, "trap_alarm", [            # a tripwire strung to a bell
    "........ll..",
    ".......llll.",
    ".......llll.",
    "......llllll",
    "........l...",
    "z.......z...",
    ".zzzzzzzz...",
], L, oy=3)
reg(G, "trap_curse_rune", [       # a glowing rune cut in the floor
    "....pp......",
    "...p..p.....",
    "..p.pp.p....",
    ".p.p..p.p...",
    "..p.pp.p....",
    "...p..p.....",
    "....pp......",
], L, oy=4)
reg(G, "status_fallen", [         # down a pit: a hand over the rim
    "............",
    "...qqq......",
    "..q.q.q.....",
    "tttttttttt..",
    "teeeeeeeet..",
    ".teeeeeet...",
    "..tttttt....",
], L + " q=SKIN", oy=4)
reg(G, "roll_essence", [          # an essence orb
    "....vvvv....",
    "..vvvvvvvv..",
    ".vvvxvvvvvv.",
    ".vvxvvvvvvv.",
    ".vvvvvvvvvv.",
    ".vvvvvvvvvv.",
    "..vvvvvvvv..",
    "....vvvv....",
], L, oy=3)
reg(G, "riftkey", [               # a riftkey: a bow with a rift's eye, a long bit
    "...oooo.....",
    "..oo..oo....",
    "..o.pp.o....",
    "..oo..oo....",
    "...oooo.....",
    "....oo......",
    "....oo......",
    "....oooo....",
    "....oo......",
    "....ooo.....",
], L)
