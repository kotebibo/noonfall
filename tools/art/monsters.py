"""Monster sprites: the Goblin, the Goblin Slinger, the Razorhound and the Yeti.

    python tools/art/build_all.py monsters

Writes game/assets/sprites/monster/<id>_<anim>.png through style.Family("monsters"),
tools/art/manifests/monsters.json and the contact sheet tools/art/sheets/monsters.png.

Every creature is a small puppet: ellipses, tapered limbs and polygons with a depth (z),
posed per frame by a few numbers, rasterised at pixel centres and shaded from each
part's own shape against the one light (top-left). Parts never blend: each pixel takes
the ramp level of the part on top. The renderer adds contact shadows where a part
overlaps a lower one, optional inner lines, the eyes and teeth as fixed pixels, and the
1 px Ink outline. Nothing is random, so the same command writes the same bytes.

Rows are down, side (facing right), up. The first attack frame is the wind-up pose
the game holds through the telegraph. Death is one row.
"""

from __future__ import annotations

import math

import numpy as np

import pixel
import style
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, GOBLIN, ICE, INK, IRON, LEATHER, MAROON,
                   PINE, RIME, SLATE, STEEL, TAN, VENOM, WHITE)

# ---------------------------------------------------------------- light
_L = np.array([-0.60, -0.66, 0.46])
LIGHT = _L / np.linalg.norm(_L)


class Mat:
    """A material: a ramp (dark to light) and the level its flat face sits at.

    A dome-shaded pixel gets base+1 where its normal faces the light more than `lit`,
    base+2 above `hi`, base-1 below `mid` and base-2 below `deep`."""

    def __init__(self, ramp, base, lit=0.70, mid=0.12, hi=None, deep=None, tex=None):
        self.ramp = list(ramp)
        self.base = base
        self.lit, self.mid, self.hi, self.deep = lit, mid, hi, deep
        self.tex = tex  # surface detail drawn only at k > 1: see TEXTURES

    def textured(self, tex):
        """A copy of this material with a surface texture (fur, hide, scale, stone, cloth, ice, bark)."""
        m = Mat(self.ramp, self.base, self.lit, self.mid, self.hi, self.deep, tex)
        return m

    def level(self, dot):
        b = self.base
        out = np.full(dot.shape, b, int)
        if self.deep is not None:
            out = np.where(dot < self.deep, b - 2, out)
            out = np.where((dot >= self.deep) & (dot < self.mid), b - 1, out)
        else:
            out = np.where(dot < self.mid, b - 1, out)
        out = np.where(dot >= self.lit, b + 1, out)
        if self.hi is not None:
            out = np.where(dot >= self.hi, b + 2, out)
        return out

    def colour(self, lvl):
        return self.ramp[max(0, min(len(self.ramp) - 1, int(lvl)))]


# Shared materials (palette colours only; Signal, Frost and Lantern never appear on a body)
M = {
    "gob": Mat([DEEP, PINE, GOBLIN, VENOM], 2, lit=0.66, mid=0.08),
    "gob_dark": Mat([DEEP, PINE, GOBLIN, VENOM], 1, lit=0.80, mid=0.0),
    "loin": Mat([MAROON, BARK, LEATHER, TAN], 1, lit=0.62, mid=0.05),
    "leather": Mat([MAROON, BARK, LEATHER, TAN], 2, lit=0.62, mid=0.05),
    "hood": Mat([DEEP, SLATE, STEEL, ICE], 2, lit=0.64, mid=0.08),
    "cord": Mat([BARK, LEATHER, TAN, FAIR], 2, lit=0.6, mid=0.0),
    "iron": Mat([DEEP, SLATE, IRON, RIME, WHITE], 2, lit=0.55, mid=0.0, hi=0.9),
    "stone": Mat([DEEP, SLATE, IRON, RIME], 2, lit=0.55, mid=0.0),
    "fur_br": Mat([MAROON, BARK, LEATHER, TAN], 2, lit=0.66, mid=0.10),
    "fur_br_dark": Mat([MAROON, BARK, LEATHER, TAN], 1, lit=0.75, mid=0.0),
    "belly_br": Mat([BARK, LEATHER, TAN, FAIR], 2, lit=0.66, mid=0.10),
    "blade": Mat([DEEP, SLATE, IRON, RIME, WHITE], 2, lit=0.45, mid=-0.05, hi=0.85),
    "mouth": Mat([MAROON, MAROON, BRICK, EMBER], 1, lit=0.9, mid=-0.2),
    "fang": Mat([ICE, RIME, WHITE], 2, lit=0.4, mid=-0.4),
    "fur_w": Mat([SLATE, STEEL, ICE, RIME, WHITE], 3, lit=0.70, mid=0.30, deep=-0.22),
    "fur_w_dark": Mat([SLATE, STEEL, ICE, RIME, WHITE], 1, lit=0.7, mid=0.0, deep=-0.5),
    "yskin": Mat([DEEP, SLATE, STEEL, ICE], 1, lit=0.62, mid=-0.05),
    "ice": Mat([SLATE, STEEL, ICE, RIME, WHITE], 2, lit=0.50, mid=0.0, hi=0.85),
    "horn": Mat([SLATE, IRON, RIME, WHITE], 1, lit=0.55, mid=0.0, hi=0.9),
}


# ---------------------------------------------------------------- the puppet renderer
class Prim:
    __slots__ = ("mask", "lvl", "mat", "z", "cast", "sep", "grp", "recv")

    def __init__(self, mask, lvl, mat, z, cast, sep, grp, recv):
        self.mask, self.lvl, self.mat, self.z = mask, lvl, mat, z
        self.cast, self.sep, self.grp, self.recv = cast, sep, grp, recv


def _poly_mask(X, Y, pts):
    inside = np.zeros(X.shape, bool)
    n = len(pts)
    for i in range(n):
        x0, y0 = pts[i]
        x1, y1 = pts[(i + 1) % n]
        if y0 == y1:
            continue
        cond = (y0 > Y) != (y1 > Y)
        xint = x0 + (Y - y0) * (x1 - x0) / (y1 - y0)
        inside ^= cond & (X < xint)
    return inside


def _chamfer(mask, cap=32):
    """4-connected distance to the outside, in pixels (1 on the edge)."""
    d = np.zeros(mask.shape, int)
    cur = mask.copy()
    k = 0
    while cur.any() and k < cap:
        k += 1
        d[cur] = k
        cur = pixel.erode(cur)
    return d


