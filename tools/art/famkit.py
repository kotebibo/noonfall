"""Shared kit for the full-game monster families (fam_constructs.py, fam_machines.py, ...).

Not a family itself (build_all only picks up fam_*.py). It builds on the puppet renderer of
monsters.py and adds:

- biped(): one parametric upright body plan (down, side facing right, up) with hooks for the
  head, torso details, hands and weapons, so a family's creatures share one hand;
- pose generators (idle, move, attack styles, death by falling) that work for any biped;
- Creature and build_family(): write the strips, the manifest fragment, the checks and the
  family contact sheet.

Rows are down, side, up. The first attack frame is the wind-up pose held during the telegraph.
Death is one row, drawn from the side. Nothing is random: the same command writes the same bytes.
"""

from __future__ import annotations

import math
import os
from dataclasses import dataclass, field
from pathlib import Path
from types import SimpleNamespace
from typing import Callable

import numpy as np

import pixel
import style
from monsters import (lift_rim, Mat, Rig, M, check_edges, check_reserved, delver_placeholder, first_frames, ik, lerp,
                      lerp_pt, lineup, polar, silhouette)
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON, PINE, RIME,
                   SLATE, SOUL_DARK, SOUL_LIGHT, STEEL, TAN, VENOM, WHITE)

# ---------------------------------------------------------------- shared materials
M.update({
    "brass": Mat([MAROON, BARK, LEATHER, TAN, FAIR], 2, lit=0.58, mid=0.05, hi=0.92),
    "brass_dark": Mat([MAROON, BARK, LEATHER, TAN, FAIR], 1, lit=0.7, mid=0.0),
    "wood": Mat([MAROON, BARK, LEATHER, TAN], 2, lit=0.6, mid=0.05),
    "wood_dark": Mat([MAROON, BARK, LEATHER, TAN], 1, lit=0.75, mid=0.0),
    "rock": Mat([DEEP, SLATE, STEEL, IRON, RIME], 2, lit=0.5, mid=0.0, hi=0.9),
    "rock_dark": Mat([DEEP, SLATE, STEEL, IRON, RIME], 1, lit=0.7, mid=-0.05),
    "glass": Mat([SLATE, STEEL, ICE, RIME, WHITE], 3, lit=0.5, mid=0.0, hi=0.9),
    "glow": Mat([BRICK, EMBER, FLAME, FLAME], 2, lit=0.99, mid=-0.9),
    "char": Mat([INK, MAROON, BARK, LEATHER], 1, lit=0.6, mid=0.05),
    "char_dark": Mat([INK, MAROON, BARK, LEATHER], 0, lit=0.7, mid=0.0),
})


def mat(name):
    return M[name] if isinstance(name, str) else name


