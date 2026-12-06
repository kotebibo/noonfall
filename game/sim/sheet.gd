class_name Sheet
## The character sheet (contract C9): the form check Sim.create runs on every party member.
## It checks shape and ids only. It never judges whether a character is legal (race ceilings,
## creation caps, budgets): the program deals and trains, and the simulation plays what it is given.

const KEYS: Array[String] = [
	"asset", "attuned", "class", "essences", "firstKills", "items", "level", "look", "name",
	"race", "stats", "warded", "xp", "zone",
]
## Optional keys (CR-002, C9 as amended for M2): absent means the default; present, they are
## part of the canonical sheet and so of its hash. A value that would be 0 or empty is omitted,
## so each character has one canonical sheet.
const OPTIONAL_KEYS: Array[String] = ["bar", "curses", "portals", "riftBells", "marks", "rites", "blood"]   # C9 M3, M4
const CURSES_MIN := 15            # persistent curse stacks: 15 to 30
const CURSES_MAX := 30
const FLOORS := 10
const BAR_PLACES := 6
const ESSENCE_KEYS: Array[String] = ["colour", "grade", "id", "slot"]
const ITEM_KEYS: Array[String] = ["count", "id"]
const ITEM_OPTIONAL: Array[String] = ["asset", "button", "colour", "essence", "pattern", "rift", "slot", "tier", "wear"]   # C9 M3
const SLOTS: Array[String] = ["weapon", "offhand", "body", "head", "hands", "feet", "trinket1", "trinket2"]
const ELEMENTS: Array[String] = ["fire", "cold", "lightning", "earth", "poison", "holy", "dark"]
const ZONES: Array[String] = ["north", "east", "south", "west"]
const COLOURS: Array[String] = [
	"red", "orange", "gold", "yellow", "green", "blue", "navy", "violet", "white", "grey", "brown",
	"black", "rainbow",
]
const MAX_LEVEL := 10
const ESSENCE_SLOTS := 11


## The race mechanic's keys by its kind (races.json `mechanic`; C9 M4 `blood`). A race with no
## mechanic in M4 has no `mechanic` and takes no blood.
const BLOOD_KEYS := {
	"marks": ["branch", "marks", "raw"],
	"pact": ["beast", "called", "clan", "pact"],
	"heart": ["heart", "words"],
}


## "" when the sheet is in C9 form and every id is in the content data, else the reason.
static func check(sheet: Dictionary) -> String:
	var why := _exact_keys(sheet, KEYS, "sheet", OPTIONAL_KEYS)
	if not why.is_empty():
		return why
	# C9 M4 rites: rites.json ids, ascending number, each once.
	if sheet.has("rites"):
		if not sheet["rites"] is Array:
			return "rites is an array"
		var last_rite := 0
		for id: Variant in sheet["rites"]:
			var rt: Dictionary = Content.table("rites").get(String(id), {})
			if not id is String or rt.is_empty() or int(rt["number"]) <= last_rite:
				return "an unknown rite, or rites out of order"
			last_rite = int(rt["number"])
	# C9 M4 marks: lasting marks of marks.json, ascending number, each once.
	if sheet.has("marks"):
		if not sheet["marks"] is Array:
			return "marks is an array"
		var last := 0
		for id: Variant in sheet["marks"]:
			var mk: Dictionary = Content.table("marks").get(String(id), {})
			if not id is String or mk.is_empty() or int(mk["number"]) <= last:
				return "an unknown mark, or marks out of order"
			last = int(mk["number"])
	if not why.is_empty():
		return why
	for key: String in ["asset", "name", "race", "class", "attuned", "warded", "zone"]:
		if not sheet[key] is String:
			return "%s is not a string" % key
	for key: String in ["look", "level", "xp"]:
		if not sheet[key] is int:
			return "%s is not a whole number" % key
	if Content.race(sheet["race"]).is_empty():
		return "unknown race " + String(sheet["race"])
	if sheet.has("blood"):
		why = check_blood(String(sheet["race"]), sheet["blood"])
		if not why.is_empty():
			return why
	var cls := Content.class_def(sheet["class"])
	if cls.is_empty():
		return "unknown class " + String(sheet["class"])
	if Content.item(String(cls.get("weapon", ""))).is_empty():
		return "class %s has no weapon in items.json" % String(sheet["class"])
	if int(sheet["level"]) < 1 or int(sheet["level"]) > MAX_LEVEL or int(sheet["xp"]) < 0:
		return "level or xp out of range"
	if not ELEMENTS.has(sheet["attuned"]) or not ELEMENTS.has(sheet["warded"]):
		return "unknown element"
	if not ZONES.has(sheet["zone"]):
		return "unknown zone"
	why = _check_stats(sheet["stats"])
	if why.is_empty():
		why = _check_first_kills(sheet["firstKills"])
	if why.is_empty():
		why = _check_essences(sheet["essences"])
	if why.is_empty():
		why = _check_items(sheet["items"])
	if why.is_empty() and sheet.has("bar"):
		why = _check_bar(sheet["bar"], sheet["essences"])
	if why.is_empty():
		why = _check_m2(sheet)
	return why