class Rig:
    """Collects posed parts for one frame and renders them to RGBA."""

    def __init__(self, w: int, h: int, pivot=None, k: float = 1.0):
        # k > 1 draws the same puppet at k times the resolution: every part is still given in design
        # pixels (w x h), but the frame is round(w * k) x round(h * k) and each output pixel centre is
        # sampled at design coordinates. The outline, inner lines and fixed pixels stay one output
        # pixel, so a boss redrawn at k = 2 keeps the delvers' pixel density and gains surface detail.
        self.k = float(k)
        self.dw, self.dh = w, h
        w, h = int(round(w * self.k)), int(round(h * self.k))
        self.w, self.h = w, h
        ys, xs = np.mgrid[0:h, 0:w]
        self.X = (xs + 0.5) / self.k
        self.Y = (ys + 0.5) / self.k
        self.X0, self.Y0 = self.X, self.Y
        self.prims: list[Prim] = []
        self.decals: list[tuple] = []
        self.rot = 0.0
        self.piv = pivot or (w / 2, h - 1)
        self.off = (0.0, 0.0)
        self.sy = 1.0  # vertical squash about the pivot before the rotation (a crouch)
        self.psy = 1.0  # vertical squash after the rotation (a body lying flat)
        self._grp = 0
        self._key = None

    # The pose transform (squash, rotate clockwise by rot about the pivot, squash, shift) is
    # applied by sampling: each output pixel centre is mapped back into the unposed space, where
    # the parts are evaluated. Normals are turned back to the screen before lighting.
    def _grid(self):
        key = (self.rot, self.off, self.sy, self.psy)
        if key == self._key:
            return
        px, py = self.piv
        X = self.X0 - self.off[0]
        Y = self.Y0 - self.off[1]
        Y = py + (Y - py) / self.psy
        c, s = math.cos(-self.rot), math.sin(-self.rot)
        dx, dy = X - px, Y - py
        X, Y = px + dx * c - dy * s, py + dx * s + dy * c
        Y = py + (Y - py) / self.sy
        self.X, self.Y = X, Y
        self._key = key

    def tf(self, x, y):
        """Forward transform of one point (for fixed pixels such as eyes)."""
        px, py = self.piv
        y = py + (y - py) * self.sy
        dx, dy = x - px, y - py
        c, s = math.cos(self.rot), math.sin(self.rot)
        x, y = px + dx * c - dy * s, py + dx * s + dy * c
        y = py + (y - py) * self.psy
        return x + self.off[0], y + self.off[1]

    def group(self):
        self._grp += 1
        return 10_000 + self._grp

    def _add(self, mask, lvl, mat, z, cast=True, sep=False, grp=None, recv=True, bias=0, uv=None, tex=None):
        if not mask.any():
            return
        m = M[mat] if isinstance(mat, str) else mat
        kind = m.tex if tex is None else tex
        if kind and self.k > 1.0 and uv is not None:
            lvl = texture(kind, uv[0] * self.k, uv[1] * self.k, mask, lvl, m.base, len(m.ramp), uv[2] if len(uv) > 2 else "ell")
        self.prims.append(Prim(mask, lvl + bias, m, z, cast, sep, grp if grp is not None else len(self.prims), recv))

    def _dome(self, mat, nx, ny, nz, turn=True):
        if turn and self.rot:
            c, s = math.cos(self.rot), math.sin(self.rot)
            nx, ny = nx * c - ny * s, nx * s + ny * c
        n = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-9
        dot = (nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]) / n
        m = M[mat] if isinstance(mat, str) else mat
        return m.level(dot)

    def ellipse(self, mat, cx, cy, rx, ry, z, a=0.0, **kw):
        self._grid()
        dx, dy = self.X - cx, self.Y - cy
        c, s = math.cos(a), math.sin(a)
        u = dx * c + dy * s
        v = -dx * s + dy * c
        nu, nv = u / rx, v / ry
        r2 = nu * nu + nv * nv
        mask = r2 <= 1.0
        nz = np.sqrt(np.clip(1.0 - r2, 0.0, 1.0))
        nx = nu * c - nv * s
        ny = nu * s + nv * c
        self._add(mask, self._dome(mat, nx, ny, nz), mat, z, uv=(u, v), **kw)

    def shaggy(self, mat, cx, cy, rx, ry, z, a=0.0, tufts=8, depth=0.25, a0=0.15, a1=math.pi - 0.15,
               phase=0.0, **kw):
        """An ellipse whose rim between angles a0 and a1 (0 = right, pi/2 = down, before
        rotation) breaks into pointed tufts: fur. Shaded as the smooth ellipse. Drawn at k > 1 the
        fringe splits into more locks of uneven length (a long lock, then a short one)."""
        pts = []
        fine = self.k > 1.0
        n = 96 if not fine else int(96 * self.k)
        nt = tufts if not fine else max(tufts, int(round(tufts * (1.0 + 0.55 * (self.k - 1.0)))))
        for i in range(n):
            t = 2 * math.pi * i / n
            r = 1.0
            tt = t % (2 * math.pi)
            if a0 <= tt <= a1 or (a1 > 2 * math.pi and tt <= a1 - 2 * math.pi):
                q = (tt - a0) / (a1 - a0) * nt + phase
                f = q % 1.0
                dd = depth
                if fine:
                    j = int(math.floor(q))
                    dd = depth * (1.0, 0.62, 0.85, 0.55, 0.95, 0.7)[j % 6]
                r = 1.0 + dd * (1.0 - abs(2.0 * f - 1.0))
            ux, uy = math.cos(t) * rx * r, math.sin(t) * ry * r
            c, s = math.cos(a), math.sin(a)
            pts.append((cx + ux * c - uy * s, cy + ux * s + uy * c))
        self._grid()
        mask = _poly_mask(self.X, self.Y, pts)
        dx, dy = self.X - cx, self.Y - cy
        c, s = math.cos(a), math.sin(a)
        u = dx * c + dy * s
        v = -dx * s + dy * c
        nu, nv = u / rx, v / ry
        r2 = nu * nu + nv * nv
        nz = np.sqrt(np.clip(1.0 - r2, 0.0, 1.0))
        k = np.where(r2 > 1.0, 1.0 / np.sqrt(r2 + 1e-9), 1.0)
        nx = (nu * c - nv * s) * k
        ny = (nu * s + nv * c) * k
        self._add(mask, self._dome(mat, nx, ny, nz), mat, z, uv=(u, v), **kw)

    def capsule(self, mat, x0, y0, x1, y1, r0, r1=None, z=0.0, **kw):
        r1 = r0 if r1 is None else r1
        self._grid()
        dx, dy = x1 - x0, y1 - y0
        l2 = dx * dx + dy * dy or 1e-9
        t = np.clip(((self.X - x0) * dx + (self.Y - y0) * dy) / l2, 0.0, 1.0)
        qx, qy = x0 + t * dx, y0 + t * dy
        r = r0 + (r1 - r0) * t
        ex, ey = self.X - qx, self.Y - qy
        d = np.sqrt(ex * ex + ey * ey)
        mask = d <= r
        nz = np.sqrt(np.clip(1.0 - (d / r) ** 2, 0.0, 1.0))
        uv = None
        if self.k > 1.0:
            L = math.sqrt(l2)
            uv = (((self.X - x0) * -dy + (self.Y - y0) * dx) / L, ((self.X - x0) * dx + (self.Y - y0) * dy) / L, "cap")
        self._add(mask, self._dome(mat, ex / r, ey / r, nz), mat, z, uv=uv, **kw)

    def limb(self, mat, pts, radii, z, **kw):
        """A chain of tapered capsules through pts (shoulder, elbow, hand ...), one group."""
        g = kw.pop("grp", None) or self.group()
        for i in range(len(pts) - 1):
            self.capsule(mat, *pts[i], *pts[i + 1], radii[i], radii[i + 1], z, grp=g, **kw)

    def poly(self, mat, pts, z, mode="dome", **kw):
        self._grid()
        mask = _poly_mask(self.X, self.Y, pts)
        m = M[mat] if isinstance(mat, str) else mat
        if mode == "flat":
            lvl = np.full(mask.shape, m.base, int)
        elif mode == "edge":
            up = pixel.shift(mask, 0, 1)
            left = pixel.shift(mask, 1, 0)
            down = pixel.shift(mask, 0, -1)
            right = pixel.shift(mask, -1, 0)
            lvl = np.full(mask.shape, m.base, int)
            lvl = np.where(mask & (~down | ~right), m.base - 1, lvl)
            lvl = np.where(mask & (~up | ~left), m.base + 1, lvl)
        else:
            d = _chamfer(mask, 32 * max(1, int(math.ceil(self.k)))).astype(float)
            if self.k == 1.0:
                hgt = np.sqrt(np.minimum(d, 4.0))
                gy, gx = np.gradient(hgt)
            else:  # the same bevel in design pixels
                hgt = np.sqrt(np.minimum(d / self.k, 4.0))
                gy, gx = np.gradient(hgt)
                gx, gy = gx * self.k, gy * self.k
            lvl = self._dome(mat, -gx * 1.6, -gy * 1.6, np.full(mask.shape, 0.55), turn=False)
        uv = None
        if self.k > 1.0:  # a polygon's texture hangs from its own top-left corner
            uv = (self.X - min(p[0] for p in pts), self.Y - min(p[1] for p in pts), "poly")
        self._add(mask, lvl, mat, z, uv=uv, **kw)

    def blade(self, mat, pts, base, n, width, z, **kw):
        """A flat sliver (blade, spike, shard) banded across its width by the light."""
        self._grid()
        mask = _poly_mask(self.X, self.Y, pts)
        bx, by = base
        nx, ny = n
        c, s = math.cos(self.rot), math.sin(self.rot)
        lx, ly = -0.45 * c - 0.9 * s, 0.45 * s - 0.9 * c  # the light from above, turned into the unposed space
        side = 1.0 if (nx * lx + ny * ly) > 0 else -1.0  # thin slivers catch the light from above
        t = ((self.X - bx) * nx + (self.Y - by) * ny) * side
        m = M[mat] if isinstance(mat, str) else mat
        lvl = np.full(mask.shape, m.base, int)
        lvl = np.where(t > 0.15 * width, m.base + 1, lvl)
        lvl = np.where(t < -0.5 * width, m.base - 1, lvl)
        kw.setdefault("cast", False)
        self._add(mask, lvl, mat, z, **kw)

    def tri(self, mat, base0, base1, tip, z, mode="edge", **kw):
        self.poly(mat, [base0, tip, base1], z, mode=mode, **kw)

    def dot(self, colour, x, y, z, force=False, size=None):
        """One fixed-colour pixel (an eye, a tooth) at the pixel containing (x, y). At k > 1 it is a
        block of round(k) output pixels (or `size`), centred on the point: a feature, not a speck."""
        tx, ty = self.tf(x, y)
        if self.k == 1.0 and size is None:
            self.decals.append((int(math.floor(tx)), int(math.floor(ty)), colour, z, force))
            return
        n = int(size) if size is not None else max(1, int(round(self.k)))
        x0 = int(math.floor(tx * self.k - n / 2 + 0.5))
        y0 = int(math.floor(ty * self.k - n / 2 + 0.5))
        for yy in range(y0, y0 + n):
            for xx in range(x0, x0 + n):
                self.decals.append((xx, yy, colour, z, force))

    def pix(self, colour, x, y, z, offs, force=False):
        """Output pixels at integer offsets (dx, dy) from the output pixel holding the posed point (x, y):
        the fine marks of a feature drawn at k > 1 (a socket, a brow, a glint)."""
        tx, ty = self.tf(x, y)
        X, Y = int(math.floor(tx * self.k)), int(math.floor(ty * self.k))
        for dx, dy in offs:
            self.decals.append((X + dx, Y + dy, colour, z, force))

    def line(self, colour, x0, y0, x1, y1, z, force=False):
        tx0, ty0 = self.tf(x0, y0)
        tx1, ty1 = self.tf(x1, y1)
        if self.k != 1.0:
            tx0, ty0, tx1, ty1 = tx0 * self.k, ty0 * self.k, tx1 * self.k, ty1 * self.k
        n = int(max(abs(tx1 - tx0), abs(ty1 - ty0))) + 1
        seen = set()
        for i in range(n + 1):
            t = i / max(n, 1)
            p = (int(math.floor(tx0 + (tx1 - tx0) * t)), int(math.floor(ty0 + (ty1 - ty0) * t)))
            if p not in seen:
                seen.add(p)
                self.decals.append((p[0], p[1], colour, z, force))

    def render(self, outline=INK, clean=True) -> np.ndarray:
        h, w = self.h, self.w
        own = np.full((h, w), -1, int)
        zb = np.full((h, w), -1e9)
        for i in sorted(range(len(self.prims)), key=lambda k: (self.prims[k].z, k)):
            m = self.prims[i].mask
            own[m] = i
            zb[m] = self.prims[i].z
        lvl = np.zeros((h, w), int)
        for i, p in enumerate(self.prims):
            sel = own == i
            lvl[sel] = p.lvl[sel]
        # contact shadow: a pixel under (or right of) a higher part of another group drops below base
        base = np.zeros((h, w), int)
        for i, p in enumerate(self.prims):
            base[own == i] = p.mat.base
        reach = max(1, int(round(self.k)))  # the contact shadow is as deep as one design pixel
        padded = np.pad(own, reach, constant_values=-1)
        offs = ((0, -1), (-1, -1)) if reach == 1 else tuple((dx, dy) for d in range(1, reach + 1)
                                                            for dx, dy in ((0, -d), (-d, -d)))
        for dx, dy in offs:
            nb = padded[reach + dy:reach + dy + h, reach + dx:reach + dx + w]
            for y, x in zip(*np.nonzero((own >= 0) & (nb >= 0) & (nb != own))):
                a, b = self.prims[own[y, x]], self.prims[nb[y, x]]
                if b.cast and a.recv and b.z > a.z and a.grp != b.grp:
                    lvl[y, x] = min(lvl[y, x], base[y, x] - 1)
        # inner lines: pixels of a lower part touching a part marked sep take the darkest shade
        sepline = np.zeros((h, w), bool)
        for i, p in enumerate(self.prims):
            if not p.sep:
                continue
            top = own == i
            ring = pixel.dilate(top) & ~top & (own >= 0)
            for y, x in zip(*np.nonzero(ring)):
                q = self.prims[own[y, x]]
                if q.z < p.z and q.grp != p.grp:
                    sepline[y, x] = True
        img = pixel.canvas(w, h)
        key = np.full((h, w), -1, int)
        for i, p in enumerate(self.prims):
            sel = own == i
            if not sel.any():
                continue
            ramp = np.array(p.mat.ramp, np.uint8)
            li = np.clip(lvl[sel], 0, len(ramp) - 1)
            li = np.where(sepline[sel], 0, li)
            img[sel] = ramp[li]
        if clean:
            img = _clean(img, own >= 0)
        fixed = np.zeros((h, w), bool)
        for x, y, c, z, force in self.decals:
            if 0 <= x < w and 0 <= y < h and (force or (own[y, x] >= 0 and zb[y, x] <= z)):
                img[y, x] = c
                fixed[y, x] = True
        if outline is not None:
            m = img[..., 3] > 0
            ring = pixel.dilate(m) & ~m
            img[ring] = outline
        return img


# ---------------------------------------------------------------- surface textures (k > 1 only)
def _h(a, b, salt=0):
    """A deterministic hash of integer arrays to [0, 1)."""
    x = (a.astype(np.int64) * 73856093) ^ (b.astype(np.int64) * 19349663) ^ (salt * 83492791)
    x = (x ^ (x >> 13)) * 1274126177
    return ((x ^ (x >> 16)) & 0xFFFF) / 65536.0


def texture(kind, U, V, mask, lvl, base, nlev, prim="ell"):
    """Surface detail in a part's own coordinates (U across, V along, in output pixels), so it moves
    with the part from frame to frame. Returns the part's levels with the texture marked in: a strand,
    crack or fold is one ramp step darker; a glint one lighter. Only where the part is drawn."""
    ys, xs = np.nonzero(mask)
    if len(ys) == 0:
        return lvl
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    U = U[y0:y1, x0:x1]
    V = V[y0:y1, x0:x1]
    L = lvl[y0:y1, x0:x1].copy()
    m = mask[y0:y1, x0:x1]
    Ui, Vi = np.floor(U).astype(np.int64), np.floor(V).astype(np.int64)
    dark = np.zeros(m.shape, bool)
    light = np.zeros(m.shape, bool)
    if kind in ("fur", "fur_fine"):
        cw = 3 if kind == "fur" else 2
        sl = np.floor(U + V * 0.18).astype(np.int64)  # strands lean a little
        col = np.floor_divide(sl, cw)
        xin = sl - col * cw
        hc = _h(col, col * 0 + 7)
        ln = 4 + np.floor(hc * 5)
        vs = V + hc * ln
        seg = np.floor(vs / ln)
        t = vs - seg * ln
        hs = _h(col, seg.astype(np.int64), 1)
        on = (xin == np.floor(hs * cw)) & (t >= 1.0) & (t < ln - 1.0 - np.floor(hs * 2.0))
        dark = on & (_h(col, seg.astype(np.int64), 2) < 0.5)
        light = on & (_h(col, seg.astype(np.int64), 3) < 0.34)
        dark &= L >= base
        light &= L == base - 1
    elif kind == "hide":
        col, row = np.floor_divide(Ui, 6), np.floor_divide(Vi, 5)
        hs = _h(col, row, 4)
        xin, yin = Ui - col * 6, Vi - row * 5
        dark = (yin == np.floor(hs * 4)) & (xin >= np.floor(_h(col, row, 5) * 3)) & \
               (xin < np.floor(_h(col, row, 5) * 3) + 2 + np.floor(hs * 2)) & (_h(col, row, 6) < 0.45)
        dark &= L >= base
    elif kind == "scale":
        row = np.floor_divide(Vi, 4)
        sh = (row % 2) * 3
        col = np.floor_divide(Ui + sh, 6)
        xin, yin = Ui + sh - col * 6, Vi - row * 4
        dark = ((yin == 3) & (xin >= 1) & (xin <= 4)) | ((yin == 2) & ((xin == 0) | (xin == 5)))
        light = (yin == 0) & (xin >= 2) & (xin <= 3)
        dark &= L >= base - 1
        light &= L >= base
    elif kind in ("stone", "ice"):
        cs = 9 if kind == "stone" else 11
        cx, cy = np.floor_divide(Ui, cs), np.floor_divide(Vi, cs)
        d1 = np.full(m.shape, 1e9)
        d2 = np.full(m.shape, 1e9)
        i1 = np.zeros(m.shape, np.int64)
        for oy in (-1, 0, 1):
            for ox in (-1, 0, 1):
                gx, gy = cx + ox, cy + oy
                sx = (gx + _h(gx, gy, 8)) * cs
                sy = (gy + _h(gx, gy, 9)) * cs
                d = np.hypot(U - sx, V - sy)
                closer = d < d1
                d2 = np.where(closer, d1, np.minimum(d2, d))
                i1 = np.where(closer, gx * 1000 + gy, i1)
                d1 = np.where(closer, d, d1)
        edge = (d2 - d1) < 1.0
        keep = _h(i1, i1 * 0 + 3, 10) < (0.55 if kind == "stone" else 0.4)
        if kind == "stone":
            dark = edge & keep & (L >= base - 1)
        else:
            light = edge & keep & (L >= base)
            dark = edge & keep & (L == base - 1)
    elif kind in ("cloth", "bark"):
        sp = 6 if kind == "cloth" else 4
        col = np.floor_divide(Ui, sp)
        xin = Ui - col * sp
        hc = _h(col, col * 0 + 11, 12)
        fx = np.floor(hc * (sp - 2)).astype(np.int64) + 1
        if kind == "cloth":
            start = np.floor(_h(col, col * 0, 13) * 6.0)
            dark = (xin == fx) & (V >= start) & (hc < 0.8)
            light = (xin == fx - 1) & (V >= start + 2) & (hc < 0.8)
            dark &= L >= base - 1
            light &= L == base
        else:  # bark and wood: broken vertical grain
            seg = np.floor((V + hc * 7) / 7)
            dark = (xin == fx) & (_h(col, seg.astype(np.int64), 14) < 0.7) & ((V + hc * 7) - seg * 7 < 5.5)
            dark &= L >= base - 1
    elif kind == "plate":  # articulated plate: lames across a limb, a lit lip under each seam
        if prim == "cap":
            ph = np.mod(Vi, 6)
            dark = (ph == 0) & (L >= base - 1)
            light = (ph == 1) & (L >= base)
    elif kind == "feather":
        row = np.floor_divide(Vi, 5)
        sh = (row % 2) * 4
        col = np.floor_divide(Ui + sh, 8)
        xin, yin = Ui + sh - col * 8, Vi - row * 5
        dark = (yin == 4) & (xin >= 1) | ((xin == 0) & (yin >= 1))
        dark &= L >= base
    lo, hi_ = 0, nlev - 1
    L = np.where(m & dark, np.maximum(L - 1, lo), L)
    L = np.where(m & light & ~dark, np.minimum(L + 1, hi_), L)
    out = lvl.copy()
    out[y0:y1, x0:x1] = L
    return out