# ---------------------------------------------------------------- the biped body plan
def biped(S: dict, facing: str, P: dict) -> np.ndarray:
    """One upright creature. S is the spec (sizes in units u, materials, hooks), P the pose.

    Spec keys (units u unless noted): W, H (frame px), base (feet row), u, skin, dark, arm, legmat,
    ty, trx, try_ (torso), hy0, hrx, hry (head), sw, sy0 (shoulders), hw, hip_y, stance, leg_r,
    arm_l1, arm_l2, arm_r, nolegs, hooks: back, torso, head, hand, front, legs. Hooks take a context
    C with facing, front, side, P, S, u, B, H, r (the Rig) and positions.

    Pose keys: bx, by, hx, hy (px), lf, rf (foot dx, dy px), wh, oh (hand offset from its shoulder in
    u units: dx outward, or forward in the side view; dy down), rot, off, sy, psy; any others are
    passed to the hooks."""
    u = S["u"]
    W, H_ = S["W"], S["H"]
    cx, base = W / 2.0, float(S["base"])
    r = Rig(W, H_, pivot=(cx, base))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    r.sy = P.get("sy", 1.0)
    r.psy = P.get("psy", 1.0)
    bx, by = P.get("bx", 0.0), P.get("by", 0.0)
    hx, hy = P.get("hx", 0.0), P.get("hy", 0.0)
    lf, rf = P.get("lf", (0.0, 0.0)), P.get("rf", (0.0, 0.0))
    skin, dark, armm = S["skin"], S.get("dark", S["skin"]), S.get("arm", S["skin"])
    legm = S.get("legmat", skin)
    g = S.get
    side = facing == "side"
    front = facing == "down"
    ty, trx, try_ = g("ty", -13.0), g("trx", 4.6), g("try_", 5.2)
    sw, sy0 = g("sw", 5.2), g("sy0", -16.5)
    l1, l2 = g("arm_l1", 4.2) * u, g("arm_l2", 4.4) * u
    ar = g("arm_r", 1.6)
    C = SimpleNamespace(r=r, facing=facing, front=front, side=side, P=P, S=S, u=u, cx=cx, base=base, bx=bx, by=by)
    if side:
        C.B = (cx + bx - 0.4 * u, base + ty * u + by)
        C.H = (cx + bx + g("head_fwd", 2.0) * u + hx, base + g("hy0", -21.0) * u + by + hy)
    else:
        C.B = (cx + bx, base + ty * u + by)
        C.H = (cx + bx + hx, base + g("hy0", -21.0) * u + by + hy)
    B, Hh = C.B, C.H
    C.ws = -1 if front else 1  # the weapon arm's side (viewer's left when facing down)
    hooks = {k: S.get(k) for k in ("back", "torso", "head", "hand", "front", "legs")}
    if hooks["back"]:
        hooks["back"](C)
    # ---- legs
    hip_y = base + g("hip_y", -8.0) * u + by
    if hooks["legs"]:
        hooks["legs"](C)
    elif not S.get("nolegs"):
        lr0, lr1 = g("leg_r", 1.7) * u, g("leg_r", 1.7) * u * 0.85
        if side:
            for k, (f, z, m) in enumerate(((rf, 0.5, dark), (lf, 3.5, legm))):
                hip = (B[0] + (0.7 if k else -0.7) * u, hip_y)
                foot = (cx + (1.6 if k else -1.4) * u + f[0], base - 1.4 * u + f[1])
                gg = r.group()
                r.capsule(m, *hip, foot[0], foot[1], lr0, lr1, z, grp=gg)
                r.ellipse(m, foot[0] + 0.9 * u, foot[1] + 1.0 * u * 0.55, 2.1 * u, 1.1 * u, z + 0.1, grp=gg)
        else:
            for sx, f in ((-1, lf), (1, rf)):
                hip = (cx + bx + sx * g("hw", 2.2) * u, hip_y)
                foot = (cx + sx * g("stance", 2.9) * u + f[0], base - 1.4 * u + f[1])
                gg = r.group()
                r.capsule(legm, *hip, foot[0], foot[1], lr0, lr1, 1.0, grp=gg)
                r.ellipse(legm, foot[0] + sx * 0.3 * u, foot[1] + 0.5 * u, 2.0 * u, 1.1 * u, 1.1, grp=gg)
    # ---- torso
    r.ellipse(skin, *B, trx * u, try_ * u, 2.0, a=(-0.2 if side else 0.0))
    if hooks["torso"]:
        hooks["torso"](C)
    # ---- arms
    za = 6.5 if (front or side) else 1.5
    wo = P.get("wh", (1.5, 8.0))
    oo = P.get("oh", (1.5, 8.0))
    if side:
        wsh = (B[0] + 0.6 * u, base + sy0 * u + by)
        osh = (B[0] + 0.2 * u, base + sy0 * u + by)
        hands = (("o", osh, oo, 0.8, dark, 1), ("w", wsh, wo, za, armm, 1))
    else:
        wsh = (B[0] + C.ws * sw * u, base + sy0 * u + by)
        osh = (B[0] - C.ws * sw * u, base + sy0 * u + by)
        hands = (("w", wsh, wo, za, armm, C.ws), ("o", osh, oo, za, armm, -C.ws))
    for kind, sh, off, z, am, sx in hands:
        if side:
            hand = (sh[0] + off[0] * u, sh[1] + off[1] * u)
            bend = 1
        else:
            hand = (sh[0] + sx * off[0] * u, sh[1] + off[1] * u)
            bend = -sx
        hand = (min(max(hand[0], 3.5), W - 4.5), max(hand[1], g('hand_ymin', 3.8)))
        el = ik(sh, hand, l1, l2, bend)
        gg = r.group()
        if g("shoulder_pad"):
            g("shoulder_pad")(C, sh, z + 0.05, kind)
        r.limb(am, [sh, el, hand], [ar * u, ar * u * 0.88, ar * u * 0.78], z, grp=gg, sep=front)
        C.hand_ang = math.atan2(hand[1] - el[1], hand[0] - el[0])
        C.elbow = el
        if hooks["hand"]:
            hooks["hand"](C, hand, kind, z, sx)
        else:
            r.ellipse(am, hand[0], hand[1], 1.5 * u, 1.4 * u, z + 0.1, grp=gg)
    # ---- head
    if hooks["head"]:
        hooks["head"](C)
    else:
        r.ellipse(skin, *Hh, g("hrx", 3.8) * u, g("hry", 3.6) * u, 5.0)
    if hooks["front"]:
        hooks["front"](C)
    return r.render()


