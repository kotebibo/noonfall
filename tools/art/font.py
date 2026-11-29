"""The Noonfall bitmap fonts, written as BMFont text files that Godot 4 imports natively.

    game/assets/fonts/noonfall.fnt        capitals 7 px tall, 1 px spacing, ASCII 32 to 126 and EXTRA
    game/assets/fonts/noonfall_small.fnt  capitals 5 px tall, for dense HUD numbers (lower case is small capitals)

EXTRA is the handful of typographic marks the screens use past ASCII (the middle dot, the
dashes, the ellipsis, the host's star, arrows, curly quotes, the degree sign, the numero sign of relic numbers). Anything else
(a name typed in another script) falls back at run time to the engine's own font
(UiKit.install_font_fallbacks), so no character ever draws as a box.

The glyphs are white; the game tints them. Both fonts are original, drawn here pixel by pixel.
The same tables draw the text baked into the UI images (draw / text_img), so art and game agree.

    python tools/art/build_all.py font
"""

from __future__ import annotations

from pathlib import Path

import numpy as np

import pixel
from pixel import canvas, scale
from style import DEEP, ICE, RIME, SLATE, WHITE, SHEETS

FONT_DIR = pixel.ROOT / "fonts"

# ---------------------------------------------------------------- the 7 px font
# Each glyph is (y offset from the top of the capitals, rows). Capitals, digits and ascenders
# start at 0 and span rows 0-6; the baseline is below row 6; descenders reach row 8.
_M: dict[str, tuple[int, list[str]]] = {}


def _g(ch: str, rows: list[str], y: int = 0) -> None:
    _M[ch] = (y, rows)