def _clean(img, inside):
    """Orphans: an inside pixel whose four neighbours share one other colour takes it."""
    h, w = inside.shape
    code = (img[..., 0].astype(int) << 16) | (img[..., 1].astype(int) << 8) | img[..., 2].astype(int)
    code = np.where(inside, code, -1)
    out = img.copy()
    if h < 3 or w < 3:
        return out
    c = code[1:-1, 1:-1]
    up, dn, lf, rt = code[:-2, 1:-1], code[2:, 1:-1], code[1:-1, :-2], code[1:-1, 2:]
    sel = inside[1:-1, 1:-1] & (up >= 0) & (up == dn) & (dn == lf) & (lf == rt) & (up != c)
    inner = out[1:-1, 1:-1]
    inner[sel] = img[:-2, 1:-1][sel]
    return out


def lerp(a, b, t):
    return a + (b - a) * t


def pt(p, dx=0.0, dy=0.0):
    return (p[0] + dx, p[1] + dy)


def polar(p, ang, r):
    return (p[0] + math.cos(ang) * r, p[1] + math.sin(ang) * r)


# ---------------------------------------------------------------- goblins (24 x 24)
G_W, G_H = 24, 24
G_BASE = 22.0  # bottom edge of the feet (the pivot row is 21)


def goblin_frame(facing: str, P: dict, slinger: bool = False) -> np.ndarray:
    """One goblin frame. P holds the pose: body offset (bx, by), head offset (hx, hy),
    feet (lf, rf as dx, dy), the weapon hand wh and off hand oh (absolute), the knife angle
    ka, ears (ear), mouth (0/1), whole-body rot/off/sy for falls."""
    if P.get("dead"):
        return goblin_dead(slinger)
    r = Rig(G_W, G_H, pivot=(12.0, G_BASE))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    r.sy = P.get("sy", 1.0)
    bx, by = P.get("bx", 0.0), P.get("by", 0.0)
    hx, hy = P.get("hx", 0.0), P.get("hy", 0.0)
    if slinger:  # stands taller and straighter than the hunched blade goblin
        by -= 1.2
        hx -= 0.8 if facing == "side" else 0.0
    lf, rf = P.get("lf", (0.0, 0.0)), P.get("rf", (0.0, 0.0))
    ear = P.get("ear", 0.0)
    skin = "gob"
    if facing in ("down", "up"):
        front = facing == "down"
        T = (12.0 + bx, 15.2 + by)
        H = (12.0 + bx + hx, 10.0 + by + hy)
        # feet and legs
        for side, f in ((-1, lf), (1, rf)):
            hip = (12.0 + bx + side * 1.7, 17.6 + by)
            foot = (12.0 + side * 2.6 + f[0], G_BASE - 1.0 + f[1])
            r.capsule(skin, *hip, *foot, 1.05, 0.95, 1.0, grp=900 + side)
            r.ellipse(skin, foot[0] + side * 0.4, foot[1] + 0.1, 1.7, 0.95, 1.2, grp=900 + side)
        # torso (hunched: mostly under the head)
        r.ellipse(skin, *T, 4.1, 3.4, 2.0)
        # loincloth, ragged hem
        lo = 16.3 + by
        hem = [(7.9 + bx, lo), (16.1 + bx, lo), (15.6 + bx, lo + 2.4), (14.6 + bx, lo + 3.4), (13.6 + bx, lo + 2.5),
               (12.4 + bx, lo + 3.6), (11.2 + bx, lo + 2.5), (10.0 + bx, lo + 3.3), (8.6 + bx, lo + 2.6)]
        r.poly("loin", hem, 3.0, mode="dome")
        if slinger:
            r.ellipse("leather", 15.6 + bx if front else 8.4 + bx, lo + 1.0, 1.8, 1.6, 3.5)  # stone pouch
        # ears: long, out and up
        for side in (-1, 1):
            a = -0.42 - ear
            root0 = (H[0] + side * 3.2, H[1] - 1.6)
            root1 = (H[0] + side * 3.4, H[1] + 0.9)
            tip = (H[0] + side * (3.6 + 5.8 * math.cos(a)), H[1] + 5.8 * math.sin(a) - 0.4)
            r.poly(skin, [root0, tip, root1], 4.0, mode="edge")
            if front:
                r.line(PINE, *lerp_pt(root0, root1, 0.5), *lerp_pt(lerp_pt(root0, root1, 0.5), tip, 0.55), 4.1)
        # head (the slinger's sits above its capelet)
        zh = 7.0 if slinger else 5.0
        zd = zh + 1.0
        r.ellipse(skin, *H, 4.4, 3.8, zh)
        if slinger:
            hood_cap(r, H, front, facing, z=zh + 0.3)
            r.shaggy("hood", T[0], T[1] - 1.6, 5.0 if front else 4.4, 2.3 if front else 1.9, 6.8, tufts=5,
                     depth=0.16, a0=0.2, a1=2.94)
        if front:
            ey = H[1] + (1.0 if slinger else 0.2)
            r.dot(FLAME, H[0] - 2.0, ey, zd)
            r.dot(FLAME, H[0] + 1.6, ey, zd)
            if not slinger:
                r.line(PINE, H[0] - 3.0, ey - 1.0, H[0] - 1.2, ey - 0.6, zd)  # brows
                r.line(PINE, H[0] + 2.6, ey - 1.0, H[0] + 0.8, ey - 0.6, zd)
                r.dot(VENOM, H[0] - 0.2, H[1] + 1.2, zd)  # nose
            my = H[1] + 2.4
            if P.get("mouth", 0):
                r.line(INK, H[0] - 1.6, my, H[0] + 1.2, my, zd)
                r.line(INK, H[0] - 1.0, my + 0.9, H[0] + 0.6, my + 0.9, zd)
                r.dot(WHITE, H[0] - 1.6, my, zd + 0.1)
                r.dot(WHITE, H[0] + 1.2, my, zd + 0.1)
            else:
                r.line(INK, H[0] - 1.6, my, H[0] + 1.2, my, zd)
                r.dot(WHITE, H[0] - 1.0, my, zd + 0.1)
        elif not slinger:
            r.line(PINE, H[0] - 0.2, H[1] + 1.0, H[0] - 0.2, H[1] + 3.0, zd)  # nape
        # arms: the weapon arm is the goblin's right (viewer's left when facing down)
        ws = -1 if front else 1
        wsh = (T[0] + ws * 3.3, T[1] - 1.9)
        osh = (T[0] - ws * 3.3, T[1] - 1.9)
        wh = P.get("wh", (T[0] + ws * 4.8, T[1] + 2.4))
        oh = P.get("oh", (T[0] - ws * 4.8, T[1] + 2.2))
        za = 6.5 if front else 1.5
        zw = za + P.get("wz", 0.0)
        r.limb(skin, [wsh, wh], [1.05, 0.95], zw, sep=front)
        r.ellipse(skin, *wh, 1.25, 1.2, zw + 0.1)
        r.limb(skin, [osh, oh], [1.05, 0.95], za, sep=front)
        r.ellipse(skin, *oh, 1.2, 1.15, za + 0.1)
        if not slinger:
            knife(r, wh, P.get("ka", -math.pi * 0.72 if front else -math.pi * 0.4), zw + (0.2 if front else -0.05),
                  length=P.get("kl", 6.4))
        else:
            sling(r, wh, P, zw)
    else:  # side, facing right
        T = (11.2 + bx, 15.0 + by)
        H = (14.4 + bx + hx, 11.0 + by + hy)
        for k, (f, z, sh) in enumerate(((rf, 0.5, -1), (lf, 3.5, 0))):
            hip = (11.2 + bx + (0.6 if k else -0.6), 17.8 + by)
            foot = ((13.2 if k else 10.2) + f[0], G_BASE - 1.0 + f[1])
            mat = "gob" if k else "gob_dark"
            g = r.group()
            r.capsule(mat, *hip, *foot, 1.1, 0.95, z, grp=g)
            r.ellipse(mat, foot[0] + 0.8, foot[1] + 0.1, 1.9, 0.95, z + 0.1, grp=g)
        # far arm (behind the body)
        osh = (T[0] + 0.4, T[1] - 2.0)
        oh = P.get("oh", (T[0] + 3.0, T[1] + 2.6))
        r.limb("gob_dark", [osh, oh], [1.0, 0.9], 0.8)
        r.ellipse("gob_dark", *oh, 1.15, 1.1, 0.9)
        r.ellipse(skin, *T, 4.0, 3.5, 2.0, a=-0.55)
        lo = 16.4 + by
        hem = [(8.0 + bx, lo - 0.4), (14.6 + bx, lo), (14.4 + bx, lo + 2.6), (13.2 + bx, lo + 3.5), (12.0 + bx, lo + 2.6),
               (10.6 + bx, lo + 3.4), (9.4 + bx, lo + 2.3), (8.0 + bx, lo + 2.6)]
        r.poly("loin", hem, 3.0, mode="dome")
        if slinger:
            r.ellipse("leather", 8.6 + bx, lo + 1.2, 1.7, 1.6, 3.2)
        # ear: long, swept back and up
        a = math.pi + 0.5 + ear
        root0 = (H[0] - 1.8, H[1] - 2.2)
        root1 = (H[0] - 2.4, H[1] + 0.6)
        tip = (H[0] - 2.0 + 6.4 * math.cos(a), H[1] - 1.0 + 6.4 * math.sin(a))
        r.poly(skin, [root0, tip, root1], 4.0, mode="edge")
        r.line(PINE, *lerp_pt(root0, root1, 0.5), *lerp_pt(lerp_pt(root0, root1, 0.5), tip, 0.5), 4.1)
        zh = 7.0 if slinger else 5.0
        zd = zh + 1.0
        r.ellipse(skin, *H, 3.8, 3.5, zh)
        # long nose
        r.poly(skin, [(H[0] + 2.6, H[1] - 0.6), (H[0] + 6.2, H[1] + 1.6), (H[0] + 2.8, H[1] + 1.7)], zh + 0.2,
               mode="edge")
        if slinger:
            hood_cap(r, H, False, "side", z=zh + 0.3)
            r.shaggy("hood", T[0] - 0.4, T[1] - 1.8, 3.6, 2.6, 6.8, a=-0.3, tufts=4, depth=0.16, a0=0.3, a1=2.9)
        ey = H[1] + (0.7 if slinger else -0.2)
        r.dot(FLAME, H[0] + 1.6, ey, zd)
        if not slinger:
            r.line(PINE, H[0] + 0.6, H[1] - 1.4, H[0] + 2.6, H[1] - 0.8, zd)
        my = H[1] + 2.2
        if P.get("mouth", 0):
            r.line(INK, H[0] + 0.8, my, H[0] + 3.0, my - 0.2, zd)
            r.line(INK, H[0] + 1.2, my + 0.8, H[0] + 2.4, my + 0.8, zd)
            r.dot(WHITE, H[0] + 2.4, my - 0.2, zd + 0.1)
        else:
            r.line(INK, H[0] + 1.0, my, H[0] + 3.0, my - 0.2, zd)
            r.dot(WHITE, H[0] + 2.2, my - 0.2, zd + 0.1)
        wsh = (T[0] + 0.2, T[1] - 1.8)
        wh = P.get("wh", (T[0] + 2.4, T[1] + 2.8))
        r.limb(skin, [wsh, wh], [1.1, 0.95], 6.5, sep=True)
        r.ellipse(skin, *wh, 1.25, 1.2, 6.6)
        if not slinger:
            knife(r, wh, P.get("ka", 0.35), 6.7, length=P.get("kl", 6.4))
        else:
            sling(r, wh, P, 6.5)
    return r.render()


