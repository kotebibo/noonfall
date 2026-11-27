"""Mock 640x360 screens that put the city pieces together: the city, the market with its trade window, the Codex.

They are pictures to judge the pieces in context, not the game's scenes: the game draws the same pieces at run time.
"""

from __future__ import annotations

import json

import numpy as np

import fam_icons_full
import font
import pixel
import ui
from iconset import kit
from pixel import canvas
from style import (BARK, BRICK, DEEP, EMBER, FAIR, FLAME, ICE, INK, LANTERN, LEATHER, MAROON, RIME, SHEETS, SLATE, SPRITES,
                   STEEL, TAN, VENOM, WHITE)
from uicity import parts

_ICONS: dict[str, np.ndarray] = {}


def icon(name: str) -> np.ndarray:
    if not _ICONS:
        fam_icons_full.load()
        _ICONS.update(kit.make_all())
        import icons as slice_icons
        _ICONS.update(slice_icons.make_all())
    return _ICONS[name]


def sprite(path: str) -> np.ndarray | None:
    p = SPRITES / f"{path}.png"
    if not p.exists():
        return None
    man = json.loads((SPRITES / "manifest.json").read_text(encoding="utf-8"))["sheets"].get(path)
    img = pixel.load(p)
    if man:
        fw, fh = man["frame"]
        return img[:fh, :fw]
    return img


def tx(img, x, y, s, col, small=True, shadow=None):
    font.draw(img, x, y, s, col, small=small, shadow=shadow)


def cell(img: np.ndarray, frames: int, i: int) -> np.ndarray:
    w = img.shape[1] // frames
    return img[:, i * w:(i + 1) * w]


class Kit:
    def __init__(self, made):
        self.d = {n: im for n, im, _ in made}

    def n(self, name: str, w: int, h: int) -> np.ndarray:
        return ui.nine(self.d[name], parts.NINE[name], w, h)

    def put(self, dst, name: str, x: int, y: int, w: int | None = None, h: int | None = None):
        img = self.n(name, w, h) if w else self.d[name]
        pixel.blend(dst, img, x, y)
        return img


def _stage(seed: int) -> np.ndarray:
    return ui._floor(640, 360, seed)


