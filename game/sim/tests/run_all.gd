extends SceneTree
## The simulation's test suite. Run headless:
##   godot --headless --path game -s res://sim/tests/run_all.gd
## Prints one line per test and ends with ALL SIM TESTS PASSED, or exits with code 1.
## Add a test: write a func _test_name() and list it in _init().

const Resim := preload("res://sim/resim.gd")
const PilotRun := preload("res://sim/pilot_run.gd")

## Every band I Baseline sheet spends exactly the 900 bp of a new character (Party Roles).
const BASE_BUDGET := 900
const TRIO: Array[String] = ["vanguard_b1", "striker_b1", "ranger_b1"]
## The 37 sub-stats in C10 index order. stats.json must list exactly these.
const C10_ORDER: Array[String] = [
	"STR", "AGI", "BON", "PR", "END", "REG", "WGT", "FLX", "VIS", "CUT", "PAIN", "COG", "MEN", "FSP",
	"SIX", "LCK", "CTL", "ADP", "SOUL", "SRG", "MR", "SEN_FIRE", "SEN_COLD", "SEN_LIGHTNING",
	"SEN_EARTH", "SEN_POISON", "SEN_HOLY", "SEN_DARK", "RES_FIRE", "RES_COLD", "RES_LIGHTNING",
	"RES_EARTH", "RES_POISON", "RES_HOLY", "RES_DARK", "MSN", "RST",
]

## Final state hash of the golden run (three pilots, the training rift, the seed below).
## It changes only when the simulation's results change: bump Sim.SIM_VERSION, then update it.
const GOLDEN_HASH := "b8801c587d9cd780d7f39e14a3dc6fa19c7c8e7af273487e4f9d0da39286c098"

var _failures: Array[String] = []
var _checks := 0
var _current := ""