def goblin_dead(slinger: bool) -> np.ndarray:
    """Last death frame: on its back, head left, knees up, the weapon dropped beside it."""
    r = Rig(G_W, G_H)
    skin = "gob"
    # dropped weapon first (lowest)
    if not slinger:
        knife(r, (17.0, 20.4), 0.12, 0.5, length=5.0)
    else:
        r.line(TAN, 15.0, 20.8, 19.2, 20.4, 0.5)
        r.ellipse("leather", 20.2, 20.2, 1.4, 1.1, 0.6)
    # far leg flat, near leg with the knee up
    r.limb("gob_dark", [(14.4, 19.6), (19.0, 20.4)], [1.1, 0.95], 1.0)
    r.ellipse("gob_dark", 19.4, 19.6, 0.95, 1.7, 1.1)
    r.limb(skin, [(14.6, 18.8), (16.8, 15.4), (18.6, 18.8)], [1.15, 1.05, 0.95], 3.4)
    r.ellipse(skin, 19.0, 18.2, 0.95, 1.8, 3.5)
    r.ellipse(skin, 10.6, 18.8, 4.4, 2.9, 2.0)
    hem = [(12.4, 16.0), (15.6, 16.4), (16.4, 18.4), (15.4, 21.2), (13.2, 21.6), (12.6, 19.0)]
    r.poly("loin", hem, 3.0)
    if slinger:
        r.ellipse("leather", 11.2, 21.0, 1.7, 1.2, 3.2)
    # arm flung up-left above the head, the other across the belly
    r.limb(skin, [(8.2, 17.6), (5.6, 13.6)], [1.05, 0.95], 2.6)
    r.ellipse(skin, 5.4, 13.2, 1.2, 1.15, 2.7)
    # head on its side, ear flat on the ground, nose to the sky
    H = (5.6, 18.4)
    r.poly(skin, [(3.2, 17.6), (1.2, 21.2), (4.4, 20.2)], 4.0, mode="edge")
    r.ellipse(skin, *H, 3.5, 3.2, 5.0)
    r.poly(skin, [(5.4, 15.6), (6.8, 12.6), (7.8, 15.8)], 5.2, mode="edge")
    if slinger:
        r.shaggy("hood", 4.2, 18.4, 2.4, 3.2, 5.3, tufts=3, depth=0.12, a0=1.6, a1=4.6)
    r.line(INK, H[0] + 0.2, H[1] - 0.6, H[0] + 1.6, H[1] - 0.6, 6)  # shut eye
    r.line(INK, H[0] + 2.4, H[1] + 0.6, H[0] + 2.4, H[1] + 1.8, 6)  # slack mouth
    r.dot(WHITE, H[0] + 1.6, H[1] + 1.8, 6.1)
    return r.render()


