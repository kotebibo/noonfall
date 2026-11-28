"""Relics of the Reckoning: one icon per written entry, id relic_<number>, plus relic_unknown for a secret entry.

Tier is carried by the setting: four-digit relics are plain metal and wood, three-digit add gold, two-digit add
soul-light, one-digit relics glow (a lantern or white edge).
"""

from __future__ import annotations

from .kit import reg

G = "relics"
L = "s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA k=SHADE h=BRASS z=IRONR p=CLOTH e=@ink x=WHITER y=@white l=LAMP n=@lantern"

reg(G, "relic_9311", [   # Rimeseal Ring
    "....aaaa....",
    "...axxxxa...",
    "...axaaxa...",
    "....aaaa....",
    "..zz.zz.zz..",
    ".zz......zz.",
    ".z........z.",
    ".zz......zz.",
    "..zzzzzzzz..",
], L)
reg(G, "relic_8142", [   # Bulwark Greaves
    "...zzzzz....",
    "...zzzzz....",
    "...zxzzz....",
    "...zzzzz....",
    "..zzzzzzzz..",
    ".zzzzzzzzzzz",
    "zzzzzzzzzzzd",
    "dddddddddddd",
], L)
reg(G, "relic_7350", [   # Gravecheat
    "...bbbbbb...",
    "..bbbbbbbb..",
    ".bbbbbbbbbb.",
    ".bbeebbeebb.",
    ".bbeebbeebb.",
    "..bbbbbbbb..",
    "..bb.bb.bb..",
    "...bbbbbb...",
], L)
reg(G, "relic_7007", [   # Gambler's Torc
    "..oo....oo..",
    ".ooo....ooo.",
    "oo........oo",
    "o..........o",
    "o..........o",
    "oo........oo",
    ".oo......oo.",
    "..oooooooo..",
], L)
reg(G, "relic_6120", [   # Lodestone Charm
    "rr......ss..",
    "rr......ss..",
    "rr......ss..",
    "rrr....sss..",
    ".rrr..sss...",
    "..rrrsss....",
    "...zzzz.....",
], L, post=["............", "..........ii"])
reg(G, "relic_4471", [   # Moth-Glass Lantern
    "....dd......",
    "...dzzd.....",
    "..dxxxxd....",
    "..dxnnxd....",
    "..dxnnxd....",
    "..dxxxxd....",
    "..dzzzzd....",
    "...dddd.....",
], L, post=[])
reg(G, "relic_2907", [   # Warder's Vambrace
    "..zzzzzzz...",
    ".zzxxxzzzz..",
    ".zzzzzzzzz..",
    ".zzhzzzhzz..",
    ".zzzzzzzzz..",
    "..zzzzzzz...",
    "..zzzzzzz...",
    "...ddddd....",
], L)
reg(G, "relic_1648", [   # Quickening Glass
    "dddddddddd..",
    ".dxxxxxxd...",
    "..dxxxxd....",
    "...dxxd.....",
    "....dd......",
    "...dvvd.....",
    "..dvvvvd....",
    "dddddddddd..",
], L)
reg(G, "relic_866", [   # Cinder Ward
    "...hhhh.....",
    "..hffffh....",
    ".hffoofffh..",
    ".hffooffh...",
    "..hffffh....",
    "...hhhh.....",
    "....hh......",
    "...hhhh.....",
], L)
reg(G, "relic_740", [   # Oracle's Lens
    "...hhhhhh...",
    "..hxxxxxxh..",
    ".hxxeeeexxh.",
    ".hxeddddexh.",
    ".hxxeeeexxh.",
    "..hxxxxxxh..",
    "...hhhhhhh..",
    ".........hh.",
    "..........hh",
], L)
reg(G, "relic_618", [   # Stalwart Buckle
    "wwwwwwwwwwww",
    "wwhhhhhhhhww",
    "wwhwwwwwwhww",
    "wwhwhhhhwhww",
    "wwhwhhhhwhww",
    "wwhwwwwwwhww",
    "wwhhhhhhhhww",
    "wwwwwwwwwwww",
], L)
reg(G, "relic_512", [   # Wallbreaker
    "zzzz.dd.dd..",
    "zzzzzzzzzz..",
    "zxzzzzzzzzd.",
    "zzzzzzzzzzd.",
    ".zzzzzzzzd..",
    "..hhhhhhh...",
    "..hhhhhhh...",
], L)
reg(G, "relic_137", [   # Quarry Brand
    "wwww........",
    "wwww........",
    ".ww.........",
    "..ww........",
    "...dd.......",
    "....dddddd..",
    "....dffffd..",
    ".....dffd...",
    "......dd....",
], L)
reg(G, "relic_71", [   # Wellspring Stone
    "...zzzz.....",
    "..zxxzzz....",
    ".zxzzzzzz...",
    ".zzzzzzzzd..",
    "..zzzzzzd...",
    "...dddd.....",
    "..a.a...a...",
    ".aaa.a.aaa..",
], L)
reg(G, "relic_44", [   # Noon Door
    "...zzzzzz...",
    "..zzzzzzzz..",
    ".zzzfffzzzz.",
    ".zzfooofzzz.",
    ".zzfooofzzz.",
    ".zzzfffzzzz.",
    ".zzzzzzzzzz.",
    ".zzzzzzzzzz.",
    "dddddddddddd",
], L)
reg(G, "relic_38", [   # Stillwater Torc
    "..aa....aa..",
    ".aaa....aaa.",
    "aa........aa",
    "a..........a",
    "a..........a",
    "aa........aa",
    ".aa......aa.",
    "..aaaaaaaa..",
], L)
reg(G, "relic_23", [   # Riftwright's Key
    "..oooo......",
    ".oo..oo.....",
    ".o....o.....",
    ".oo..oo.....",
    "..oooo......",
    "...oo.......",
    "...ooooo....",
    "...oo.oo....",
    "...ooooo....",
], L)
reg(G, "relic_7", [   # The Unshuttered Eye
    "..l..l..l...",
    "...l.l.l....",
    "..zzzzzzzz..",
    ".zxxxxxxxxz.",
    "zxxeeeeeexxz",
    "zxeeddddeexz",
    ".zxxeeeexxz.",
    "..zzzzzzzz..",
], L)
reg(G, "relic_3", [   # The Lampwright's Heart
    "..rr....rr..",
    ".rrrr..rrrr.",
    "rrlrrrrrrrrr",
    "rllrrrrrrrrr",
    "rrrrrrrrrrr.",
    ".rrrrrrrrr..",
    "..rrrrrrr...",
    "...rrrrr....",
    "....rrr.....",
], L)
reg(G, "relic_unknown", [   # a secret entry, not yet appraised
    "..ppppppp...",
    ".pxxxxxxxp..",
    ".pxx.eeexp..",
    ".pxxxxeexp..",
    ".pxxxeexxp..",
    ".pxxxxxxxp..",
    ".pxxxeexxp..",
    "..ppppppp...",
], L)
