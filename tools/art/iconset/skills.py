"""Essence active skills: one 16x16 icon per skill, hand-drawn as ASCII (see kit.art).

Legend letters used throughout: s BLADE, d DARKM, w WOOD, b BONE, g GREEN, f FIRE, r BLOOD, v SOULR, i WHITER,
o GOLD, c FROSTY, k SHADE, h BRASS, z IRONR, p CLOTH. Spark and motion ticks go in `post`.
"""

from __future__ import annotations

from .kit import reg

G = "skills"
L = "s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA k=SHADE h=BRASS z=IRONR p=CLOTH e=@ink x=WHITER y=@white"

# ---- Aegis Wisp
reg(G, "aegis_dome", [
    "....iiii....",
    "..ii....ii..",
    ".i........i.",
    ".i...aa...i.",
    "i...aaaa...i",
    "i...axxa...i",
    "i....aa....i",
    "dddddddddddd",
], L)
reg(G, "lend_ward", [
    "..aa........",
    ".axxa..iiii.",
    ".axxa.i....i",
    "..aa.i.aa..i",
    "..hh.i.aa..i",
    ".hhhh.i...i.",
    ".hhh...iii..",
    "..hh........",
], L)
reg(G, "return_light", [
    "....iiiiii..",
    "...i......i.",
    "..i........i",
    "..i....ii..i",
    "...i..iiii.i",
    "i...i..ii.i.",
    "ii...i...i..",
    "iii.........",
], L)
reg(G, "wisp_step", [
    "......aa....",
    ".....axxa...",
    "....axxxxa..",
    "...axxxxxa..",
    "....axxxa...",
    "..iiiaaaa...",
    ".i..........",
    "ii..........",
], L, post=[".........."])
reg(G, "mote_lance", [
    ".........ss.",
    "........ssxs",
    "......sssxs.",
    "..aasssss...",
    ".axxasss....",
    ".axxxa......",
    "..aaa.......",
], L)

# ---- Barrow Knight
reg(G, "grave_pall", [
    "..kkkkkkkk..",
    ".kvvvvvvvvk.",
    "kvvv.vv.vvvk",
    "kvv..vv..vvk",
    "kvvvvvvvvvvk",
    ".kvvv..vvvk.",
    "..kvv..vvk..",
    "...kv..vk...",
], L)
reg(G, "barrow_cleave", [
    "........vvv.",
    "......vvvvvv",
    "....vvvv..vv",
    "..vvvv....vv",
    ".vvv...kk.v.",
    "vvv...kkkk..",
    "vv....kkkk..",
    "......kkkk..",
], L)

# ---- Blank Idol
reg(G, "borrowed_face", [
    "..zzzzzzzz..",
    ".zzzzzzzzzz.",
    "zzzzzzzzzzzz",
    "zzeezzzzeezz",
    "zzzzzzzzzzzz",
    "zzzzzzzzzzzz",
    ".zzzeeeezzz.",
    "..zzzzzzzz..",
    "...zzzzzz...",
], L, post=["............"])

# ---- Brass Titan
reg(G, "piston_fist", [
    "dddd........",
    "dhhd..hhhh..",
    "dhhdhhhhhhh.",
    "dhhhhhhhhhhh",
    "dhhdhhhhhhh.",
    "dhhd..hhhh..",
    "dddd........",
], L, post=["..............ee", "..............ee"])
reg(G, "rivet_volley", [
    "......hh....",
    "..hh.hhhh.hh",
    "hhhh.hhhh.hh",
    "hhhh..hh.hhh",
    ".hh..hh..hh.",
    "....hhhh....",
    "..hh.hhhh.hh",
    ".hhhh.hh..hh",
], L)
reg(G, "bulkhead", [
    "dddddddddddd",
    "dzzzzzzzzzzd",
    "dzoozzzzoozd",
    "dzoozzzzoozd",
    "dzzzzssszzzd",
    "dzzzzssszzzd",
    "dzoozzzzoozd",
    "dzzzzzzzzzzd",
    "dddddddddddd",
], L)
reg(G, "overclock", [
    "..h.hh.h....",
    ".hhhhhhhh...",
    "hhhd..dhhh.f",
    ".hhd..dhh.ff",
    "hhhd..dhhhff",
    ".hhhhhhhh.f.",
    "..h.hh.h....",
], L)
reg(G, "steam_vent", [
    "...ii.ii....",
    "..iiiiiiii..",
    ".iiiiiiiiii.",
    "..iiiiiiii..",
    "....i..i....",
    "....zzzz....",
    "...zzzzzz...",
    "...dddddd...",
], L)

