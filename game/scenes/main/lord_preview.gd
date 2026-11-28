class_name LordPreview
## An offline preview of a floor lord's waking and fight (main.gd `--screen run --bell <offset>
## --lord <id>`, T-136), for screenshots and the trailer until the sim fields the lords itself.
## lords.json names Morrowgrim and Old Hollowmaw, but their fights (monsters.json entries) arrive
## with sim T-122; until then this puts a data-only stand-in in this process's content tables (as
## the sim's own test does with its test lord: Floor Lords' frame, lord.gd), drawn with the lord's
## art and moves, and wakes it with a C13 `lord_wake` stamp on the first tick. Nothing here is a
## verifiable run: it is the offline practice of SheetDriver, and a real Bell's lords are the sim's.
## Once monsters.json has the lord, install() leaves it alone and only the stamp is made.

## The stand-in fights, by lord: each move named after its art strip (boss/<lord>_<move>).
const STAND_INS := {
	"morrowgrim": {"name": "Morrowgrim", "grade": 6, "family": "beasts", "behaviour": "lord", "hp": 2600, "light": 22,
		"heavy": 64, "speed": 46, "radius": 42, "arena": 260, "hold": 44, "pr": 0, "mr": 0, "traits": [],
		"moves": {
			"rake": {"shape": "cone", "range": 82, "arc": 70, "hit": "light", "telegraph": 16, "target": "nearest", "type": "slashing"},
			"dread_howl": {"shape": "circle", "radius": 96, "ahead": 0, "hit": "heavy", "telegraph": 30, "target": "nearest", "type": "blunt",
				"answer": {"kind": "struck_in_windup", "reeling": 90}},
			"shroud_of_doubt": {"shape": "circle", "radius": 420, "ahead": 0, "hit": "ruin", "telegraph": 48, "target": "nearest", "type": "blunt"}},
		"phases": [{"below_pct": 100, "rotation": [{"do": "rake", "rest": 36}, {"do": "rake", "rest": 30}, {"do": "dread_howl", "rest": 48}]},
			{"below_pct": 50, "rotation": [{"do": "rake", "rest": 30}, {"do": "dread_howl", "rest": 36}]}],
		"enrage_book": [{"do": "shroud_of_doubt", "rest": 30}],
		"tolls": {"dread_howl": 12, "cap": 40}},
	"old_hollowmaw": {"name": "Old Hollowmaw", "grade": 5, "family": "beasts", "behaviour": "lord", "hp": 3200, "light": 26,
		"heavy": 72, "speed": 24, "radius": 57, "arena": 280, "hold": 56, "pr": 0, "mr": 0, "traits": [],
		"moves": {
			"tongue_lash": {"shape": "line", "length": 150, "width": 22, "hit": "light", "telegraph": 18, "target": "farthest", "type": "blunt"},
			"rim_snap": {"shape": "cone", "range": 96, "arc": 90, "hit": "heavy", "telegraph": 26, "target": "nearest", "type": "slashing",
				"answer": {"kind": "struck_in_windup", "reeling": 90}},
			"shelf_break": {"shape": "circle", "radius": 440, "ahead": 0, "hit": "ruin", "telegraph": 54, "target": "nearest", "type": "blunt"}},
		"phases": [{"below_pct": 100, "rotation": [{"do": "tongue_lash", "rest": 40}, {"do": "rim_snap", "rest": 44}]},
			{"below_pct": 50, "rotation": [{"do": "rim_snap", "rest": 32}, {"do": "tongue_lash", "rest": 30}]}],
		"enrage_book": [{"do": "shelf_break", "rest": 30}],
		"tolls": {"rim_snap": 12, "cap": 40}},
}


## True when the sim's own content fields this lord (sim T-122 landed): no stand-in is needed.
static func fielded(lord: String) -> bool:
	var meta := Content.lord(lord)
	return not meta.is_empty() and not Content.monster(String(meta.get("monster", lord))).is_empty()


## Puts the stand-in fight in this process's content tables, standing `east_px` east of slot 0.
## Returns false when the lord is unknown.
static func install(lord: String, sim: Sim, east_px: int = 150) -> bool:
	if Content.lord(lord).is_empty() or not STAND_INS.has(lord):
		return fielded(lord)
	var meta := Content.lord(lord)
	var kind := String(meta.get("monster", lord))
	var monsters := Content.table("monsters")
	if not fielded(lord):
		var def: Dictionary = (STAND_INS[lord] as Dictionary).duplicate(true)
		var tolls: Dictionary = def["tolls"]
		def.erase("tolls")
		def["number"] = 240 + int(meta.get("number", 1))
		monsters[kind] = def
		var lords := Content.table("lords")
		var row: Dictionary = lords[lord]
		var merged: Dictionary = (row.get("tolls", {}) as Dictionary).duplicate()
		for k: String in tolls:
			if not merged.has(k):
				merged[k] = tolls[k]
		row["tolls"] = merged
		print("LordPreview: %s is a data-only stand-in until sim T-122 fields it" % kind)
	if sim != null and not sim.delvers.is_empty():
		(monsters[kind] as Dictionary)["place"] = {"x": (sim.delvers[0].x >> 16) + east_px, "y": sim.delvers[0].y >> 16}
	return true


## The C13 stamp that wakes the lord on the run's first tick: kind 5, two bytes (number, writ).
static func stamp(lord: String, writ: bool = true) -> PackedByteArray:
	return PackedByteArray([Sim.STAMP_LORD_WAKE, 2, int(Content.lord(lord).get("number", 0)), 1 if writ else 0])