func _init() -> void:
	for test: String in [
		"fx", "rng_reference", "geo", "input_record", "nfl_round_trip", "nfl_rejects_bad_files",
		"combat_formulas", "content_tables", "baseline_sheets", "sheet_refusals", "sheet_hash",
		"determinism", "replay_matches_live_run",
		"replay_detects_tampering", "run_ends", "descent_results", "sealed_rift_ends", "class_table",
		"weapon_timing", "guard", "shield_bash", "sidestep", "pinning_shot", "rear_arc", "steady_aim",
		"winded_refuses", "first_kills_and_levels", "first_lesson_orbs", "orb_blocking", "essence_drops",
		"dodge_and_stamina", "pilot_decide", "pilot_run_harness",
		"golden_run", "no_forbidden_calls",
	]:
		_current = test
		var before := _failures.size()
		call("_test_" + test)
		print("%s  %s" % ["ok  " if _failures.size() == before else "FAIL", test])
	if _failures.is_empty():
		print("ALL SIM TESTS PASSED (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("  " + f)
		printerr("%d FAILURE(S)" % _failures.size())
		quit(1)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures.append("%s: %s" % [_current, what])


func _eq(got: Variant, want: Variant, what: String) -> void:
	_check(got == want, "%s: got %s, want %s" % [what, str(got), str(want)])


static func _seed(tag: int) -> PackedByteArray:
	var s := PackedByteArray()
	s.resize(32)
	for k in 32:
		s[k] = (tag * 31 + k * 7) & 0xFF
	return s


## The Baseline sheets of `ids`, in slot order.
static func _sheets(ids: Array[String]) -> Array:
	var out: Array = []
	for id in ids:
		out.append(Content.baseline(id).duplicate(true))
	return out


static func _party(ids: Array[String]) -> Array:
	var party: Array = []
	var sheets := _sheets(ids)
	for slot in sheets.size():
		party.append({"slot": slot, "sheet": sheets[slot]})
	return party


static func _config(ids: Array[String], seed_tag: int) -> Dictionary:
	return {"seed": _seed(seed_tag), "rift": 0, "party": _party(ids)}


## Plays a run with pilots and records it. Returns [sim, log].
static func _pilot_run(ids: Array[String], seed_tag: int, max_ticks: int = 6000) -> Array:
	var sim := Sim.create(_config(ids, seed_tag))
	var log := Nfl.new()
	log.sim_version = Sim.SIM_VERSION
	log.players = ids.size()
	log.seed = _seed(seed_tag)
	log.rift = 0
	log.sheet_hashes = sim.sheet_hashes()
	while not sim.is_over() and sim.tick < max_ticks:
		var row := Pilot.row(sim)
		log.add_row(row)
		sim.step(row)
	return [sim, log]


# ------------------------------------------------------------------ tests

func _test_fx() -> void:
	_eq(Fx.mul(3 * Fx.ONE, 2 * Fx.ONE), 6 * Fx.ONE, "mul")
	_eq(Fx.div(6 * Fx.ONE, 2 * Fx.ONE), 3 * Fx.ONE, "div")
	_eq(Fx.isqrt(144), 12, "isqrt")
	_eq(Geo.cos_u(0), Fx.ONE, "cos east")
	_eq(Geo.sin_u(64), Fx.ONE, "sin south")
	_eq(Geo.cos_u(128), -Fx.ONE, "cos west")
	_eq(Geo.sin_u(192), -Fx.ONE, "sin north")


func _test_rng_reference() -> void:
	# The published PCG32 demo vector: pcg32_srandom(42, 54).
	var r := Rng.seeded(42, 54)
	var want: Array[int] = [0xa15c02b7, 0x7b47f409, 0xba1d3330, 0x83d2f293, 0xbfa4784b, 0xcbed606e]
	for k in want.size():
		_eq(r.next_u32(), want[k], "output %d" % k)
	var a := Rng.stream(_seed(1), Rng.STREAM_LOOT)
	var b := Rng.stream(_seed(1), Rng.STREAM_LOOT)
	var c := Rng.stream(_seed(1), Rng.STREAM_AI)
	_eq(a.next_u32(), b.next_u32(), "same seed and stream agree")
	_check(a.next_u32() != c.next_u32(), "different streams differ")


func _test_geo() -> void:
	var o := 100 << 16
	_eq(Geo.heading(o, o, o + (50 << 16), o), 0, "east")
	_eq(Geo.heading(o, o, o, o + (50 << 16)), 64, "south")
	_eq(Geo.heading(o, o, o - (50 << 16), o), 128, "west")
	_eq(Geo.heading(o, o, o, o - (50 << 16)), 192, "north")
	_eq(Geo.angle_diff(250, 5), 11, "angle wraps")
	_eq(Geo.move_for(0), 1, "move east")
	_eq(Geo.move_for(64), 5, "move south")
	_eq(SimInput.move_units(5), 64, "units of move 5")
	_check(Geo.in_arc(o, o, 0, o + (20 << 16), o, 26, 48), "target ahead is in the arc")
	_check(not Geo.in_arc(o, o, 0, o - (20 << 16), o, 26, 48), "target behind is not")
	_check(not Geo.in_arc(o, o, 0, o + (40 << 16), o, 26, 48), "target out of range is not")


func _test_input_record() -> void:
	var rec := SimInput.pack(5, 200, SimInput.ATTACK | SimInput.DODGE, SimInput.PING)
	_eq(rec.size(), 4, "size")
	_eq(rec[0], 5, "move")
	_eq(rec[1], 200, "aim")
	_eq(rec[2], 5, "low")
	_eq(rec[3], 8, "high")
	_check(SimInput.valid(rec, 0), "valid record")
	_check(not SimInput.valid(PackedByteArray([17, 0, 0, 0]), 0), "move 17 is invalid")
	_check(not SimInput.valid(PackedByteArray([0, 0, 0, 16]), 0), "reserved bits must be clear")


func _test_nfl_round_trip() -> void:
	var log := Nfl.new()
	log.sim_version = Sim.SIM_VERSION
	log.players = 3
	log.seed = _seed(9)
	log.rift = 1
	for k in 3:
		log.sheet_hashes.append(_seed(40 + k))
	var a := SimInput.pack(1, 0, 0, 0) + SimInput.pack(0, 64, SimInput.ATTACK, 0) + SimInput.neutral()
	var b := SimInput.pack(9, 128, 0, 0) + SimInput.neutral() + SimInput.pack(3, 3, SimInput.DODGE, 0)
	for _k in 300:
		log.add_row(a)
	for _k in 2:
		log.add_row(b)
	log.add_row(a)
	var bytes := log.to_bytes()
	_eq(bytes.size(), 44 + 96 + 13 * 4, "300 equal rows compress to two groups, plus two more groups")
	var back := Nfl.from_bytes(bytes)
	_eq(back.error, "", "parses")
	_eq(back.ticks(), 303, "ticks")
	_eq(back.rows, log.rows, "rows survive")
	_eq(back.seed, log.seed, "seed survives")
	_eq(back.rift, 1, "rift survives")
	_eq(bytes[42], Nfl.CLASS_OPEN, "the class byte is 1 (OPEN)")
	_eq(back.sheet_hashes, log.sheet_hashes, "sheet hashes survive")
	_eq(back.input_hash(), log.input_hash(), "input hash is stable")
	var changed := Nfl.from_bytes(bytes)
	changed.rows[5] = 77
	_check(changed.input_hash() != log.input_hash(), "any changed byte changes the input hash")


func _test_nfl_rejects_bad_files() -> void:
	_check(not Nfl.from_bytes(PackedByteArray([1, 2, 3])).error.is_empty(), "too short")
	var log := Nfl.new()
	log.sim_version = Sim.SIM_VERSION
	log.players = 1
	log.seed = _seed(2)
	log.sheet_hashes.append(_seed(3))
	log.add_row(SimInput.neutral())
	var bytes := log.to_bytes()
	for class_byte: int in [0, 2]:
		var other_class := bytes.duplicate()
		other_class[42] = class_byte
		_check(not Nfl.from_bytes(other_class).error.is_empty(), "class byte %d is refused" % class_byte)
	var bad_magic := bytes.duplicate()
	bad_magic[0] = 0x58
	_check(not Nfl.from_bytes(bad_magic).error.is_empty(), "bad magic")
	var bad_record := bytes.duplicate()
	bad_record[bytes.size() - 4] = 99
	_check(not Nfl.from_bytes(bad_record).error.is_empty(), "invalid move value")
	var truncated := bytes.slice(0, bytes.size() - 2)
	_check(not Nfl.from_bytes(truncated).error.is_empty(), "truncated group")


func _test_combat_formulas() -> void:
	_eq(Combat.physical(10, 14, 0, 0), 11, "10 x 114 / 100")
	_eq(Combat.physical(10, 14, 0, 100), 5, "armour 100 halves")
	_eq(Combat.physical(10, 14, 0, 500), 5, "armour is capped at 100")
	_eq(Combat.physical(7, 16, 10, 0), 8, "slashing adds cutting force")
	_eq(Combat.physical(1, 0, 0, 100), 1, "minimum 1")
	_eq(Combat.scaled_hp(3300, "warden", 1), 3300, "warden solo")
	_eq(Combat.scaled_hp(3300, "warden", 3), 8580, "warden for three")
	_eq(Combat.scaled_hp(3300, "warden", 5), 13860, "warden for five")
	_eq(Combat.scaled_hp(70, "normal", 5), 70, "normal monsters do not scale")
	_eq(Combat.scaled_hp(100, "named", 3), 180, "named for three")


func _test_content_tables() -> void:
	var rows: Array = Content.table("stats").get("stats", [])
	_eq(rows.size(), 37, "stats.json holds the 37 sub-stats")
	_eq(Content.stat_order(), C10_ORDER, "stats.json is in C10 index order")
	for k in rows.size():
		var row: Dictionary = rows[k]
		_eq(int(row.get("index", -1)), k, "stats.json index of %s" % String(row.get("code", "")))
		_check([5, 10, 20, 30].has(int(row.get("bp", 0))), "%s has a canon bp price" % String(row.get("code", "")))
		_check(["body", "mind", "spirit"].has(row.get("group", "")), "%s has a group" % String(row.get("code", "")))
	var races := Content.table("races")
	var weight := 0
	var numbers: Array[int] = []
	for id: String in races:
		var r: Dictionary = races[id]
		weight += int(r.get("weight", 0))
		numbers.append(int(r.get("number", 0)))
		var groups: Dictionary = r.get("groups", {})
		_eq(int(groups.get("body", 0)) + int(groups.get("mind", 0)) + int(groups.get("spirit", 0)), 100, "%s group weights" % id)
		_eq((r.get("looks", []) as Array).size(), 4, "%s has four looks" % id)
		for table: String in ["floors", "ceilings"]:
			for code: String in r.get(table, {}):
				_check(C10_ORDER.has(code), "%s %s names a sub-stat: %s" % [id, table, code])
		for code: String in r.get("favoured", []):
			_check(C10_ORDER.has(code), "%s favours a sub-stat: %s" % [id, code])
	_eq(weight, 100, "race weights sum to 100")
	numbers.sort()
	_eq(numbers, [1, 2, 3, 4, 5, 6] as Array[int], "race numbers follow C10")
	var classes := Content.table("classes")
	for id: String in classes:
		var c: Dictionary = classes[id]
		_check(not Content.item(String(c.get("weapon", ""))).is_empty(), "%s weapon is an item" % id)
		var start: Array = c.get("start", [])
		_check(not start.is_empty() and String((start[0] as Dictionary).get("id", "")) == String(c.get("weapon", "")), "%s starts with its weapon" % id)
		for entry: Dictionary in start:
			_check(not Content.item(String(entry.get("id", ""))).is_empty(), "%s start item %s exists" % [id, str(entry.get("id"))])
	_eq(int(Content.class_def("vanguard").get("number", 0)), 1, "vanguard is class 1")
	_eq(int(Content.class_def("ranger").get("number", 0)), 3, "ranger is class 3")


func _test_baseline_sheets() -> void:
	var bp := {}
	for row: Dictionary in Content.table("stats").get("stats", []):
		bp[String(row["code"])] = int(row["bp"])
	# Party Roles: HP, stamina, soul power, speed and light recovery of the three band I sheets.
	var want := {
		"vanguard_b1": [183, 132, 40, 72, 12],
		"striker_b1": [168, 132, 35, 77, 7],
		"ranger_b1": [159, 140, 35, 76, 13],
	}
	for id: String in TRIO:
		var sheet := Content.baseline(id)
		_eq(Sheet.check(sheet), "", "%s is a C9 sheet" % id)
		_eq(String(sheet.get("asset", "")), id, "%s asset is its key" % id)
		var total := 0
		var stats: Dictionary = sheet.get("stats", {})
		for code: String in stats:
			total += int(bp.get(code, 0)) * int(stats[code])
		_eq(total, BASE_BUDGET, "%s spends the base budget" % id)
		_eq(int(stats.get("LCK", 0)), 0, "%s has LCK 0" % id)
		var d := Delver.from_sheet(0, sheet)
		var w: Array = want[id]
		_eq(d.max_hp, w[0], "%s max HP" % id)
		_eq(d.max_stamina, w[1], "%s max stamina" % id)
		_eq(d.max_soul, w[2], "%s max soul power" % id)
		_eq(d.speed, w[3], "%s speed" % id)
		_eq(d.recovery, w[4], "%s light recovery" % id)
		_eq(d.weapon, Content.item(String(Content.class_def(d.class_id)["weapon"])), "%s weapon is its class's" % id)
		# Survives exactly three benchmark heavy hits of 52 through the real hit path, dies to the fourth.
		var sim := Sim.create({"seed": _seed(1), "rift": 0, "party": [{"slot": 0, "sheet": sheet}]})
		var hero := sim.delvers[0]
		for _k in 3:
			sim.hurt_delver(hero, 52, sim.monsters[0])
		_check(hero.alive(), "%s survives three heavy hits (%d HP left)" % [id, hero.hp])
		sim.hurt_delver(hero, 52, sim.monsters[0])
		_check(not hero.alive(), "%s dies to the fourth" % id)
	var trained := Content.baseline("ranger_b1").duplicate(true)
	trained["stats"]["BON"] = int(trained["stats"]["BON"]) + 1
	_eq(Delver.from_sheet(0, trained).max_hp, 162, "one trained BON point adds 3 HP")
	var quick := Content.baseline("striker_b1").duplicate(true)
	quick["stats"]["AGI"] = 200
	_eq(Delver.from_sheet(0, quick).speed, 93, "speed is capped at +30%")
	_eq(Delver.from_sheet(0, quick).recovery, 5, "recovery is cut by 30% at most")
	_eq(Delver.level_soul(5), 40, "levels 2 to 5 add 10 soul power each")
	_eq(Delver.level_soul(7), 100, "levels 6 and 7 add 30 each")


func _test_sheet_refusals() -> void:
	var good := _config(["striker_b1"], 3)
	_eq(Sim.config_error(good), "", "a Baseline config is accepted")
	_check(Sim.create(good) != null, "and creates a run")
	var cases := {}
	var c := good.duplicate(true)
	c["class"] = 1
	cases["an old class key in the config"] = c
	c = good.duplicate(true)
	c["party"] = [{"slot": 0, "kit": "striker"}]
	cases["an old kit member"] = c
	c = good.duplicate(true)
	c["party"][0]["kit"] = "striker"
	cases["a kit key beside the sheet"] = c
	c = good.duplicate(true)
	c["party"][0]["slot"] = 1
	cases["a party that does not start at slot 0"] = c
	c = good.duplicate(true)
	c["seed"] = PackedByteArray([1, 2, 3])
	cases["a short seed"] = c
	c = good.duplicate(true)
	c["rift"] = 999
	cases["an unknown rift"] = c
	c = good.duplicate(true)
	c["party"] = []
	cases["an empty party"] = c
	var sheet_cases := {
		"an unknown sheet key": func(s: Dictionary) -> void: s["hp"] = 200,
		"a missing sheet key": func(s: Dictionary) -> void: s.erase("zone"),
		"an unknown race": func(s: Dictionary) -> void: s["race"] = "gnome",
		"an unknown class": func(s: Dictionary) -> void: s["class"] = "paladin",
		"an unknown sub-stat": func(s: Dictionary) -> void: s["stats"]["SPD"] = 3,
		"a sub-stat of 0": func(s: Dictionary) -> void: s["stats"]["LCK"] = 0,
		"a fractional sub-stat": func(s: Dictionary) -> void: s["stats"]["STR"] = 16.5,
		"an unknown monster in firstKills": func(s: Dictionary) -> void: s["firstKills"] = ["goblin", "dragon"],
		"firstKills out of order": func(s: Dictionary) -> void: s["firstKills"] = ["razorhound", "goblin"],
		"an unknown essence": func(s: Dictionary) -> void: s["essences"][0]["id"] = "mimic",
		"a colour the essence lacks": func(s: Dictionary) -> void: s["essences"][0]["colour"] = "blue",
		"an extra key in an essence": func(s: Dictionary) -> void: s["essences"][0]["rated"] = 9,
		"essence slots out of order": func(s: Dictionary) -> void: s["essences"].reverse(),
		"an unknown item": func(s: Dictionary) -> void: s["items"].append({"id": "lantern", "count": 1}),
		"an unknown element": func(s: Dictionary) -> void: s["attuned"] = "wind",
		"an unknown zone": func(s: Dictionary) -> void: s["zone"] = "up",
		"level 0": func(s: Dictionary) -> void: s["level"] = 0,
	}
	for what: String in sheet_cases:
		c = good.duplicate(true)
		(sheet_cases[what] as Callable).call(c["party"][0]["sheet"])
		cases[what] = c
	for what: String in cases:
		var config: Dictionary = cases[what]
		_check(not Sim.config_error(config).is_empty(), "refuses %s" % what)
		_check(Sim.create(config) == null, "Sim.create returns null for %s" % what)
	var from_json := good.duplicate(true)
	from_json["party"][0]["sheet"] = JSON.parse_string(JSON.stringify(Content.baseline("striker_b1")))
	_eq(Sim.config_error(from_json), "", "a sheet parsed from JSON (whole floats) is accepted")


func _test_sheet_hash() -> void:
	var sheet := Content.baseline("striker_b1")
	var h := Content.sheet_hash(sheet, Sim.SIM_VERSION)
	_eq(h.size(), 32, "32 bytes")
	_eq(Content.sheet_hash(sheet.duplicate(true), Sim.SIM_VERSION), h, "the same sheet gives the same hash")
	_check(Content.sheet_hash(sheet, Sim.SIM_VERSION + 1) != h, "the sim version is part of the hash")
	var trained := sheet.duplicate(true)
	trained["stats"]["BON"] = int(trained["stats"]["BON"]) + 1
	_check(Content.sheet_hash(trained, Sim.SIM_VERSION) != h, "a trained point changes the hash")
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(sheet))
	var sim := Sim.create({"seed": _seed(4), "rift": 0, "party": [{"slot": 0, "sheet": parsed}]})
	_eq(sim.sheet_hashes()[0], h, "a sheet parsed from JSON hashes as the original")
	_check(Content.canonical_json(sheet).begins_with('{"asset":"striker_b1","attuned":"fire","class":"striker"'), "canonical JSON sorts keys")