# ---------------------------------------------------------------- pose generators for bipeds
def bp_idle(u, bob=0.5, sway=0.0):
    return [dict(), dict(by=bob * u, hy=0.3 * u, bx=sway)]


def bp_move(u, facing, swing=1.8, lift=1.2, bob=0.6, arms=1.0):
    s, l, b = swing * u, lift * u, bob * u
    if facing == "side":
        return [dict(lf=(s, 0), rf=(-s, 0), wh=(arms * -1.2, 8.0), oh=(arms * 1.2, 8.0)),
                dict(lf=(0.3 * u, -l), by=-b, wh=(0, 8.4), oh=(0, 8.4)),
                dict(lf=(-s, 0), rf=(s, 0), wh=(arms * 1.2, 8.0), oh=(arms * -1.2, 8.0)),
                dict(rf=(0.3 * u, -l), by=-b, wh=(0, 8.4), oh=(0, 8.4))]
    return [dict(lf=(0, -l), bx=-0.3 * u, wh=(1.5, 8.0 - arms * 0.6), oh=(1.5, 8.0 + arms * 0.6)),
            dict(by=-b),
            dict(rf=(0, -l), bx=0.3 * u, wh=(1.5, 8.0 + arms * 0.6), oh=(1.5, 8.0 - arms * 0.6)),
            dict(by=-b)]