# ---------------------------------------------------------------- the city
def mock_city(k: Kit) -> np.ndarray:
    img = _stage(21)
    # top bar
    k.put(img, "city_panel_stone", 4, 4, 632, 34)
    pixel.blend(img, cell(k.d["bell_bell"], 4, 1), 10, 8)
    tx(img, 38, 10, "BELL 4812  NOON", WHITE)
    k.put(img, "bell_gate_frame", 38, 21, 96, 10)
    img[23:29, 40:40 + int(92 * 0.6)] = pixel.np.tile(k.d["bell_fill_open"][:6, :1], (1, int(92 * 0.6), 1)) if False else k.d["bell_fill_open"][:6, :1].repeat(int(92 * 0.6), axis=1)
    tx(img, 140, 23, "GATE OPEN 3 MIN", ICE)
    pixel.blend(img, icon("shard"), 232, 11)
    tx(img, 252, 14, "148,230", WHITE, small=False)
    pixel.blend(img, cell(k.d["renown_tier"], 6, 2), 330, 9)
    k.put(img, "renown_meter_frame", 354, 17, 112, 12)
    img[19:27, 356:356 + 40] = k.d["renown_fill"][:8, :1].repeat(40, axis=1)[:8]
    tx(img, 356, 9, "KNOWN 241", ICE)
    pixel.blend(img, cell(k.d["bell_year_ring"], 13, 7), 478, 3)
    tx(img, 514, 10, "MONTH 7 OF 12", WHITE)
    tx(img, 514, 20, "TITHE IN 5 BELLS", FLAME)
    # facility list
    k.put(img, "city_panel_stone", 4, 44, 160, 166)
    tx(img, 14, 51, "FACILITIES", ICE)
    names = [("guild", "GUILD HALL"), ("temple", "TEMPLE"), ("bank", "BANK"), ("assay", "ASSAY HOUSE"),
             ("auction", "BLIND AUCTION"), ("training", "TRAINING GROUND"), ("library", "LIBRARY"), ("spire", "THE SPIRE")]
    for i, (fid, label) in enumerate(names):
        y = 62 + i * 18
        k.put(img, "city_row_selected" if fid == "bank" else "city_row", 10, y, 148, 17)
        pixel.blend(img, k.d[f"city_facility_{fid}"], 11, y)
        tx(img, 30, y + 6, label, WHITE if fid == "bank" else ICE)
    # the ward map
    k.put(img, "city_panel_paper", 172, 44, 300, 252)
    tx(img, 184, 52, "DUNMARROW", BARK, small=False)
    road = TAN

    def ward(x, y, w, h, key, label, dark=False):
        k.put(img, "city_panel_stone", x, y, w, h)
        pixel.blend(img, k.d[f"city_ward_{key}"], x + 4, y + h // 2 - 8)
        tx(img, x + 24, y + h // 2 - 3, label, WHITE if not dark else ICE)

    for (x0, y0, x1, y1) in [(318, 100, 318, 112), (220, 156, 220, 112), (310, 156, 310, 212), (230, 208, 400, 212)]:
        for t in range(0, max(abs(x1 - x0), abs(y1 - y0)), 3):
            xx = x0 + (x1 - x0) * t // max(abs(x1 - x0), abs(y1 - y0), 1)
            yy = y0 + (y1 - y0) * t // max(abs(x1 - x0), abs(y1 - y0), 1)
            img[yy, xx] = road
    ward(262, 68, 112, 32, "crownward", "CROWNWARD")
    for i in range(4):
        ward(182 + i * 70, 112, 66, 34, "scales", f"SCALE {i + 1}")
    ward(182, 156, 90, 40, "greenward", "GREENWARD")
    ward(372, 156, 92, 40, "ashlot", "ASHLOT", dark=True)
    for i in range(7):
        x = 182 + i * 40
        k.put(img, "city_panel_stone", x, 216, 36, 36)
        pixel.blend(img, k.d["city_ward_gatewards"], x + 10, 220)
        tx(img, x + 15, 241, str(i + 1), ICE)
    tx(img, 182, 258, "THE GATEWARDS: PORTALS, LODGING, TEMPLES", BARK)
    tx(img, 182, 268, "ACCESS  CROWNWARD NEEDS RENOWN 650", MAROON)
    tx(img, 182, 278, "YOU ARE IN THE SECOND SCALE", BARK)
    # right column: the notice board
    k.put(img, "guild_board", 480, 44, 156, 120)
    for i, (head, a, b) in enumerate([("HUNT", "6 YETI", "ONE BELL"), ("ESCORT", "A NEWCOMER", "FLOOR 2")]):
        x, y = 488 + i * 70, 56
        k.put(img, "guild_request_card", x, y, 66, 74)
        pixel.blend(img, k.d[f"guild_kind_{head.lower()}"], x + 25, y + 10)
        tx(img, x + 8, y + 30, head, BARK)
        tx(img, x + 8, y + 40, a, MAROON)
        tx(img, x + 8, y + 49, b, MAROON)
        pixel.blend(img, k.d["guild_grade_7" if i == 0 else "guild_grade_8"], x + 22, y + 56 - 4)
    tx(img, 490, 137, "REQUESTS  1 PER BELL", WHITE)
    tx(img, 490, 147, "MERIT", ICE)
    for i in range(8):
        pixel.blend(img, k.d["guild_merit_on" if i < 5 else "guild_merit_off"], 516 + i * 9, 146)
    # the Tithe notice
    k.put(img, "tithe_notice", 480, 170, 156, 126)
    tx(img, 496, 184, "THE TITHE", MAROON, small=False)
    pixel.rect(img, 492, 196, 624, 197, TAN)
    for i, (a, b) in enumerate([("YEAR", "2"), ("DUE", "BELL 24"), ("OWED", "90,000"), ("EARNED", "132,400")]):
        tx(img, 494, 202 + i * 10, a, BARK)
        t = ui.txt(b, MAROON, small=True)
        pixel.blend(img, t, 622 - t.shape[1], 202 + i * 10)
    pixel.blend(img, k.d["tithe_earned_chip"], 494, 246)
    tx(img, 508, 249, "EARNED ONLY", BARK)
    tx(img, 494, 264, "GRACE", BARK)
    pixel.blend(img, k.d["tithe_grace_lit"], 526, 260)
    pixel.blend(img, k.d["tithe_grace_dark"], 542, 260)
    pixel.blend(img, cell(k.d["tithe_paid"], 6, 5), 560, 262)
    # bottom: the banner and a ledger line
    pixel.blend(img, k.d["tithe_due"], 216, 306)
    k.put(img, "city_panel_stone", 4, 218, 160, 78)
    tx(img, 14, 226, "BANK", ICE)
    pixel.blend(img, k.d["bank_vault_door"][::1, ::1][:48, :48], 12, 238) if False else None
    for i, (a, b) in enumerate([("VAULT", "52 SLOTS"), ("HEIR", "SELF"), ("SEAL", "ON AXE")]):
        tx(img, 70, 242 + i * 12, a, ICE)
        tx(img, 100, 242 + i * 12, b, WHITE)
    pixel.blend(img, k.d["bank_vault_door"], 14, 240)
    # temple strip, bottom left
    tx(img, 6, 306, "TEMPLE OF THE TRIPLE LAMP", ICE)
    pixel.blend(img, k.d["temple_lamp"], 6, 318)
    for i in range(6):
        pixel.blend(img, k.d["temple_curse_pip_on" if i < 2 else "temple_curse_pip_off"], 34 + i * 10, 324)
    tx(img, 34, 338, "CURSE 2 STACKS  300 EACH", STEEL)
    pixel.blend(img, k.d["temple_socket"], 168, 326)
    tx(img, 200, 328, "DELETE AN ESSENCE", STEEL)
    tx(img, 200, 338, "50,000 SHARDS", STEEL)
    pixel.blend(img, cell(k.d["bell_bell"], 4, 0), 440, 310)
    pixel.blend(img, cell(k.d["bell_bell"], 4, 2), 468, 310)
    tx(img, 500, 322, "NEXT BELL 12:30", WHITE)
    tx(img, 500, 332, "REPAIR  BUY  SELL  GO", STEEL)
    return img


# ---------------------------------------------------------------- the market
def mock_market(k: Kit) -> np.ndarray:
    img = _stage(33)
    k.put(img, "city_panel_stone", 6, 6, 404, 348)
    tx(img, 18, 14, "LISTING BOARD", WHITE, small=False)
    k.put(img, "market_rail_shards_on", 18, 28, 64, 16)
    k.put(img, "market_rail_wallet_off", 86, 28, 64, 16)
    tx(img, 36, 33, "SHARDS", WHITE)
    tx(img, 104, 33, "WALLET", STEEL)
    for i, nm in enumerate(["ALL", "ARMS", "RELICS", "DRAUGHTS"]):
        k.put(img, "city_tab_active" if i == 1 else "city_tab_normal", 168 + i * 46, 30, 44, 14)
        tx(img, 168 + i * 46 + 22 - font.width(nm, True) // 2, 34, nm, WHITE if i == 1 else ICE)
    tx(img, 48, 52, "ITEM", STEEL)
    tx(img, 232, 52, "TIER", STEEL)
    tx(img, 268, 52, "LEFT", STEEL)
    tx(img, 340, 52, "PRICE", STEEL)
    rows = [("eq_axe_t3", "SHARDSTEEL AXE", "3", "11 DAYS", "9,400"), ("eq_mail_t2", "STEEL MAIL", "2", "6 DAYS", "1,150"),
            ("relic_8142", "BULWARK GREAVES", "R", "2 DAYS", "21,000"), ("draught_great", "GREAT DRAUGHT", "-", "5 DAYS", "30,000"),
            ("essence_phial", "PHIAL: OGRE (RED)", "-", "7 DAYS", "212,000"), ("eq_bow_t4", "BLACKSTEEL BOW", "4", "1 DAY", "88,000"),
            ("relic_1648", "QUICKENING GLASS", "R", "4 DAYS", "34,500"), ("eq_helm_t2", "STEEL HELM", "2", "9 DAYS", "640"),
            ("flare", "FLARES X 10", "-", "3 DAYS", "2,000"), ("eq_spear_t3", "SHARDSTEEL SPEAR", "3", "10 DAYS", "8,800")]
    for i, (ic, nm, tier, left, price) in enumerate(rows):
        y = 62 + i * 25
        k.put(img, "market_listing_row_selected" if i == 2 else "market_listing_row", 16, y, 384, 22)
        k.put(img, "city_slot", 18, y + 1, 20, 20)
        pixel.blend(img, icon(ic), 20, y + 3 - 0) if False else pixel.blend(img, icon(ic)[1:15, 1:15], 21, y + 4)
        tx(img, 46, y + 8, nm, WHITE)
        tx(img, 236, y + 8, tier, ICE)
        tx(img, 268, y + 8, left, STEEL)
        k.put(img, "city_price_well", 330, y + 5, 64, 12)
        pixel.blend(img, icon("shard")[2:14, 2:14], 331, y + 5)
        t = ui.txt(price, WHITE, small=True)
        pixel.blend(img, t, 392 - t.shape[1], y + 8)
    pixel.blend(img, cell(k.d["market_sold"], 6, 5), 150, 72 + 25 * 3 - 22) if False else None
    tx(img, 18, 318, "FEE 5%  BURNT FROM THE SELLER", STEEL)
    pixel.blend(img, k.d["market_fee_burnt"], 160 - 0, 326) if False else pixel.blend(img, k.d["market_fee_burnt"], 8 + 6, 330)
    tx(img, 34, 333, "10 LISTINGS A WEEK. THE GATE: 14 DAYS, 24 BELLS", STEEL)
    pixel.blend(img, k.d["market_gate_hourglass"], 18 + 0, 328) if False else None
    # the trade window
    k.put(img, "market_trade_window", 418, 6, 216, 348)
    k.put(img, "market_trade_title", 424, 12, 204, 14)
    tx(img, 526 - font.width("TRADE WITH ISOLDE", True) // 2, 16, "TRADE WITH ISOLDE", WHITE)
    for side, x in (("YOU OFFER", 426), ("THEY OFFER", 528)):
        tx(img, x + 2, 32, side, ICE)
        k.put(img, "market_offer_well", x, 42, 98, 72)
        items = {426: [("eq_axe_t3", 0, 0), ("draught_great", 1, 0), ("flare", 3, 1)],
                 528: [("relic_1648", 0, 0), ("essence_phial", 2, 0)]}[x]
        for r in range(3):
            for c in range(4):
                k.put(img, "city_slot", x + 8 + c * 20 - 7 + 1, 46 + r * 21, 20, 20) if False else None
        for r in range(3):
            for c in range(4):
                pixel.blend(img, k.d["city_slot"], x + 9 + c * 20 - 2, 45 + r * 22 - 1) if False else None
        for c in range(4):
            for r in range(3):
                k.put(img, "city_slot", x + 9 + c * 21 - 6 + 0, 46 + r * 22, 20, 20) if False else None
        for r in range(3):
            for c in range(4):
                sx, sy = x + 4 + c * 23 - 0, 46 + r * 22
                if sx + 20 <= x + 96:
                    k.put(img, "city_slot", sx, sy, 20, 20)
        for ic, c, r in items:
            sx, sy = x + 4 + c * 23, 46 + r * 22
            pixel.blend(img, icon(ic)[1:15, 1:15], sx + 3, sy + 3)
    pixel.blend(img, k.d["market_lock_closed"], 436, 120)
    pixel.blend(img, k.d["market_lock_open"], 538, 120)
    tx(img, 456, 126, "LOCKED", LANTERN)
    tx(img, 558, 126, "CHOOSING", STEEL)
    pixel.blend(img, k.d["market_trade_arrows"], 510, 142)
    k.put(img, "city_row", 426, 162, 200, 18)
    pixel.blend(img, icon("shard")[2:14, 2:14], 430, 165)
    tx(img, 446, 168, "YOU ADD 2,000 SHARDS", WHITE)
    k.put(img, "city_row", 426, 184, 200, 18)
    pixel.blend(img, icon("shard")[2:14, 2:14], 430, 187)
    tx(img, 446, 190, "THEY ADD 0", STEEL)
    # fee, balance, a gate note
    k.put(img, "city_panel_paper", 426, 212, 200, 70)
    tx(img, 436, 222, "NOTHING IS MINTED OR MARKED UP", BARK)
    tx(img, 436, 234, "SHARD RAIL: THE FEE IS BURNT", MAROON)
    pixel.blend(img, k.d["market_fee_burnt"], 436, 244)
    tx(img, 452, 247, "5% OF 9,400 = 470", BARK)
    pixel.blend(img, k.d["market_fee_treasury"], 436, 258)
    tx(img, 452, 261, "WALLET RAIL: TO THE TREASURY", BARK)
    pixel.blend(img, k.d["market_gate_hourglass"], 602, 214)
    k.put(img, "lobby_button_normal" if False else "lobby_button_hover", 426, 290, 96, 22) if False else None
    for i, (nm, st) in enumerate([("ACCEPT", "hover"), ("CANCEL", "normal")]):
        x = 426 + i * 104
        pixel.blend(img, ui.nine(ui.button(st), ui.NINE[f"lobby_button_{st}"], 96, 22), x, 292)
        tx(img, x + 48 - font.width(nm, True) // 2, 300, nm, WHITE)
    pixel.blend(img, k.d["market_blind_seal"], 426, 322)
    tx(img, 454, 328, "ONE-DIGIT RELICS: THE BLIND AUCTION ONLY", STEEL)
    tx(img, 454, 338, "SEALED BIDS, SECOND PRICE", STEEL)
    pixel.blend(img, cell(k.d["market_sold"], 6, 5), 262, 74)
    return img


# ---------------------------------------------------------------- the Codex
def entry_plate(k: Kit, img, x, y, mid: str | None, state: int):
    """A 40x40 plate: unknown, met, killed or first kill, with its monster."""
    spr = sprite(f"monster/{mid}_idle") if mid and state else None
    if spr is None:
        k.put(img, "codex_entry_unknown", x, y)
        return False
    k.put(img, "codex_entry_plate", x, y, 40, 40)
    h, w = spr.shape[:2]
    sc = 1 if max(w, h) > 24 else 1
    pixel.blend(img, spr, x + (40 - w) // 2, y + (40 - h) // 2)
    marks = ["codex_mark_met", "codex_mark_killed", "codex_mark_first"][:state]
    for i, m in enumerate(marks):
        pixel.blend(img, k.d[m], x + 28 - i * 11 + 0, y + 29)
    return True


def mock_codex(k: Kit) -> np.ndarray:
    img = _stage(47)
    # the table under the book
    img[:, :] = ui._floor(640, 360, 3)
    x0, y0, pw, ph = 52, 22, 244, 316
    k.put(img, "codex_page_left", x0, y0, pw, ph)
    k.put(img, "codex_spine", x0 + pw, y0, 8, ph)
    k.put(img, "codex_page_right", x0 + pw + 8, y0, pw, ph)
    # side tabs
    for i, t in enumerate(["essences", "monsters", "floors", "rifts", "races"]):
        k.put(img, "city_tab_active" if t == "monsters" else "city_tab_normal", 6, 40 + i * 34, 44, 28)
        pixel.blend(img, k.d[f"codex_tab_{t}"], 20, 46 + i * 34)
    pixel.blend(img, k.d["codex_bookmark"], x0 + pw + 8 + pw - 30, y0 - 4)
    # left page: the bestiary grid
    tx(img, x0 + 22, y0 + 18, "BESTIARY", BARK, small=False)
    tx(img, x0 + 22, y0 + 32, "FLOOR 1 AND THE RIMEHOLLOW", MAROON)
    pixel.rect(img, x0 + 22, y0 + 42, x0 + pw - 22, y0 + 43, TAN)
    ids = [("goblin", 3), ("goblin_slinger", 2), ("razorhound", 1), ("yeti", 3), ("cairn_golem", 1), ("gravefiend", 0),
           ("hollow_mail", 0), ("orc_shaman", 0), ("slime", 2), ("blank_idol", 0), ("ridge_stalker", 0), ("rimefox", 0)]
    for i, (mid, st) in enumerate(ids):
        c, r = i % 4, i // 4
        known = entry_plate(k, img, x0 + 20 + c * 50, y0 + 54 + r * 62, mid, st)
        st = st if known else 0
        nm = mid.replace("_", " ").upper() if st else "UNKNOWN"
        tx(img, x0 + 40 + c * 50 - font.width(nm[:9], True) // 2, y0 + 96 + r * 62, nm[:9], BARK if st else STEEL)
    tx(img, x0 + 22, y0 + ph - 30, "MET  KILLED  FIRST KILL", BARK)
    for i, m in enumerate(["codex_mark_met", "codex_mark_killed", "codex_mark_first"]):
        pixel.blend(img, k.d[m], x0 + 22 + i * 12, y0 + ph - 20)
    tx(img, x0 + pw - 60, y0 + ph - 18, "PAGE 4", BARK)
    # right page: one entry in full
    rx = x0 + pw + 8
    tx(img, rx + 22, y0 + 18, "GOBLIN", BARK, small=False)
    tx(img, rx + 22, y0 + 32, "GRADE 9  FAMILY GOBLINS", MAROON)
    k.put(img, "codex_entry_plate", rx + 22, y0 + 48, 76, 76)
    g = sprite("monster/goblin_idle")
    if g is not None:
        big = np.repeat(np.repeat(g, 3, axis=0), 3, axis=1)
        pixel.blend(img, big, rx + 22 + (76 - big.shape[1]) // 2, y0 + 48 + (76 - big.shape[0]) // 2)
    k.put(img, "codex_new", rx + 102, y0 + 48)
    tx(img, rx + 104, y0 + 62, "SEEN IN", BARK)
    tx(img, rx + 104, y0 + 72, "THE NORTH", MAROON)
    tx(img, rx + 104, y0 + 86, "KILLS 214", BARK)
    pixel.blend(img, icon("goblin"), rx + 104, y0 + 98)
    tx(img, rx + 122, y0 + 104, "ESSENCE", BARK)
    pixel.rect(img, rx + 22, y0 + 132, rx + pw - 22, y0 + 133, TAN)
    tx(img, rx + 22, y0 + 138, "PATTERN", MAROON)
    for i, (a, b) in enumerate([("LIGHT HIT", "SLASH  12 TICKS"), ("TELEGRAPH", "20 TICKS"), ("PACK", "4 TO 8"), ("WEAK TO", "FIRE  BLUNT"), ("RESISTS", "POISON")]):
        k.put(img, "codex_pattern_row", rx + 22, y0 + 150 + i * 15, pw - 44, 12)
        tx(img, rx + 25, y0 + 153 + i * 15, a, ICE)
        t = ui.txt(b, WHITE, small=True)
        pixel.blend(img, t, rx + pw - 25 - t.shape[1], y0 + 153 + i * 15)
    tx(img, rx + 22, y0 + 232, "NOTES", MAROON)
    for i, line in enumerate(["SHORT, QUICK, AND LOUD. IT ALWAYS", "COMES WITH FRIENDS. THE NUMBING EDGE", "SLOWS EVERY FOURTH HIT.", "", "PAGES ABOVE GRADE 9 ARE SOLD BY", "THE GUILD. THIS ONE IS FREE."]):
        tx(img, rx + 22, y0 + 244 + i * 9, line, BARK)
    pixel.blend(img, k.d["codex_cover"], 596, 300)
    return img


def build(made) -> list[str]:
    from sheet import Sheet
    k = Kit(made)
    out = {"ui_mock_city": mock_city(k), "ui_mock_market": mock_market(k), "ui_mock_codex": mock_codex(k)}
    files = []
    s = Sheet("ui_city_mocks", width=1300)
    for name, im in out.items():
        pixel.save(im, SHEETS / f"{name}.png")
        files.append(str(SHEETS / f"{name}.png"))
        s.title(name.replace("ui_mock_", "mock ") + " at 2x")
        s.add(im, None, k=2)
        s.newline()
    files.append(s.save())
    return files
