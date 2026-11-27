"""The 44 essence orbs that icons.py does not draw: one orb each, same recipe as icons.essence().

An orb is a base shape (disc, square or drop) shaded with the family's ramp, a silhouette that names the creature
(ears, horns, a crown ...), a dark emblem on its belly and a white glint on the top-left. Wardens and floor lords
are rainbow orbs: soul ramp, as Hoarfang's is.
"""

from __future__ import annotations

import numpy as np

from .kit import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RIME, SLATE,
                  SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE, Icon, add, disc, poly, rect)

# family ramps, dark, mid, light
R_GREEN = (GOBLIN, VENOM, RIME)
R_DGREEN = (PINE, GOBLIN, VENOM)
R_ORC = (PINE, GOBLIN, TAN)
R_STONE = (DEEP, SLATE, STEEL)
R_SLAB = (SLATE, STEEL, ICE)
R_BONE = (TAN, FAIR, RIME)
R_WOOD = (BARK, LEATHER, TAN)
R_BRASS = (LEATHER, TAN, FAIR)
R_FIRE = (BRICK, EMBER, FLAME)
R_RED = (MAROON, BRICK, EMBER)
R_SEA = (SLATE, STEEL, ICE)
R_FROST = (STEEL, ICE, WHITE)
R_SOUL = (DEEP, SOUL_DARK, SOUL_LIGHT)
R_PALESOUL = (SOUL_DARK, SOUL_LIGHT, RIME)
R_IRON = (SLATE, IRON, RIME)
R_SHADE = (INK, DEEP, SOUL_DARK)
R_GOLD = (EMBER, FLAME, FAIR)
R_PELT = (BARK, LEATHER, FAIR)


def _mirror(pts):
    return [(16 - x, y) for x, y in pts]


def base_mask(kind: str) -> np.ndarray:
    if kind == "square":
        m = rect(3, 4, 13, 14)
        for x, y in [(3, 4), (12, 4), (3, 13), (12, 13)]:
            m[y, x] = False
        return m
    if kind == "wide":
        return disc(8, 10, 5.2) | rect(3, 8, 13, 13)
    if kind == "drop":
        return disc(8, 10, 4.6) | poly([(8, 2.5), (11.5, 8), (4.5, 8)])
    return disc(8, 9, 5)