func _test_determinism() -> void:
	var a := Sim.create(_config(TRIO, 7))
	var b := Sim.create(_config(TRIO, 7))
	var other := Sim.create(_config(TRIO, 8))
	_check(a.state_hash() != other.state_hash(), "a different seed gives a different state")
	var same := true
	for _t in 600:
		var row := Pilot.row(a)
		a.step(row)
		b.step(row)
		if a.state_hash() != b.state_hash():
			same = false
			break
	_check(same, "two simulations fed the same rows agree on every tick")
	_eq(a.tick, b.tick, "tick")


func _test_replay_matches_live_run() -> void:
	var ids: Array[String] = ["vanguard_b1", "striker_b1"]
	var run := _pilot_run(ids, 11)
	var sim: Sim = run[0]
	var log: Nfl = run[1]
	var res := Resim.replay(Nfl.from_bytes(log.to_bytes()), _sheets(ids))
	_check(not res.has("error"), "replays: " + str(res.get("error", "")))
	_eq(res.get("stateHash", ""), sim.state_hash().hex_encode(), "final state hash")
	_eq(res.get("ticks", -1), sim.tick, "ticks")
	_eq(res.get("outcome", ""), String(sim.result()["outcome"]), "outcome")
	_eq(res.get("inputHash", ""), log.input_hash().hex_encode(), "input hash")
	var hashes: Array = res.get("hashes", [])
	_check(hashes.size() >= sim.tick / 30, "a hash every 30 ticks")
	_eq(res.get("clearTick", -1), int(sim.result()["clearTick"]), "clearTick")
	_eq(res.get("delvers", []), sim.result()["delvers"], "C11 delvers")
	_eq(res.get("items", null), [], "C11 items")


func _test_replay_detects_tampering() -> void:
	var ids: Array[String] = ["striker_b1"]
	var run := _pilot_run(ids, 12)
	var sim: Sim = run[0]
	var log: Nfl = run[1]
	var honest := Resim.replay(log, _sheets(ids))
	# Delete the attack from one early row: a different run, so a different state.
	var forged := Nfl.from_bytes(log.to_bytes())
	for t in forged.ticks():
		if (forged.rows[t * 4 + 2] & SimInput.ATTACK) != 0:
			forged.rows[t * 4 + 2] = 0
			break
	var res := Resim.replay(forged, _sheets(ids))
	_check(res.get("stateHash", "") != sim.state_hash().hex_encode(), "a forged log does not reproduce the state")
	_check(res.get("inputHash", "") != honest.get("inputHash", ""), "a forged log has a different input hash")
	var wrong_sheet := Resim.replay(log, _sheets(["vanguard_b1"] as Array[String]))
	_check(wrong_sheet.has("error"), "a different sheet fails the sheet hash")
	var trained: Dictionary = Content.baseline("striker_b1").duplicate(true)
	trained["stats"]["BON"] = 17
	_check(Resim.replay(log, [trained]).has("error"), "one trained point fails the sheet hash")
	var wrong_count := Resim.replay(log, _sheets(["striker_b1", "ranger_b1"] as Array[String]))
	_check(wrong_count.has("error"), "a wrong number of sheets is rejected")


## Outside a sealed rift the run ends only at the timer or a wipe; clearTick is the warden's fall (C1).
func _test_run_ends() -> void:
	var run := _pilot_run(TRIO, 13)
	var sim: Sim = run[0]
	_check(sim.is_over(), "a pilot party's training run ends")
	var res := sim.result()
	_eq(String(res["outcome"]), "timeout", "the training yard ends at its timer")
	_eq(int(res["ticks"]), int(sim.rift["time_limit"]), "the end tick is the time limit")
	_check(int(res["clearTick"]) > 0 and int(res["clearTick"]) < int(res["ticks"]), "clearTick is the tick the warden (the dummy) fell")
	_eq(int(res["bossHp"]), 0, "no warden health left")
	for d: Dictionary in res["delvers"]:
		_check(bool(d["alive"]), "slot %d returns alive at the timer" % int(d["slot"]))
	var frozen := sim.state_hash()
	sim.step(SimInput.neutral_row(3))
	_eq(sim.state_hash(), frozen, "stepping after the end changes nothing")


func _test_descent_results() -> void:
	var sim := Sim.create(_config(TRIO, 14))
	var res := sim.result()
	_eq(String(res["outcome"]), "running", "a new run is running")
	_eq(res["items"], [], "no mintable items in the slice yet")
	var keys: Array = ["slot", "asset", "xpGained", "xp", "level", "firstKills", "essences", "alive", "death"]
	keys.sort()
	var entries: Array = res["delvers"]
	_eq(entries.size(), 3, "one entry per delver")
	for k in entries.size():
		var e: Dictionary = entries[k]
		var got: Array = e.keys()
		got.sort()
		_eq(got, keys, "slot %d has exactly the C11 keys" % k)
		_eq(int(e["slot"]), k, "slot order")
		_eq(String(e["asset"]), TRIO[k], "asset from the sheet")
		_eq(int(e["xpGained"]), 0, "nothing gained yet")
		_eq(int(e["xp"]), int(Content.baseline(TRIO[k])["xp"]), "xp is the sheet's")
		_eq(int(e["level"]), 2, "level is the sheet's")
		_check(bool(e["alive"]) and e["death"] == null, "standing, no death")
	# Slot 1 falls to the dummy at tick 0; the run is a wipe only when all three have fallen.
	var by: Monster = sim.monsters[0]
	var striker := sim.delvers[1]
	while striker.alive():
		sim.hurt_delver(striker, 52, by)
	var death_events := sim.events.filter(func(ev: Dictionary) -> bool: return ev["type"] == "death")
	_eq(death_events.size(), 1, "one death event")
	_eq(death_events[0].get("cause", ""), "training_dummy", "the death event names its cause")
	var fallen: Dictionary = sim.result()["delvers"][1]
	_check(not bool(fallen["alive"]), "the fallen delver is not alive")
	_eq(fallen["death"], {"tick": 0, "cause": "training_dummy"}, "death records tick and cause")
	sim.step(SimInput.neutral_row(3))
	_check(not sim.is_over(), "two standing delvers keep the run going")
	for slot: int in [0, 2]:
		while sim.delvers[slot].alive():
			sim.hurt_delver(sim.delvers[slot], 52, by)
	sim.step(SimInput.neutral_row(3))
	_check(sim.is_over(), "the last fall ends the run")
	_eq(String(sim.result()["outcome"]), "wipe", "a wipe")
	_eq(int(sim.result()["deaths"]), 3, "three deaths")
	var h := sim.state_hash()
	var twin := Sim.create(_config(TRIO, 14))
	while twin.delvers[1].alive():
		twin.hurt_delver(twin.delvers[1], 52, twin.monsters[0])
	_check(twin.state_hash() != Sim.create(_config(TRIO, 14)).state_hash(), "a death is in the state hash")
	_check(h.size() == 32, "hashes")