def bp_attack(u, facing, style="slam", lean=1.0):
    """Five frames: the wind-up (held), the draw, the strike, the hold and the recovery (callers use
    the first four). Hands are offsets from the shoulder in units u (dx outward, or forward in the
    side view; dy down)."""
    d = facing != "side"
    L = lean
    if style == "slam":
        if d:
            return [dict(by=-0.8 * u, hy=-0.6 * u, wh=(-1.0, -10.5), oh=(-1.0, -10.5), lf=(-0.6, 0), rf=(0.6, 0)),
                    dict(by=0.4 * u, wh=(-1.5, -7.0), oh=(-1.5, -7.0)),
                    dict(by=2.6 * u * L, hy=1.8 * u, wh=(-1.2, 10.5), oh=(-1.2, 10.5), lf=(-1.0, 0), rf=(1.0, 0)),
                    dict(by=1.8 * u * L, hy=1.2 * u, wh=(-1.2, 10.0), oh=(-1.2, 10.0), lf=(-1.0, 0), rf=(1.0, 0)),
                    dict(by=0.4 * u, wh=(0.8, 7.0), oh=(0.8, 7.0))]
        return [dict(bx=-1.4 * u, by=-0.8 * u, hx=-0.8 * u, hy=-0.8 * u, wh=(-3.0, -10.5), oh=(-3.5, -10.0),
                     lf=(1.2, 0), rf=(-1.4, 0)),
                dict(bx=0.0, by=0.2 * u, wh=(2.5, -9.0), oh=(2.0, -9.0)),
                dict(bx=1.6 * u * L, by=2.2 * u * L, hx=1.0 * u, hy=1.6 * u, wh=(8.0, 7.0), oh=(7.0, 7.2),
                     lf=(1.8, 0), rf=(-1.2, 0)),
                dict(bx=1.4 * u * L, by=1.8 * u * L, hx=0.8 * u, hy=1.2 * u, wh=(8.0, 7.0), oh=(7.0, 7.2),
                     lf=(1.8, 0), rf=(-1.2, 0)),
                dict(bx=0.4 * u, by=0.4 * u, wh=(2.0, 8.0), oh=(1.5, 8.0))]
    if style == "swing":
        if d:
            return [dict(by=-0.4 * u, hy=-0.4 * u, wh=(4.5, -8.0), oh=(0.5, 5.0), lf=(-0.6, 0), rf=(0.6, 0)),
                    dict(by=0.2 * u, wh=(3.0, -4.0), oh=(0.5, 5.0)),
                    dict(by=1.6 * u * L, hy=1.2 * u, wh=(-3.0, 10.0), oh=(-1.0, 3.0), lf=(-0.8, 0), rf=(0.8, 0)),
                    dict(by=1.2 * u * L, hy=0.8 * u, wh=(-3.0, 10.0), oh=(-1.0, 3.0)),
                    dict(by=0.3 * u, wh=(2.0, 8.0), oh=(1.5, 8.0))]
        return [dict(bx=-1.2 * u, hx=-0.6 * u, wh=(-4.5, -5.0), oh=(-1.0, 4.0), lf=(1.2, 0), rf=(-1.4, 0)),
                dict(bx=0.0, wh=(-1.0, -6.0), oh=(0.5, 4.0)),
                dict(bx=1.4 * u * L, hx=0.8 * u, hy=0.6 * u, wh=(9.0, 3.5), oh=(2.0, 5.0), lf=(2.0, 0), rf=(-1.4, 0)),
                dict(bx=1.2 * u * L, hx=0.6 * u, wh=(9.0, 3.5), oh=(2.0, 5.0), lf=(2.0, 0), rf=(-1.4, 0)),
                dict(bx=0.3 * u, wh=(2.0, 8.0), oh=(1.5, 8.0))]
    if style == "thrust":
        if d:
            return [dict(by=-0.4 * u, wh=(2.0, 2.0), oh=(0.0, 6.0), lf=(-0.6, 0), rf=(0.6, 0)),
                    dict(by=0.4 * u, wh=(1.0, 4.0), oh=(0.0, 6.0)),
                    dict(by=1.4 * u * L, hy=1.2 * u, wh=(0.0, 11.0), oh=(0.0, 5.0), lf=(-0.8, 0), rf=(0.8, 0)),
                    dict(by=1.2 * u * L, hy=0.8 * u, wh=(0.0, 11.0), oh=(0.0, 5.0)),
                    dict(by=0.3 * u, wh=(2.0, 8.0), oh=(1.5, 8.0))]
        return [dict(bx=-1.4 * u, hx=-0.6 * u, wh=(-3.5, 1.0), oh=(-1.0, 4.0), lf=(1.2, 0), rf=(-1.6, 0)),
                dict(bx=-0.8 * u, wh=(-4.0, 0.5), oh=(-1.0, 4.0)),
                dict(bx=1.6 * u * L, hx=0.8 * u, wh=(10.0, 0.5), oh=(3.0, 4.0), lf=(2.2, 0), rf=(-1.6, 0)),
                dict(bx=1.4 * u * L, hx=0.6 * u, wh=(10.0, 0.5), oh=(3.0, 4.0), lf=(2.2, 0), rf=(-1.6, 0)),
                dict(bx=0.3 * u, wh=(2.0, 8.0), oh=(1.5, 8.0))]
    if style == "cast":
        if d:
            return [dict(by=-0.4 * u, hy=-0.4 * u, wh=(3.0, -6.0), oh=(3.0, -6.0)),
                    dict(by=-0.8 * u, wh=(3.5, -9.0), oh=(3.5, -9.0)),
                    dict(by=0.4 * u, hy=0.6 * u, wh=(1.0, 5.0), oh=(1.0, 5.0)),
                    dict(by=0.2 * u, wh=(1.0, 5.5), oh=(1.0, 5.5)),
                    dict(by=0.0, wh=(1.5, 8.0), oh=(1.5, 8.0))]
        return [dict(bx=-0.6 * u, wh=(-1.0, -7.0), oh=(1.0, -5.0)),
                dict(bx=-0.8 * u, wh=(0.0, -9.5), oh=(2.0, -7.0)),
                dict(bx=0.8 * u, hy=0.6 * u, wh=(8.0, 1.0), oh=(6.0, 2.0)),
                dict(bx=0.6 * u, wh=(8.0, 1.5), oh=(6.0, 2.0)),
                dict(bx=0.0, wh=(1.5, 8.0), oh=(1.5, 8.0))]
    raise KeyError(style)


