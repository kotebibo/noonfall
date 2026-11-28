class_name CityItems
## What the city's screens know about a thing: its name, icon, list and assay prices, weight, carry
## limit and wear, for a stack ({id, count}), a good piece ({ref} with its row in the city state's
## `pieces`) or an item asset (its item view, C5). Presentation only: prices shown here are the
## content's (C7, C15); the server's answer is the one that counts.
##
## STAND-IN until T-084: `items.json` does not yet carry the equipment entries (`offhand`, `body`,
## `head`, `hands`, `feet`, `trinket`) with their `units` and `patterns`, nor `bands.json` `gear`.
## Until it does, PATTERNS and GEAR below are taken from Equipment Tiers and Wear and Repair, and
## every lookup prefers the content data the moment it has the entry.

const SLOTS: Array[String] = ["weapon", "offhand", "body", "head", "hands", "feet", "trinket1", "trinket2"]
const SLOT_WORDS := {"weapon": "Weapon", "offhand": "Off-hand", "body": "Body", "head": "Head", "hands": "Hands",
	"feet": "Feet", "trinket1": "Trinket", "trinket2": "Trinket"}
const ROMAN: Array[String] = ["", "I", "II", "III", "IV", "V"]

## Equipment Tiers, Patterns (line at tier t, points per t; weights in grams). Weapons share
## edge, brute and balance and keep their family's weight.
const PATTERNS := {
	"weapon": {"units": 2, "patterns": {
		"edge": {"number": 1, "line": {"CUT": 1}, "weight": 0},
		"brute": {"number": 2, "line": {"STR": 2, "FLX": -2}, "weight": 0},
		"balance": {"number": 3, "line": {"AGI": 1}, "weight": 0}}},
	"offhand": {"units": 2, "patterns": {
		"round": {"number": 1, "line": {"BON": 1}, "weight": 3000},
		"tower": {"number": 2, "line": {"BON": 2, "AGI": -1}, "weight": 5000},
		"grip": {"number": 3, "line": {"END": 2}, "weight": 0}}},
	"body": {"units": 3, "patterns": {
		"plate": {"number": 1, "line": {"PR": 1, "AGI": -1, "FLX": -1}, "weight": 10000},
		"mail": {"number": 2, "line": {"BON": 1, "END": 1}, "weight": 6000},
		"leather": {"number": 3, "line": {"FLX": 1, "END": 1, "VIS": 1}, "weight": 3000},
		"robe": {"number": 4, "line": {"MEN": 1, "MSN": 1}, "weight": 2000}}},
	"head": {"units": 1, "patterns": {
		"helm": {"number": 1, "line": {"PAIN": 2, "FLX": -1}, "weight": 2000},
		"hood": {"number": 2, "line": {"SIX": 1}, "weight": 1000}}},
	"hands": {"units": 1, "patterns": {
		"gauntlets": {"number": 1, "line": {"END": 2, "FLX": -1}, "weight": 1000},
		"gloves": {"number": 2, "line": {"FLX": 1}, "weight": 500}}},
	"feet": {"units": 1, "patterns": {
		"sabatons": {"number": 1, "line": {"FSP": 2, "FLX": -1}, "weight": 2000},
		"boots": {"number": 2, "line": {"END": 1}, "weight": 1000}}},
	"trinket": {"units": 1, "patterns": {
		"charm": {"number": 1, "line": {"RES": 1}, "weight": 100},
		"lens": {"number": 2, "line": {"VIS": 1}, "weight": 100}}},
}
## bands.json `gear` (C7 M3), for tiers 1 to 5.
const GEAR := {"base": [10, 12, 14, 16, 18], "unit_price": [120, 600, 9000, 90000, 900000],
	"durability": [300, 400, 540, 720, 960], "material": [9, 8, 6, 4, 2], "offence_share": [20, 40, 60, 80, 100]}
## bands.json `relics` (C7 M3), for bands 1 to 5.
const RELICS := {"worn": [1, 2, 2, 3, 3], "allowance": [40, 80, 120, 160, 200], "best": [4, 4, 3, 2, 1]}
## grades.json (C7 M3) shard values, grades 1 to 9.
const SHARD := [0, 500000, 150000, 50000, 15000, 5000, 1500, 400, 100, 20]
## Equipment Tiers rule 5: offence sub-stats may be positive only on the weapon line.
const OFFENCE: Array[String] = ["STR", "CUT", "WGT", "AGI", "LCK", "SEN", "SOUL", "SRG"]
const WEAPON_ICON := {"axe_shield": "eq_axe", "twin_blades": "eq_twin_blades", "bow": "eq_bow", "spear": "eq_spear",
	"hammer": "eq_hammer", "focus": "eq_focus", "staff": "eq_staff"}