## A sealed rift: clear on the warden's fall, a 900-tick spoils window in which no monster acts,
## the end when it closes; the time limit first is an enrage (C1). Uses test rifts added to the table.
func _test_sealed_rift_ends() -> void:
	var rifts := Content.table("rifts")
	rifts["test_sealed"] = {
		"number": 901, "name": "Test", "kind": "sealed", "floor": 0, "band": 1, "time_limit": 3000,
		"arena": {"w": 480, "h": 288}, "starts": [{"x": 200, "y": 144}],
		"monsters": [
			{"kind": "goblin", "x": 240, "y": 144, "role": "warden"},
			{"kind": "goblin", "x": 460, "y": 20, "role": "normal"},
		],
	}
	rifts["test_enrage"] = {
		"number": 902, "name": "Test", "kind": "sealed", "floor": 0, "band": 1, "time_limit": 60,
		"arena": {"w": 480, "h": 288}, "starts": [{"x": 20, "y": 20}],
		"monsters": [{"kind": "training_dummy", "x": 460, "y": 260, "role": "warden"}],
	}
	var sim := Sim.create({"seed": _seed(15), "rift": 901, "party": _party(["vanguard_b1"] as Array[String])})
	var warden: Monster = sim.monsters[0]
	var add: Monster = sim.monsters[1]
	var spoils_events := 0
	while warden.alive() and sim.tick < 3000:
		# Attack the warden only, so the add is still standing when the window opens.
		var d := sim.delvers[0]
		var aim := Geo.heading(d.x, d.y, warden.x, warden.y)
		var near := Geo.dist2_px(d.x, d.y, warden.x, warden.y) <= 20 * 20
		sim.step(SimInput.pack(0 if near else Geo.move_for(aim), aim, SimInput.ATTACK if near else 0, 0))
		spoils_events += sim.events.filter(func(ev: Dictionary) -> bool: return ev["type"] == "spoils").size()
	_check(not warden.alive(), "the pilot fells the warden")
	var res := sim.result()
	_eq(String(res["outcome"]), "clear", "the outcome is clear at once")
	_eq(int(res["clearTick"]), sim.tick, "clearTick is the warden's fall")
	_eq(spoils_events, 1, "a spoils event opens the window")
	_check(not sim.is_over(), "the run goes on through the spoils window")
	_check(add.alive(), "the add still stands")
	var add_at := [add.x, add.y, add.state, add.state_ticks]
	var clear_tick := sim.tick
	while not sim.is_over() and sim.tick < clear_tick + 2000:
		sim.step(SimInput.neutral())
	_eq([add.x, add.y, add.state, add.state_ticks], add_at, "no monster acts in the spoils window")
	_eq(sim.tick, clear_tick + Sim.SPOILS_TICKS, "the run ends when the window closes")
	res = sim.result()
	_eq(int(res["ticks"]), clear_tick + Sim.SPOILS_TICKS, "ticks is the end tick")
	_eq(int(res["clearTick"]), clear_tick, "clearTick stays the warden's fall")
	_check(bool(res["delvers"][0]["alive"]), "the delver walks out")
	var slow := Sim.create({"seed": _seed(16), "rift": 902, "party": _party(["ranger_b1"] as Array[String])})
	while not slow.is_over() and slow.tick < 200:
		slow.step(SimInput.neutral())
	_eq(String(slow.result()["outcome"]), "enrage", "the time limit in a sealed rift is an enrage")
	_eq(int(slow.result()["ticks"]), 60, "it ends on the limit")
	_eq(int(slow.result()["clearTick"]), 0, "an enrage has clearTick 0")
	rifts.erase("test_sealed")
	rifts.erase("test_enrage")


## A run in a flat test arena: the delvers of `ids` at `starts`, the monsters of `spawns`.
static func _arena(ids: Array[String], starts: Array, spawns: Array) -> Sim:
	var rifts := Content.table("rifts")
	rifts["test_arena"] = {
		"number": 990, "name": "Test", "kind": "training", "floor": 0, "band": 0, "time_limit": 100000,
		"arena": {"w": 480, "h": 288}, "starts": starts, "monsters": spawns,
	}
	var sim := Sim.create({"seed": _seed(30), "rift": 990, "party": _party(ids)})
	rifts.erase("test_arena")
	return sim


static func _dummy(x: int, y: int, role: String = "normal") -> Dictionary:
	return {"kind": "training_dummy", "x": x, "y": y, "role": role}


static func _press(sim: Sim, low: int, aim: int = 0, move: int = 0) -> void:
	sim.step(SimInput.pack(move, aim, low, 0))


static func _count(sim: Sim, type: String) -> int:
	return sim.events.filter(func(ev: Dictionary) -> bool: return ev["type"] == type).size()


## The canon table of section 5, as classes.json carries it.
func _test_class_table() -> void:
	var want := {
		"vanguard": [1, 1, "axe_shield", "guard", "shield_bash", "stamina", 15, 300],
		"striker": [2, 1, "twin_blades", "rear_arc", "sidestep", "stamina", 20, 240],
		"ranger": [3, 1, "bow", "steady_aim", "pinning_shot", "stamina", 15, 300],
		"mender": [4, 0, "hammer", "lampbearer", "mend", "soul", 20, 600],
		"caster": [5, 0, "focus", "attuned", "spark", "soul", 10, 90],
	}
	for id: String in want:
		var c := Content.class_def(id)
		var w: Array = want[id]
		var active: Dictionary = c.get("active", {})
		_eq([int(c["number"]), int(c["slice"]), String(c["weapon"]), String(c["passive"]["id"]), String(active["id"]),
				String(active["resource"]), int(active["cost"]), int(active["cooldown"])], w, "%s row" % id)
		_check((c["families"] as Array).has(String(Content.item(String(c["weapon"]))["family"])), "%s weapon is of its families" % id)
	_eq(Content.class_def("striker")["families"], ["twin_blades", "spear"], "the Striker's families")
	_eq(int(Content.class_def("vanguard")["passive"]["damage_pct"]), 50, "Guard halves")
	_eq(int(Content.class_def("vanguard")["passive"]["stamina"]), 10, "Guard costs 10 a block")
	_eq(int(Content.class_def("vanguard")["passive"]["threat_mult"]), 3, "Guard x3 threat")
	_eq(int(Content.class_def("striker")["passive"]["damage_pct"]), 125, "Rear Arc 125%")
	_eq([int(Content.class_def("ranger")["passive"]["range"]), int(Content.class_def("ranger")["passive"]["damage_pct"])], [96, 115], "Steady Aim 115% beyond 96 px")
	# Weapons: canon base, timing and reach (Equipment Tiers, Controls and Feel).
	var weapons := {"axe_shield": [10, 6, 3, 12, 28, 1], "twin_blades": [7, 4, 2, 8, 22, 0], "bow": [10, 8, 1, 14, 160, 0]}
	for id: String in weapons:
		var it := Content.item(id)
		_eq([int(it["base"]), int(it["windup"]), int(it["active"]), int(it["recovery"]), int(it["range"]), int(it["guard"])], weapons[id], "%s numbers" % id)
	_eq(int(Content.item("bow")["speed"]), 8, "arrows fly 8 px a tick")
	# A slice-0 class is data only: its R does nothing.
	var mender := Content.baseline("ranger_b1").duplicate(true)
	mender["class"] = "mender"
	mender["items"] = [{"id": "hammer", "count": 1}]
	var sim := Sim.create({"seed": _seed(31), "rift": 0, "party": [{"slot": 0, "sheet": mender}]})
	var soul := sim.delvers[0].soul
	_press(sim, Delver.ACTIVE_KEY)
	_eq(_count(sim, "active"), 0, "the Mender's R does nothing in the slice")
	_eq(sim.delvers[0].soul, soul, "and costs nothing")