# ---- Brine
reg(G, "high_tide", [
    "......aa....",
    "....aaaaa...",
    "..aaaa..aa..",
    ".aaa.....aa.",
    "aaa......aaa",
    "aa.........a",
    "xxaaaaaaaaa.",
    "axxaaaaaaaa.",
    "aaaaaaaaaaaa",
], L)

# ---- Burrow Gnome
reg(G, "stonecloak", [
    "...dddd.....",
    "..dzzzzd....",
    ".dzzpppzd...",
    ".dzpppppzd..",
    "dzpppppppzd.",
    "dzpppddppzd.",
    "dzpppddppzd.",
    "dddddddddddd",
], L)

# ---- Cairn Golem
reg(G, "pin", [
    "...ssss.....",
    "...sxxs.....",
    "....ss......",
    "....ss......",
    "....ss......",
    "....ss......",
    "....dd......",
    "..zzzzzzzz..",
    ".zzzzzzzzzzz",
], L)

# ---- Charnel Golem
reg(G, "flesh_burst", [
    "r..ff..ff..r",
    ".rf.ffff.fr.",
    "..fffbbfff..",
    "rffbbbbbbffr",
    "rffbbbbbbffr",
    "..fffbbfff..",
    ".rf.ffff.fr.",
    "r..ff..ff..r",
], L)

# ---- Discord
reg(G, "unravel", [
    "...vvvvvv...",
    "..vv....vv..",
    ".vv.vvvv.vv.",
    ".v.vv..vv.v.",
    ".v.v.vv.v.v.",
    ".v.vv..v..v.",
    ".vv.vvv..vv.",
    "..vv......v.",
    "...vvvvv..v.",
    ".........vv.",
], L)

# ---- Drake
reg(G, "cauterise", [
    "......ff....",
    ".....ffff...",
    "....ffoff...",
    "....ffoff...",
    "...hhffffh..",
    "..hhh.ff.hh.",
    ".hh..........",
    "hh..........",
], L)
reg(G, "drake_breath", [
    "ss..........",
    "sss....f.ff.",
    "sss..ffffff.",
    "ssshffoofff.",
    ".sshhoooffff",
    "sss..ffffff.",
    "sss....f.ff.",
    "ss..........",
], L)

# ---- Gorgon
reg(G, "stone_gaze", [
    "...zzzzzz...",
    ".zzzxxxxzzz.",
    "zzxxeeeexxzz",
    "zxxeddddexxz",
    "zzxxeeeexxzz",
    ".zzzxxxxzzz.",
    "..dzzzzzzd..",
    "...dddddd...",
], L)
reg(G, "viper_brood", [
    "gg..gg......",
    "gggggg..gg..",
    "g.gg.g.gggg.",
    ".gg..gggg.g.",
    "..gggggg.gg.",
    ".gggg.gggg..",
    "gg..gggg....",
    "g...........",
], L, post=["..."])

# ---- Grave Regent
reg(G, "stay_of_death", [
    "....bbbb....",
    "...bbxxbb...",
    "....bbbb....",
    ".....bb.....",
    "..bbbbbbbb..",
    ".....bb.....",
    ".....bb.....",
    ".....bb.....",
], L)
reg(G, "raise_court", [
    "bb.bbbb.bb..",
    "bbbbbbbbbb..",
    ".bbbbbbbb...",
    ".bbeebbee...",
    ".bbbbeebb...",
    "..bbbbbb....",
    "..b.b.b.b...",
    "wwwwwwwwwwww",
], L)
reg(G, "reaping_arc", [
    "....vvvvvv..",
    "..vvvvvvvvv.",
    ".vvv......vv",
    "vvw.......vv",
    "vw.......vv.",
    "w.......vv..",
    "w..........",
    "w..........",
], L)
reg(G, "bone_tithe", [
    "bb.bb.......",
    ".bbbb...oo..",
    "..bb...oooo.",
    ".bbbb..oxxo.",
    "bb.bb..oxxo.",
    ".......oooo.",
    "........oo..",
], L)