## C9's M2 keys: `curses` 15 to 30; `portals` floors 1 to 10, ascending, at least one;
## `riftBells` {rift id: bell id above 0}, at least one, each a rift of rifts.json.
static func _check_m2(sheet: Dictionary) -> String:
	if sheet.has("curses") and (not sheet["curses"] is int or int(sheet["curses"]) < CURSES_MIN or int(sheet["curses"]) > CURSES_MAX):
		return "curses is not 15 to 30"
	if sheet.has("portals"):
		var p: Variant = sheet["portals"]
		if not p is Array or (p as Array).is_empty():
			return "portals is not a list of floors"
		var last := 0
		for n: Variant in p:
			if not n is int or int(n) <= last or int(n) > FLOORS:
				return "portals is not ascending floors 1 to 10"
			last = int(n)
	if sheet.has("riftBells"):
		var r: Variant = sheet["riftBells"]
		if not r is Dictionary or (r as Dictionary).is_empty():
			return "riftBells is not an object of rift ids"
		for id: Variant in r:
			if not id is String or not Content.table("rifts").has(id) or not r[id] is int or int(r[id]) <= 0:
				return "riftBells names an unknown rift or a bell id that is not above 0"
	return ""


## The hotbar arrangement (CR-002): up to 6 essence slot numbers in place order (Q, E, C, then
## the second page), each a filled slot of the sheet, each at most once.
static func _check_bar(value: Variant, essences: Array) -> String:
	if not value is Array or (value as Array).size() > BAR_PLACES:
		return "bar is not a list of at most 6 slots"
	var filled := {}
	for e: Dictionary in essences:
		filled[int(e["slot"])] = true
	var seen := {}
	for s: Variant in value:
		if not s is int or not filled.has(int(s)) or seen.has(int(s)):
			return "bar names a slot that is not filled, or one twice"
		seen[int(s)] = true
	return ""


static func _exact_keys(d: Dictionary, keys: Array[String], what: String, optional: Array[String] = []) -> String:
	for key: Variant in d:
		if not key is String or not (keys.has(key) or optional.has(key)):
			return "%s has an unknown key %s" % [what, str(key)]
	for key in keys:
		if not d.has(key):
			return "%s has no %s" % [what, key]
	return ""


static func _check_stats(value: Variant) -> String:
	if not value is Dictionary:
		return "stats is not an object"
	var codes := Content.stat_order()
	var stats: Dictionary = value
	for code: Variant in stats:
		if not codes.has(code):
			return "unknown sub-stat " + str(code)
		if not stats[code] is int or int(stats[code]) <= 0:
			return "sub-stat %s must be a whole number above 0" % str(code)
	return ""


## Monster ids in ascending monster number, each once.
static func _check_first_kills(value: Variant) -> String:
	if not value is Array:
		return "firstKills is not an array"
	var last := 0
	for id: Variant in value:
		if not id is String or Content.monster(id).is_empty():
			return "unknown monster in firstKills: " + str(id)
		var number := int(Content.monster(id).get("number", 0))
		if number <= last:
			return "firstKills is not in ascending monster number"
		last = number
	return ""