def orb(ramp, ec, extras=(), emblem=(), base="disc", y0=None, x0=6, sparkle=False, glint=True) -> np.ndarray:
    m = base_mask(base)
    for pts in extras:
        m = m | (poly(pts) if len(pts) >= 3 else m)
    ic = Icon().paint(m, ramp)
    rows = list(emblem)
    if rows:
        top = (9 - len(rows) // 2) if y0 is None else y0
        for y, r in enumerate(rows):
            for x, ch in enumerate(r):
                if ch == "#":
                    ic.img[top + y, x0 + x] = ec
                elif ch == "o":
                    ic.img[top + y, x0 + x] = WHITE
    if glint:
        ic.img[7, 5] = WHITE
        ic.img[7, 6] = WHITE
        ic.img[8, 5] = WHITE
    if sparkle:
        ic.after([(14, 1), (13, 2), (14, 2), (15, 2), (14, 3)], WHITE)
    return ic.done()


def horns(x, y, tip_x, tip_y, w=2.0):
    """A horn on each side of the head: base points near the orb, tip outward and up."""
    left = [(x, y), (tip_x, tip_y), (x + w, y - 1.5)]
    return [left, _mirror(left)]


# id: (ramp, emblem colour, extras, emblem rows, options)
ESSENCES = {
    "burrow_gnome": (R_WOOD, BARK, [[(5, 5.5), (8, 0.8), (11, 5.5)], [(4, 6.5), (12, 6.5), (11, 4.5), (5, 4.5)]],
                     ["#.#.#", ".###.", "..#.."], {}),
    "slime": (R_GREEN, PINE, [[(2, 13.5), (2.6, 9), (13.4, 9), (14, 13.5)], [(7, 3.5), (8, 1.4), (9, 3.5)]],
              ["#.#", "...", ".#."], {"base": "wide"}),
    "cairn_golem": (R_SLAB, DEEP, [[(6, 1.5), (10, 1.5), (10, 5), (6, 5)], [(2, 6), (5, 6), (5, 9), (2, 9)],
                                   [(11, 6), (14, 6), (14, 9), (11, 9)]],
                    ["..#..", ".###.", "#####"], {"base": "square"}),
    "gravefiend": (R_BONE, BARK, horns(4.8, 5.5, 3, 1.6) + [[(3, 12), (1.4, 14.5), (4.5, 14)]],
                   ["#...#", "..#..", ".#.#."], {}),
    "hollow_mail": (R_IRON, DEEP, [[(8, 0.8), (9.8, 4.5), (6.2, 4.5)], [(3, 8), (3, 12), (1.5, 12.5), (1.5, 8.5)]],
                    ["#####", "..#..", "..#.."], {"base": "square"}),
    "orc_shaman": (R_ORC, MAROON, [[(4, 5.5), (3, 1), (6, 4.5)], [(7, 4.5), (8, 0.6), (9, 4.5)], [(12, 5.5), (13, 1), (10, 4.5)]],
                   ["#.#.#", ".###.", "..#.."], {}),
    "saurian_scout": (R_DGREEN, FLAME, [[(8, 7), (11.5, 3), (14.8, 6.5), (13, 8.5)], [(4, 12), (1.2, 14), (4.5, 14)]],
                      ["..#..", ".###.", "..#.."], {}),
    "ridge_stalker": (R_IRON, DEEP, [[(4, 5.5), (5.5, 1.5), (7, 4.5)], [(7, 4.5), (8.5, 0.8), (10, 4.5)], [(9, 4.5), (11.5, 1.5), (12.5, 5.5)]],
                      ["#.#.#", ".#.#.", "#.#.."], {}),
    "charnel_golem": (R_BONE, BRICK, [[(1.5, 6), (5, 6), (5, 10), (1.5, 9)], [(11, 6), (14.5, 6), (14.5, 9), (11, 10)]],
                      ["#####", ".....", "#####"], {"base": "square"}),
    "ossuary_knight": (R_BONE, DEEP, [[(8, 0.8), (9.6, 4.5), (6.4, 4.5)]],
                       ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"], {"y0": 7}),
    "rimefox": (R_FROST, STEEL, [[(4.5, 7), (4.2, 1.2), (7.5, 4.5)], [(11.5, 7), (11.8, 1.2), (8.5, 4.5)], [(12, 12), (15, 11), (14.5, 14.5)]],
                ["#.#.#", ".###.", "..#.."], {}),
    "ramhorn": (R_BRASS, BARK, [[(3.5, 6), (1, 7), (0.8, 11), (3, 12.5), (4.5, 10)], [(12.5, 6), (15, 7), (15.2, 11), (13, 12.5), (11.5, 10)]],
                ["#####", "#...#", "..#.."], {}),
    "mimic": (R_WOOD, BARK, [], ["#####", "#.#.#", ".#.#."], {"base": "square"}),
    "blank_idol": (R_SLAB, DEEP, [[(5, 2), (11, 2), (11, 4.5), (5, 4.5)]],
                   [".###.", "...#.", "..#..", ".....", "..#.."], {"base": "square", "y0": 6}),
    "barrow_knight": (R_STONE, ICE, [[(8, 0.8), (10.2, 4.5), (5.8, 4.5)], [(2, 8), (3.5, 6), (3.5, 11)], [(14, 8), (12.5, 6), (12.5, 11)]],
                      ["..#..", "..#..", "#####", "..#.."], {}),
    "omen_crow": (R_STONE, FLAME, [[(10.5, 7), (14.8, 8), (10.8, 10)], [(4, 8), (0.5, 5), (1.5, 12), (4.5, 12)]],
                  ["#.###", "..##.", "..#.."], {}),
    "stormcoil": (R_STONE, RIME, [[(3, 6), (1.2, 7), (3, 8.5)], [(13, 6), (14.8, 7), (13, 8.5)]],
                  ["..##.", ".##..", "####.", ".##..", "##..."], {"x0": 6}),
    "vampire": (R_SOUL, MAROON, horns(4.8, 6, 2, 2.4), ["..#..", ".###.", "#####", ".###."], {"sparkle": False}),
    "orc_warchief": (R_ORC, MAROON, [[(3.8, 11), (2.5, 15), (5.5, 13)], [(12.2, 11), (13.5, 15), (10.5, 13)], [(4, 5), (5.5, 2), (7, 4.5)], [(12, 5), (10.5, 2), (9, 4.5)]],
                     ["###..", "####.", "###..", "..#..", "..#.."], {}),
    "troll": (R_ORC, BARK, [[(1.5, 6), (4, 5), (4, 11)], [(14.5, 6), (12, 5), (12, 11)], [(6, 4.5), (8, 2.5), (10, 4.5)]],
              ["#.#.#", "#####", "#####"], {"base": "wide"}),
    "redbellow": (R_FIRE, MAROON, [[(3, 7), (0.8, 6), (1.5, 11), (3.5, 10)], [(13, 7), (15.2, 6), (14.5, 11), (12.5, 10)]],
                  ["..###", "###.#", "..###"], {"x0": 5}),
    "drake": (R_FIRE, MAROON, horns(5, 5.5, 3.2, 1.2) + [[(5, 13), (8, 15.5), (11, 13)]],
              ["#.#.#", ".###.", "..#.."], {}),
    "tainted_shade": (R_SHADE, SOUL_LIGHT, [[(3, 12), (4, 15.5), (6, 13)], [(7, 13), (8, 15.8), (9.5, 13)], [(10, 13), (12, 15.5), (13, 12)]],
                      ["##.##", "##.##"], {"y0": 8}),
    "gorgon": (R_GREEN, PINE, [[(4, 6), (2, 2), (5.5, 4.5)], [(5.5, 4.5), (5, 0.8), (7, 4.5)], [(9, 4.5), (11, 0.8), (10.5, 4.5)], [(10.5, 4.5), (14, 2), (12, 6)]],
               ["#####", ".###.", "..#.."], {}),
    "manticore": (R_FIRE, MAROON, [[(2, 6), (3.5, 2), (6, 4.5)], [(14, 6), (12.5, 2), (10, 4.5)], [(11, 13), (14.5, 10), (15.2, 14.8)]],
                  ["#...#", ".#.#.", "..#.."], {}),
    "hael": (R_SOUL, RIME, [[(5, 4.5), (6, 1.2), (7.5, 4.5)], [(8.5, 4.5), (10, 1.2), (11, 4.5)]],
             ["#####", "#...#", "#.#.#", "#.###"], {"base": "square", "y0": 6}),
    "oathbinder": (R_SEA, DEEP, [[(8, 0.8), (11, 4.5), (5, 4.5)]], ["###", "#.#", "###", ".#."], {"x0": 7, "y0": 7}),
    "rotgull_serpent": (R_SEA, PINE, [[(10, 7), (14.8, 7.5), (10.5, 9.5)], [(3, 12), (1, 14), (5, 14.5)], [(5, 4.5), (4, 1.5), (7, 4)]],
                        ["#.##.", ".#..#", "..##."], {}),
    "tide_broker": (R_SEA, EMBER, [[(1.5, 8), (4, 6), (4, 11)], [(14.5, 8), (12, 6), (12, 11)]],
                    [".###.", "#.#..", ".###.", "..#.#", ".###."], {"y0": 7}),
    "marionettist": (R_WOOD, BARK, [[(6, 0.8), (10, 0.8), (10, 1.8), (6, 1.8)], [(7.5, 1.8), (8.5, 1.8), (8.5, 4.5), (7.5, 4.5)]],
                     ["#.#.#", "..#..", "#.#.#"], {}),
    "ogre": ((LEATHER, TAN, FAIR), BARK, [[(1.5, 6), (4.2, 5), (4, 11)], [(14.5, 6), (11.8, 5), (12, 11)], [(5, 13), (4, 15.5), (6.5, 14)], [(11, 13), (12, 15.5), (9.5, 14)]],
             ["#.#.#", ".....", "#####"], {"base": "wide"}),
    "squallmaw": (R_SEA, DEEP, [[(8, 12), (3, 15), (13, 15)]], ["#.#.#.#", ".#.#.#."], {"y0": 10, "x0": 5}),
    "hoardscale": (R_GOLD, BRICK, [[(5, 5.5), (6.5, 1.5), (8, 4.5)], [(8, 4.5), (9.5, 1.5), (11, 5.5)]],
                   [".###.", "#...#", "#.#.#", "#...#", ".###."], {"y0": 7}),
    "slatehide": (R_SLAB, DEEP, [[(2, 6), (5, 6), (5, 10), (2, 9)], [(11, 6), (14, 6), (14, 9), (11, 10)]],
                  ["###.#", ".#.#.", "#.###"], {"base": "square"}),
    "trench_colossus": (R_STONE, ICE, [[(8, 0.8), (10, 4.5), (6, 4.5)], [(8, 0.8), (13.5, 2.5), (12.5, 4.5), (9, 3)]],
                        ["..#..", ".#.#.", "..#.."], {}),
    "grave_regent": (R_BONE, BRICK, [[(5, 4.5), (4.5, 1), (6.5, 3), (8, 0.8), (9.5, 3), (11.5, 1), (11, 4.5)]],
                     ["#...#", ".###.", "#.#.#"], {}),
    "brass_titan": (R_BRASS, BARK, [[(2, 6), (4.5, 5), (4.5, 11), (2, 11)], [(14, 6), (11.5, 5), (11.5, 11), (14, 11)]],
                    ["#.#.#", ".###.", "##.##", ".###.", "#.#.#"], {"base": "square", "y0": 7}),
    "wailwing": (R_PALESOUL, DEEP, [[(4, 6.5), (0.5, 3), (1, 10), (4.5, 11)], [(12, 6.5), (15.5, 3), (15, 10), (11.5, 11)]],
                 [".###.", "#...#", "#...#", ".###."], {"y0": 8}),
    "thrice_risen": (R_SOUL, RIME, [[(5, 4.5), (6.5, 1.5), (8, 4.5)], [(8, 4.5), (9.5, 1.5), (11, 4.5)]],
                     ["#.#.#", "#.#.#", "#.#.#"], {}),
    "aegis_wisp": (R_FROST, STEEL, [[(5, 5), (8, 0.8), (11, 5)], [(6.5, 13), (8, 15.6), (9.5, 13)]],
                   [".###.", "#...#", "#...#"], {"y0": 8}),
    "jinx_sovereign": (R_SOUL, EMBER, horns(5, 6, 2.2, 1.4) + [[(6, 4.5), (8, 1.5), (10, 4.5)]],
                       ["#.#.#", ".###.", "#.#.#"], {}),
    "ocul": (R_SOUL, RIME, [[(5, 4.5), (4.4, 1.6), (6.4, 3.6)], [(7, 4), (8, 1), (9, 4)], [(9.6, 3.6), (11.6, 1.6), (11, 4.5)]],
             [".###.", "#.#.#", ".###."], {"y0": 8}),
    "brine": (R_SOUL, SOUL_LIGHT, [[(1, 12), (3, 7), (5, 11)], [(15, 12), (13, 7), (11, 11)]],
              [".#.#.", "#.#.#", "....."], {"sparkle": True, "y0": 9}),
    "discord": (R_SOUL, RIME, [[(3, 5), (5, 1), (7, 4.5)], [(9, 4.5), (11, 1), (13, 5)]],
                ["#...#", ".#.#.", "..#..", ".#.#."], {"sparkle": True}),
}

# the emblem of a warden or floor lord stays visible on the soul ramp: light marks on a dark orb
GROUP = "essences"


def _make(spec):
    ramp, ec, extras, emblem, opt = spec
    return lambda: orb(ramp, ec, extras, emblem, **opt)


for _k, _spec in ESSENCES.items():
    add(GROUP, _k, _make(_spec))