# ---- Gravefiend
reg(G, "raise_ghouls", [
    "..b....b....",
    ".bbb..bbb...",
    ".bb....bb...",
    "..bbb.bbb...",
    "...bbbbb....",
    "..dddddddd..",
    ".dddddddddd.",
    "dddddddddddd",
], L)

# ---- Hael
reg(G, "mark_quarry", [
    "....ff......",
    "....ff......",
    "..ffffffff..",
    ".f........f.",
    "ff...ss...ff",
    "ff...ss...ff",
    ".f........f.",
    "..ffffffff..",
    "....ff......",
    "....ff......",
], L)
reg(G, "mazewall", [
    "zzzzzzzzzzzz",
    "z..........z",
    "z.zzzzzzzz.z",
    "z.z......z.z",
    "z.z.zzzz.z.z",
    "z.z.z..z.z.z",
    "z.z.z.zz.z.z",
    "z...z......z",
    "zzzzzzzz.zzz",
], L)
reg(G, "echo_sentry", [
    "...dddd.....",
    "..dzzzzd.vv.",
    "..dzeezd.vvv",
    "..dzzzzd.vv.",
    "...dzzd.vvv.",
    "...dzzd.vv..",
    "..dzzzzd....",
    ".dddddddd...",
], L)

# ---- Hoardscale
reg(G, "misers_scales", [
    ".....oo.....",
    "..oooooooo..",
    ".o...oo...o.",
    ".o...oo...o.",
    "oooo.oo.oooo",
    "oxxo.oo.oxxo",
    "oooo.oo.oooo",
    ".....oo.....",
    "...oooooo...",
], L)
reg(G, "hoard_pearl", [
    "..vvvvvvvv..",
    ".v.........v",
    "v....xxx....",
    "v...xyyxx...",
    "v...xyxxx...",
    "v....xxx....",
    ".v.........v",
    "..vvvvvvvv..",
], L)
reg(G, "gilded_breath", [
    "..oo........",
    ".oooo....o.o",
    ".oooo..oooooo",
    ".oooooooooooo",
    ".oooo..oooooo",
    ".oooo....o.o",
    "..oo........",
], L)
reg(G, "appraising_glare", [
    "..oooooooo..",
    ".oxxxxxxxxo.",
    "oxxeeeeeexxo",
    "oxeeddddeexo",
    "oxxeeeeeexxo",
    ".oxxxxxxxxo.",
    "..oooooooo.h",
    "..........h.",
], L)
reg(G, "coin_ward", [
    "..oooooooo..",
    ".ooxxxxxxoo.",
    "oooxoooooxoo",
    "oooxoooooxoo",
    "oooxxxxxxxoo",
    ".oooooooooo.",
    "..oooooooo..",
    "....oooo....",
], L)

# ---- Hollow Mail
reg(G, "rewind", [
    "...zzzzzz...",
    "..zz....zz..",
    ".zz......zz.",
    "zzzz.......z",
    "zzzzz......z",
    ".zz.......zz",
    "..zz.....zz.",
    "...zzzzzzz..",
], L)

# ---- Jinx Sovereign
reg(G, "call_the_debt", [
    ".hhhhhhhhh..",
    ".hxxxxxxxh..",
    ".hxxxxxxxh..",
    ".hhhhhhhhh..",
    ".hxxxxxxxh..",
    ".hxx.ooo.h..",
    ".hxxooxoo.h.",
    ".hhhhooohhh.",
], L)
reg(G, "evil_eye", [
    "....vvvv....",
    "..vvvxxvvv..",
    ".vvxxeeexxv.",
    "vvxxeddexxvv",
    ".vvxxeeexxv.",
    "..vvvxxvvv..",
    "....vvvv....",
    ".v..v..v..v.",
], L)
reg(G, "snake_eyes", [
    "iiiiii......",
    "iiiiii.iiiiii",
    "iieeii.iiiiii",
    "iieeii.iieeii",
    "iiiiii.iieeii",
    "iiiiii.iiiiii",
    ".......iiiiii",
], L, ox=1, oy=4)
reg(G, "black_cat", [
    "k..k........",
    "kkkk........",
    "kkoxkk......",
    "kkkkkk....k.",
    ".kkkkkk..kk.",
    ".kkkkkkkkk..",
    ".kkkkkkkk...",
    "..k.k.k.k...",
], L)
reg(G, "misrule", [
    "vv.vv.vv.vv.",
    "vvvvvvvvvvv.",
    ".vvvvvvvvv..",
    "..hhhhhhh...",
    "....vvv.....",
    "...vvvvv....",
    "....vvv.....",
    ".....v......",
], L)

