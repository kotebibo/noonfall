class_name RiftSheet
## The rift sheet (Rift Rules, C7 M4): every rift other than training and the old cave run is one
## sheet, and a new rift adds a sheet, never a rule. check() names every limit a sheet breaks;
## a sheet with no map is a draft its own task fills (it never opens: weight 0) and a run on it is
## refused (Sim.config_error).

## The sim's special-rule library: each id is one rule the sim implements, with its integers.
const RULES: Array[String] = ["arena_seal"]
const ROOMS_MIN := 3
const ROOMS_MAX := 5
const SIDE_MIN := 4
const SIDE_MAX := 40
const ARENA_W := [24, 32]
const ARENA_H := [18, 24]
const WARDEN_GRADES := {1: [8], 2: [6, 5], 3: [4], 4: [3], 5: [2, 1]}
const VARIANT_CHANCE := 10


## True when the sheet can be played: a map (or a bare test arena), not a draft.
static func complete(sheet: Dictionary) -> bool:
	return sheet.has("map") or sheet.has("arena")


## Every limit the sheet breaks, in the table's order; [] when it is a legal sheet.
static func check(sheet: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if not (int(sheet.get("weight", 0)) >= 0 and int(sheet.get("weight", 0)) <= 10):
		out.append("weight is 0 to 10")
	if not sheet.has("map"):
		out.append("no map: a draft")
		return out
	var map: Dictionary = sheet["map"]
	var arena := String((sheet.get("seal", {}) as Dictionary).get("room", ""))   # the arena is the room the seal closes
	var rooms := 0
	for room: Dictionary in map.get("rooms", []):
		var w := int(room.get("w", 0))
		var h := int(room.get("h", 0))
		if String(room.get("id", "")) == arena:
			if w < int(ARENA_W[0]) or w > int(ARENA_W[1]) or h < int(ARENA_H[0]) or h > int(ARENA_H[1]):
				out.append("the arena is 24 to 32 tiles wide and 18 to 24 deep")
			continue
		rooms += 1
		if w < SIDE_MIN or w > SIDE_MAX or h < SIDE_MIN or h > SIDE_MAX:
			out.append("a room's sides are 4 to 40 tiles")
	if rooms < ROOMS_MIN or rooms > ROOMS_MAX:
		out.append("3 to 5 rooms before the arena")
	if (sheet.get("fields", []) as Array).size() != 1 or not Content.table("fields").has(String((sheet.get("fields", [""]) as Array)[0])):
		out.append("exactly one field effect of fields.json")
	var devices: Dictionary = sheet.get("devices", {})
	if devices.size() > 3:
		out.append("at most 3 device kinds")
	for kind: String in devices:
		if not Content.table("devices").has(kind):
			out.append("a device kind not in devices.json: " + kind)
	if not RULES.has(String(sheet.get("rule", ""))):
		out.append("exactly one special rule of the sim's library")
	var kinds: Array = sheet.get("monsters", [])
	var families := {}
	for k: String in kinds:
		families[String(Content.monster(k).get("family", ""))] = true
	if kinds.size() < 2 or kinds.size() > 3:
		out.append("2 or 3 room monster types")
	if families.size() > 2:
		out.append("room monsters from at most 2 families")
	var warden: Dictionary = sheet.get("warden", {})
	var whp := int(Content.monster(String(warden.get("kind", ""))).get("hp", 0))
	var solo := 0
	for room: String in map.get("packs", {}):
		for p: Dictionary in map["packs"][room]:
			solo += int(Content.monster(String(p["kind"])).get("hp", 0)) * int(p.get("count", 1))
	if solo * 100 > whp * 25:
		out.append("room monsters' solo health over 25% of the warden's")
	var grades: Array = WARDEN_GRADES.get(int(sheet.get("band", 1)), [])
	if warden.is_empty() or not grades.has(int(Content.monster(String(warden.get("kind", ""))).get("grade", 0))):
		out.append("one warden of the band's grade")
	var variant: Dictionary = sheet.get("variant", {})
	if not variant.is_empty() and int(variant.get("chance", 0)) != VARIANT_CHANCE:
		out.append("a variant's chance is 10")
	return out