func _test_weapon_timing() -> void:
	var sim := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var starts: Array[int] = []
	var strikes: Array[int] = []
	for k in 45:
		_press(sim, SimInput.ATTACK)
		if _count(sim, "attack_start") > 0:
			starts.append(k)
		if _count(sim, "attack_strike") > 0:
			strikes.append(k)
	_eq(starts, [0, 21, 42] as Array[int], "an axe swing takes 6 + 3 + 12 = 21 ticks")
	_eq(strikes, [6, 27] as Array[int], "it lands 6 ticks after it starts")
	var bow := _arena(["ranger_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(180, 100)])
	_press(bow, SimInput.ATTACK)
	for _k in 8:
		_press(bow, 0)
	_eq(bow.projectiles.size(), 1, "the bow looses an arrow on its active tick")
	var x0 := bow.projectiles[0].x
	_press(bow, 0)
	_eq(bow.projectiles[0].x - x0, 8 << 16, "it flies 8 px a tick")
	var hp := bow.monsters[0].hp
	for _k in 20:
		_press(bow, 0)
	_eq(bow.monsters[0].hp, hp - 11, "and hits for 10 x 114 / 100 = 11")
	_eq(bow.projectiles.size(), 0, "then it is gone")


func _test_guard() -> void:
	var sim := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(140, 100)])
	var d := sim.delvers[0]
	var m := sim.monsters[0]
	_press(sim, SimInput.HEAVY_GUARD)
	_check(not d.guarding, "Guard is not up on the first tick")
	_press(sim, SimInput.HEAVY_GUARD)
	_check(d.guarding, "Guard is raised after 2 ticks")
	var stamina := d.stamina()
	sim.hurt_delver(d, 52, m)
	_eq(d.hp, 183 - 24, "a frontal heavy of 52 lands as 49 after PR and is halved to 24")
	_eq(d.stamina(), stamina - 10, "a block costs 10 stamina")
	_press(sim, SimInput.HEAVY_GUARD, 128)
	sim.hurt_delver(d, 52, m)
	_eq(d.hp, 183 - 24 - 49, "a hit from behind the shield is not halved")
	m.threat[0] = 10
	_eq(Ai.counted_threat(sim, m, 0), 30, "threat counts x3 while Guard is raised")
	_eq(m.threat[0], 10, "the stored number does not change")
	d.stamina30 = 50 * 30
	for _k in 60:
		_press(sim, SimInput.HEAVY_GUARD)
	_eq(d.stamina(), 50, "no stamina returns while Guard is raised")
	# Lowering: 4 ticks in which nothing else starts; threat lingers x3 for 45 ticks.
	var started := -1
	for k in 8:
		_press(sim, SimInput.ATTACK)
		if started < 0 and d.state == Delver.ST_WINDUP:
			started = k
	_eq(started, 4, "an attack starts only after the 4 lowering ticks")
	var sim2 := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(140, 100)])
	var d2 := sim2.delvers[0]
	var m2 := sim2.monsters[0]
	m2.threat[0] = 10
	for _k in 3:
		_press(sim2, SimInput.HEAVY_GUARD)
	_press(sim2, 0)
	_check(not d2.guarding, "Guard is down once released")
	for _k in 44:
		_press(sim2, 0)
	_eq(Ai.counted_threat(sim2, m2, 0), 30, "threat still counts x3 44 ticks after lowering")
	_press(sim2, 0)
	_eq(Ai.counted_threat(sim2, m2, 0), 10, "and x1 after 45")
	var striker := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(140, 100)])
	for _k in 3:
		_press(striker, SimInput.HEAVY_GUARD)
	_check(not striker.delvers[0].guarding, "only a shield gives Guard")


func _test_shield_bash() -> void:
	var sim := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}],
			[_dummy(120, 100), _dummy(110, 115), _dummy(130, 100)])
	var d := sim.delvers[0]
	_press(sim, Delver.ACTIVE_KEY)
	_eq(_count(sim, "active"), 1, "R uses Shield Bash")
	_eq(d.stamina(), 132 - 15, "it costs 15 stamina")
	_eq(d.active_cd, 300, "and waits 300 ticks")
	_eq(sim.monsters[0].hp, 300 - 11, "100% weapon damage, 10 x 113 / 100 = 11, to a monster 20 px ahead")
	_eq(sim.monsters[1].hp, 300, "nothing outside the 90 degree cone (56 degrees off the aim)")
	_eq(sim.monsters[2].hp, 300, "nothing beyond 24 px")
	_press(sim, 0)
	_press(sim, Delver.ACTIVE_KEY)
	_eq(_count(sim, "active"), 0, "refused while cooling down")
	_eq(d.active_cd, 298, "the cooldown counts one a tick")
	# The interrupt: a normal monster's telegraph is cancelled, a warden's is not.
	var spawns := [
		{"kind": "goblin", "x": 118, "y": 96, "role": "normal"},
		{"kind": "goblin", "x": 118, "y": 104, "role": "warden"},
	]
	var bash := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], spawns)
	for m in bash.monsters:
		m.state = Monster.ST_WINDUP
		m.state_ticks = 5
		m.target = 0
	_press(bash, Delver.ACTIVE_KEY)
	_eq(_count(bash, "interrupt"), 1, "one interrupt")
	_eq(bash.monsters[0].state, Monster.ST_RECOVER, "the normal Goblin's telegraph is interrupted")
	_eq(bash.monsters[1].state, Monster.ST_WINDUP, "the warden's is not")
	_check(bash.telegraphs.size() == 1 and int(bash.telegraphs[0]["monster"]) == bash.monsters[1].id, "only the warden still telegraphs")


func _test_sidestep() -> void:
	var sim := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var d := sim.delvers[0]
	_press(sim, Delver.ACTIVE_KEY)
	_eq(d.state, Delver.ST_SIDESTEP, "R starts Sidestep")
	_eq(d.stamina(), 132 - 20, "it costs 20 stamina")
	_eq(d.active_cd, 240, "and waits 240 ticks")
	var immune: Array[int] = []
	for k in range(1, 13):
		_press(sim, 0)
		if d.immune():
			immune.append(k)
	_eq(immune, [1, 2, 3, 4, 5, 6, 7, 8] as Array[int], "immune on ticks 1 to 8")
	_eq(d.x, 140 << 16, "a 40 px dash")
	_eq(d.state, Delver.ST_IDLE, "over 12 ticks")
	var v := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	_press(v, Delver.ACTIVE_KEY)
	_check(v.delvers[0].state != Delver.ST_SIDESTEP, "Sidestep is the Striker's alone")