# ---- Manticore
reg(G, "tail_spike", [
    "........ss..",
    ".......sxs..",
    "......sxs...",
    ".....sss....",
    "ff..ff......",
    "fff.ff......",
    ".ffff.......",
    "..ff........",
], L)
reg(G, "lions_roar", [
    "...ff.ff....",
    "..fffffff...",
    ".ffxefxeff..",
    ".ffffffff...",
    ".ffeeeeff.ii",
    ".fffddfff.ii",
    "..fffffff.ii",
    "...fff......",
], L)

# ---- Marionettist
reg(G, "string_puppet", [
    "wwwwwwww....",
    ".w.ww.w.....",
    ".w.ww.w.....",
    ".w.hh.w.....",
    ".w.hh.w.....",
    "..hhhh......",
    "..h..h......",
    ".hh..hh.....",
], L)
reg(G, "wooden_double", [
    "..wwww......",
    ".wwxxww.....",
    ".wwwwww.....",
    "..wwww......",
    ".wwwwww.....",
    "w.wwww.w....",
    "..w..w......",
    ".ww..ww.....",
], L)

# ---- Mimic
reg(G, "hidden_hold", [
    "wwwwwwwwwwww",
    "whhhhhhhhhhw",
    "wxxxxxxxxxxw",
    "wxexexexexew",
    "wwxxxxxxxxww",
    "wwwwwhhwwwww",
    "whhhhhhhhhhw",
    "wwwwwwwwwwww",
], L)

# ---- Oathbinder
reg(G, "keep_faith", [
    "dddddddddddd",
    "dsssssssssd.",
    "dssshhhsssd.",
    "dssshhhsssd.",
    ".dsshhhssd..",
    "..dsshhsd...",
    "...ddsdd....",
    ".....dd.....",
], L)
reg(G, "oathbrand", [
    "........ss..",
    ".......sxs..",
    "......sxs...",
    "..ff.sxs....",
    "..ffsxs.....",
    "..hhhs......",
    ".hhhw.......",
    "hhw.........",
], L)

# ---- Ocul
reg(G, "warding_eye", [
    "...aaaaaa...",
    "..axxxxxxa..",
    ".axxeeeexxa.",
    ".axeddddexa.",
    ".axxeeeexxa.",
    "..axxxxxxa..",
    "...axxxxa...",
    "....aaaa....",
], L)
reg(G, "searing_eye", [
    "..zzzz......",
    ".zxxxxz.....",
    "zxeeeexz.fff",
    "zeddddezffoo",
    "zxeeeexz.fff",
    ".zxxxxz.....",
    "..zzzz......",
], L)
reg(G, "blinking_eye", [
    "...vvvv.....",
    "..vxxxxv....",
    ".vxeeeexv...",
    ".vxeddexv.v.",
    "..vxeeexv...",
    "...vvvv..v.v",
    "............",
    "v.v.v.......",
], L)
reg(G, "stilling_eye", [
    "...aaaaaa...",
    "..axxxxxxa..",
    ".axxeeeexxa.",
    ".axeddddexa.",
    ".axxeeeexxa.",
    "..axxxxxxa..",
    "...aiaaia...",
    "....aaaa....",
], L)
reg(G, "mirror_eye", [
    "..zzzz.zzzz.",
    ".zxxxxzxxxxz",
    "zxeedzzdeexz",
    "zxeedzzdeexz",
    ".zxxxxzxxxxz",
    "..zzzz.zzzz.",
], L)
reg(G, "draining_eye", [
    "...vvvvvv...",
    "..vxxxxxxv..",
    ".vxxeeeexxv.",
    ".vxeddddexv.",
    ".vxxeeeexxv.",
    "..vxxxxxxv..",
    "...vvvvvv...",
    "....rr.rr...",
    "....rr..r...",
], L)

