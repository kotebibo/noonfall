"""Consumables and tools (torch and ration are in icons.py): flare, salves, the compass, five draughts, scrolls,
the essence phial, whisperstone, pack and pocket ring. Draught size shows in the glass: small, medium, great and
grand grow taller and fuller; the soul draught is violet.
"""

from __future__ import annotations

from .kit import reg

G = "items"
L = "s=BLADE d=DARKM w=WOOD b=BONE g=GREEN f=FIRE r=BLOOD v=SOULR i=WHITER o=GOLD c=FROSTY a=SEA k=SHADE h=BRASS z=IRONR p=CLOTH e=@ink x=WHITER y=@white l=LAMP n=@lantern q=SKIN"

reg(G, "flare", [
    "......l.l...",
    ".....lnl....",
    "....lnnnl...",
    ".....lll....",
    "....rrrr....",
    "....rrrr....",
    "....rrrr....",
    "....rbbr....",
    "....rrrr....",
    "....dddd....",
], L)
reg(G, "antidote", [
    "....dd......",
    "....hh......",
    "...dxxd.....",
    "..dxggxd....",
    ".dxgggggxd..",
    ".dxgggggxd..",
    "..dxgggxd...",
    "...dddd.....",
], L)
reg(G, "bandage", [
    "..xxxxxxxx..",
    ".xxxxxxxxxx.",
    ".xxrxxxxrxx.",
    ".xxxxrrxxxx.",
    ".xxrxxxxrxx.",
    ".xxxxxxxxxx.",
    "..xxxxxxxx..",
], L)
reg(G, "portal_compass", [
    "...hhhhhh...",
    "..hxxxxxxh..",
    ".hxxxfxxxxh.",
    ".hxxxffxxxh.",
    ".hxxxfxxxxh.",
    ".hxxxxxxxxh.",
    "..hxxxxxxh..",
    "...hhhhhh...",
], L)


reg(G, "draught_small", [
    "....hh......",
    "....dd......",
    "...dxxd.....",
    "..dxrrxd....",
    "..dxrrxd....",
    "...dddd.....",
], L)
reg(G, "draught_medium", [
    "....hh......",
    "....dd......",
    "...dxxd.....",
    "..dxrrxd....",
    ".dxrrrrxd...",
    ".dxrrrrxd...",
    ".dxrrrrxd...",
    "..dddddd....",
], L)
reg(G, "draught_great", [
    "....hh......",
    "....dd......",
    "...dxxd.....",
    "..dxrrxd....",
    ".dxrrrrxd...",
    "dxrrrrrrxd..",
    "dxrrrrrrxd..",
    "dxrrrrrrxd..",
    ".dxrrrrxd...",
    "..dddddd....",
], L)
reg(G, "draught_grand", [
    "....hh......",
    "....hh......",
    "...dxxd.....",
    "...dxxd.....",
    "..dxrrxd....",
    ".dxrrrrxd...",
    "dxrrrrrrxd..",
    "dxrrrrrrxd..",
    "dxrrfrrrxd..",
    "dxrrrrrrxd..",
    ".dxrrrrxd...",
    "..dddddd....",
], L, post=["..........l.", ".........lll", "..........l."])
reg(G, "draught_soul", [
    "....hh......",
    "....dd......",
    "...dxxd.....",
    "..dxvvxd....",
    ".dxvvvvxd...",
    ".dxvvvvxd...",
    ".dxvvvvxd...",
    "..dddddd....",
], L)
reg(G, "scroll_stillbind", [
    "..hhhhhhhh..",
    ".hqqqqqqqqh.",
    "..qqeeeeqq..",
    "..qqqqqqqq..",
    "..qqeeeeqq..",
    "..qqqqqqqq..",
    ".hqqqqqqqqh.",
    "..hhhhhhhh..",
], L)
reg(G, "scroll_tether", [
    "..hhhhhhhh..",
    ".hqqqqqqqqh.",
    "..qqqrrqqq..",
    "..qqrrrrqq..",
    "..qqqrrqqq..",
    "..qqeeeeqq..",
    ".hqqqqqqqqh.",
    "..hhhhhhhh..",
], L)
reg(G, "essence_phial", [
    "....ww......",
    "....dd......",
    "...dxxd.....",
    "...dxxd.....",
    "..dxvvxd....",
    ".dxvvvvxd...",
    ".dxvvvvxd...",
    "..dxvvxd....",
    "...dddd.....",
], L)
reg(G, "whisperstone", [
    "...zzzzz....",
    "..zxxzzzz...",
    ".zxzzzzzzz..",
    ".zzzzzvvzd..",
    ".zzzzvvvzd..",
    "..zzzzzzd...",
    "...dddd.....",
], L, post=["..v.........", ".v..........", "............", ".........v..", "........v..."], poy=3)
reg(G, "expandable_pack", [
    "...wwwwww...",
    "..wwwwwwww..",
    ".wwhhhhhhww.",
    ".wwwwwwwwww.",
    ".wwhwwwwhww.",
    ".wwhwwwwhww.",
    ".wwwwwwwwww.",
    "..wwwwwwww..",
], L)
reg(G, "pocket_ring", [
    "....vvvv....",
    "...vxxxxv...",
    "..hh.vv.hh..",
    ".hh......hh.",
    ".h........h.",
    ".hh......hh.",
    "..hhhhhhhh..",
], L)
