class_name Cues
extends RefCounted
## What to play, read from assets/audio/cues.json (written by tools/audio/write_cues.py): each
## monster's voice set and pitch, each boss's sounds by move, the music and ambience of every
## floor, rift and screen, the fight themes and their two intensities, the stingers, the interface
## sounds and every Sim.events type with its sound and visual twin. Nothing here chooses by a
## monster, floor or rift id in code: a new one is a row in the file.

const PATH := "res://assets/audio/cues.json"
const MOVES: Array[String] = ["alert", "attack", "hurt", "death"]
const PITCH_SPREAD := 0.03        # each creature +-3% on top of its set's pitch (AUDIO_NOTES)

static var _doc: Dictionary = {}


static func doc() -> Dictionary:
	if _doc.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_doc = parsed if parsed is Dictionary else {"about": "missing"}
	return _doc


static func section(name: String) -> Dictionary:
	var v: Variant = doc().get(name, {})
	return v if v is Dictionary else {}


## The row of a monster: {set, pitch, alert?}; a monster with no row speaks with its family's set.
static func voice_row(kind: String, family: String = "") -> Dictionary:
	var row: Variant = section("voices").get(kind)
	if row is Dictionary:
		return row
	var fam: Variant = section("families").get(family)
	return fam if fam is Dictionary else {}


## A creature's sound for one of its moves (alert, attack, hurt, death) and the pitch to play it at,
## {sound, pitch}; a boss's moves come from boss_sound(). `instance` spreads look-alikes by +-3%.
static func voice(kind: String, move: String, family: String = "", instance: int = 0) -> Dictionary:
	if is_boss(kind):
		var s := boss_sound(kind, "roar" if move == "alert" else move)
		return {"sound": s, "pitch": 1.0} if not s.is_empty() else {}
	var row := voice_row(kind, family)
	if row.is_empty() or String(row.get("set", "")).is_empty():
		return {}
	var sound := String(row.get("alert", "")) if move == "alert" and row.has("alert") else "%s_%s" % [String(row.get("set", "")), move]
	var pitch := float(row.get("pitch", 1.0))
	if instance != 0:
		pitch *= 1.0 + PITCH_SPREAD * (float(posmod(instance * 37, 7)) - 3.0) / 3.0
	return {"sound": sound, "pitch": pitch}


static func is_boss(kind: String) -> bool:
	return section("bosses").has(kind)


## A boss's sound for a move (its roar, death, stagger or a named attack), or "".
static func boss_sound(kind: String, move: String) -> String:
	var row: Variant = section("bosses").get(kind)
	if not row is Dictionary:
		return ""
	var moves: Dictionary = (row as Dictionary).get("moves", {})
	if moves.has(move):
		return String(moves[move])
	# A move id the sounds name with more words ("howl" -> "<prefix>_winter_howl").
	for m: String in moves:
		if m.ends_with("_" + move):
			return String(moves[m])
	return ""


## "warden" or "lord" for a boss; "" for any other monster.
static func fight_kind(kind: String) -> String:
	var row: Variant = section("bosses").get(kind)
	return String((row as Dictionary).get("fight", "warden")) if row is Dictionary else ""


## The fight theme {tracks: [intensity 1, intensity 2?], bpm} a boss plays in a place; a rift
## with its own fight music (the Rimehollow) overrides the boss's theme.
static func fight_theme(boss_kind: String, place: Dictionary) -> Dictionary:
	if place.get("fight") is Dictionary:
		return place["fight"]
	var theme: Variant = section("fights").get(fight_kind(boss_kind))
	return theme if theme is Dictionary else {}


## The music, ambience and footstep surface of a floor (floors.json number) or a rift (content id).
static func floor_place(number: int) -> Dictionary:
	var row: Variant = (section("places").get("floors", {}) as Dictionary).get(str(number))
	return row if row is Dictionary else {}


static func rift_place(rift_id: String) -> Dictionary:
	var rifts: Dictionary = section("places").get("rifts", {})
	var row: Variant = rifts.get(rift_id)
	if row is Dictionary:
		return row
	# A rift written later with only its sounds: music_rift_<id> and ambience_rift_<id>.
	var names := SoundBoard.names()
	if names.has("music_rift_" + rift_id):
		return {"music": "music_rift_" + rift_id, "ambience": "ambience_rift_" + rift_id, "surface": "stone"}
	return {}


## A run's place: a Bell descent's floor, or the rift a rift run plays.
static func place_of(s: Sim) -> Dictionary:
	if s.bell_descent():
		var p := floor_place(s.floor)
		if not p.is_empty():
			return p
		return floor_place(1)
	var p2 := rift_place(rift_id(s.rift_number))
	if p2.is_empty():
		# A staged copy of a rift (a preview's arena) still sounds like the rift it copies.
		var named := String(s.rift.get("name", "")).to_snake_case().trim_prefix("the_")
		p2 = rift_place(named)
	if p2.is_empty():
		p2 = rift_place("training")
	return p2


## The content id of a rift number (rifts.json is keyed by id).
static func rift_id(number: int) -> String:
	var rifts := Content.table("rifts")
	for key: String in rifts:
		if int((rifts[key] as Dictionary).get("number", -1)) == number:
			return key
	return ""


static func screen_music(screen: String) -> String:
	return String((section("places").get("screens", {}) as Dictionary).get(screen, ""))


static func stinger(name: String) -> String:
	return String(section("stingers").get(name, ""))


static func ui(name: String) -> String:
	return String(section("ui").get(name, "ui_click"))


static func moment(name: String) -> String:
	return String(section("moments").get(name, ""))


## A weapon's swing by its family (items.json family): "axe_swing", "hammer_swing", "focus_bolt"...
static func weapon_sound(family: String) -> String:
	return String(section("weapons").get(family, "axe_swing"))


## An active's sound: its id, or the file named for it ("snare_trap" -> "snare_trap_arm").
static func active_sound(id: String) -> String:
	return String(section("actives").get(id, id))


## An event's row: {sound, at, db, twin, why?, code?}; {} for a type the file does not know.
static func event(type: String) -> Dictionary:
	var row: Variant = section("events").get(type)
	return row if row is Dictionary else {}


static func clock() -> Dictionary:
	return section("clock")


static func release() -> void:
	_doc = {}