# ---- Ogre
reg(G, "maul", [
    "......ww....",
    ".....wwww...",
    "....wwwww...",
    "...wwwww....",
    "..ww.ww.....",
    ".hww........",
    "hhw.........",
    "hh..........",
], L)
reg(G, "hunker", [
    "...zzzzzz...",
    "..zzzzzzzz..",
    ".zzxxzzzzzz.",
    "zzxxzzzzzzzz",
    "zzzzzzzzzzzd",
    "zzzzzzzzzzdd",
    ".zzzzzzzzdd.",
    "..dddddddd..",
], L)
reg(G, "boulder_toss", [
    "....zzzz....",
    "...zxxzzz...",
    "..zxxzzzzz..",
    "..zzzzzzzd..",
    "...zzzzzdd..",
    "....dddd....",
    "i..........",
    "ii.........",
], L, post=["............", "............", "............", "............", "..........."])
reg(G, "ground_stomp", [
    "..hhhh......",
    ".hhhhhh.....",
    ".hhhhhh.....",
    "..hhhh......",
    "ssssssssssss",
    "d.dd.dd.dd.d",
    ".d..d..d..d.",
], L)
reg(G, "drag_down", [
    "....hh......",
    "...hhhh.....",
    "..hhhhhh....",
    "...hhhh.....",
    "....ss......",
    "....ss......",
    "..dddddddd..",
    ".dddddddddd.",
], L)

# ---- Omen Crow
reg(G, "foretell", [
    "...kkkk.....",
    "..kkkkkk....",
    ".kkexkkkoo..",
    ".kkkkkkkoo..",
    "..kkkkkk....",
    "...kkkk.....",
    "...o..o.....",
    "..oo.oo.....",
], L)
reg(G, "crows_curse", [
    "..kkkk..vv..",
    ".kkkkkk.vv..",
    "kkxkkkkkvvv.",
    "kkkkkkkk.vv.",
    ".kkkkkk..vv.",
    "..kkkk..bbbb",
    "........bebe",
    ".........bb.",
], L)

# ---- Orc Shaman
reg(G, "warding_chant", [
    "....ww......",
    "...wwww..vv.",
    "..wwxxww.vvv",
    "..wwwwww.vv.",
    "...wwww..vvv",
    "....ww....vv",
    "....ww......",
    "...wwww.....",
], L)

# ---- Orc Warchief
reg(G, "war_cry", [
    "ff.ff.ff.ff.",
    ".ffffffff...",
    "..ffffff....",
    ".ffeeeeff.ii",
    ".ffeddeff.ii",
    ".ffeeeeff.ii",
    "..ffffff....",
], L)
reg(G, "war_banner", [
    "wwwwwwwwww..",
    "w.rrrrrrrr..",
    "w.rrbbbbrr..",
    "w.rrbbbbrr..",
    "w..rrbbrr...",
    "w...rrrr....",
    "w....rr.....",
    "w...........",
    "w...........",
], L)
reg(G, "loom", [
    "...gggg.....",
    "..gggggg....",
    ".gggggggg...",
    "gggggggggg..",
    "ggg.gg.ggg..",
    "gg..gg..gg..",
    "g...gg...g..",
    "....gg......",
], L)

# ---- Ossuary Knight
reg(G, "leech_strike", [
    "........ss..",
    ".......sxs..",
    "......sxs...",
    ".....sxs.rr.",
    "..hhsxs.rrrr",
    "...hhs..rrrr",
    "..wwh....rr.",
    ".ww.........",
], L)
reg(G, "marrow_lance", [
    "..........bb",
    "........bbbb",
    "......bbbbb.",
    "....bbbbb...",
    "..bbbbb.....",
    "bbbbb.......",
    "bb.bb.......",
], L)
reg(G, "bone_ward", [
    "..bbbbbbbb..",
    ".bbbbbbbbbb.",
    "bbddbbbbddbb",
    "bbbbbbbbbbbb",
    ".bbddbbddbb.",
    ".bbbbbbbbbb.",
    "..bbbbbbbb..",
    "....bbbb....",
], L)

# ---- Ramhorn
reg(G, "rooted_stance", [
    "..hhhh.hhh..",
    ".hh..hhh..h.",
    ".h..hh.h..h.",
    ".hh.hh.hh.h.",
    "..hhhhhhhh..",
    "....wwww....",
    "..w.wwww.w..",
    ".ww.w..w.ww.",
    "w...w..w...w",
], L)