def bp_death(S, fall=-1.5, dx=None, lie=None):
    """Falls backwards (towards the left of the side view) and lies flat. Four frames."""
    u = S["u"]
    h = abs(S.get("hgt", 24.0)) * u
    dx = 0.5 * h if dx is None else dx
    lie = (S.get("trx", 4.6) + 1.0) * u if lie is None else lie
    return [dict(bx=-0.6 * u, hx=-0.8 * u, hy=-1.2 * u, wh=(1.0, 4.0), oh=(1.0, 4.0), jaw=1.0),
            dict(rot=fall * 0.35, off=(dx * 0.2, -lie * 0.4), by=0.8 * u, hy=0.6 * u, wh=(0.5, 5.0), oh=(0.5, 5.0), jaw=0.6),
            dict(rot=fall * 0.68, off=(dx * 0.66, -lie * 0.6), by=1.0 * u, wh=(-1.0, 5.0), oh=(-1.0, 5.0)),
            dict(rot=fall, off=(dx, -lie), psy=0.9, wh=(-2.0, 6.0), oh=(-1.0, 6.0))]


# ---------------------------------------------------------------- creatures and the family writer
FPS = {"idle": 6, "move": 8, "attack": 10, "attack2": 10, "death": 8}


@dataclass
class Creature:
    id: str
    w: int
    h: int
    base: int  # the pivot row: the lowest body row of the feet
    frame: Callable  # frame(facing, P) -> RGBA
    poses: Callable  # poses(anim, facing) -> list of P
    anims: tuple = ("idle", "move", "attack", "death")
    fps: dict = field(default_factory=dict)
    pivot_x: int | None = None
    notes: str = ""


ROWS3 = ("down", "side", "up")