## Filled essence slots in ascending slot order.
static func _check_essences(value: Variant) -> String:
	if not value is Array:
		return "essences is not an array"
	var last := -1
	for e: Variant in value:
		if not e is Dictionary:
			return "an essence is not an object"
		var entry: Dictionary = e
		var why := _exact_keys(entry, ESSENCE_KEYS, "essence")
		if not why.is_empty():
			return why
		if not entry["slot"] is int or not entry["grade"] is int or not entry["id"] is String or not entry["colour"] is String:
			return "an essence has a field of the wrong type"
		var slot: int = entry["slot"]
		if slot <= last or slot >= ESSENCE_SLOTS:
			return "essence slots out of order or range"
		last = slot
		var def := Content.essence(entry["id"])
		if def.is_empty():
			return "unknown essence " + String(entry["id"])
		var warden_form: bool = entry["colour"] == "rainbow" and Content.has_warden_form(entry["id"])
		if not COLOURS.has(entry["colour"]) or not ((def.get("colours", []) as Array).has(entry["colour"]) or warden_form):
			return "essence %s has no colour %s" % [String(entry["id"]), String(entry["colour"])]
	return ""


static func _check_items(value: Variant) -> String:
	if not value is Array:
		return "items is not an array"
	var buttons := {}
	var slots := {}
	for i: Variant in value:
		if not i is Dictionary:
			return "an item is not an object"
		var entry: Dictionary = i
		var why := _exact_keys(entry, ITEM_KEYS, "item", ITEM_OPTIONAL)
		if not why.is_empty():
			return why
		if not entry["id"] is String or not entry["count"] is int or int(entry["count"]) < 1:
			return "an item has a field of the wrong type"
		if Content.item(entry["id"]).is_empty():
			return "unknown item " + String(entry["id"])
		why = _check_piece(entry, slots)
		if not why.is_empty():
			return why
		if entry.has("button"):
			# C9 M3: a button holds a consumable (a draught or another) or a worn active relic, one
			# entry a button.
			var kind := String(Content.item(entry["id"]).get("kind", ""))
			var active_relic := kind == "relic" and entry.has("slot") and int(Content.item(entry["id"]).get("active", 0)) == 1
			if not entry["button"] is int or not [1, 2].has(int(entry["button"])) or not (["consumable", "draught"].has(kind) or active_relic):
				return "button is 1 or 2, on a consumable or a worn active relic"
			if buttons.has(int(entry["button"])):
				return "two items on one button"
			buttons[int(entry["button"])] = true
	if slots.has("offhand") and slots.has("weapon") and int(Content.item(String(slots["weapon"])).get("hands", 1)) == 2:
		return "a two-handed weapon with an off-hand"
	var relics := {}
	for slot: String in slots:
		var id := String(slots[slot])
		if String(Content.item(id).get("kind", "")) == "relic":
			if relics.has(id):
				return "two copies of one relic worn"
			relics[id] = true
	return ""


## C9 M3: a worn piece names a slot its entry can fill, at most one entry a slot; a pattern is one of
## its entry's, with a tier of 1 to 5; wear is a count; asset only on a piece of tier 2 or more or a
## relic, riftkey or phial; essence and colour only on a phial; rift only on a riftkey or a lordstone.
## Kinds that are assets at any tier (C16): relics, riftkeys and filled phials.
const ASSET_KINDS: Array[String] = ["relic", "riftkey", "phial", "regalia", "lordstone"]