# ---- Redbellow
reg(G, "lend_voice", [
    ".iiiiiiii...",
    "i........i..",
    "i.fff.f..i..",
    "i........i..",
    ".iiiiii.i...",
    "......ii....",
    "......i.....",
    "...hhhh.....",
    "..hhhhhh.cc.",
], L)

# ---- Ridge Stalker
reg(G, "skewer_shot", [
    "............",
    "ss.zz.zz.zz.",
    "sssdddddddd.",
    "ss.zz.zz.zz.",
    "............",
], L, ox=2, oy=4)
reg(G, "scree_burst", [
    "..z...z.....",
    ".zzz.zzz.z..",
    "..z.zzzzzzz.",
    "z..zzzzzzz..",
    "zzz.zzzzz.z.",
    ".z...zzz.zzz",
    "...z.....z..",
], L)
reg(G, "weak_point", [
    "..zzzzzzzz..",
    ".zzzzzzzzzz.",
    "zzzzzfzzzzzz",
    "zzzzzfzzzzzz",
    "zzzfffffzzzz",
    "zzzzzfzzzzzz",
    ".zzzzfzzzzz.",
    "..dzzzzzzd..",
], L)

# ---- Rimefox
reg(G, "frost_fangs", [
    "bbbbbbbbbbbb",
    "bxbbbbbbbbxb",
    ".bxb....bxb.",
    "..bb....bb..",
    "...c....c...",
    "..ccc..ccc..",
    "...c....c...",
], L)
reg(G, "snowveil", [
    "..........ic",
    ".......iiicc",
    ".....iiiic..",
    "..iiiiicc...",
    "iiiiicc.....",
    "..iiicc.....",
    ".....cc.....",
], L)

# ---- Rotgull Serpent
reg(G, "scurvy_gulls", [
    "ii...ii..ii.",
    "iiiiiiiiiiii",
    ".iiv.iivii..",
    "..iv..iv....",
    "............",
    ".ii.....ii..",
    "iiiiii.iiii.",
], L)
reg(G, "rot_wake", [
    "g....g......",
    ".gg.gg..g.g.",
    "gggggggggggg",
    "gvvvvvvvvvvg",
    "gggggggggggg",
    ".g.gg.g..gg.",
    "..g...g...g.",
], L)

# ---- Saurian Scout
reg(G, "heat_sight", [
    "..f..f..f...",
    "..f..f..f...",
    "..gggggggg..",
    ".gggxxxxggg.",
    "gggxefxxxggg",
    "gggxffxxxggg",
    ".gggxxxxggg.",
    "..gggggggg..",
], L)

# ---- Slatehide
reg(G, "martyrs_casket", [
    "...dwwwd....",
    "..dwhhhwd...",
    ".dwwhhhwwd..",
    ".dwwwhwwwd..",
    ".dwwhhhwwd..",
    "..dwwwwwd...",
    "...dwwwd....",
    "....ddd.....",
], L)
reg(G, "slate_bash", [
    "....zzzzzz..",
    "...zxxxzzzz.",
    "..zxxzzzzzzd",
    "..zzzzzzzzdd",
    "..zzzzzzzdd.",
    "...zzzzzdd..",
    "ii.dddddd...",
    "ii..........",
], L)
reg(G, "shed_plates", [
    "zz....zz....",
    "zzz..zzz.zz.",
    ".zz...zz.zzz",
    "..ddddd..zz.",
    ".dzzzzzd....",
    "dzzzzzzzd...",
    ".dzzzzzd....",
    "..ddddd.....",
], L)
reg(G, "bedrock", [
    "............",
    "..zzzzzzzz..",
    ".zxxzzzzzzd.",
    "zzxzzzzzzzzd",
    "zzzzzzzzzzzd",
    "dzzzzzzzzzdd",
    "dddddddddddd",
    "dzdzdzdzdzdz",
], L)
reg(G, "quarry_wall", [
    "zzzzdzzzzzzd",
    "zxxzdzxxzzzd",
    "dddddddddddd",
    "zzdzzzzdzzzz",
    "zxdzxxxdzxxz",
    "dddddddddddd",
    "zzzzdzzzzzzd",
    "zxxzdzxxzzzd",
], L)