# capitals
_g("A", [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"])
_g("B", ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."])
_g("C", [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."])
_g("D", ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."])
_g("E", ["#####", "#....", "#....", "####.", "#....", "#....", "#####"])
_g("F", ["#####", "#....", "#....", "####.", "#....", "#....", "#...."])
_g("G", [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".###."])
_g("H", ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"])
_g("I", ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"])
_g("J", ["..##", "...#", "...#", "...#", "...#", "#..#", ".##."])
_g("K", ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"])
_g("L", ["#....", "#....", "#....", "#....", "#....", "#....", "#####"])
_g("M", ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"])
_g("N", ["#...#", "##..#", "##..#", "#.#.#", "#..##", "#..##", "#...#"])
_g("O", [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."])
_g("P", ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."])
_g("Q", [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"])
_g("R", ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"])
_g("S", [".####", "#....", "#....", ".###.", "....#", "....#", "####."])
_g("T", ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."])
_g("U", ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."])
_g("V", ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."])
_g("W", ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"])
_g("X", ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"])
_g("Y", ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."])
_g("Z", ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"])

# lower case: x-height 5 (rows 2-6), ascenders reach row 0, descenders row 8
_g("a", [".###.", "....#", ".####", "#...#", ".####"], 2)
_g("b", ["#...", "#...", "###.", "#..#", "#..#", "#..#", "###."])
_g("c", [".###", "#...", "#...", "#...", ".###"], 2)
_g("d", ["...#", "...#", ".###", "#..#", "#..#", "#..#", ".###"])
_g("e", [".##.", "#..#", "####", "#...", ".###"], 2)
_g("f", [".##", "#..", "###", "#..", "#..", "#..", "#.."])
_g("g", [".###", "#..#", "#..#", "#..#", ".###", "...#", "###."], 2)
_g("h", ["#...", "#...", "###.", "#..#", "#..#", "#..#", "#..#"])
_g("i", ["#", ".", "#", "#", "#", "#", "#"])
_g("j", ["..#", "...", "..#", "..#", "..#", "..#", "..#", "#.#", ".#."])
_g("k", ["#...", "#..#", "#.#.", "##..", "#.#.", "#..#", "#..#"])
_g("l", ["##.", ".#.", ".#.", ".#.", ".#.", ".#.", ".##"])
_g("m", ["##.#.", "#.#.#", "#.#.#", "#.#.#", "#.#.#"], 2)
_g("n", ["###.", "#..#", "#..#", "#..#", "#..#"], 2)
_g("o", [".##.", "#..#", "#..#", "#..#", ".##."], 2)
_g("p", ["###.", "#..#", "#..#", "#..#", "###.", "#...", "#..."], 2)
_g("q", [".###", "#..#", "#..#", "#..#", ".###", "...#", "...#"], 2)
_g("r", ["#.##", "##..", "#...", "#...", "#..."], 2)
_g("s", [".###", "#...", ".##.", "...#", "###."], 2)
_g("t", [".#.", "###", ".#.", ".#.", ".#.", ".##"], 1)
_g("u", ["#..#", "#..#", "#..#", "#..#", ".###"], 2)
_g("v", ["#...#", "#...#", "#...#", ".#.#.", "..#.."], 2)
_g("w", ["#...#", "#...#", "#.#.#", "#.#.#", ".#.#."], 2)
_g("x", ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"], 2)
_g("y", ["#..#", "#..#", "#..#", "#..#", ".###", "...#", "###."], 2)
_g("z", ["####", "...#", "..#.", ".#..", "####"], 2)

# digits
_g("0", [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."])
_g("1", ["..#.", ".##.", "..#.", "..#.", "..#.", "..#.", ".###"])
_g("2", [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"])
_g("3", ["####.", "....#", "....#", ".###.", "....#", "....#", "####."])
_g("4", ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."])
_g("5", ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."])
_g("6", [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."])
_g("7", ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."])
_g("8", [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."])
_g("9", [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."])

# punctuation
_g("!", ["#", "#", "#", "#", "#", ".", "#"])
_g('"', ["#.#", "#.#"])
_g("#", [".#.#.", ".#.#.", "#####", ".#.#.", "#####", ".#.#.", ".#.#."])
_g("$", ["..#..", ".####", "#.#..", ".###.", "..#.#", "####.", "..#.."])
_g("%", ["##..#", "##..#", "...#.", "..#..", ".#...", "#..##", "#..##"])
_g("&", [".##..", "#..#.", "#..#.", ".##..", "#.#.#", "#..#.", ".##.#"])
_g("'", ["#", "#"])
_g("(", [".#", "#.", "#.", "#.", "#.", "#.", ".#"])
_g(")", ["#.", ".#", ".#", ".#", ".#", ".#", "#."])
_g("*", ["#.#.#", ".###.", "#.#.#"], 1)
_g("+", [".#.", "###", ".#."], 2)
_g(",", [".#", ".#", "#."], 5)
_g("-", ["###"], 3)
_g(".", ["#"], 6)
_g("/", ["...#", "...#", "..#.", "..#.", ".#..", ".#..", "#..."])
_g(":", ["#", ".", ".", "#"], 2)
_g(";", [".#", "..", "..", ".#", "#."], 2)
_g("<", ["..#", ".#.", "#..", ".#.", "..#"], 1)
_g("=", ["####", "....", "####"], 2)
_g(">", ["#..", ".#.", "..#", ".#.", "#.."], 1)
_g("?", [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."])
_g("@", [".###.", "#...#", "#.###", "#.#.#", "#.###", "#....", ".###."])
_g("[", ["##", "#.", "#.", "#.", "#.", "#.", "##"])
_g("\\", ["#...", "#...", ".#..", ".#..", "..#.", "..#.", "...#"])
_g("]", ["##", ".#", ".#", ".#", ".#", ".#", "##"])
_g("^", [".#.", "#.#"])
_g("_", ["#####"], 8)
_g("`", ["#.", ".#"])
_g("{", ["..#", ".#.", ".#.", "#..", ".#.", ".#.", "..#"])
_g("|", ["#", "#", "#", "#", "#", "#", "#", "#", "#"])
_g("}", ["#..", ".#.", ".#.", "..#", ".#.", ".#.", "#.."])
_g("~", [".##.#", "#.##."], 2)

# past ASCII (EXTRA)
_g("\u00b7", ["#"], 3)                                                # middle dot
_g("\u2013", ["####"], 3)                                             # en dash
_g("\u2014", ["######"], 3)                                           # em dash
_g("\u2026", ["#.#.#"], 6)                                            # ellipsis
_g("\u2605", ["...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", ".#...#."])  # star
_g("\u00d7", ["#.#", ".#.", "#.#"], 2)                                # times
_g("\u2018", ["#", "#"])                                              # left single quote
_g("\u2019", ["#", "#"])                                              # right single quote
_g("\u201c", ["#.#", "#.#"])                                          # left double quote
_g("\u201d", ["#.#", "#.#"])                                          # right double quote
_g("\u2192", ["..#..", "...#.", "#####", "...#.", "..#.."], 1)        # right arrow
_g("\u2190", ["..#..", ".#...", "#####", ".#...", "..#.."], 1)        # left arrow
_g("\u00b0", [".#.", "#.#", ".#."])                                   # degree
_g("\u2116", ["#..#...", "##.#.##", "#.##.##", "#..#...", "#..#.##", "#..#...", "#..#..."])  # numero (relic numbers)

# ---------------------------------------------------------------- the 5 px font
_S: dict[str, tuple[int, list[str]]] = {}


def _s(ch: str, rows: list[str], y: int = 0) -> None:
    _S[ch] = (y, rows)


for _ch, _rows in pixel._GLYPHS.items():
    if _ch.isalpha() and _ch.isupper() or _ch.isdigit():
        _S[_ch] = (0, list(_rows))
_s("J", ["..#", "..#", "..#", "#.#", ".#."])
_s("0", ["###", "#.#", "#.#", "#.#", "###"])
_s("1", [".#.", "##.", ".#.", ".#.", "###"])
_s("2", ["###", "..#", "###", "#..", "###"])
_s("3", ["###", "..#", ".##", "..#", "###"])
_s("4", ["#.#", "#.#", "###", "..#", "..#"])
_s("5", ["###", "#..", "###", "..#", "###"])
_s("6", ["###", "#..", "###", "#.#", "###"])
_s("7", ["###", "..#", "..#", ".#.", ".#."])
_s("8", ["###", "#.#", "###", "#.#", "###"])
_s("9", ["###", "#.#", "###", "..#", "###"])
_s("!", ["#", "#", "#", ".", "#"])
_s('"', ["#.#", "#.#"])
_s("#", [".#.#.", "#####", ".#.#.", "#####", ".#.#."])
_s("$", [".###", "#.#.", ".##.", "..#.", "###."])
_s("%", ["#..#", "..#.", ".#..", "#..#"], 0)
_s("&", [".#..", "#.#.", ".##.", "#.##", ".#.#"])
_s("'", ["#", "#"])
_s("(", [".#", "#.", "#.", "#.", ".#"])
_s(")", ["#.", ".#", ".#", ".#", "#."])
_s("*", ["#.#", ".#.", "#.#"], 1)
_s("+", [".#.", "###", ".#."], 1)
_s(",", [".#", "#."], 4)
_s("-", ["###"], 2)
_s(".", ["#"], 4)
_s("/", ["..#", "..#", ".#.", "#..", "#.."])
_s(":", ["#", ".", "#"], 1)
_s(";", [".#", "..", ".#", "#."], 1)
_s("<", ["..#", ".#.", "#..", ".#.", "..#"])
_s("=", ["###", "...", "###"], 1)
_s(">", ["#..", ".#.", "..#", ".#.", "#.."])
_s("?", ["###", "..#", ".##", "...", ".#."])
_s("@", [".###.", "#.###", "#.###", "#....", ".###."])
_s("[", ["##", "#.", "#.", "#.", "##"])
_s("\\", ["#..", "#..", ".#.", "..#", "..#"])
_s("]", ["##", ".#", ".#", ".#", "##"])
_s("^", [".#.", "#.#"])
_s("_", ["###"], 5)
_s("`", ["#.", ".#"])
_s("{", [".##", ".#.", "#..", ".#.", ".##"])
_s("|", ["#", "#", "#", "#", "#", "#"])
_s("}", ["##.", ".#.", "..#", ".#.", "##."])
_s("~", [".#.#", "#.#."], 1)
_s("\u00b7", ["#"], 2)                                                # middle dot
_s("\u2013", ["####"], 2)                                             # en dash
_s("\u2014", ["#####"], 2)                                            # em dash
_s("\u2026", ["#.#.#"], 4)                                            # ellipsis
_s("\u2605", ["..#..", "#####", ".###.", ".#.#.", "#...#"])           # star
_s("\u00d7", ["#.#", ".#.", "#.#"], 1)                                # times
_s("\u2018", ["#", "#"])                                              # left single quote
_s("\u2019", ["#", "#"])                                              # right single quote
_s("\u201c", ["#.#", "#.#"])                                          # left double quote
_s("\u201d", ["#.#", "#.#"])                                          # right double quote
_s("\u2192", ["..#.", "####", "..#."], 1)                             # right arrow
_s("\u2190", [".#..", "####", ".#.."], 1)                             # left arrow
_s("\u00b0", [".#.", "#.#", ".#."])                                   # degree
_s("\u2116", ["#..#..", "##.#.#", "#.##..", "#..#.#", "#..#.."])     # numero (relic numbers)
for _c in "abcdefghijklmnopqrstuvwxyz":
    _S[_c] = _S[_c.upper()]
_S[" "] = (0, [])

SPACE = {"big": 3, "small": 2}
# The characters past ASCII both fonts carry, packed after ASCII in this order.
EXTRA = "\u00b7\u2013\u2014\u2026\u2605\u00d7\u2018\u2019\u201c\u201d\u2192\u2190\u00b0\u2116"
FONTS = {
    "big": {"glyphs": _M, "line": 10, "base": 7, "name": "noonfall", "cap": 7},
    "small": {"glyphs": _S, "line": 8, "base": 5, "name": "noonfall_small", "cap": 5},
}


def _glyph_img(font: str, ch: str) -> np.ndarray | None:
    if ch == " ":
        return None
    yoff, rows = FONTS[font]["glyphs"][ch]
    w = max(len(r) for r in rows)
    img = canvas(w, len(rows))
    for y, r in enumerate(rows):
        if len(r) != w:
            raise ValueError(f"{font} glyph {ch!r} has ragged rows")
        for x, v in enumerate(r):
            if v == "#":
                img[y, x] = WHITE
    return img


def advance(font: str, ch: str) -> int:
    if ch == " ":
        return SPACE[font]
    g = FONTS[font]["glyphs"].get(ch)
    if g is None:
        g = FONTS[font]["glyphs"]["?"]
    return max(len(r) for r in g[1]) + 1


def width(s: str, small: bool = False) -> int:
    f = "small" if small else "big"
    return max(0, sum(advance(f, c) for c in s) - 1)


def draw(a: np.ndarray, x: int, y: int, s: str, colour, small: bool = False, shadow=None) -> int:
    """Draw s with its capital tops at row y; returns the x after the text."""
    f = "small" if small else "big"
    glyphs = FONTS[f]["glyphs"]
    cx = x
    for ch in s:
        if ch != " ":
            yoff, rows = glyphs.get(ch, glyphs["?"])
            for gy, r in enumerate(rows):
                for gx, v in enumerate(r):
                    if v == "#":
                        if shadow is not None:
                            pixel.px(a, cx + gx + 1, y + yoff + gy + 1, shadow)
        cx += advance(f, ch)
    cx = x
    for ch in s:
        if ch != " ":
            yoff, rows = glyphs.get(ch, glyphs["?"])
            for gy, r in enumerate(rows):
                for gx, v in enumerate(r):
                    if v == "#":
                        pixel.px(a, cx + gx, y + yoff + gy, colour)
        cx += advance(f, ch)
    return cx


def text_img(s: str, colour, small: bool = False, shadow=None, pad: int = 0) -> np.ndarray:
    cap = FONTS["small" if small else "big"]["cap"]
    desc = 2 if not small else 1
    img = canvas(width(s, small) + 2 * pad + (1 if shadow else 0), cap + desc + 2 * pad + (1 if shadow else 0))
    draw(img, pad, pad, s, colour, small, shadow)
    return img


# ---------------------------------------------------------------- BMFont writer
def _pow2(n: int) -> int:
    p = 8
    while p < n:
        p *= 2
    return p


def write_font(font: str) -> list[str]:
    spec = FONTS[font]
    glyphs = spec["glyphs"]
    chars = [chr(i) for i in range(32, 127)] + list(EXTRA)
    for c in chars:
        if c != " " and c not in glyphs:
            raise KeyError(f"{font}: missing glyph {c!r}")
    imgs = {c: _glyph_img(font, c) for c in chars}
    # shelf pack with 1 px of clear space around each glyph
    page_w = 128
    x = y = 1
    row_h = 0
    pos: dict[str, tuple[int, int]] = {}
    for c in chars:
        g = imgs[c]
        if g is None:
            continue
        h, w = g.shape[:2]
        if x + w + 1 > page_w:
            x = 1
            y += row_h + 1
            row_h = 0
        pos[c] = (x, y)
        x += w + 1
        row_h = max(row_h, h)
    page_h = _pow2(y + row_h + 1)
    page = canvas(page_w, page_h)
    for c, (gx, gy) in pos.items():
        g = imgs[c]
        page[gy:gy + g.shape[0], gx:gx + g.shape[1]] = g
    FONT_DIR.mkdir(parents=True, exist_ok=True)
    png = FONT_DIR / f"{spec['name']}.png"
    pixel.save(page, png)
    lines = [
        f'info face="{spec["name"]}" size={spec["cap"]} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        f'common lineHeight={spec["line"]} base={spec["base"]} scaleW={page_w} scaleH={page_h} pages=1 packed=0',
        f'page id=0 file="{spec["name"]}.png"',
        f"chars count={len(chars)}",
    ]
    for c in chars:
        g = imgs[c]
        if g is None:
            lines.append(f"char id=32 x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance={SPACE[font]} page=0 chnl=15")
            continue
        gx, gy = pos[c]
        h, w = g.shape[:2]
        lines.append(f"char id={ord(c)} x={gx} y={gy} width={w} height={h} xoffset=0 yoffset={glyphs[c][0]} xadvance={w + 1} page=0 chnl=15")
    fnt = FONT_DIR / f"{spec['name']}.fnt"
    fnt.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return [str(fnt), str(png)]


def build() -> dict:
    from sheet import Sheet

    out = write_font("big") + write_font("small")
    s = Sheet("font", width=1500)
    sample = [
        "THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG",
        "the quick brown fox jumps over the lazy dog",
        "Pack my box with five dozen liquor jugs. 0123456789",
        "HP 120/120  STR 10  AGI 12  Lv 7  x3  +15%  25.5s  (a) [b] {c}",
        "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~",
        "\u2605 0  \u00b7 1  POOL #3 \u00b7 band 1 \u2013 2 \u2014 wait\u2026  3\u00d7  \u2190 back  next \u2192  \u201cquote\u201d \u2018it\u2019s\u2019  -5\u00b0",
    ]
    for name, small in (("noonfall 7 px", False), ("noonfall small 5 px", True)):
        s.title(name)
        for line in sample:
            s.add(text_img(line, WHITE, small), None, k=1, gap=0, bg=SLATE)
            s.newline()
            s.add(text_img(line, RIME, small), None, k=3, gap=0)
            s.newline()
    s.title("every glyph, 4x")
    allc = "".join(chr(i) for i in range(33, 127)) + EXTRA
    for small in (False, True):
        for i in range(0, len(allc), 32):
            s.add(text_img(allc[i:i + 32], ICE, small), None, k=4, gap=0)
            s.newline()
    # in context: numbers on a bar, the way the HUD uses them
    bar = canvas(120, 26, DEEP)
    draw(bar, 4, 3, "128 / 140", WHITE)
    draw(bar, 4, 15, "128 / 140", WHITE, small=True)
    draw(bar, 64, 3, "Dwarf Vanguard", ICE)
    draw(bar, 64, 15, "LV 7  XP 340", ICE, small=True)
    s.title("in use, 1x and 3x")
    s.add(bar, None, k=1)
    s.add(bar, None, k=3)
    out.append(s.save())
    return {"files": out}


if __name__ == "__main__":
    for p in build()["files"]:
        print("wrote", p)