def edge_sides(img, fw, fh):
    from monsters import body_mask
    out = []
    for r_ in range(img.shape[0] // fh):
        for c in range(img.shape[1] // fw):
            a = body_mask(img[r_ * fh:(r_ + 1) * fh, c * fw:(c + 1) * fw])
            sd = ("T" if a[0].any() else "") + ("B" if a[-1].any() else "") + ("L" if a[:, 0].any() else "") + ("R" if a[:, -1].any() else "")
            if sd:
                out.append(f"{r_}{c}:{sd}")
    return " ".join(out)


def build_strip(c: Creature, anim: str) -> np.ndarray:
    rows_ = ("side",) if anim == "death" else ROWS3
    out = []
    for facing in rows_:
        frames = []
        for P in c.poses(anim, facing):
            P = {k: v for k, v in P.items() if v is not None}
            frames.append(lift_rim(c.id, c.frame(facing, P)))
        out.append(style.strip(frames))
    return style.rows(out)


def block(sheet, c: Creature, strips: dict, snow, k: int = 2) -> None:
    sheet.title(f"{c.id.replace('_', ' ')}  {c.w}x{c.h}")
    for anim, img in strips.items():
        sheet.add(img, f"{c.id}_{anim}", k=k)
        sheet.add(img, "on snow", k=k, bg=snow)
    sheet.newline()
    for anim, img in strips.items():
        sheet.add(img, f"{anim} 1x", k=1, gap=8)
        sheet.add(img, "snow", k=1, bg=snow, gap=16)


def creature_sheet(c: Creature, strips: dict, outdir: Path) -> str:
    import sheet as sheet_mod
    from sheet import BG_SNOW, Sheet
    sh = Sheet(f"monster_{c.id}", width=1500)
    block(sh, c, strips, BG_SNOW, k=3)
    sh.title("beside a delver-sized figure (32x32), pivots aligned: idle and the held wind-up, down, side, up")
    items = [(delver_placeholder(), 29)]
    for anim in ("idle", "attack"):
        items += [(f, c.base) for f in first_frames(strips[anim], c.w, c.h)]
    for bg in (style.DEEP, BG_SNOW):
        sh.add(lineup(items, bg, k=3), None, k=1)
    sh.newline()
    sh.add(lineup([(silhouette(i), p) for i, p in items], BG_SNOW, k=3), "silhouettes", k=1)
    old = sheet_mod.SHEETS
    sheet_mod.SHEETS = outdir
    try:
        return sh.save()
    finally:
        sheet_mod.SHEETS = old


def build_family(name: str, creatures: list[Creature], fx: dict | None = None) -> None:
    """Write every strip, the manifest fragment and the family contact sheet (sheets/fam_<name>.png).

    fx maps an effect name to (strip, (fw, fh), fps, loop, pivot): written as fx/<name>.png."""
    from sheet import BG_SNOW, Sheet

    fam = style.Family(f"fam_{name}")
    sheet = Sheet(f"fam_{name}", width=1500)
    built: dict[str, dict] = {}
    for c in creatures:
        built[c.id] = {}
        for anim in c.anims:
            img = build_strip(c, anim)
            rows_ = 1 if anim == "death" else 3
            n = img.shape[1] // c.w
            check_reserved(img, f"{c.id}_{anim}")
            try:
                check_edges(img, c.w, c.h, f"{c.id}_{anim}")
            except ValueError as e:
                if not os.environ.get("NF_LAX"):
                    raise
                print("WARN", e, edge_sides(img, c.w, c.h))
            fam.sheet(img, "monster", f"{c.id}_{anim}", (c.w, c.h), n, rows=rows_,
                      fps=c.fps.get(anim, FPS.get(anim, 8)), loop=anim in ("idle", "move"),
                      pivot=(c.pivot_x if c.pivot_x is not None else c.w // 2, c.base))
            built[c.id][anim] = img
        rd = os.environ.get("NF_REVIEW_DIR")
        if rd:
            Path(rd).mkdir(parents=True, exist_ok=True)
            creature_sheet(c, built[c.id], Path(rd))
        block(sheet, c, built[c.id], BG_SNOW, k=2)
    sheet.title("size line-up beside a delver-sized figure (32x32): idle down, side, up for each; 3x then 1x")
    items = [(delver_placeholder(), 29)]
    for c in creatures:
        for f in first_frames(built[c.id]["idle"], c.w, c.h):
            items.append((f, c.base))
    for bg in (style.DEEP, BG_SNOW):
        sheet.add(lineup(items, bg, k=2), None, k=1)
    sheet.newline()
    for bg in (style.DEEP, BG_SNOW):
        sheet.add(lineup(items, bg, k=1), None, k=1)
    sheet.title("silhouettes: idle and the held wind-up")
    for anim in ("idle", "attack"):
        sil = [(silhouette(delver_placeholder()), 29)]
        for c in creatures:
            for f in first_frames(built[c.id][anim], c.w, c.h):
                sil.append((silhouette(f), c.base))
        sheet.add(lineup(sil, BG_SNOW, k=2), None, k=1)
        sheet.newline()
    if fx:
        sheet.title("effects")
        for key, (strip, frame, fps, loop, pivot) in fx.items():
            n = strip.shape[1] // frame[0]
            fam.sheet(strip, "fx", key, frame, n, fps=fps, loop=loop, pivot=pivot)
            sheet.add(strip, key, k=3)
            sheet.add(strip, "snow", k=3, bg=BG_SNOW)
    fam.write()
    print(sheet.save())


def fit_len(r, hand, ang, length, margin=2.5):
    """Shorten a weapon so its tip stays inside the frame (the pose is untransformed here)."""
    for _ in range(40):
        tip = polar(hand, ang, length)
        if margin <= tip[0] <= r.w - margin - 1 and margin <= tip[1] <= r.h - margin - 1:
            break
        length -= 0.5
    return max(length, 3.0)
