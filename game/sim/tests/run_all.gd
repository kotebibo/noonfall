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
const GOLDEN_HASH := "627497d792b799390d5efe52f06078bfc9cbd1d755067599f0d6da9505b4b39d"

var _failures: Array[String] = []
var _checks := 0
var _current := ""


func _init() -> void:
	for test: String in [
		"fx", "rng_reference", "geo", "input_record", "nfl_round_trip", "nfl_rejects_bad_files",
		"combat_formulas", "content_tables", "baseline_sheets", "sheet_refusals", "sheet_hash",
		"determinism", "replay_matches_live_run",
		"replay_detects_tampering", "run_ends", "descent_results", "sealed_rift_ends", "dodge_and_stamina",
		"pilot_decide", "pilot_run_harness",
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
	Content.table("rifts").erase("test_pilot_telegraph")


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