func _test_pinning_shot() -> void:
	var sim := _arena(["ranger_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(150, 100)])
	var d := sim.delvers[0]
	var m := sim.monsters[0]
	_press(sim, Delver.ACTIVE_KEY)
	_eq(_count(sim, "active"), 1, "R looses Pinning Shot")
	_eq(d.stamina(), 140 - 15, "it costs 15 stamina")
	_eq(d.active_cd, 300, "and waits 300 ticks")
	var rooted := 0
	for _k in 20:
		_press(sim, 0)
		var ev := sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "status")
		if not ev.is_empty():
			_eq([String(ev[0]["status"]), int(ev[0]["ticks"])], ["root", 45], "the arrow roots for 45")
			rooted = 1
			break
	_eq(m.hp, 300 - 13, "one arrow for 120%: 12 x 114 / 100 = 13")
	while m.root_ticks > 0 and rooted < 100:
		_press(sim, 0)
		rooted += 1
	_eq(rooted, 45, "the monster is rooted on exactly 45 of its ticks")
	_check(not m.root(45), "and cannot root again for 90 ticks")
	var boss := _arena(["ranger_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(150, 100, "warden")])
	_press(boss, Delver.ACTIVE_KEY)
	for _k in 10:
		_press(boss, 0)
	_eq(boss.monsters[0].root_ticks, 0, "a warden is not rooted")
	_check(boss.monsters[0].numb_ticks > 0 and boss.monsters[0].numb_ticks <= 45, "it is Numbed instead")
	var goblin := Monster.spawn(99, "goblin", 0, 0, 1, "warden")
	goblin.numb(45)
	_eq(goblin.move_speed(), 60 * 90 / 100, "a warden takes Numb at half strength")
	var normal := Monster.spawn(98, "goblin", 0, 0, 1, "normal")
	normal.numb(45)
	_eq(normal.move_speed(), 60 * 80 / 100, "Numb is -20% move speed")


func _test_rear_arc() -> void:
	# The dummy faces east (aim 0). West of it is its rear half.
	var behind := _arena(["striker_b1"] as Array[String], [{"x": 70, "y": 100}], [_dummy(80, 100)])
	_press(behind, SimInput.ATTACK, 0)
	for _k in 6:
		_press(behind, 0, 0)
	_eq(behind.monsters[0].hp, 300 - 10, "from behind: 8 x 125 / 100 = 10")
	var front := _arena(["striker_b1"] as Array[String], [{"x": 90, "y": 100}], [_dummy(80, 100)])
	_press(front, SimInput.ATTACK, 128)
	for _k in 6:
		_press(front, 0, 128)
	_eq(front.monsters[0].hp, 300 - 8, "from the front: 7 x 126 / 100 = 8")
	var vanguard := _arena(["vanguard_b1"] as Array[String], [{"x": 70, "y": 100}], [_dummy(80, 100)])
	_press(vanguard, SimInput.ATTACK, 0)
	for _k in 8:
		_press(vanguard, 0, 0)
	_eq(vanguard.monsters[0].hp, 300 - 11, "no rear bonus for another class")


func _test_steady_aim() -> void:
	var far := _arena(["ranger_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(230, 100)])
	var near := _arena(["ranger_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(180, 100)])
	for s: Sim in [far, near]:
		_press(s, SimInput.ATTACK)
		for _k in 30:
			_press(s, 0)
	_eq(far.monsters[0].hp, 300 - 12, "beyond 96 px: 11 x 115 / 100 = 12")
	_eq(near.monsters[0].hp, 300 - 11, "within 96 px: 11")


func _test_winded_refuses() -> void:
	var sim := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var d := sim.delvers[0]
	d.stamina30 = 13 * 30
	_press(sim, 0)
	_check(d.winded, "under 10% of 132 stamina is exhausted")
	_press(sim, Delver.ACTIVE_KEY)
	_eq(_count(sim, "active"), 0, "no class active while exhausted")
	_press(sim, 0)
	_press(sim, SimInput.DODGE)
	_eq(d.state, Delver.ST_IDLE, "no roll while exhausted")
	var x0 := d.x
	_press(sim, 0, 0, 1)
	_eq(d.x - x0, ((d.speed / 2) << 16) / Fx.TICKS, "half speed while exhausted")
	d.stamina30 = 32 * 30
	_press(sim, 0)
	_check(d.winded, "still exhausted below 25%")
	d.stamina30 = 33 * 30
	_press(sim, 0)
	_check(not d.winded, "recovered at 25% (33 of 132)")


## A fresh level-1 character from a Baseline: no XP, no first kills, no essences.
static func _fresh(id: String) -> Dictionary:
	var s := Content.baseline(id).duplicate(true)
	s["level"] = 1
	s["xp"] = 0
	s["firstKills"] = []
	s["essences"] = []
	return s


static func _arena_sheets(sheets: Array, starts: Array, spawns: Array) -> Sim:
	var rifts := Content.table("rifts")
	rifts["test_arena"] = {
		"number": 990, "name": "Test", "kind": "training", "floor": 1, "band": 1, "time_limit": 100000,
		"arena": {"w": 480, "h": 288}, "starts": starts, "monsters": spawns,
	}
	var party: Array = []
	for slot in sheets.size():
		party.append({"slot": slot, "sheet": sheets[slot]})
	var sim := Sim.create({"seed": _seed(32), "rift": 990, "party": party})
	rifts.erase("test_arena")
	return sim


## Fells `m` with one blow from `slot`; the events list then holds only what that kill caused.
static func _kill(sim: Sim, slot: int, m: Monster) -> void:
	sim.events.clear()
	m.hp = 1
	sim._hit_monster(sim.delvers[slot], m, 100)


func _test_first_kills_and_levels() -> void:
	var cave := [
		{"kind": "goblin", "x": 120, "y": 100, "role": "normal"},
		{"kind": "goblin_slinger", "x": 120, "y": 110, "role": "normal"},
		{"kind": "razorhound", "x": 120, "y": 120, "role": "normal"},
		{"kind": "goblin", "x": 120, "y": 130, "role": "normal"},
	]
	var sim := _arena_sheets([_fresh("striker_b1")], [{"x": 100, "y": 100}], cave)
	var d := sim.delvers[0]
	var soul := d.soul
	d.hp -= 20
	_kill(sim, 0, sim.monsters[0])
	_eq([d.xp, d.level], [1, 1], "the first Goblin pays 1")
	_eq(_count(sim, "first_kill"), 1, "a first_kill event")
	_eq(sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "xp")[0]["why"], "first_kill", "xp says why")
	_kill(sim, 0, sim.monsters[1])
	_eq([d.xp, d.level], [2, 1], "the first Slinger pays 1")
	_kill(sim, 0, sim.monsters[2])
	_eq([d.xp, d.level], [3, 2], "the third first kill gives 3 XP and level 2")
	var lv := sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "level")
	_check(lv.size() == 1 and int(lv[0]["level"]) == 2 and int(lv[0]["tick"]) == sim.tick, "level 2 lands on the tick of the third kill")
	_eq(d.max_soul, 20 + 5 + 10, "level 2 adds 10 max soul power")
	_eq(d.soul, soul + 10, "and its soul power at once")
	_eq(d.hp, 168 - 20, "health is not refilled")
	_kill(sim, 0, sim.monsters[3])
	_eq(d.xp, 3, "a second Goblin pays nothing")
	_eq(_count(sim, "first_kill"), 0, "and is no first kill")
	var res: Dictionary = sim.result()["delvers"][0]
	_eq(res["firstKills"], ["goblin", "goblin_slinger", "razorhound"], "C11 lists the first kills in monster-number order")
	_eq([int(res["xpGained"]), int(res["xp"]), int(res["level"])], [3, 3, 2], "C11 XP and level")
	# A type already in the sheet pays nothing.
	var vet := _arena_sheets([Content.baseline("striker_b1").duplicate(true)], [{"x": 100, "y": 100}], cave)
	_kill(vet, 0, vet.monsters[0])
	_eq(vet.delvers[0].xp, 3, "a monster already in the sheet's firstKills pays nothing")
	# Presence: within 240 px shares, 241 px does not; the killing blow does not matter.
	var party := _arena_sheets([_fresh("vanguard_b1"), _fresh("ranger_b1"), _fresh("striker_b1")],
			[{"x": 100, "y": 100}, {"x": 340, "y": 100}, {"x": 341, "y": 100}],
			[{"kind": "goblin", "x": 100, "y": 100, "role": "normal"}])
	_kill(party, 0, party.monsters[0])
	_eq([party.delvers[0].xp, party.delvers[1].xp, party.delvers[2].xp], [1, 1, 0], "240 px earns it, 241 px does not")
	# The Rimehollow: the Yeti (grade 7) pays 3 and Hoarfang, a warden, 3 on every kill.
	var rift := [
		{"kind": "yeti", "x": 120, "y": 100, "role": "normal"},
		{"kind": "hoarfang", "x": 120, "y": 120, "role": "warden"},
		{"kind": "hoarfang", "x": 120, "y": 140, "role": "warden"},
	]
	var lvl2 := _arena_sheets([Content.baseline("ranger_b1").duplicate(true)], [{"x": 100, "y": 100}], rift)
	var r := lvl2.delvers[0]
	_kill(lvl2, 0, lvl2.monsters[0])
	_eq(r.xp, 6, "the first Yeti pays 3")
	_kill(lvl2, 0, lvl2.monsters[1])
	_eq([r.xp, r.level], [9, 3], "the Yeti and Hoarfang take a level-2 delver to 9 XP and level 3")
	_eq(lvl2.events.filter(func(e: Dictionary) -> bool: return e["type"] == "xp")[0]["why"], "warden", "a warden's XP says warden")
	_kill(lvl2, 0, lvl2.monsters[2])
	_eq(r.xp, 12, "a warden pays again on every kill")
	_eq(lvl2.result()["delvers"][0]["firstKills"], ["yeti"], "a warden is not a first kill")
	_eq(Delver.level_for(549), 9, "549 XP is level 9")
	_eq(Delver.level_for(100000), 10, "the cap is 10")


## Steps the run with every delver standing still.
static func _wait(sim: Sim, ticks: int) -> void:
	for _k in ticks:
		sim.step(SimInput.neutral_row(sim.delvers.size()))


## Puts the delver on the orb, then steps once.
static func _touch(sim: Sim, slot: int, o: Orb) -> void:
	sim.delvers[slot].x = o.x
	sim.delvers[slot].y = o.y
	_wait(sim, 1)


func _test_first_lesson_orbs() -> void:
	var cave := [
		{"kind": "goblin", "x": 140, "y": 60, "role": "normal"},
		{"kind": "goblin_slinger", "x": 200, "y": 60, "role": "normal"},
		{"kind": "razorhound", "x": 260, "y": 60, "role": "normal"},
		{"kind": "goblin", "x": 320, "y": 60, "role": "normal"},
	]
	var sim := _arena_sheets([_fresh("striker_b1"), _fresh("ranger_b1")], [{"x": 100, "y": 200}, {"x": 120, "y": 200}], cave)
	var d := sim.delvers[0]
	var orb_events := 0
	for k in 4:
		_kill(sim, 0, sim.monsters[k])
		var evs := sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "orb")
		orb_events += evs.size()
		for e: Dictionary in evs:
			_check(int(e["owner"]) in [0, 1], "a first-lesson orb is owned")
	_eq(orb_events, 6, "three orbs for each of the two delvers: one per grade-9 type, none for the second Goblin")
	var mine := sim.orbs_for(0)
	var theirs := sim.orbs_for(1)
	_eq(mine.size(), 3, "slot 0 sees its three orbs")
	_eq(theirs.size(), 3, "slot 1 sees its own three")
	for o in mine:
		_check(not theirs.has(o), "and never the other's")
	var essences: Array[String] = []
	for o in mine:
		essences.append(o.essence)
	_eq(essences, ["goblin", "goblin_slinger", "razorhound"] as Array[String], "one orb per type, in drop order")
	_eq(mine[0].ticks_left, Orb.LIFETIME, "an orb lasts 1,800 ticks")
	# Slot 1 stands on slot 0's Goblin orb: it is not theirs to take.
	_touch(sim, 1, mine[0])
	_check(mine[0].alive, "another delver cannot take an owned orb")
	# Absorption by touch: the first free slot; a full slot lets the next orb pass.
	sim.delvers[1].x = 100 << 16
	_eq(d.level, 2, "three first kills made level 2")
	var lvl1 := _arena_sheets([_fresh("striker_b1")], [{"x": 100, "y": 200}], cave.slice(0, 3))
	var hero := lvl1.delvers[0]
	_kill(lvl1, 0, lvl1.monsters[0])
	var goblin_orb := lvl1.orbs_for(0)[0]
	_touch(lvl1, 0, goblin_orb)
	var absorbs := lvl1.events.filter(func(e: Dictionary) -> bool: return e["type"] == "absorb")
	_eq(absorbs.size(), 1, "touching its orb absorbs it")
	_eq([String(absorbs[0]["essence"]), String(absorbs[0]["colour"]), int(absorbs[0]["index"])], ["goblin", "green", 0], "into slot 0, green")
	_kill(lvl1, 0, lvl1.monsters[1])
	var slinger_orb := lvl1.orbs_for(0)[0]
	_touch(lvl1, 0, slinger_orb)
	_check(slinger_orb.alive and hero.level == 1, "at level 1 the second orb passes through")
	_kill(lvl1, 0, lvl1.monsters[2])
	_eq(hero.level, 2, "the third first kill opens a second slot")
	_touch(lvl1, 0, slinger_orb)
	_check(not slinger_orb.alive, "now the Slinger orb is absorbed")
	var hound_orb := lvl1.orbs_for(0)[0]
	_touch(lvl1, 0, hound_orb)
	_check(hound_orb.alive, "with both slots full the Razorhound orb passes")
	var res: Dictionary = lvl1.result()["delvers"][0]
	_eq(res["essences"], [
		{"slot": 0, "id": "goblin", "colour": "green", "grade": 9},
		{"slot": 1, "id": "goblin_slinger", "colour": "grey", "grade": 9},
	], "each absorbed essence is in C11 with its slot and colour")
	var left := hound_orb.ticks_left
	_wait(lvl1, left - 1)
	_check(hound_orb.alive, "the orb is still there on its last tick")
	_wait(lvl1, 1)
	_check(not hound_orb.alive and not lvl1.orbs.has(hound_orb), "and lapses after 1,800 ticks")
	_check(not lvl1.is_over(), "the run was still going")


func _test_orb_blocking() -> void:
	# A level-3 Striker holding Razorhound and Goblin: a Goblin orb shares Numbing Edge.
	var s := Content.baseline("striker_b1").duplicate(true)
	s["level"] = 3
	s["xp"] = 9
	var sim := _arena_sheets([s], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var d := sim.delvers[0]
	_eq(sim.free_slot(d), 2, "slots 0 and 1 are filled by the sheet, 2 is free")
	var dup := Orb.drop(900, "goblin", "green", -1, 100 << 16, 100 << 16)
	sim.orbs.append(dup)
	_wait(sim, 1)
	_check(dup.alive, "an orb sharing a skill passes through")
	var yeti := Orb.drop(901, "yeti", "white", -1, 100 << 16, 100 << 16)
	sim.orbs.append(yeti)
	_wait(sim, 1)
	_check(not yeti.alive, "a new essence fills the free slot")
	_eq(d.absorbed[0]["slot"], 2, "slot 2")
	_eq(Sim._skills("hoarfang", "rainbow"), ["tyrants_hide", "winter_howl", "glacier_charge"] as Array[String], "a rainbow orb grants every active")


func _test_essence_drops() -> void:
	# A veteran (all three cave types in its sheet) kills 400 Goblins: no first lesson, one
	# 0.5% roll on the loot stream per kill.
	var spawns: Array = []
	for k in 400:
		spawns.append({"kind": "goblin", "x": 20 + (k % 20) * 20, "y": 20 + (k / 20) * 12, "role": "normal"})
	var sim := _arena_sheets([Content.baseline("striker_b1").duplicate(true)], [{"x": 460, "y": 270}], spawns)
	var replica := Rng.stream(_seed(32), Rng.STREAM_LOOT)
	var expected := 0
	for m in sim.monsters:
		_kill(sim, 0, m)
		if replica.chance_bp(50):
			expected += 1
	_eq(sim.orbs.size(), expected, "one 0.5%% roll per kill on the loot stream (%d drops)" % expected)
	for o in sim.orbs:
		_eq(o.owner, -1, "a normal drop outside a rift is anyone's")
	# Inside a sealed rift: ten times likelier, owned by the killing blow and held until the
	# warden falls, then set down beside the owner.
	var rifts := Content.table("rifts")
	var yetis: Array = [{"kind": "training_dummy", "x": 440, "y": 270, "role": "warden"}]
	for k in 100:
		yetis.append({"kind": "yeti", "x": 20 + (k % 20) * 20, "y": 20 + (k / 20) * 20, "role": "normal"})
	rifts["test_sealed_drops"] = {
		"number": 903, "name": "Test", "kind": "sealed", "floor": 1, "band": 1, "time_limit": 100000,
		"arena": {"w": 480, "h": 288}, "starts": [{"x": 300, "y": 200}], "monsters": yetis,
	}
	var rift := Sim.create({"seed": _seed(33), "rift": 903, "party": _party(["ranger_b1"] as Array[String])})
	rifts.erase("test_sealed_drops")
	var rift_replica := Rng.stream(_seed(33), Rng.STREAM_LOOT)
	var rift_expected := 0
	for k in range(1, rift.monsters.size()):
		_kill(rift, 0, rift.monsters[k])
		if rift_replica.chance_bp(500):
			rift_expected += 1
	_eq(rift.orbs.size(), rift_expected, "5%% a Yeti inside a rift (%d drops)" % rift_expected)
	_check(rift_expected > 0, "the seed gives at least one drop to check")
	for o in rift.orbs:
		_check(o.owner == 0 and o.held, "held for the killing blow")
	_eq(rift.orbs_for(0).size(), 0, "nothing is on the ground before the warden falls")
	_kill(rift, 0, rift.monsters[0])
	_wait(rift, 1)
	_eq(rift.orbs_for(0).size(), rift_expected, "the spoils window sets them down")
	var d := rift.delvers[0]
	for o in rift.orbs:
		_check(o.x == d.x + (Sim.SPOILS_OFFSET_PX << 16) and o.y == d.y, "beside their owner")


func _test_dodge_and_stamina() -> void:
	var sim := Sim.create(_config(["striker_b1"] as Array[String], 5))
	var d := sim.delvers[0]
	var full := d.stamina()
	sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
	_eq(d.state, Delver.ST_DODGE, "dodge starts on the press")
	_eq(d.stamina(), full - Delver.DODGE_COST, "dodge costs stamina")
	var x0 := d.x
	sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
	_check(d.immune(), "immune early in the roll")
	_check(d.x > x0, "the roll moves the delver")
	for _t in Delver.DODGE_TICKS:
		sim.step(SimInput.pack(0, 0, SimInput.DODGE, 0))
	_eq(d.state, Delver.ST_IDLE, "the roll ends; a held button does not roll again")
	for _t in 200:
		sim.step(SimInput.neutral())
	_eq(d.stamina(), full, "stamina regenerates when idle")


## Pilot.decide returns valid C2 records, dodges away from a telegraph at patience 0,
## and never dodges when told not to.
func _test_pilot_decide() -> void:
	# A rift built for this test: a single goblin (the only telegraphing monster) spawns
	# within reach of the delver, so a telegraph fires in the first handful of ticks.
	Content.table("rifts")["test_pilot_telegraph"] = {
		"number": 911, "name": "Pilot Telegraph", "kind": "sealed", "floor": 0, "band": 1,
		"time_limit": 600, "arena": {"w": 160, "h": 160},
		"starts": [{"x": 80, "y": 80}],
		"monsters": [{"kind": "goblin", "x": 100, "y": 80, "role": "warden"}],
	}
	# Valid C2 records for every slot.
	var sim := Sim.create(_config(TRIO, 31))
	for d in sim.delvers:
		var rec := Pilot.decide(sim, d.slot, 0)
		_eq(rec.size(), SimInput.SIZE, "record size for slot %d" % d.slot)
		_check(SimInput.valid(rec, 0), "record for slot %d is a valid C2" % d.slot)
	# No telegraphs on tick 0 of the training rift: decide matches record.
	var twin := Sim.create(_config(TRIO, 31))
	for d in twin.delvers:
		_eq(Pilot.decide(twin, d.slot, 0), Pilot.record(twin, d.slot), "no telegraph -> same as record (slot %d)" % d.slot)
	# A goblin within reach produces a telegraph the pilot either flees or endures.
	var flawless := Sim.create({"seed": _seed(32), "rift": 911, "party": _party(["vanguard_b1"] as Array[String])})
	var brave := Sim.create({"seed": _seed(32), "rift": 911, "party": _party(["vanguard_b1"] as Array[String])})
	var dodged_flawless := false
	var dodged_brave := false
	for _t in 120:
		var row_a := PackedByteArray()
		row_a.append_array(Pilot.decide(flawless, 0, 0))
		var row_b := PackedByteArray()
		row_b.append_array(Pilot.decide(brave, 0, Pilot.NEVER_DODGES))
		if (row_a[2] & SimInput.DODGE) != 0:
			dodged_flawless = true
		if (row_b[2] & SimInput.DODGE) != 0:
			dodged_brave = true
		flawless.step(row_a)
		brave.step(row_b)
	_check(dodged_flawless, "the flawless pilot dodges a telegraph that threatens it")
	_check(not dodged_brave, "the never-dodges pilot never dodges")
	# Having dodged, the flawless pilot takes fewer hits than the never-dodges pilot.
	_check(flawless.delvers[0].hp >= brave.delvers[0].hp, "the flawless pilot ends with at least as much HP as the never-dodges pilot (%d vs %d)" % [flawless.delvers[0].hp, brave.delvers[0].hp])
	# A Vanguard with the active ready and a monster in the Shield Bash cone presses R.
	# Cooldown starts at 0 so the first in-reach tick qualifies.
	Content.table("rifts")["test_pilot_bash"] = {
		"number": 912, "name": "Pilot Bash", "kind": "sealed", "floor": 0, "band": 1,
		"time_limit": 600, "arena": {"w": 160, "h": 160},
		"starts": [{"x": 80, "y": 80}],
		"monsters": [{"kind": "training_dummy", "x": 96, "y": 80, "role": "warden"}],
	}
	var bash := Sim.create({"seed": _seed(35), "rift": 912, "party": _party(["vanguard_b1"] as Array[String])})
	var saw_bash := false
	for _t in 60:
		var r := Pilot.decide(bash, 0, 0)
		if (r[2] & Delver.ACTIVE_KEY) != 0:
			saw_bash = true
		bash.step(r)
	_check(saw_bash, "the Vanguard presses R when a target sits in its Shield Bash cone")
	_check(bash.delvers[0].active_cd > 0, "the active went on cooldown")
	Content.table("rifts").erase("test_pilot_bash")
	# A visible orb nearer than any monster pulls the pilot off the monster line.
	Content.table("rifts")["test_pilot_orb"] = {
		"number": 913, "name": "Pilot Orb", "kind": "sealed", "floor": 0, "band": 1,
		"time_limit": 600, "arena": {"w": 160, "h": 160},
		"starts": [{"x": 80, "y": 80}],
		"monsters": [{"kind": "training_dummy", "x": 140, "y": 80, "role": "warden"}],
	}
	var lure := Sim.create({"seed": _seed(36), "rift": 913, "party": _party(["vanguard_b1"] as Array[String])})
	# Plant a public orb just north of the delver: closer than the dummy at (140, 80).
	lure.orbs.append(Orb.drop(1000, "goblin", "green", -1, 80 << 16, 70 << 16))
	var pull := Pilot.decide(lure, 0, 0)
	_eq(pull[2], 0, "orb pickup is a plain move, no buttons")
	_eq(pull[1], 192, "aims north toward the orb")
	# Regression guard: in a solo Striker training run, NEVER_DODGES decide matches
	# Pilot.record tick-for-tick. The Striker never triggers Shield Bash or Pinning Shot
	# (wrong class), its Sidestep only fires on telegraph threat (gated by patience),
	# and training_dummy drops no orb, so the two pilots must agree.
	var witness := Sim.create(_config(["striker_b1"] as Array[String], 37))
	for _t in 300:
		var want := Pilot.row(witness)
		var got := Pilot.decide(witness, 0, Pilot.NEVER_DODGES)
		_eq(got, want, "solo Striker NEVER_DODGES matches Pilot.row at tick %d" % witness.tick)
		witness.step(want)
	Content.table("rifts").erase("test_pilot_telegraph")
	Content.table("rifts").erase("test_pilot_orb")


## pilot_run.play writes a .nfl + sheets sidecar that replays bit-for-bit under resim.
func _test_pilot_run_harness() -> void:
	var out_base := OS.get_user_data_dir() + "/t029_pilot_run"
	var ids: Array[String] = ["vanguard_b1", "striker_b1"]
	var summary := PilotRun.play(ids, 0, 33, 0, out_base, 1800)
	_check(not summary.has("error"), "harness plays: " + str(summary.get("error", "")))
	_check(summary.has("state") and String(summary["state"]).length() == 12, "summary carries a 12-hex state prefix")
	# Sidecar is the exact JSON shape resim expects.
	var sheets_text := FileAccess.get_file_as_string(out_base + ".sheets.json")
	var parsed: Variant = JSON.parse_string(sheets_text)
	_check(parsed is Array and (parsed as Array).size() == ids.size(), "sidecar is a JSON array of sheets")
	# The .nfl file replays bit-for-bit and matches a fresh in-memory run with the same inputs.
	var data := FileAccess.get_file_as_bytes(out_base + ".nfl")
	var log := Nfl.from_bytes(data)
	_eq(log.error, "", "the written .nfl parses")
	var res := Resim.replay(log, parsed)
	_check(not res.has("error"), "resim replays the written log: " + str(res.get("error", "")))
	_eq(String(res["outcome"]), summary["outcome"], "replay outcome matches")
	_eq(int(res["ticks"]), int(summary["ticks"]), "replay ticks match")
	# Determinism: a second play with the same arguments writes an identical .nfl.
	var twin_base := OS.get_user_data_dir() + "/t029_pilot_run_twin"
	PilotRun.play(ids, 0, 33, 0, twin_base, 1800)
	_eq(FileAccess.get_file_as_bytes(twin_base + ".nfl"), data, "two plays with the same inputs produce the same .nfl")
	# Changing patience changes the input stream (so the log, too).
	var patient_base := OS.get_user_data_dir() + "/t029_pilot_run_patient"
	PilotRun.play(ids, 0, 33, Pilot.NEVER_DODGES, patient_base, 1800)
	_check(FileAccess.get_file_as_bytes(patient_base + ".nfl") != data, "a different patience is a different run")


func _test_golden_run() -> void:
	var run := _pilot_run(TRIO, 21)
	var sim: Sim = run[0]
	var got := sim.state_hash().hex_encode()
	if GOLDEN_HASH == "REPLACE_ME":
		print("      golden run: %s after %d ticks (%s)" % [got, sim.tick, sim.result()["outcome"]])
		_check(false, "GOLDEN_HASH is not set; paste the hash printed above")
	else:
		_eq(got, GOLDEN_HASH, "results changed: bump Sim.SIM_VERSION and update GOLDEN_HASH if this was intended")


func _test_no_forbidden_calls() -> void:
	# Nothing inside the simulation may use floats, engine randomness, clocks or engine hashing.
	var forbidden: Array[String] = [
		"[:>]\\s*float\\b", "\\bfloat\\(", "\\bVector2\\b", "\\bVector3\\b", "\\brandi\\b", "\\brandf\\b",
		"\\brandomize\\b", "RandomNumberGenerator", "\\bTime\\.", "\\bOS\\.get_ticks", "(?<![_a-zA-Z.])hash\\(",
		"\\.shuffle\\(", "\\.pick_random\\(", "_process\\(", "\\bsignal\\b",
	]
	var allowed_files: Array[String] = ["fx.gd"]  # holds the two float helpers presentation uses
	var dir := DirAccess.open("res://sim")
	_check(dir != null, "res://sim opens")
	if dir == null:
		return
	for file in dir.get_files():
		if not file.ends_with(".gd") or allowed_files.has(file):
			continue
		var lines := FileAccess.get_file_as_string("res://sim/" + file).split("\n")
		for n in lines.size():
			var code := lines[n].split("#")[0]
			for pattern in forbidden:
				var re := RegEx.create_from_string(pattern)
				if re.search(code) != null:
					_check(false, "%s:%d uses a forbidden construct (%s)" % [file, n + 1, pattern])