const WEAPON_WORD := {"axe_shield": "axe", "twin_blades": "twin blades", "bow": "bow", "spear": "spear",
	"hammer": "hammer", "focus": "focus", "staff": "staff"}
const PIECE_ICON := {"round": "eq_round_shield", "tower": "eq_tower_shield", "grip": "eq_grip", "plate": "eq_plate",
	"mail": "eq_mail", "leather": "eq_leather_armour", "robe": "eq_robe"}
const CONSUMABLE_ICON := {"small_draught": "draught_small", "medium_draught": "draught_medium",
	"great_draught": "draught_great", "grand_draught": "draught_grand", "soul_draught": "draught_soul"}
## Two-handed families fill the off-hand with their grip (Equipment Tiers rule 1).
const TWO_HANDED: Array[String] = ["twin_blades", "bow", "spear", "hammer", "staff"]


# ---------------------------------------------------------------- content lookups

## The content entry of an id: items.json, then relics.json (C7 M3), then the stand-in slots.
static func entry(id: String) -> Dictionary:
	var e := Content.item(id)
	if not e.is_empty():
		return e
	var relics := Content.table("relics") if FileAccess.file_exists("res://data/relics.json") else {}
	if relics.has(id):
		return relics[id]
	if PATTERNS.has(id):
		var slot_def: Dictionary = PATTERNS[id]
		return {"kind": "equipment", "slot": id, "units": slot_def["units"], "patterns": slot_def["patterns"], "price": 0}
	return {}


## True when the id is a weapon family entry (the six weapons of items.json).
static func is_weapon(id: String) -> bool:
	return String(entry(id).get("kind", "")) == "weapon"


## The slot family of an equipment id: "weapon", "offhand", "body", ..., "trinket", or "".
static func slot_family(id: String) -> String:
	if is_weapon(id):
		return "weapon"
	var e := entry(id)
	if e.has("slot") and String(e.get("kind", "")) != "relic":
		return String(e["slot"])
	if String(e.get("kind", "")) == "armour":
		return "body"
	return ""


static func units(id: String) -> int:
	var e := entry(id)
	if e.has("units"):
		return int(e["units"])
	var fam := slot_family(id)
	return int((PATTERNS.get(fam, {}) as Dictionary).get("units", 0))


static func patterns(id: String) -> Dictionary:
	var e := entry(id)
	if e.has("patterns") and e["patterns"] is Dictionary:
		return e["patterns"]
	var fam := slot_family(id)
	return (PATTERNS.get(fam, {}) as Dictionary).get("patterns", {})


## Points per tier of each sub-stat in a pattern's line ({"BON": 1, "END": 1}).
static func line(id: String, pattern: String) -> Dictionary:
	return (patterns(id).get(pattern, {}) as Dictionary).get("line", {})


static func gear(key: String, tier: int) -> int:
	var table: Dictionary = Content.table("bands").get("gear", {}) as Dictionary
	var list: Array = table.get(key, GEAR.get(key, [])) as Array
	return int(list[clampi(tier, 1, 5) - 1]) if not list.is_empty() else 0


static func relic_rule(key: String, band: int) -> int:
	var table: Dictionary = Content.table("bands").get("relics", {}) as Dictionary
	var list: Array = table.get(key, RELICS.get(key, [])) as Array
	return int(list[clampi(band, 1, 5) - 1]) if not list.is_empty() else 0


static func shard_value(grade: int) -> int:
	var grades: Dictionary = Content.table("grades") if FileAccess.file_exists("res://data/grades.json") else {}
	if grades.has(str(grade)):
		return int((grades[str(grade)] as Dictionary).get("shard", 0))
	return int(SHARD[clampi(grade, 1, 9)])


## Basis points per point of a sub-stat (stats.json `bp`); RES and SEN as their families.
static func stat_bp(code: String) -> int:
	for s: Dictionary in Content.table("stats").get("stats", []):
		if String(s.get("code", "")) == code:
			return int(s.get("bp", 10))
	match code:
		"RES": return 5
		"SEN": return 10
	return 10


# ---------------------------------------------------------------- a thing's words and numbers

## A thing is {"id", "count"} (a stack), {"id", "pattern", "tier", ...} (a piece's row), an item
## view (has "asset" and "kind"), or a listing's {"id", "count"}.
static func is_piece(thing: Dictionary) -> bool:
	return thing.has("pattern") and thing.get("pattern") != null and int(thing.get("tier", 0)) > 0 and String(thing.get("kind", "equipment")) == "equipment"


