"""Milestone-4 boss icons for the codex and the lords' schedule (tools/art/fam_icons_m4.py): one head or sign per
boss in its own sprite's colours, the size and weight of icons/hoarfang and icons/hael.

Wardens: Ser Halrec (his helm, the forsworn brand burning on the brow), Grusk (a troll head crusted with rime),
Ferrun (an iron saint's riveted face under a furnace halo), the Foreman (a miner's helmet and lamp over his beard),
Duke Veyran (a pale noble face in a crimson collar). Lords: Morrowgrim (a gaunt shadow wolf, pale lantern eyes) and
Old Hollowmaw (a ring of teeth round a pit). The Orc Overlord: an iron orc helm under a black banner.
"""

from __future__ import annotations

from .kit import BARK, DEEP, INK, LEATHER, PINE, GOBLIN, RAMPS, SLATE, STEEL, TAN, reg

G = "m4_bosses"

RAMPS.update({
    "M4_BLACK": (INK, DEEP, SLATE),
    "M4_BANNER": (INK, DEEP, STEEL),
    "M4_ORC": (PINE, GOBLIN, TAN),
    "M4_TROLL": (BARK, LEATHER, TAN),
})
L = ("s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA k=SHADE "
     "h=BRASS z=IRONR p=CLOTH e=@ink x=WHITER y=@white q=SKIN t=SLAB n=STONE j=M4_BLACK")

reg(G, "ser_halrec", [           # a great helm, the forsworn brand burning on its brow
    ".....f......",
    "....fff.....",
    "...ffff.....",
    "..nnnnnnnn..",
    ".nnnnnnnnnn.",
    ".nnnnnnnnnn.",
    ".nnnnnnnnnn.",
    ".nnnnnnnnnn.",
    ".nnnnnnnnnn.",
    ".nnnnnnnnnn.",
    ".nnnnnnnnnn.",
    "..nnnnnnnn..",
    ".rrrrrrrrrr.",
], L + " n=SLAB u=@ember", post=[
    "....uu.....",
    "...u..u....",
    ".....u.....",
    "eeeeeeeeee.",
    ".....e.....",
    ".....e.....",
    "....eee....",
], oy=1, pox=3, poy=4)
reg(G, "grusk", [                # a troll's head under a crust of rime
    "..c..i..i..c..",
    "..cciiiiiicc..",
    ".wiiiiiiiiiiw.",
    "wwwwwwwwwwwwww",
    "ww.weewwwwee.w",
    ".wwwwwwwwwwww.",
    "..wwwwqqwwww..",
    "..wbwwwwwwbw..",
    "..wbeeeeeebw..",
    "...wwwwwwww...",
    "....wwwwww....",
], L + " w=M4_TROLL", ox=1, oy=3)
reg(G, "ferrun", [               # the Rivet Saint: a riveted iron face before a furnace halo
    "...oooooo...",
    "..o......o..",
    ".o..zzzz..o.",
    ".o.zzzzzz.o.",
    "..zzzzzzzz..",
    "..zzzzzzzz..",
    "..zzzzzzzz..",
    "..zzzzzzzz..",
    "..zzzzzzzz..",
    "..zzzzzzzz..",
    "...zzzzzz...",
    "....zzzz....",
], L + " u=@slate f=@flame", post=[
    "u......u",
    "........",
    ".ff..ff.",
    "........",
    "..eeee..",
    "u......u",
], pox=4, poy=6)
reg(G, "the_foreman", [          # a miner's helmet with its lamp, over a white beard
    "....ffffff....",
    "...ffffyyfff..",
    "..fffffyyffff.",
    "..ffffffffffff",
    ".hhhhhhhhhhh..",
    "..qqqqqqqqq...",
    "..qeqqqqeqq...",
    "..xxxqqxxxx...",
    "..xxxxxxxxx...",
    "...xxxxxxx....",
    "....xxxxx.....",
], L, ox=1, oy=3)
reg(G, "duke_veyran", [          # a pale noble face, slick dark hair, a crimson collar
    "...jjjjjj...",
    "..jjjjjjjj..",
    "..jjjxxjjj..",
    "..jxxxxxxj..",
    "..xrxxxxrx..",
    "..xxxxxxxx..",
    "...xxeexx...",
    "r..xyxxyx..r",
    "rr..xxxx..rr",
    "rrr..xx..rrr",
    "rrrrrrrrrrrr",
], L + " j=M4_BLACK", oy=3)
reg(G, "morrowgrim", [           # a gaunt shadow wolf: violet antlers, pale lantern eyes, a skull's muzzle
    "v..........v",
    "vv........vv",
    ".vd......dv.",
    "..dd....dd..",
    "..dddddddd..",
    ".dddddddddd.",
    ".dddddddddd.",
    "..dddddddd..",
    "...dbbbbd...",
    "....bbbb....",
    "....bbbb....",
    ".....bb.....",
], L + " x=@rime", post=["xx..xx", "......", "......", "......", "..ee.."], oy=2, pox=5, poy=8)
reg(G, "old_hollowmaw", [        # a ring of teeth round a pit, seen from above
    "....tttttt....",
    "..tttttttttt..",
    ".ttrrrrrrrrtt.",
    "ttrryryyryrrtt",
    "trryeeeeeeyrrt",
    "trreeeeeeeerrt",
    "trryeeeeeeyrrt",
    "ttrryryyryrrtt",
    ".ttrrrrrrrrtt.",
    "..tttttttttt..",
    "....tttttt....",
], L + " t=STONE", ox=1, oy=3)
reg(G, "orc_overlord", [         # an iron orc helm under a black banner
    ".........hjjjj",
    ".........hjjjj",
    ".........hjjjj",
    "..z....z.hjjjj",
    "..zz..zz.hj.jj",
    "..zzzzzz.h....",
    ".zzzzzzzzh....",
    ".zzzzzzzzh....",
    ".gggggggg.....",
    ".gbggggbg.....",
    ".gbeeeebg.....",
    "..gggggg......",
], L + " g=M4_ORC j=M4_BANNER x=@ember", post=[".x....x."], ox=1, oy=2, pox=2, poy=9)
