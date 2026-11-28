"""Status effects (05 Combat/Status Effects.md): id status_<name>. Cold statuses use Frost cyan; poison is green,
blood is brick, the mind effects are soul-coloured; nothing else uses the reserved colours."""

from __future__ import annotations

from .kit import reg

G = "status"
L = "s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA k=SHADE h=BRASS z=IRONR p=CLOTH e=@ink x=WHITER y=@white q=SKIN t=SLAB m=WHITER"

reg(G, "status_numb", [        # a dull foot with a slow arrow
    "..qqq.......",
    ".qqqqq......",
    ".qqqqq..gg..",
    ".qqqqq.gggg.",
    "..qqq..gggg.",
    "..qqqqq.gg..",
    ".qqqqqq.....",
    "............",
    "g.g.g.......",
], L)
reg(G, "status_chill", [
    "....cc......",
    "..c.cc.c....",
    "...cccc.....",
    "ccccxxcccc..",
    "ccccxxcccc..",
    "...cccc.....",
    "..c.cc.c....",
    "....cc......",
], L)
reg(G, "status_root", [
    "...gggg.....",
    "...gggg.....",
    "....ww......",
    "....ww......",
    "..w.ww.w....",
    ".ww.ww.ww...",
    "ww..ww..ww..",
    "w...ww...w..",
], L)
reg(G, "status_light_poison", [
    "....gg......",
    "...gggg.....",
    "..gggggg....",
    "..gxgggg....",
    "..gggggg....",
    "...gggg.....",
    "............",
    ".dd.........",
], L)
reg(G, "status_heavy_poison", [
    "....gg..gg..",
    "...gggg.gg..",
    "..ggggggg...",
    "..gxgggggg..",
    "..ggggggg...",
    "...gggg.....",
    "..bbbbbb....",
    "..bebbeb....",
    "...bbbb.....",
], L)
reg(G, "status_bleeding", [
    "....rr......",
    "...rrrr.....",
    "..rrxrrr....",
    "..rrrrrr....",
    "...rrrr.....",
    ".....rr.....",
    "..rr........",
    ".rrrr.......",
    "..rr........",
], L)
reg(G, "status_paralysis", [
    "......f.....",
    "....ff......",
    "...ffff.....",
    "....ff......",
    "..ff.ff.....",
    ".ff...ff....",
    ".f.....f....",
], L)
reg(G, "status_stun", [
    "..o...o.....",
    ".ooo.ooo....",
    "..o...o.....",
    "....o.......",
    "...ooo..o...",
    "....o..ooo..",
    "........o...",
    "..vvvvvv....",
    ".vvvvvvvv...",
], L)
reg(G, "status_pin", [
    "...ssss.....",
    "...sxxs.....",
    "....ss......",
    "....ss......",
    "....ss......",
    "....ss......",
    "....dd......",
    "..zzzzzzzz..",
], L)
reg(G, "status_petrification", [
    "..zzzz.zzzz.",
    ".zxxzzzxxzz.",
    ".zzzzzzzzzzd",
    "..zzzzzzzzd.",
    "..zzzzzzzd..",
    "...zzzzzd...",
    "....dddd....",
], L)
reg(G, "status_petrified", [
    "...zzzz.....",
    "..zxxzzz....",
    "..zzzzzz....",
    "...zzzz.....",
    "..zzzzzzz...",
    ".zzzzzzzzz..",
    ".zzzzzzzzzd.",
    ".dddddddddd.",
], L)
reg(G, "status_confusion", [
    "..vvvv......",
    ".vv..vv.....",
    "....vv......",
    "...vv.......",
    "...vv.......",
    "............",
    "...vv.......",
    "...vv.......",
], L, post=["..........v.", ".........vv.", "..........v."], poy=4)
reg(G, "status_fear", [
    "..xxxxxx....",
    ".xxxxxxxx...",
    ".xeexxeexx..",
    ".xeexxeexx..",
    ".xxxxxxxx...",
    ".xxeeeexx...",
    ".xxexxexx...",
    "..xxxxxx....",
], L)
reg(G, "status_charm", [
    "..vv....vv..",
    ".vvvv..vvvv.",
    "vvvxvvvvvvvv",
    "vvvvvvvvvvv.",
    ".vvvvvvvvv..",
    "..vvvvvvv...",
    "...vvvvv....",
    "....vvv.....",
], L)
reg(G, "status_lethargy", [
    "xxxxxx......",
    "...xx.......",
    "..xx........",
    ".xxxxxx.....",
    "............",
    "..vvvv......",
    "..vvvvvv....",
    "..vvvv......",
], L)
reg(G, "status_exhaustion", [
    "..hhhhhhh...",
    ".hwwwwwwwh..",
    ".hwwwwwwwh..",
    "..hwwwwwh...",
    "...hhhhh....",
    "....hhh.....",
    "..ww.ww.ww..",
], L)
reg(G, "status_winded", [
    "..ii........",
    ".iiii.ii....",
    "..ii.iiii...",
    "....iiiiiii.",
    "..ii.iiii...",
    ".iiii.ii....",
    "..ii........",
], L)
reg(G, "status_shivering", [
    "..cc...cc...",
    "..cc...cc...",
    "...cc.cc....",
    "..xcxxxcx...",
    "..cxxxxxc...",
    "...cxxxc....",
    "....c.c.....",
    "...cc.cc....",
], L)
reg(G, "status_stiff", [
    "..cccccc....",
    ".cxxxxxxc...",
    ".cxcxxcxc...",
    ".cxxxxxxc...",
    "..cxxxxc....",
    "..cc..cc....",
    ".ccc..ccc...",
    ".cc....cc...",
], L)
reg(G, "status_frostbitten", [
    "..zzzzzz....",
    ".zxxxxxxz...",
    ".zxcxxcxz...",
    ".zxxxxxxz...",
    "..zcccczz...",
    "..zzzzzzzz..",
    ".zzcczzzzzz.",
    ".zzzzzzzzzd.",
], L)
reg(G, "status_frozen", [
    "..cccccccc..",
    ".cxxxxxxxxc.",
    "cxxxqqqqxxxc",
    "cxxqqeqqxxxc",
    "cxxxqqqqxxxc",
    "cxxxxqqxxxxc",
    ".cxxxxxxxxc.",
    "..cccccccc..",
], L)
reg(G, "status_curse", [
    "..vvvvvv....",
    ".vvxxxxvv...",
    "vvvxeexxvv..",
    "vvvxxxxxvv..",
    ".vvvxxxvv...",
    "..vv.v.vv...",
    "...v.v.v....",
], L)
reg(G, "status_withered", [
    "g...g.......",
    ".g.g........",
    "..ww..w.....",
    "..ww.ww.....",
    "...wwww.....",
    "...ww.......",
    "...ww..g....",
    "..wwww.g....",
], L)