static func _check_piece(entry: Dictionary, slots: Dictionary) -> String:
	var item := Content.item(String(entry["id"]))
	if entry.has("slot"):
		var slot: Variant = entry["slot"]
		if not slot is String or not SLOTS.has(slot):
			return "an unknown slot"
		var fits := String(item.get("slot", ""))
		if not (fits == slot or (fits == "trinket" and String(slot).begins_with("trinket"))):
			return "an item in a slot it cannot fill"
		if slots.has(slot):
			return "two items in one slot"
		slots[slot] = String(entry["id"])
	if entry.has("pattern") or entry.has("tier"):
		if not entry.get("pattern") is String or not (item.get("patterns", {}) as Dictionary).has(entry.get("pattern")):
			return "an unknown pattern"
		if not entry.get("tier") is int or int(entry["tier"]) < 1 or int(entry["tier"]) > 5:
			return "a tier is 1 to 5"
	if entry.has("wear") and (not entry["wear"] is int or int(entry["wear"]) < 0):
		return "wear is a count"
	if entry.has("asset") and (not entry["asset"] is String or (int(entry.get("tier", 0)) < 2 and not ASSET_KINDS.has(String(item.get("kind", ""))))):
		return "an asset on an item that cannot be one"
	if (entry.has("essence") or entry.has("colour")) and String(item.get("kind", "")) != "phial":
		return "an orb outside a phial"
	if entry.has("rift") and not ["riftkey", "lordstone"].has(String(item.get("kind", ""))):
		return "a rift outside a riftkey or a lordstone"
	return ""


## "" when `blood` is a canonical C9 M4 race mechanic for `race`, else the reason: only the race's
## own keys, each in range and none at 0, false or empty (an empty one is omitted); ancestor-marks
## with a branch exactly from stage 3 and raw no more than the newest stage's; a pact only on a
## Called roll and a beast only with a pact; the Words each once, in the order learned. The ids
## come from races.json.
static func check_blood(race: String, blood: Variant) -> String:
	if not blood is Dictionary or (blood as Dictionary).is_empty():
		return "blood is a non-empty object"
	var b: Dictionary = blood
	var def := Content.race(race)
	var kind := String(def.get("mechanic", ""))
	var allowed: Array = BLOOD_KEYS.get(kind, [])
	for key: Variant in b:
		if not allowed.has(String(key)):
			return "blood has %s, not a %s's" % [String(key), race]
	match kind:
		"marks":
			var stages: Array = def.get("marks", [])
			var stage: Variant = b.get("marks", 0)
			if not stage is int or int(stage) < 1 or int(stage) > stages.size():
				return "blood marks out of range"
			if (int(stage) >= 3) != b.has("branch"):
				return "a branch exactly from mark stage 3"
			if b.has("branch") and (not b["branch"] is String or not (def.get("branches", {}) as Dictionary).has(String(b["branch"]))):
				return "unknown branch"
			if b.has("raw"):
				var most := int((stages[int(stage) - 1] as Dictionary).get("raw", 0))
				if not b["raw"] is int or int(b["raw"]) < 1 or int(b["raw"]) > most:
					return "blood raw out of range"
		"pact":
			var pact: Dictionary = def.get("pact", {})
			if b.has("clan") and (not b["clan"] is String or not (def.get("clans", {}) as Dictionary).has(String(b["clan"]))):
				return "unknown clan"
			if b.has("called") and not (b["called"] is bool and bool(b["called"])):
				return "called is true or omitted"
			if b.has("pact") and (not b["pact"] is String or not (pact.get("types", {}) as Dictionary).has(String(b["pact"]))):
				return "unknown pact"
			if b.has("pact") and not b.has("called"):
				return "a pact only on a Called roll"
			if b.has("beast") and (not b["beast"] is int or int(b["beast"]) < 1 or int(b["beast"]) > int(pact.get("stages", 0))):
				return "blood beast out of range"
			if b.has("beast") and not b.has("pact"):
				return "a beast only with a pact"
		"heart":
			var sets: Dictionary = (def.get("heart", {}) as Dictionary).get("sets", {})
			if b.has("heart") and (not b["heart"] is String or not sets.has(String(b["heart"]))):
				return "unknown heart"
			if b.has("words"):
				if not b["words"] is Array or (b["words"] as Array).is_empty():
					return "words is a non-empty array"
				var seen := {}
				for w: Variant in b["words"]:
					if not w is String or not (def.get("words", {}) as Dictionary).has(String(w)) or seen.has(String(w)):
						return "an unknown or repeated Word"
					seen[String(w)] = true
	return ""