static func tier_word(tier: int) -> String:
	return ROMAN[clampi(tier, 0, 5)]


static func name_of(thing: Dictionary) -> String:
	if thing.has("name") and not String(thing.get("name", "")).is_empty() and thing.has("asset"):
		return String(thing["name"])
	var id := String(thing.get("id", ""))
	if is_piece(thing):
		return piece_name(id, String(thing["pattern"]), int(thing["tier"]))
	if id.is_empty() and thing.has("ref"):
		# A piece whose row the city state does not carry (a find at the Guild, asked of net).
		return "A good piece"
	var kind := String(thing.get("kind", ""))
	if kind == "relic":
		return "№%d %s" % [int(thing.get("number", 0)), String(entry(id).get("name", id.capitalize()))]
	var e := entry(id)
	return String(e.get("name", id.replace("_", " ").capitalize()))


static func piece_name(id: String, pattern: String, tier: int) -> String:
	var fam := slot_family(id)
	var word := ""
	match fam:
		"weapon": word = "%s %s" % [pattern.capitalize(), String(WEAPON_WORD.get(id, id))]
		"offhand": word = "Grip" if pattern == "grip" else pattern.capitalize() + " shield"
		"body": word = pattern.capitalize() + " body"
		_: word = pattern.capitalize()
	return "%s %s" % [word, tier_word(tier)]


## The icon's texture key (C8: icons/...), "" when none is drawn.
static func icon_key(thing: Dictionary) -> String:
	var id := String(thing.get("id", ""))
	var kind := String(thing.get("kind", ""))
	if kind == "relic" or String(entry(id).get("kind", "")) == "relic":
		var n := int(thing.get("number", entry(id).get("number", 0)))
		var key := "icons/relic_%d" % n
		return key if UiKit.tex(key) != null else "icons/relic_unknown"
	if kind == "phial" or id == "essence_phial" or id == "phial":
		return "icons/essence_phial"
	if kind == "riftkey" or id == "riftkey":
		return "icons/riftkey" if UiKit.tex("icons/riftkey") != null else "icons/portal_compass"
	var tier := maxi(1, int(thing.get("tier", 1)))
	if is_weapon(id):
		return "icons/%s_t%d" % [String(WEAPON_ICON.get(id, "eq_axe")), tier]
	if is_piece(thing):
		var p := String(thing["pattern"])
		return "icons/%s_t%d" % [String(PIECE_ICON.get(p, "eq_" + p)), tier]
	if id == "plain_clothes":
		return "icons/eq_robe_t1"
	if CONSUMABLE_ICON.has(id):
		return "icons/" + String(CONSUMABLE_ICON[id])
	if id == "stillbind_scroll" or id == "scroll_stillbind":
		return "icons/scroll_stillbind"
	return "icons/" + id if UiKit.tex("icons/" + id) != null else "icons/shard"


## The list price of one (C15: items.json `price`; a piece is units x its tier's unit price).
static func list_price(thing: Dictionary) -> int:
	var id := String(thing.get("id", ""))
	if is_piece(thing):
		return units(id) * gear("unit_price", int(thing["tier"]))
	var e := entry(id)
	if String(e.get("kind", "")) == "material":
		return 2 * shard_value(int(e.get("grade", 9)))
	return int(e.get("price", 0))


## What the Assay House pays for one (C15 `sell`): half list; a material its grade's shard; a
## riftkey twice its warden's grade's shard; a relic its `assay`. 0 when it never buys it.
static func assay(thing: Dictionary) -> int:
	var id := String(thing.get("id", ""))
	var kind := String(thing.get("kind", entry(id).get("kind", "")))
	if kind == "relic":
		var n := int(thing.get("number", entry(id).get("number", 0)))
		if n > 0 and n < 10:
			return 0
		var e := entry(id)
		if e.has("assay"):
			return int(e["assay"])
		return [0, 0, 2500000, 250000, 20000][clampi(str(n).length(), 1, 4)]
	if kind == "phial" and thing.has("essence"):
		return 0
	if kind == "riftkey":
		return 2 * shard_value(int(thing.get("grade", 8)))
	if kind == "material":
		return shard_value(int(entry(id).get("grade", 9)))
	return list_price(thing) / 2


static func weight(thing: Dictionary) -> int:
	var id := String(thing.get("id", ""))
	var count := maxi(1, int(thing.get("count", 1)))
	if is_piece(thing) and not is_weapon(id):
		return int((patterns(id).get(String(thing["pattern"]), {}) as Dictionary).get("weight", 0))
	return int(entry(id).get("weight", 0)) * count