# ---- Slime
reg(G, "mire", [
    "............",
    "...gg..gg...",
    ".gggggggggg.",
    "gggxggggxggg",
    "ggggggggggg.",
    ".gggggggggg.",
    "..gg.gggg.g.",
], L)

# ---- Squallmaw
reg(G, "undertow", [
    "..aaaaaaaa..",
    ".aa......aa.",
    "aa.aaaaaa.aa",
    "a.aa....aa.a",
    "a.a.aaaa.a.a",
    "a.a.a..a.a.a",
    "a.aa.aa..a..",
    ".aa.......a.",
    "..aaaaaaaa..",
], L)
reg(G, "thunderclap", [
    "..iiii.iiii.",
    ".iiiiiiiiii.",
    "iiiiiiiiiiii",
    ".iiiiiiiiii.",
    "....ssss....",
    "...ssss.....",
    "....ssss....",
    "...ss.......",
], L)
reg(G, "squalls_eye", [
    "..iiiiiiii..",
    ".ii......ii.",
    "ii..iiii..ii",
    "i..ii..ii..i",
    "i..i.aa.i..i",
    "i..ii..ii..i",
    "ii..iiii..ii",
    ".ii......ii.",
    "..iiiiiiii..",
], L)
reg(G, "maw_snap", [
    "zzzzzzzzzzzz",
    "zxzxzxzxzxzx",
    ".z.z.z.z.z.z",
    "............",
    "x.x.x.x.x.x.",
    "zxzxzxzxzxzx",
    "zzzzzzzzzzzz",
], L)
reg(G, "breach", [
    "...aa.......",
    "..aaaaa.....",
    ".aaaxaaaa.aa",
    "aaaaaaaaaaaa",
    ".aaaaaaa.aa.",
    "aa..aa..a...",
    "xxxxaxxxxxxx",
    "aaaaaaaaaaaa",
], L)

# ---- Stormcoil
reg(G, "arc_release", [
    "....ssss....",
    "...ssxxs....",
    "....ssxxs...",
    "...ssss.....",
    ".iiiiiii....",
    "iizzzzzzii..",
    ".iiiiiii....",
], L)
reg(G, "live_wire", [
    "ddd.dd.ddd..",
    "dzzdzzdzzd..",
    "dzzzzzzzzd..",
    ".dzzzzzzd...",
    "dzzdzzdzzd..",
    "ddd.dd.ddd..",
    "....ss......",
    "...ss.......",
], L)

# ---- Tainted Shade
reg(G, "smear", [
    "............",
    ".kkk..kk....",
    "kkvvkkkvkk..",
    "kvvvvvvvvvk.",
    "kkvvvvkvvkkk",
    ".kkkkk.kkkk.",
    "............",
], L)
reg(G, "shadeform", [
    "...kkkk.....",
    "..kkkkkk....",
    "..kkxkkk....",
    "...kkkk.....",
    "..kkkkkk....",
    ".kkkkkkkk...",
    ".kk.kk.kk...",
    "kk..kk..kk..",
], L)

# ---- Thrice-Risen
reg(G, "risen_altar", [
    ".....ff.....",
    "....ffff....",
    "....ffof....",
    ".....ff.....",
    "..zzzzzzzz..",
    "..zxxzzzzd..",
    "...zzzzzd...",
    "..dddddddd..",
], L)
reg(G, "pale_thrall", [
    "...bbbb.....",
    "..bbbbbb....",
    "..beebee....",
    "..bbbbbb....",
    "...bbbb.....",
    "..bbbbbb.bb.",
    ".bb.bb.bb...",
    "....bb......",
], L)
reg(G, "winter_pall", [
    "..cccccccc..",
    ".cxxxxxxxxc.",
    "cxxxcccccxxc",
    "cxxcc..ccxxc",
    "cxxxcccccxxc",
    ".cxxxxxxxxc.",
    "..c.cc.cc.c.",
    "..c..c..c...",
], L)