def lerp_pt(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def knife(r: Rig, hand, ang, z, length=6.4):
    """A crude notched knife: a Bark grip in the fist and a 2 px Iron blade along ang."""
    nx, ny = -math.sin(ang), math.cos(ang)
    grip0 = polar(hand, ang + math.pi, 1.6)
    grip1 = polar(hand, ang, 1.4)
    r.capsule("loin", *grip0, *grip1, 0.6, 0.6, z - 0.2, cast=False)
    b0 = polar(hand, ang, 1.2)
    b1 = polar(hand, ang, length - 1.4)
    tip = polar(hand, ang, length)
    w = 1.05
    pts = [(b0[0] + nx * w, b0[1] + ny * w), (b1[0] + nx * w, b1[1] + ny * w), tip,
           (b1[0] - nx * 0.15, b1[1] - ny * 0.15), (b0[0] - nx * 0.15, b0[1] - ny * 0.15)]
    r.poly("blade", pts, z, mode="edge", cast=False)
    mid = polar(hand, ang, length * 0.58)
    r.dot(SLATE, mid[0] + nx * 0.7, mid[1] + ny * 0.7, z + 0.01)  # the notch


def hood_cap(r: Rig, H, front, facing, z=7.3):
    """The slinger's cowl: a Steel hood whose rim shades the eyes, its point flopped back."""
    if facing == "side":
        r.poly("hood", [(H[0] - 2.4, H[1] - 3.2), (H[0] - 7.6, H[1] - 0.4), (H[0] - 2.6, H[1] + 0.4)], z - 0.05,
               mode="edge")
        r.shaggy("hood", H[0] - 0.7, H[1] - 1.5, 4.1, 2.7, z, a=0.15, tufts=3, depth=0.12, a0=1.9, a1=3.2)
    elif front:
        r.poly("hood", [(H[0] + 0.6, H[1] - 3.6), (H[0] + 5.6, H[1] - 6.0), (H[0] + 3.4, H[1] - 2.0)], z - 0.05,
               mode="edge")
        r.shaggy("hood", H[0], H[1] - 1.7, 4.8, 2.6, z, tufts=5, depth=0.10, a0=0.5, a1=2.64)
    else:
        r.shaggy("hood", H[0], H[1] - 0.6, 4.5, 3.5, z, tufts=5, depth=0.10, a0=0.4, a1=2.74)
        r.poly("hood", [(H[0] - 1.6, H[1] + 2.0), (H[0] + 1.2, H[1] + 5.6), (H[0] + 1.8, H[1] + 2.0)], z + 0.05,
               mode="edge")


def sling(r: Rig, hand, P, z):
    """Sling cord from the fist to a leather pouch (with its stone) at P['pouch']."""
    pouch = P.get("pouch", (hand[0] - 0.4, hand[1] + 4.2))
    pz = P.get("pz", z + 0.25)
    r.line(TAN, hand[0], hand[1], pouch[0], pouch[1], max(z, pz) + 0.2, force=True)
    r.ellipse("leather", *pouch, 1.5, 1.3, pz)
    if P.get("stone", True):
        r.dot(RIME, pouch[0] - 0.4, pouch[1] - 0.5, pz + 0.05)


def slinger_poses(anim: str, facing: str):
    if anim in ("idle", "move", "death"):
        base = goblin_poses(anim, facing)
        if anim == "death":  # the sling flies loose, then lies beside the body
            pouches = [(18.4, 5.0), (18.6, 19.6), (18.4, 15.6), None]
            return [dict(P, pouch=pp, stone=False) if pp else P for P, pp in zip(base, pouches)]
        sway = (-0.8, 0.6, 0.8, -0.6)
        out = []
        for i, P in enumerate(base):
            P = dict(P)
            if facing == "down":
                hand = (7.0 + P.get("bx", 0.0), 17.0 + P.get("by", 0.0))
                P["wh"] = hand
                P["pouch"] = (hand[0] - 0.6 + (sway[i] if anim == "move" else 0.3 * i), 20.4)
            elif facing == "side":
                hand = (13.4 + P.get("bx", 0.0), 17.2 + P.get("by", 0.0))
                P["wh"] = hand
                P["pouch"] = (hand[0] + 0.8 + (sway[i] if anim == "move" else -0.3 * i), 20.4)
            else:
                hand = (17.0 + P.get("bx", 0.0), 17.0 + P.get("by", 0.0))
                P["wh"] = hand
                P["pouch"] = (hand[0] + 0.6 + (sway[i] if anim == "move" else 0.3 * i), 20.4)
                P["pz"] = 1.4
            out.append(P)
        return out
    if anim == "attack":
        if facing == "down":
            return [dict(by=0.6, hy=-0.4, wh=(6.8, 6.0), pouch=(13.4, 2.8), pz=9.0, oh=(16.6, 15.4), mouth=1,
                         lf=(-0.6, 0), rf=(0.6, 0)),
                    dict(by=0.6, wh=(7.6, 5.6), pouch=(4.0, 2.8), pz=9.0, oh=(16.6, 15.0), mouth=1),
                    dict(by=1.0, hy=1.0, wh=(9.6, 16.4), pouch=(11.2, 20.4), stone=False, oh=(17.0, 13.6), mouth=1,
                         lf=(-0.6, 0), rf=(0.6, 0)),
                    dict(by=0.4, wh=(13.4, 17.0), pouch=(15.6, 20.4), stone=False)]
        if facing == "side":
            return [dict(bx=-0.8, by=0.6, hx=-0.6, wh=(9.4, 4.6), pouch=(3.6, 3.4), pz=0.5, oh=(16.0, 14.0), mouth=1,
                         lf=(1.8, 0), rf=(-1.4, 0)),
                    dict(bx=-0.4, by=0.4, wh=(12.0, 4.4), pouch=(9.0, 2.8), pz=9.0, oh=(16.0, 14.4), mouth=1,
                         lf=(1.8, 0), rf=(-1.2, 0)),
                    dict(bx=1.2, by=0.6, hx=0.8, wh=(18.0, 11.4), pouch=(21.0, 13.4), stone=False, mouth=1,
                         lf=(2.4, 0), rf=(-1.8, 0)),
                    dict(bx=0.4, by=0.3, wh=(16.0, 16.4), pouch=(17.6, 20.2), stone=False, lf=(1.0, 0), rf=(-0.8, 0))]
        return [dict(by=0.6, wh=(17.4, 5.6), pouch=(10.4, 2.8), pz=9.0, lf=(-0.6, 0), rf=(0.6, 0)),
                dict(by=0.6, wh=(16.8, 5.6), pouch=(20.4, 2.8), pz=9.0),
                dict(by=0.0, hy=-0.6, wh=(14.2, 5.2), pouch=(13.2, 2.8), pz=9.0, stone=False),
                dict(by=0.3, wh=(17.6, 14.0), pouch=(18.2, 18.6), stone=False, pz=1.4)]
    raise KeyError(anim)


# ---------------------------------------------------------------- poses
def goblin_poses(anim: str, facing: str):
    d = facing == "down"
    s = facing == "side"
    if anim == "idle":
        return [dict(), dict(by=0.6, hy=0.4, ear=-0.12, wh=None)]
    if anim == "move":
        if s:
            return [dict(lf=(1.6, 0), rf=(-1.6, 0), by=0.0),
                    dict(lf=(0.4, -1.0), rf=(0.0, 0), by=-0.7),
                    dict(lf=(-1.6, 0), rf=(1.6, 0), by=0.0),
                    dict(lf=(0.0, 0), rf=(0.4, -1.0), by=-0.7)]
        return [dict(lf=(0, -1.0), rf=(0, 0), by=0.0, bx=-0.3),
                dict(lf=(0, 0), rf=(0, 0), by=-0.6),
                dict(lf=(0, 0), rf=(0, -1.0), by=0.0, bx=0.3),
                dict(lf=(0, 0), rf=(0, 0), by=-0.6)]
    if anim == "attack":
        if d:  # forward is towards the camera
            return [dict(by=1.0, hy=-0.6, ear=0.35, wh=(6.6, 8.0), ka=-math.pi * 0.62, kl=5.6, oh=(16.6, 16.0), mouth=1,
                         lf=(-0.6, 0), rf=(0.6, 0)),
                    dict(by=0.6, hy=0.6, wh=(8.0, 14.6), ka=math.pi * 0.55, mouth=1),
                    dict(by=1.4, hy=1.6, wh=(10.4, 16.8), ka=math.pi * 0.5, kl=4.6, oh=(17.2, 13.6), mouth=1, lf=(-0.8, 0.0),
                         rf=(0.8, 0.0)),
                    dict(by=0.4, hy=0.4, wh=(7.6, 15.6), ka=math.pi * 0.7, kl=5.0)]
        if s:
            return [dict(bx=-1.0, by=1.0, hx=-0.8, ear=0.3, wh=(6.4, 11.2), ka=math.pi + 0.7, oh=(14.6, 16.2),
                         lf=(1.8, 0), rf=(-1.4, 0), mouth=1),
                    dict(bx=0.4, by=0.6, wh=(13.6, 13.8), ka=0.0, mouth=1, lf=(1.8, 0), rf=(-1.2, 0)),
                    dict(bx=1.6, by=0.8, hx=1.0, wh=(17.0, 14.4), ka=0.05, kl=5.4, lf=(2.6, 0), rf=(-2.0, 0), mouth=1),
                    dict(bx=0.4, by=0.3, wh=(14.4, 16.4), ka=0.25, lf=(1.0, 0), rf=(-0.8, 0))]
        # up: forward is away from the camera
        return [dict(by=1.0, ear=0.35, wh=(16.4, 17.6), ka=0.25, kl=5.2, wz=-0.5, lf=(-0.6, 0), rf=(0.6, 0)),
                dict(by=0.4, hy=-0.4, wh=(15.2, 12.0), ka=-math.pi * 0.45),
                dict(by=-0.2, hy=-1.0, wh=(13.6, 8.0), ka=-math.pi * 0.5, kl=5.6, wz=-3.0),
                dict(by=0.3, wh=(16.4, 13.6), ka=-math.pi * 0.3)]
    if anim == "death":  # drawn from the side: knocked back, knees go, falls on its back
        return [dict(rot=-0.16, bx=-0.8, hx=-1.0, hy=-0.6, ear=0.5, mouth=1, wh=(15.4, 8.4), ka=-1.1,
                     oh=(13.0, 9.6), lf=(1.2, 0), rf=(-0.8, 0)),
                dict(by=2.4, hx=0.6, hy=1.4, ear=0.7, mouth=1, wh=(15.6, 17.4), ka=0.2, kl=5.0, oh=(13.4, 19.0),
                     lf=(1.8, 0), rf=(-1.0, 0)),
                dict(rot=-0.95, off=(2.2, -2.6), by=1.8, ear=0.9, wh=(15.6, 13.6), ka=0.4, kl=5.4, lf=(2.2, -0.4)),
                dict(dead=True)]
    raise KeyError(anim)


# ---------------------------------------------------------------- helpers for legs
def leg_knee(top, paw, l1, l2, bend):
    """A leg's knee: bends the asked way unless that would push it below the paw."""
    k = ik(top, paw, l1, l2, bend)
    if k[1] > paw[1] - 0.5:
        k = ik(top, paw, l1, l2, -bend)
    return k


def ik(a, b, l1, l2, bend=1.0):
    """Knee for a two-bone limb from a to b; bend=+1 bends to the right of a->b, -1 to the left."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    d = math.hypot(dx, dy)
    if d < 1e-6:
        return a
    d = min(d, l1 + l2 - 1e-3)
    x = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    hgt = math.sqrt(max(0.0, l1 * l1 - x * x))
    ux, uy = dx / math.hypot(dx, dy), dy / math.hypot(dx, dy)
    return (a[0] + ux * x - uy * hgt * bend, a[1] + uy * x + ux * hgt * bend)


# ---------------------------------------------------------------- razorhound (32 x 24)
R_W, R_H = 32, 24
R_BASE = 22.0


def spine_blade(r: Rig, base, ang, length, z, width=1.5, mat="blade", sep=False):
    """One blade-spine: a flat Iron sliver from base along ang. Shaded in bands across its
    width: the edge facing the light is Rime, the core Iron, the far edge Slate."""
    nx, ny = -math.sin(ang), math.cos(ang)
    tip = polar(base, ang, length)
    mid = polar(base, ang, length * 0.5)
    pts = [(base[0] + nx * width, base[1] + ny * width), (mid[0] + nx * width * 0.9, mid[1] + ny * width * 0.9), tip,
           (mid[0] - nx * width * 0.35, mid[1] - ny * width * 0.35), (base[0] - nx * width * 0.6, base[1] - ny * width * 0.6)]
    r.blade(mat, pts, base, (nx, ny), width, z, sep=sep)


def hound_frame(facing: str, P: dict) -> np.ndarray:
    """Razorhound pose keys: x (whole shift), by (body drop), fh/bh (chest/hip lift), legs
    fl, fr, bl, br (paw dx, dy), head (hx, hy), jaw (0..1), tail (angle), spine (raise),
    arch (rear lift)."""
    if P.get("dead"):
        return hound_dead()
    r = Rig(R_W, R_H, pivot=(16.0, R_BASE))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    x0 = P.get("x", 0.0)
    by = P.get("by", 0.0)
    jaw = P.get("jaw", 0.0)
    sp = P.get("spine", 1.0)
    hx, hy = P.get("hx", 0.0), P.get("hy", 0.0)
    legs = {k: P.get(k, (0.0, 0.0)) for k in ("fl", "fr", "bl", "br")}
    fur, dark, belly = "fur_br", "fur_br_dark", "belly_br"
    if facing == "side":
        C = (19.4 + x0, 12.6 + by + P.get("fh", 0.0))  # chest
        Hh = (10.6 + x0, 12.4 + by + P.get("bh", 0.0))  # haunch
        # far legs (darker, behind)
        for key, top, rest, l1, l2, bend in (("fr", (C[0] - 1.0, C[1] + 1.2), (19.6, R_BASE - 0.9), 4.2, 4.6, 1.0),
                                             ("br", (Hh[0] + 1.6, Hh[1] + 1.0), (8.2, R_BASE - 0.9), 4.4, 4.8, -1.0)):
            paw = (rest[0] + x0 + legs[key][0], rest[1] + legs[key][1])
            knee = leg_knee(top, paw, l1, l2, bend)
            r.limb(dark, [top, knee, paw], [1.3, 0.9, 0.75], 0.5)
            r.ellipse(dark, paw[0] + 0.7, paw[1] + 0.1, 1.4, 0.85, 0.6)
        # tail
        ta = P.get("tail", 2.75)
        t0 = (Hh[0] - 3.0, Hh[1] - 1.2)
        t1 = polar(t0, ta, 3.6)
        t2 = polar(t1, ta + 0.35, 2.6)
        r.limb(fur, [t0, t1, t2], [1.3, 1.0, 0.5], 1.0)
        # body: haunch, waist, chest
        r.ellipse(fur, *Hh, 4.0, 3.3, 2.0, a=0.1)
        r.capsule(fur, Hh[0] + 1.0, Hh[1] - 0.6, C[0] - 1.0, C[1] - 0.8, 2.4, 2.8, 2.1, grp=50)
        r.ellipse(belly, C[0] + 0.4, C[1] + 1.4, 3.2, 2.4, 2.2, grp=50)
        r.ellipse(fur, *C, 4.0, 3.5, 2.3, a=-0.2, grp=50)
        # neck and head
        H = (24.8 + x0 + hx, 8.6 + by + hy + P.get("fh", 0.0) * 0.6)
        r.capsule(fur, C[0] + 1.4, C[1] - 0.6, H[0] - 1.0, H[1] + 0.6, 2.6, 2.0, 2.4, grp=50)
        # ears
        r.tri(fur, (H[0] - 2.2, H[1] - 1.4), (H[0] - 0.2, H[1] - 2.2), (H[0] - 2.6, H[1] - 5.6), 3.5)
        r.ellipse(fur, *H, 2.8, 2.4, 3.6)
        # snout and jaw
        ja = 0.25 + jaw * 0.55
        sn0 = (H[0] + 1.4, H[1] - 0.2)
        r.capsule(fur, *sn0, H[0] + 4.8, H[1] + 0.4, 1.5, 0.9, 3.7)
        if jaw > 0:
            r.capsule("mouth", H[0] + 1.6, H[1] + 1.0, H[0] + 4.2, H[1] + 1.0 + 1.6 * jaw, 1.2, 0.8, 3.65)
            for k in (0, 1):
                r.dot(WHITE, H[0] + 2.6 + k * 1.4, H[1] + 1.6 + jaw * 0.6 * k, 4.6)
        r.capsule(belly, H[0] + 1.0, H[1] + 1.4, *polar((H[0] + 1.0, H[1] + 1.4), ja, 3.6), 1.0, 0.6, 3.62)
        r.dot(INK, H[0] + 4.8, H[1] - 0.2, 4.5)  # nose
        r.dot(FLAME, H[0] + 0.8, H[1] - 0.8, 4.5)  # eye
        r.dot(MAROON, H[0] + 1.2, H[1] - 1.4, 4.5)  # brow
        # spines along the back, raked back
        for i, (u, ln) in enumerate(((0.08, 4.6), (0.36, 6.4), (0.64, 6.0), (0.9, 4.4))):
            bx_ = lerp(C[0] + 1.0, Hh[0] - 1.0, u)
            by_ = lerp(C[1] - 2.6, Hh[1] - 2.4, u) - 0.4
            spine_blade(r, (bx_, by_), -math.pi * 0.5 - 0.62 + 0.3 * (sp - 1.0), ln * (1 + 0.6 * (sp - 1.0)),
                        1.8 + i * 0.05, sep=True)
        # near legs
        for key, top, rest, l1, l2, bend in (("fl", (C[0] + 0.6, C[1] + 1.4), (21.6, R_BASE - 0.9), 4.2, 4.6, 1.0),
                                             ("bl", (Hh[0] + 0.6, Hh[1] + 1.2), (10.4, R_BASE - 0.9), 4.6, 4.8, -1.0)):
            paw = (rest[0] + x0 + legs[key][0], rest[1] + legs[key][1])
            knee = leg_knee(top, paw, l1, l2, bend)
            r.limb(fur, [top, knee, paw], [1.5, 1.0, 0.8], 4.0, sep=True)
            r.ellipse(fur, paw[0] + 0.7, paw[1] + 0.1, 1.5, 0.9, 4.1)
    else:
        front = facing == "down"
        cx = 16.0 + x0
        fh, bh = P.get("fh", 0.0), P.get("bh", 0.0)
        if front:  # head towards the camera: haunch far (top), chest near; the body foreshortened
            Hq, Bd, C = (cx, 7.4 + by + bh), (cx, 10.2 + by), (cx, 13.0 + by + fh)
            far, near = ("bl", "br"), ("fl", "fr")
            far_top, near_top = Hq, C
        else:  # tail towards the camera: chest far, haunch near
            C, Bd, Hq = (cx, 8.6 + by + fh), (cx, 11.4 + by), (cx, 14.4 + by + bh)
            far, near = ("fl", "fr"), ("bl", "br")
            far_top, near_top = C, Hq
        for key, sx in zip(far, (-1, 1)):
            top = (cx + sx * 3.4, far_top[1] + 1.0)
            paw = (cx + sx * (5.0 if front else 5.6) + legs[key][0], (14.6 if front else 15.2) + legs[key][1]
                   + by * 0.3)
            r.limb(dark, [top, paw], [1.4, 0.95], 0.5)
            r.ellipse(dark, paw[0], paw[1] + 0.2, 1.3, 0.9, 0.6)
        if front:
            t0 = (cx, Hq[1] - 1.8)
            tx = P.get("tail_x", 0.25)
            t1 = polar(t0, -math.pi / 2 + tx, 2.8)
            r.limb(fur, [t0, t1, polar(t1, -math.pi / 2 + tx + 0.6, 1.8)], [1.4, 1.0, 0.5], 1.0)
        if front:
            r.ellipse(fur, *Hq, 3.8, 2.8, 2.0)
            r.capsule(fur, Hq[0], Hq[1] + 0.6, C[0], C[1], 3.2, 4.8, 2.2, grp=50)
            r.ellipse(fur, *Bd, 3.3, 2.4, 2.5, grp=50)  # a lean waist between chest and haunch
            r.capsule("fur_br_dark", Hq[0], Hq[1] + 0.4, C[0], C[1] - 0.6, 0.7, 0.9, 2.55, grp=50)  # the spine
            for sx in (-1, 1):  # shoulders either side of the head
                r.ellipse(fur, C[0] + sx * 4.4, C[1] + 1.0, 2.8, 3.2, 3.2, sep=True)
        else:
            r.ellipse(fur, *C, 5.2, 2.8, 2.0, sep=True)
            r.capsule(fur, C[0], C[1], Hq[0], Hq[1], 3.4, 4.4, 2.3, grp=50)
            r.ellipse(fur, *Bd, 3.0, 2.4, 2.5, grp=50)
            r.capsule("fur_br_dark", C[0], C[1] + 0.4, Hq[0], Hq[1] - 0.8, 0.9, 0.7, 2.55, grp=50)
            r.ellipse(fur, *Hq, 6.4, 3.8, 3.0)
        # spines: two pairs fanned out from the back and one upright, a crest that breaks the outline
        if front:
            rows_ = [(Hq[1] - 0.8, 4.8, 0.0, 3.25), (Bd[1] - 0.8, 6.0, 0.58, 3.3), (C[1] - 1.6, 6.0, 1.05, 3.4)]
        else:
            rows_ = [(C[1] - 0.6, 4.6, 0.0, 3.25), (Bd[1] - 0.8, 6.0, 0.58, 3.3), (Hq[1] - 1.2, 6.0, 1.05, 3.4)]
        for yy, ln, splay, z in rows_:
            for sx in ((0,) if splay == 0 else (-1, 1)):
                spine_blade(r, (cx + sx * 0.8, yy), -math.pi / 2 + sx * splay * (0.9 + 0.3 * (sp - 1.0)),
                            ln * (1 + 0.4 * (sp - 1.0)), z, width=1.4, sep=True)
        if not front:
            t0 = (cx, Hq[1] + 1.6)
            ta = math.pi / 2 + P.get("tail_x", 0.25)
            t1 = polar(t0, ta, 2.4)
            r.limb(fur, [t0, t1, polar(t1, ta - 0.5, 1.6)], [1.3, 1.0, 0.5], 4.5)
        if front:
            # a wolf's face from the front: wide cheeks narrowing to the muzzle, tall ears
            H = (cx + hx, 15.4 + by + hy + fh)
            for sx in (-1, 1):
                r.tri(fur, (H[0] + sx * 0.8, H[1] - 1.8), (H[0] + sx * 3.4, H[1] - 0.6), (H[0] + sx * 3.8, H[1] - 6.2),
                      4.4)
                r.line(MAROON, H[0] + sx * 2.2, H[1] - 1.6, H[0] + sx * 3.2, H[1] - 4.4, 4.41)
            r.poly(fur, [(H[0] - 4.0, H[1] - 1.0), (H[0] - 2.8, H[1] - 2.6), (H[0] + 2.8, H[1] - 2.6), (H[0] + 4.0, H[1] - 1.0),
                         (H[0] + 3.2, H[1] + 1.6), (H[0] + 1.6, H[1] + 4.4), (H[0] - 1.6, H[1] + 4.4),
                         (H[0] - 3.2, H[1] + 1.6)], 4.5)
            r.ellipse(belly, H[0], H[1] + 3.2 + jaw * 0.4, 1.9, 1.7, 4.6)
            if jaw > 0:
                r.ellipse("mouth", H[0], H[1] + 4.6 + jaw * 0.8, 1.4, 0.6 + jaw * 0.8, 4.65)
                r.dot(WHITE, H[0] - 1.1, H[1] + 4.2 + jaw * 0.6, 5.0)
                r.dot(WHITE, H[0] + 0.6, H[1] + 4.2 + jaw * 0.6, 5.0)
            r.line(INK, H[0] - 0.6, H[1] + 2.4, H[0] + 0.2, H[1] + 2.4, 5.0)  # nose
            r.dot(FLAME, H[0] - 2.0, H[1] - 0.4, 5.0)
            r.dot(FLAME, H[0] + 1.4, H[1] - 0.4, 5.0)
            r.line(MAROON, H[0] - 2.8, H[1] - 1.4, H[0] - 1.2, H[1] - 0.9, 5.0)
            r.line(MAROON, H[0] + 2.2, H[1] - 1.4, H[0] + 0.6, H[1] - 0.9, 5.0)
        else:
            H = (cx + hx, 6.4 + by + hy + fh)
            r.ellipse(fur, *H, 3.6, 3.0, 1.6)
            for sx in (-1, 1):
                r.tri(fur, (H[0] + sx * 0.6, H[1] - 1.6), (H[0] + sx * 3.2, H[1] - 0.4), (H[0] + sx * 3.2, H[1] - 5.4),
                      1.7)
            # the haunch from behind: two thighs and the tail between them
            for sx in (-1, 1):
                r.ellipse(fur, Hq[0] + sx * 2.6, Hq[1] + 1.0, 2.9, 3.4, 3.05, sep=True)
        for key, sx in zip(near, (-1, 1)):
            # legs set wide, so they stand clear of the muzzle (front) or of the tail (back)
            top = (cx + sx * (4.0 if front else 3.2), near_top[1] + (1.8 if front else 2.4))
            paw = (cx + sx * (6.2 if front else 4.2) + legs[key][0], R_BASE - 0.9 + legs[key][1])
            r.limb(fur, [top, paw], [1.5, 1.0], 5.0 if not front else 4.0, sep=True)
            r.ellipse(fur, paw[0], paw[1] + 0.1, 1.5, 0.95, 5.1 if not front else 4.1)
    return r.render()


def hound_dead() -> np.ndarray:
    """Last death frame: on its side, legs out towards the camera, spines splayed."""
    r = Rig(R_W, R_H)
    fur, dark, belly = "fur_br", "fur_br_dark", "belly_br"
    # far legs
    r.limb(dark, [(19.6, 18.0), (23.0, 20.4), (25.6, 20.6)], [1.2, 0.9, 0.7], 0.5)
    r.limb(dark, [(11.6, 18.0), (14.0, 21.0), (16.4, 21.2)], [1.3, 0.9, 0.7], 0.5)
    r.limb(fur, [(8.0, 16.6), (4.6, 17.0), (2.4, 18.6)], [1.2, 0.9, 0.5], 1.0)  # tail
    r.ellipse(fur, 10.4, 17.4, 4.0, 3.0, 2.0)
    r.capsule(fur, 11.0, 17.0, 18.6, 16.8, 2.6, 2.8, 2.1, grp=50)
    r.ellipse(fur, 19.0, 17.0, 3.8, 3.2, 2.3, grp=50)
    r.ellipse(belly, 17.4, 19.0, 3.6, 1.6, 2.4, grp=50)
    # head lying flat, jaw slack
    H = (25.0, 17.8)
    r.tri(fur, (24.0, 16.2), (25.6, 15.8), (23.0, 13.0), 3.5)
    r.ellipse(fur, *H, 2.8, 2.3, 3.6)
    r.capsule(fur, H[0] + 1.4, H[1] - 0.2, H[0] + 4.4, H[1] + 0.6, 1.4, 0.9, 3.7)
    r.capsule("mouth", H[0] + 1.6, H[1] + 1.2, H[0] + 4.0, H[1] + 2.2, 1.0, 0.7, 3.65)
    r.dot(INK, H[0] + 4.4, H[1] + 0.2, 4.5)
    r.line(INK, H[0] + 0.2, H[1] - 0.8, H[0] + 1.4, H[1] - 0.6, 4.5)  # shut eye
    # spines splayed along the back
    for i, (bx_, ln, a) in enumerate(((22.0, 3.2, -2.0), (19.0, 4.4, -2.2), (15.6, 4.8, -2.35), (12.2, 4.4, -2.5),
                                      (9.0, 3.4, -2.65))):
        spine_blade(r, (bx_, 14.6 + abs(bx_ - 16) * 0.08), a, ln, 1.8 - i * 0.05)
    # near legs, limp
    r.limb(fur, [(20.4, 18.6), (23.6, 21.0), (26.6, 21.4)], [1.4, 1.0, 0.8], 4.0, sep=True)
    r.limb(fur, [(11.4, 18.8), (14.6, 21.4), (17.4, 21.6)], [1.5, 1.0, 0.8], 4.0, sep=True)
    return r.render()


def hound_poses(anim: str, facing: str):
    s = facing == "side"
    if anim == "idle":
        return [dict(tail=2.7), dict(by=0.5, fh=-0.3, tail=2.85, hy=0.4, tail_x=-0.25)]
    if anim == "move":
        if s:  # a loping gallop
            return [dict(fl=(2.6, -0.4), fr=(1.0, 0), bl=(-2.6, 0), br=(-1.0, -0.6), by=0.2, tail=2.9),
                    dict(fl=(0.6, -1.8), fr=(-1.4, -0.8), bl=(1.6, -0.4), br=(2.6, 0), by=-0.8, fh=-0.4, tail=2.75),
                    dict(fl=(-1.6, 0), fr=(-2.6, -0.4), bl=(2.6, -0.6), br=(1.0, 0), by=0.4, bh=-0.5, tail=2.6),
                    dict(fl=(1.2, -1.0), fr=(2.2, -1.6), bl=(-1.2, -1.2), br=(-2.2, -0.4), by=-0.6, tail=2.8)]
        return [dict(fl=(0, -1.0), br=(0, -1.0), by=0.0, tail_x=0.4),
                dict(by=-0.6, tail_x=0.0),
                dict(fr=(0, -1.0), bl=(0, -1.0), by=0.0, tail_x=-0.4),
                dict(by=-0.6, tail_x=0.0)]
    if anim == "attack":
        if s:  # crouch with the blades raised (held), lunge, bite
            return [dict(x=-0.6, by=2.0, fh=0.8, bh=-0.6, hx=-0.4, hy=2.0, spine=1.3, jaw=0.4,
                         fl=(-0.6, 0), fr=(-1.2, 0), bl=(-1.0, 0), br=(-1.6, 0), tail=2.5),
                    dict(x=0.8, by=-1.4, fh=-0.6, hx=0.0, hy=-0.6, jaw=1.0, spine=1.15,
                         fl=(4.0, -2.4), fr=(3.0, -1.4), bl=(-3.8, -0.8), br=(-3.0, 0), tail=2.6),
                    dict(x=0.8, by=0.6, fh=0.6, hy=1.0, jaw=0.15, spine=1.05,
                         fl=(1.4, 0), fr=(0.2, 0), bl=(-1.6, 0), br=(-2.4, 0), tail=2.8)]
        if facing == "down":
            return [dict(by=0.2, fh=1.0, hy=0.0, spine=1.2, jaw=0.4, fl=(-0.6, 0), fr=(0.6, 0)),
                    dict(by=0.0, fh=0.2, jaw=1.0, spine=1.1, fl=(-1.2, 0.0), fr=(1.2, 0.0), bl=(0, 1.0), br=(0, 1.0)),
                    dict(by=0.2, jaw=0.2, spine=1.0)]
        return [dict(by=0.8, fh=0.8, spine=1.35, bl=(-0.6, 0), br=(0.6, 0)),
                dict(by=0.0, fh=-0.2, hy=-0.2, spine=1.05, fl=(0, -1.6), fr=(0, -1.6)),
                dict(by=-0.3, fh=-0.3, hy=-0.3, spine=1.0)]
    if anim == "death":
        return [dict(hy=-1.6, hx=-0.6, jaw=1.0, by=-0.4, tail=2.2, spine=1.2),
                dict(by=2.0, fh=1.6, hy=2.6, jaw=0.6, fl=(1.6, 0), fr=(1.0, 0), spine=0.9, tail=2.9),
                dict(by=2.6, fh=2.0, bh=1.4, hy=3.0, jaw=0.4, fl=(3.0, 0), fr=(2.4, 0), bl=(2.4, 0), br=(1.6, 0),
                     spine=0.8, tail=3.1),
                dict(dead=True)]
    raise KeyError(anim)


# ---------------------------------------------------------------- yeti (32 x 32)
Y_W, Y_H = 32, 32
Y_BASE = 30.0


def fur_marks(r: Rig, pts, colour, z, length=2):
    """Short downward strokes that break a big fur area into clumps (fixed positions)."""
    for x, y in pts:
        r.line(colour, x, y, x - 0.6, y + length - 1, z)


def ice_shard(r: Rig, base, ang, length, z, width=1.2):
    """A spike of ice (Ice, Rime and White only), banded like a blade."""
    spine_blade(r, base, ang, length, z, width=width, mat="ice")


def yeti_frame(facing: str, P: dict) -> np.ndarray:
    """Yeti pose keys: bx, by (body), hx, hy (head), lh, rh (hands, absolute), lf, rf (feet dx, dy),
    jaw (0..1), rot/off for falls."""
    if P.get("dead"):
        return yeti_dead()
    r = Rig(Y_W, Y_H, pivot=(16.0, Y_BASE))
    r.rot = P.get("rot", 0.0)
    r.off = P.get("off", (0.0, 0.0))
    bx, by = P.get("bx", 0.0), P.get("by", 0.0)
    hx, hy = P.get("hx", 0.0), P.get("hy", 0.0)
    lf, rf = P.get("lf", (0.0, 0.0)), P.get("rf", (0.0, 0.0))
    jaw = P.get("jaw", 0.0)
    fur, fdark, skin = "fur_w", "fur_w_dark", "yskin"
    if facing in ("down", "up"):
        front = facing == "down"
        B = (16.0 + bx, 20.4 + by)
        H = (16.0 + bx + hx, (11.0 if front else 10.6) + by + hy)
        for sx, f in ((-1, lf), (1, rf)):
            hip = (16.0 + bx + sx * 3.4, 24.4 + by)
            foot = (16.0 + sx * 4.0 + f[0], Y_BASE - 1.5 + f[1])
            g = r.group()
            r.capsule(fdark, *hip, foot[0], foot[1] - 0.8, 2.5, 2.1, 1.0, grp=g)
            r.ellipse(skin, foot[0] + sx * 0.4, foot[1] + 0.4, 2.8, 1.25, 1.1, grp=g)
            if front:
                for k in (-1, 1):
                    r.dot(WHITE, foot[0] + sx * 0.4 + k * 1.2, foot[1] + 1.1, 1.2)
        if not front:
            r.shaggy(fur, *H, 4.4, 4.0, 1.5, tufts=7, depth=0.14, a0=3.4, a1=6.0)
        # torso, narrower than the shoulders, so the arms hang clear of it
        r.shaggy(fur, *B, 6.6, 7.0, 2.0, tufts=8, depth=0.13, a0=0.25, a1=2.9, phase=0.3)
        if front:
            r.ellipse(fdark, B[0], B[1] + 2.4, 4.2, 3.6, 2.05)  # belly, a step darker
            fur_marks(r, [(B[0] - 4.0, B[1] - 0.6), (B[0] + 4.6, B[1] - 1.0), (B[0] - 1.4, B[1] + 5.0),
                          (B[0] + 2.4, B[1] + 4.6)], ICE, 2.06)
        else:
            fur_marks(r, [(B[0] - 3.4, B[1] - 2.0), (B[0] + 3.6, B[1] - 1.2), (B[0] - 0.4, B[1] + 1.6),
                          (B[0] - 4.2, B[1] + 3.2), (B[0] + 4.2, B[1] + 3.6), (B[0] + 0.8, B[1] + 5.6)], ICE, 2.06)
            r.line(STEEL, B[0], B[1] - 5.0, B[0], B[1] + 1.0, 2.07)  # the spine furrow
        # two shoulder masses with ice grown on them; the head sits low between them
        for sx in (-1, 1):
            r.shaggy(fur, B[0] + sx * 5.6, B[1] - 5.2, 3.8, 3.2, 2.6 if front else 2.8, tufts=4, depth=0.15,
                     a0=0.3, a1=2.8, sep=True)
            sh = (B[0] + sx * 6.4, B[1] - 7.4)
            ice_shard(r, sh, -math.pi / 2 + sx * 0.55, 3.6, 2.9)
            ice_shard(r, (sh[0] - sx * 2.2, sh[1] - 0.2), -math.pi / 2 + sx * 0.2, 2.6, 2.85)
        # long arms in the shadowed fur, hands dark, claws white
        za = 3.0
        for sx, key in ((-1, "lh"), (1, "rh")):
            sh = (B[0] + sx * 7.2, B[1] - 4.8)
            hand = P.get(key, (B[0] + sx * 11.0, B[1] + 5.4))
            el = ik(sh, hand, 5.6, 5.8, -sx if front else sx)
            g = r.group()
            r.limb(fdark, [sh, el, hand], [2.7, 2.3, 2.0], za, grp=g, sep=True)
            ice_shard(r, (el[0] + sx * 0.6, el[1] + 1.4), math.pi / 2 + sx * 0.3, 2.6, za + 0.05, width=0.9)
            r.ellipse(skin, hand[0], hand[1] + 0.9, 2.4, 2.1, za + 0.1, grp=g)
            if front or hand[1] > B[1]:
                for k in (-1, 0, 1):
                    r.dot(WHITE, hand[0] + k * 1.1, hand[1] + 3.0, za + 0.2)
        if front:
            r.shaggy(fur, *H, 4.6, 4.2, 4.0, tufts=8, depth=0.14, a0=3.3, a1=6.1, phase=0.5, sep=True)
            r.ellipse(skin, H[0], H[1] + 1.6, 3.4, 2.6, 4.1)
            r.shaggy(fur, H[0], H[1] - 1.2, 4.0, 1.7, 4.2, tufts=5, depth=0.25, a0=0.3, a1=2.84)  # brow fur
            r.dot(WHITE, H[0] - 1.6, H[1] + 0.9, 5.0)
            r.dot(WHITE, H[0] + 1.4, H[1] + 0.9, 5.0)
            my = H[1] + 2.6
            if jaw > 0:
                r.ellipse("mouth", H[0], my + 0.4 * jaw, 2.0, 0.6 + 0.9 * jaw, 4.15)
                r.line(WHITE, H[0] - 1.4, my - 0.4, H[0] + 1.4, my - 0.4, 5.0)
            else:
                r.line(DEEP, H[0] - 1.6, my, H[0] + 1.6, my, 5.0)
            r.dot(WHITE, H[0] - 1.8, my - 0.6 + jaw * 0.8, 5.1)  # tusks from the underbite
            r.dot(WHITE, H[0] + 1.8, my - 0.6 + jaw * 0.8, 5.1)
    else:
        # in profile: an upright, broad-backed body leaning into its stride, a head carried forward of the hump,
        # one long arm hanging to the knee, two bent legs with a gap between them
        B = (13.2 + bx, 17.2 + by)
        H = (19.4 + bx + hx, 8.8 + by + hy)
        hipy = 22.4 + by
        for k, (f, z) in enumerate(((rf, 0.5), (lf, 3.5))):
            hip = (B[0] + (1.4 if k else -1.6), hipy)
            foot = ((17.0 if k else 11.6) + f[0], Y_BASE - 1.5 + f[1])
            knee = leg_knee(hip, foot, 4.2, 4.6, 1.0 if k else -1.0)
            mat = fur if k else fdark
            g = r.group()
            r.limb(mat, [hip, knee, foot], [2.8, 2.3, 2.0], z, grp=g)
            r.ellipse(mat, foot[0] + 1.4, foot[1] + 0.3, 3.0, 1.35, z + 0.1, grp=g)
            if k:
                r.dot(WHITE, foot[0] + 4.0, foot[1] + 1.0, z + 0.2)
        far = P.get("rh", (B[0] + 1.0, B[1] + 8.0))
        sh = (B[0] + 1.6, B[1] - 4.4)
        el = ik(sh, far, 5.2, 5.6, 1)
        r.limb(fdark, [sh, el, far], [2.8, 2.4, 2.1], 0.8)
        r.ellipse("yskin", far[0], far[1] + 0.8, 2.1, 1.9, 0.9, bias=-1)
        r.shaggy(fur, *B, 5.8, 7.4, 2.0, a=-0.22, tufts=8, depth=0.13, a0=0.3, a1=2.6, phase=0.2)
        r.ellipse(fur, B[0] - 1.0, B[1] - 5.4, 4.8, 3.4, 2.1, a=-0.3)  # the hump of the shoulders
        fur_marks(r, [(B[0] - 4.0, B[1] - 1.0), (B[0] - 1.6, B[1] + 3.6), (B[0] - 4.6, B[1] + 4.2),
                      (B[0] + 2.0, B[1] - 3.6)], ICE, 2.06)
        ice_shard(r, (B[0] - 1.0, B[1] - 8.0), -math.pi / 2 - 0.5, 4.0, 2.4)
        ice_shard(r, (B[0] - 4.0, B[1] - 6.6), -math.pi / 2 - 0.9, 3.4, 2.3)
        ice_shard(r, (B[0] + 2.0, B[1] - 8.4), -math.pi / 2 - 0.2, 3.0, 2.35)
        # head: shaggy skull, a bare dark face with a heavy brow, tusks
        r.ellipse(fdark, H[0] - 2.0, H[1] + 3.4, 3.0, 2.6, 3.9)  # the neck
        r.shaggy(fur, *H, 4.2, 3.8, 4.0, tufts=6, depth=0.15, a0=2.4, a1=5.6, phase=0.4, sep=True)
        r.ellipse(skin, H[0] + 2.8, H[1] + 1.0, 3.0, 2.8, 4.1)
        r.shaggy(fur, H[0] + 0.8, H[1] - 1.8, 4.0, 1.6, 4.2, tufts=3, depth=0.3, a0=0.2, a1=1.6)
        r.dot(WHITE, H[0] + 3.2, H[1] + 0.2, 5.0)
        my = H[1] + 2.8
        if jaw > 0:
            r.ellipse("mouth", H[0] + 4.0, my + 0.3 * jaw, 1.8, 0.5 + 1.0 * jaw, 4.15)
        else:
            r.line(DEEP, H[0] + 2.6, my, H[0] + 5.4, my - 0.4, 5.0)
        r.dot(WHITE, H[0] + 4.8, my - 0.8 + jaw * 0.6, 5.1)
        near = P.get("lh", (B[0] + 6.0, B[1] + 8.4))
        sh = (B[0] + 3.0, B[1] - 3.8)
        el = ik(sh, near, 5.6, 5.8, 1)
        g = r.group()
        r.limb(fdark, [sh, el, near], [3.0, 2.6, 2.2], 6.0, grp=g, sep=True)
        ice_shard(r, (el[0] - 0.8, el[1] + 1.8), math.pi / 2 + 0.35, 2.6, 6.05, width=0.9)
        r.ellipse(skin, near[0] + 0.4, near[1] + 0.8, 2.3, 2.0, 6.1, grp=g)
        for k in (0, 1):
            r.dot(WHITE, near[0] + 2.2, near[1] + 0.4 + k * 1.2, 6.2)
    return r.render()


def yeti_dead() -> np.ndarray:
    """Last death frame: face down, a shaggy mound with one arm flung forward."""
    r = Rig(Y_W, Y_H)
    fur, fdark, skin = "fur_w", "fur_w_dark", "yskin"
    r.capsule(fdark, 6.0, 26.0, 2.6, 28.6, 2.4, 2.0, 0.5)  # far leg
    r.ellipse(fdark, 2.2, 28.8, 1.6, 1.4, 0.6)
    r.shaggy(fur, 13.6, 24.6, 10.0, 5.0, 2.0, tufts=10, depth=0.12, a0=3.3, a1=6.1, phase=0.1)
    fur_marks(r, [(9.0, 23.0), (14.0, 22.4), (18.6, 23.4), (11.6, 26.2), (16.4, 26.6)], ICE, 2.06)
    for x, a, ln in ((10.0, -2.1, 3.6), (14.0, -1.75, 4.2), (18.0, -1.4, 3.4)):
        ice_shard(r, (x, 20.2 + abs(x - 14) * 0.12), a, ln, 2.4)
    r.shaggy(fur, 25.0, 25.8, 4.2, 3.4, 3.0, tufts=6, depth=0.14, a0=3.2, a1=6.0)
    r.limb(fur, [(19.6, 25.4), (24.4, 28.0), (28.8, 28.2)], [2.6, 2.3, 2.0], 4.0, sep=True)
    r.ellipse(skin, 29.0, 28.6, 2.0, 1.6, 4.1)
    for k in (0, 1, 2):
        r.dot(WHITE, 30.6, 27.6 + k, 4.2)
    r.capsule(fur, 7.6, 26.4, 4.0, 29.0, 2.6, 2.2, 3.0)  # near leg
    r.ellipse(fur, 3.4, 29.0, 2.0, 1.4, 3.1)
    return r.render()


def yeti_poses(anim: str, facing: str):
    s = facing == "side"
    d = facing == "down"
    if anim == "idle":
        return [dict(), dict(by=0.6, hy=0.4)]
    if anim == "move":
        if s:
            return [dict(lf=(1.8, 0), rf=(-1.6, 0), by=0.0, lh=(24.4, 25.2), rh=(13.6, 25.4)),
                    dict(lf=(0.2, -1.4), by=-0.8, lh=(23.0, 24.6), rh=(15.0, 24.6)),
                    dict(lf=(-1.6, 0), rf=(1.8, 0), by=0.0, lh=(21.6, 25.6), rh=(17.2, 25.2)),
                    dict(rf=(0.2, -1.4), by=-0.8, lh=(23.0, 24.6), rh=(15.0, 24.6))]
        return [dict(lf=(0, -1.4), bx=-0.6, by=0.0, lh=(5.4, 24.6), rh=(26.2, 26.6)),
                dict(by=-0.8),
                dict(rf=(0, -1.4), bx=0.6, by=0.0, lh=(5.8, 26.6), rh=(26.6, 24.6)),
                dict(by=-0.8)]
    if anim == "attack":  # both fists high (held), down, slam, hold, rise
        if d:
            return [dict(by=-0.6, hy=-0.8, jaw=1.0, lh=(10.6, 3.4), rh=(21.4, 3.4), lf=(-0.8, 0), rf=(0.8, 0)),
                    dict(by=0.6, jaw=1.0, lh=(9.6, 13.0), rh=(22.4, 13.0)),
                    dict(by=2.6, hy=1.8, jaw=0.6, lh=(12.4, 27.6), rh=(19.6, 27.6), lf=(-1.0, 0), rf=(1.0, 0)),
                    dict(by=2.2, hy=1.4, jaw=0.3, lh=(12.2, 27.4), rh=(19.8, 27.4), lf=(-1.0, 0), rf=(1.0, 0)),
                    dict(by=0.6, hy=0.4, lh=(8.0, 24.4), rh=(24.0, 24.4))]
        if s:
            return [dict(bx=-1.2, by=-0.4, hx=-1.0, hy=-1.2, jaw=1.0, lh=(15.6, 3.2), rh=(12.6, 4.2),
                         lf=(1.4, 0), rf=(-1.2, 0)),
                    dict(bx=0.0, by=0.4, jaw=1.0, lh=(25.0, 10.6), rh=(22.4, 10.0)),
                    dict(bx=1.4, by=2.4, hx=1.0, hy=2.0, jaw=0.6, lh=(27.2, 27.4), rh=(25.2, 27.6),
                         lf=(1.8, 0), rf=(-1.4, 0)),
                    dict(bx=1.2, by=2.0, hx=0.8, hy=1.6, jaw=0.3, lh=(27.0, 27.2), rh=(25.0, 27.4),
                         lf=(1.8, 0), rf=(-1.4, 0)),
                    dict(bx=0.4, by=0.6, lh=(22.4, 24.4), rh=(16.6, 24.8))]
        return [dict(by=-0.4, lh=(10.4, 3.2), rh=(21.6, 3.2), lf=(-0.8, 0), rf=(0.8, 0)),
                dict(by=0.4, lh=(9.8, 9.0), rh=(22.2, 9.0)),
                dict(by=1.6, hy=-0.6, lh=(10.8, 7.6), rh=(21.2, 7.6), lf=(-1.0, 0), rf=(1.0, 0)),
                dict(by=1.4, hy=-0.4, lh=(11.0, 7.8), rh=(21.0, 7.8), lf=(-1.0, 0), rf=(1.0, 0)),
                dict(by=0.6, lh=(8.0, 24.0), rh=(24.0, 24.0))]
    if anim == "death":
        return [dict(bx=-0.8, hx=-1.2, hy=-1.6, jaw=1.0, lh=(25.0, 8.0), rh=(19.0, 7.0)),
                dict(by=3.6, hy=1.0, jaw=0.6, lf=(1.8, 0), rf=(-1.0, 0), lh=(23.6, 28.0), rh=(19.0, 28.0)),
                dict(rot=0.85, off=(-8.0, -4.4), by=2.4, lh=(24.0, 22.0), rh=(20.0, 22.0)),
                dict(dead=True)]
    raise KeyError(anim)


# ---------------------------------------------------------------- sheets
def build_strip(frame_fn, poses_fn, anim, rows_):
    out = []
    for facing in rows_:
        frames = []
        for P in poses_fn(anim, facing):
            P = {k: v for k, v in P.items() if v is not None}
            frames.append(frame_fn(facing, P))
        out.append(style.strip(frames))
    return style.rows(out)


def goblin(facing, P):
    return goblin_frame(facing, P)


def slinger(facing, P):
    return goblin_frame(facing, P, slinger=True)


ROWS3 = ("down", "side", "up")


def review_strips(creature):
    fn, poses, anims = CREATURES[creature]
    out = []
    for anim in anims:
        rows_ = ("side",) if anim == "death" else ROWS3
        out.append((anim, build_strip(fn, poses, anim, rows_)))
    return out


CREATURES = {
    "goblin": (goblin, goblin_poses, ("idle", "move", "attack", "death")),
    "goblin_slinger": (slinger, slinger_poses, ("idle", "move", "attack", "death")),
    "razorhound": (hound_frame, hound_poses, ("idle", "move", "attack", "death")),
    "yeti": (yeti_frame, yeti_poses, ("idle", "move", "attack", "death")),
}
# frame size and the pivot (the feet: centre column, lowest row of the body)
SIZES = {"goblin": (G_W, G_H, int(G_BASE) - 1), "goblin_slinger": (G_W, G_H, int(G_BASE) - 1),
         "razorhound": (R_W, R_H, int(R_BASE) - 1), "yeti": (Y_W, Y_H, int(Y_BASE) - 1)}
FPS = {"idle": 6, "move": 8, "attack": 10, "death": 8}
DEATH_ROW = "side"  # the one-row death is drawn from the side (it falls on its back or its side)


# ---------------------------------------------------------------- contact-sheet helpers (also used by boss.py)
def delver_placeholder() -> np.ndarray:
    """A plain grey 32 x 32 person, feet on row 29, standing in for a delver in the size line-up."""
    r = Rig(32, 32)
    g = Mat([DEEP, SLATE, IRON, RIME], 2, lit=0.7, mid=0.1)
    for sx in (-1, 1):
        r.capsule(g, 16 + sx * 2.2, 20.0, 16 + sx * 2.6, 28.4, 1.9, 1.7, 1.0)
        r.ellipse(g, 16 + sx * 2.8, 29.0, 2.0, 1.0, 1.1)
        r.capsule(g, 16 + sx * 5.0, 12.4, 16 + sx * 6.0, 20.0, 1.6, 1.4, 2.5)
    r.capsule(g, 16.0, 12.4, 16.0, 19.2, 4.6, 4.2, 2.0)
    r.ellipse(g, 16.0, 7.0, 4.2, 4.4, 3.0)
    return r.render()


# ---------------------------------------------------------------- dark creatures on the cave floor
# Creatures whose darkest body level would vanish on style.DEEP: the darkest level is lifted one ramp step and
# the lit (top-left) edge of the body gets a 1 px lighter rim. One rule, per-creature colour steps.
_G = {DEEP: PINE, PINE: GOBLIN, GOBLIN: VENOM}
_S = {DEEP: SLATE, SLATE: STEEL, STEEL: ICE}
_K = {MAROON: BARK, BARK: LEATHER, LEATHER: TAN}
LIFTS = {
    "troll": ({DEEP: PINE}, {**_G, MAROON: BARK}),
    "ghoul": ({DEEP: SLATE}, _S),
    "ghoul_thrall": ({DEEP: SLATE}, _S),
    "cinder_dead": ({MAROON: BARK}, {**_K, BRICK: EMBER}),
    "dryad": ({DEEP: BARK}, {**_G, **_K}),
}
for _id in ("orc_raider", "orc_bonebreaker", "orc_javelineer", "orc_shaman"):
    LIFTS[_id] = ({DEEP: PINE, MAROON: BARK}, {**_G, **_K, SLATE: STEEL, IRON: RIME})


def lift_rim(cid: str, img: np.ndarray) -> np.ndarray:
    if cid not in LIFTS:
        return img
    lift, rim = LIFTS[cid]
    out = img.copy()
    a = img[..., 3] > 0
    ink = (img[..., 0] == INK[0]) & (img[..., 1] == INK[1]) & (img[..., 2] == INK[2])
    body = a & ~ink
    h, w = body.shape
    lifted = out.copy()
    for src, dst in lift.items():
        m = body & (img[..., 0] == src[0]) & (img[..., 1] == src[1]) & (img[..., 2] == src[2])
        lifted[m, :3] = dst[:3]
    up = np.zeros_like(body)
    up[1:] = body[:-1]
    left = np.zeros_like(body)
    left[:, 1:] = body[:, :-1]
    edge = body & (~up | ~left)
    out = lifted.copy()
    for src, dst in rim.items():
        m = edge & (lifted[..., 0] == src[0]) & (lifted[..., 1] == src[1]) & (lifted[..., 2] == src[2])
        out[m, :3] = dst[:3]
    return out


def body_mask(f: np.ndarray) -> np.ndarray:
    """Opaque pixels that are not the Ink outline."""
    ink = (f[..., 0] == INK[0]) & (f[..., 1] == INK[1]) & (f[..., 2] == INK[2])
    return (f[..., 3] > 0) & ~ink


def check_edges(img: np.ndarray, fw: int, fh: int, name: str) -> None:
    """No body pixel may sit on its frame's border, or its outline would be cut off."""
    rows_, cols = img.shape[0] // fh, img.shape[1] // fw
    bad = []
    for r_ in range(rows_):
        for c in range(cols):
            a = body_mask(img[r_ * fh:(r_ + 1) * fh, c * fw:(c + 1) * fw])
            if a[0].any() or a[-1].any() or a[:, 0].any() or a[:, -1].any():
                bad.append((r_, c))
    if bad:
        raise ValueError(f"{name}: frames (row, col) touch the frame edge: {bad}")


def check_reserved(img: np.ndarray, name: str) -> None:
    """Signal, Frost and Lantern belong to telegraphs and effects, never to a creature's body."""
    rgb = img[..., :3][img[..., 3] > 0]
    for c in (style.SIGNAL, style.FROST, style.LANTERN):
        if (rgb == np.array(c[:3], np.uint8)).all(axis=1).any():
            raise ValueError(f"{name}: uses a reserved colour {c}")


def silhouette(img: np.ndarray) -> np.ndarray:
    out = img.copy()
    out[img[..., 3] > 0] = INK
    return out


def lineup(items, bg, k=1, gap=6, base_pad=3):
    """Sprites side by side with their pivots on one baseline: items are (img, pivot_y)."""
    below = max(i.shape[0] - 1 - py for i, py in items)
    above = max(py + 1 for _, py in items)
    w = sum(i.shape[1] for i, _ in items) + gap * (len(items) + 1)
    h = above + below + base_pad * 2
    out = pixel.canvas(w, h, bg)
    x = gap
    for img, py in items:
        pixel.blend(out, img, x, base_pad + above - 1 - py)
        x += img.shape[1] + gap
    return pixel.scale(out, k) if k > 1 else out


def first_frames(strip_img: np.ndarray, fw: int, fh: int, rows_: int = 3) -> list[np.ndarray]:
    return [strip_img[r_ * fh:(r_ + 1) * fh, 0:fw] for r_ in range(rows_)]


def creature_block(sheet, cid: str, strips: dict[str, np.ndarray], snow) -> None:
    """One creature's strips at 3x on the cave floor and on snow, then all of them at 1x."""
    w, h, _ = SIZES[cid]
    sheet.title(f"{cid.replace('_', ' ')}  {w}x{h}")
    for anim, img in strips.items():
        sheet.add(img, f"{cid}_{anim}", k=3)
        sheet.add(img, "on snow", k=3, bg=snow)
    sheet.newline()
    for anim, img in strips.items():
        sheet.add(img, f"{anim} 1x", k=1, gap=8)
        sheet.add(img, "snow", k=1, bg=snow, gap=16)


def creature_sheet(cid: str, strips: dict[str, np.ndarray]) -> str:
    """tools/art/sheets/monster_<id>.png: one creature, its line-up beside a delver and its silhouettes."""
    from sheet import BG_SNOW, Sheet

    w, h, py = SIZES[cid]
    sheet = Sheet(f"monster_{cid}", width=1500)
    creature_block(sheet, cid, strips, BG_SNOW)
    sheet.title("beside a delver-sized figure (32x32), pivots aligned: idle and the held wind-up, down, side, up")
    items = [(delver_placeholder(), 29)]
    for anim in ("idle", "attack"):
        items += [(f, py) for f in first_frames(strips[anim], w, h)]
    for bg in (style.DEEP, BG_SNOW):
        sheet.add(lineup(items, bg, k=3), None, k=1)
    sheet.newline()
    for bg in (style.DEEP, BG_SNOW):
        sheet.add(lineup(items, bg, k=1), None, k=1)
    sheet.add(lineup([(silhouette(i), p) for i, p in items], BG_SNOW, k=2), "silhouettes", k=1)
    return sheet.save()


def build() -> None:
    from sheet import BG_SNOW, Sheet

    fam = style.Family("monsters")
    sheet = Sheet("monsters", width=1500)
    snow = BG_SNOW
    built: dict[str, dict[str, np.ndarray]] = {}
    for cid, (fn, poses, anims) in CREATURES.items():
        w, h, py = SIZES[cid]
        built[cid] = {}
        for anim in anims:
            rows_ = (DEATH_ROW,) if anim == "death" else ROWS3
            img = build_strip(fn, poses, anim, rows_)
            n = len(poses(anim, rows_[0]))
            check_reserved(img, f"{cid}_{anim}")
            check_edges(img, w, h, f"{cid}_{anim}")
            fam.sheet(img, "monster", f"{cid}_{anim}", (w, h), n, rows=len(rows_), fps=FPS[anim],
                      loop=anim in ("idle", "move"), pivot=(w // 2, py))
            built[cid][anim] = img
        creature_block(sheet, cid, built[cid], snow)
        print(creature_sheet(cid, built[cid]))
    # size line-up next to a delver-sized figure, at the pivots, and the silhouette check
    sheet.title("size line-up: delver placeholder 32x32, then each monster facing down, side, up")
    items = [(delver_placeholder(), 29)]
    for cid in CREATURES:
        w, h, py = SIZES[cid]
        for f in first_frames(built[cid]["idle"], w, h):
            items.append((f, py))
    for bg in (style.DEEP, snow):
        sheet.add(lineup(items, bg, k=3), None, k=1)
    sheet.newline()
    for bg in (style.DEEP, snow):
        sheet.add(lineup(items, bg, k=1), None, k=1)
    sheet.title("silhouettes, filled: idle (top) and the held wind-up, attack frame 1 (below)")
    for anim in ("idle", "attack"):
        sil = [(silhouette(delver_placeholder()), 29)]
        for cid in CREATURES:
            w, h, py = SIZES[cid]
            for f in first_frames(built[cid][anim], w, h):
                sil.append((silhouette(f), py))
        sheet.add(lineup(sil, snow, k=2), None, k=1)
        sheet.add(lineup(sil, snow, k=1), None, k=1)
        sheet.newline()
    fam.write()
    print(sheet.save())


if __name__ == "__main__":
    import sys
    sys.exit(0)