## The carry limit of an id in the pack (0: weight only), and the shared limit it counts against.
static func carry(id: String) -> int:
	return int(entry(id).get("carry", 0))


static func shared_limit(id: String) -> String:
	return String(entry(id).get("limit", ""))


const SHARED_LIMITS := {"draught": 6}


## A consumable (or an active relic) may sit on an item button (C9 `button`).
static func can_button(id: String) -> bool:
	var kind := String(entry(id).get("kind", ""))
	return kind == "consumable" or kind == "draught"


static func durability(thing: Dictionary) -> int:
	if thing.has("durability"):
		return int(thing["durability"])
	var e := entry(String(thing.get("id", "")))
	if String(e.get("kind", "")) == "relic":
		return int(e.get("life", e.get("uses", 0)))
	return gear("durability", int(thing.get("tier", 1)))


## Wear and Repair, Fade: 100 while d >= 30% of the maximum, else 60 + 40 x d / F.
static func fade_pct(wear: int, maximum: int) -> int:
	if maximum <= 0:
		return 100
	var f := maximum * 30 / 100
	if f <= 0 or wear >= f:
		return 100
	return 60 + 40 * maxi(0, wear) / f


## A repair at a forge (C15): missing x list / (2 x maximum), rounded up, x the modifier.
static func repair_price(thing: Dictionary, modifier: int) -> int:
	var maximum := durability(thing)
	var missing := maxi(0, maximum - int(thing.get("wear", maximum)))
	if missing == 0 or maximum <= 0:
		return 0
	var base := list_price(thing)
	if String(thing.get("kind", "")) == "relic":
		base = assay(thing)
	var raw := ceili(float(missing * base) / float(2 * maximum))
	return ceili(float(raw * modifier) / 100.0)


## The service modifier of a race (C15 Modifiers): Barbarians 125%; board for Dragonkin 200%.
static func modifier(race: String, service: String) -> int:
	if service == "board" and race == "dragonkin":
		return 200
	if race == "barbarian":
		return 125
	return 100


static func priced(price: int, mod: int) -> int:
	return ceili(float(price * mod) / 100.0)


## Whole shards as the screens write them: 148,230.
static func shards(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## "Bell 987654" as the clock (C12): bell_id = floor(unix / 1,800).
static func bell_now() -> int:
	return int(Time.get_unix_time_from_system()) / 1800


## Seconds since the current Bell rang; the gate is open for its first 300.
static func bell_seconds() -> int:
	return int(Time.get_unix_time_from_system()) % 1800


# ---------------------------------------------------------------- the city state's keys

## The bound kit's stacks in the pack ({id: count}): never sold, listed or banked (C15 `bound`).
## The city state does not carry `bound` (net asked to add it): until it does, the class's start
## stacks (classes.json `start`, C7), at most what the pack holds, which is what the server keeps
## as long as a descent has not spent them.
static func bound_of(state: Dictionary, view: Dictionary) -> Dictionary:
	if state.get("bound") is Dictionary:
		return state["bound"]
	var out := {}
	var cls := Content.class_def(String(view.get("class", state.get("class", ""))))
	for s: Dictionary in cls.get("start", []):
		var id := String(s.get("id", ""))
		var kind := String(entry(id).get("kind", ""))
		if kind == "weapon" or kind == "armour" or id == "plain_clothes":
			continue
		var held := 0
		for g: Variant in state.get("pack", []):
			if g is Dictionary and String((g as Dictionary).get("id", "")) == id and not (g as Dictionary).has("ref"):
				held += int((g as Dictionary).get("count", 1))
		var n := mini(int(out.get(id, 0)) + int(s.get("count", 1)), held)
		if n > 0:
			out[id] = n
	return out


## The key a held thing goes by (C16): a good piece's `ref` ("g:<n>"), an item asset's address.
static func key_of(g: Variant) -> String:
	if g is String:
		return g
	if g is Dictionary:
		return String((g as Dictionary).get("ref", (g as Dictionary).get("asset", "")))
	return ""


## A record id from a JSON answer as the path writes it: JSON numbers arrive as floats (1.0).
static func id_text(v: Variant) -> String:
	if v is float or v is int:
		return str(int(v))
	return str(v) if v != null else ""


## A key as the held entry it names: {"ref"} for a good piece, {"asset"} for an item asset.
static func held_of(key: String) -> Dictionary:
	if key.is_empty():
		return {}
	return {"ref": key} if key.begins_with("g:") else {"asset": key}