# ---- Tide Broker
reg(G, "unfair_terms", [
    ".hhhhhhhhh..",
    ".hxxxxxxxh..",
    ".hxxxxxxxh..",
    ".hxxxxxxxh..",
    ".hxxx.rrrh..",
    ".hhhh.rrrh..",
    "......rr....",
], L)
reg(G, "borrowed_tide", [
    "..oooooooo..",
    ".ooxxxxxxoo.",
    "ooxxaaxxxxoo",
    "ooxaaxaaxxoo",
    "ooxxxxxxaaoo",
    ".ooxxxxxxoo.",
    "..oooooooo..",
], L)

# ---- Trench Colossus
reg(G, "deep_form", [
    "...dddd.....",
    "..dzzzzd....",
    ".dzzzzzzd...",
    "dzzzzzzzzd..",
    "dzzccczzzd..",
    "dzzzzzzzzd..",
    "dzzd..dzzd..",
    "ddd....ddd..",
], L)
reg(G, "pressure", [
    "aaaaaaaaaaaa",
    "..a..a..a...",
    "..a..a..a...",
    ".aaa.aaa.aaa",
    "..a..a..a...",
    "dddddddddddd",
    "dzdzdzdzdzdz",
], L)
reg(G, "trench_hammer", [
    "dddddd......",
    "dzzzzzdww...",
    "dzzzzzzdww..",
    "dzzzzzzdww..",
    "dzzzzzd.ww..",
    "dddddd...ww.",
    ".........ww.",
    "..........w.",
], L)
reg(G, "abyss_lantern", [
    "....aa......",
    "....a.aa....",
    "...aa.a.....",
    "..kkkkkk....",
    ".kkkkkkkk...",
    ".kkexxkkk...",
    ".kkkxxkkk...",
    "..kkkkkk....",
    "...x.x.x....",
], L)

# ---- Troll
reg(G, "frenzy", [
    "f..f..f..f..",
    ".ffffffff...",
    "ffeffeffeff.",
    "ffffffffff..",
    "feeeeeeeef..",
    "ffxfxfxfff..",
    ".ffffffff...",
], L)
reg(G, "knit_flesh", [
    "............",
    "hhhhhhhhhhhh",
    "hrrxrrxrrxrh",
    "hxrrxrrxrrxh",
    "hhhhhhhhhhhh",
    "....gg......",
    "..gggggg....",
    "....gg......",
], L)

# ---- Vampire
reg(G, "blood_mark", [
    "....rr......",
    "...rrrr.....",
    "..rrrrrr....",
    ".rrrxrrrr...",
    ".rrrrrrrr...",
    "..rrrrrr....",
    "...rrrr.....",
], L, post=[])
reg(G, "red_thirst", [
    "..ii....ii..",
    "..iii..iii..",
    "...ii..ii...",
    "............",
    "...hhhhhh...",
    "...hrrrrh...",
    "....hrrh....",
    ".....hh.....",
    "....hhhh....",
], L)
reg(G, "borrowed_blood", [
    "..rr....vv..",
    ".rrrr..vvvv.",
    ".rrrr..vvvv.",
    "..rr....vv..",
    "............",
    "..hhhhhhhh..",
    "...hrrvhh...",
    "....hhhh....",
], L)

# ---- Wailwing
reg(G, "wasting_wail", [
    "..vvvvvv....",
    ".vvvvvvvv.v.",
    ".vveevveev.v",
    ".vvvvvvvv.v.",
    ".vveeeevv.v.",
    "..vveevv....",
    "...vvvv.....",
], L)
reg(G, "carrion_flock", [
    "kk....kk....",
    "kkkk.kkkk.kk",
    ".kkkkkkkkkkk",
    "..kkk.kkk.kk",
    "............",
    ".kk......kk.",
    "kkkk.kk.kkkk",
], L)
reg(G, "false_face", [
    "..xxxxxx....",
    ".xxxxxxxx...",
    "xxexxxxexx..",
    "xxxxxxxxxx..",
    "xxxxeexxxx..",
    ".xxxxxxxx...",
    "..xxxxxx....",
], L)
reg(G, "stoop", [
    "kk..........",
    "kkkk........",
    ".kkkkk......",
    "..kkkkkk....",
    "...kkkkoo...",
    "....kkko....",
    ".....kk.....",
    "......ss....",
], L)
reg(G, "shriek", [
    "......ii....",
    "..kk.i..i...",
    ".kkkk.i..i..",
    "kkexk..i..i.",
    ".kkkk.i..i..",
    "..kk.i..i...",
    "......ii....",
], L)
