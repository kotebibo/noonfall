extends SceneTree
## The simulation's test suite. Run headless:
##   godot --headless --path game -s res://sim/tests/run_all.gd
## Prints one line per test and ends with ALL SIM TESTS PASSED, or exits with code 1.
## Add a test: write a func _test_name() and list it in _init().

const Resim := preload("res://sim/resim.gd")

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
const GOLDEN_HASH := "0de2a979c65731fb388452aa8b80f6bf33e8572902d2238cc516f3905f4b861f"

var _failures: Array[String] = []
var _checks := 0
var _current := ""
var _pilots: RefCounted              # the reference pilots' cases (pilot_checks.gd)
## The reference pilots' cases, owned by the client lane (P9); loaded at run time.
const PILOT_CHECKS := "res://sim/tests/pilot_checks.gd"


func _init() -> void:
	var pilot_script := load(PILOT_CHECKS) as GDScript
	if pilot_script != null and pilot_script.can_instantiate():
		_pilots = pilot_script.new(self)
	for test: String in [
		"fx", "rng_reference", "geo", "input_record", "nfl_round_trip", "nfl_rejects_bad_files",
		"combat_formulas", "content_tables", "baseline_sheets", "sheet_refusals", "sheet_hash",
		"determinism", "replay_matches_live_run",
		"replay_detects_tampering", "run_ends", "descent_results", "sealed_rift_ends", "class_table",
		"weapon_timing", "guard", "shield_bash", "sidestep", "pinning_shot", "rear_arc", "steady_aim",
		"winded_refuses", "first_kills_and_levels", "first_lesson_orbs", "orb_blocking", "absorb_hold", "barbarian_marks", "essence_drops",
		"monster_numbers", "pack_sizes", "goblin", "attack_slots", "goblin_snare", "leash_search_return",
		"goblin_slinger", "razorhound", "yeti", "staggers", "walls_and_paths", "essence_table", "essence_lines",
		"essence_bar", "snare_trap", "soft_step", "lunge", "frost_slam", "winter_howl", "glacier_charge",
		"essence_passives", "soul_power", "actives_in_the_yard", "caves_example_walk", "caves_layouts",
		"caves_packs", "caves_meet_all_three", "caves_timer", "rimehollow_map", "hypothermia", "braziers",
		"doors_and_seal", "rimehollow_spoils", "rimehollow_walk", "hoarfang_health", "hoarfang_rotation",
		"hoarfang_phases", "hoarfang_charge", "hoarfang_icefall", "hoarfang_howl", "hoarfang_enrage",
		"hoarfang_loot", "hoarfang_never_dodging", "no_slice_ids", "heavy_attacks", "critical_hits", "hit_stun", "fixed_roll",
		"stamina_hundredths", "sprint", "fifth_hit_floor", "deal_invariants", "deal_vectors", "margin_hits", "mender", "taunt", "sheet_bar", "status_table", "bell_config", "bell_streams", "noonfall", "bell_stamps", "nfl_v2",
		"bell_resim", "bell_seeds", "floor_whole", "floor_starts", "floor_packs", "affinities", "undead_core", "burrow_gnome",
		"slime", "floor_one_first_kills", "roaming_packs", "respawn", "skill_ids", "stonecloak", "slime_essence", "caster", "five_classes_play", "traps", "curses", "field_frame", "floor_traps", "open_rift", "open_rift_endings", "noonshards", "carry_weight", "contribution_and_idle", "caves_haul", "hunger", "light", "flare", "consumables", "dark_rule", "descent", "floor_two", "two_floor_resim", "floor_two_roster", "floor_two_packs", "floor_two_roster_two", "floor_two_essences", "client_views", "audit", "gear", "gear_change", "margin_gear", "relic_picks", "relic_audit", "relic_rimeseal", "relic_bulwark", "relic_gravecheat", "relic_gambler", "relic_lodestone", "relic_moth_glass", "relic_vambrace", "relic_quickening", "chests", "barrow_chests", "mimic", "wear", "remains", "phials", "reactions", "summon_targets", "mimic_essence", "hidden_hold", "lord_frame", "keyed_opening", "rift_sheet", "stele", "forsworn", "keep_monsters", "halrec", "grusk", "chief_resim", "barrow_beasts", "iron_barrow", "verdigris_shaft", "shaft_seam", "roll_buffer", "handovers", "veyran", "vampire", "rift_threat_slots",
		"dodge_and_stamina",
		"pilot_decide", "pilot_run_harness", "pilot_rimehollow",
		"golden_run", "no_forbidden_calls",
	]:
		_current = test
		var before := _failures.size()
		var checks_before := _checks
		if has_method("_test_" + test):
			call("_test_" + test)
		elif _pilots != null:
			_pilots.call("_test_" + test)     # pilot_checks.gd (P9, the client's)
		# A test that ran no checks did not run: a script it calls failed to compile.
		if _checks == checks_before:
			_failures.append("%s: ran no checks (a script it calls failed to load?)" % test)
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
		var d := Delver.from_sheet(0, _bare(id))
		var w: Array = want[id]
		_eq(d.max_hp, w[0], "%s max HP" % id)
		_eq(d.max_stamina, w[1], "%s max stamina" % id)
		_eq(d.max_soul, w[2], "%s max soul power" % id)
		_eq(d.speed, w[3], "%s speed" % id)
		_eq(d.recovery, w[4], "%s light recovery" % id)
		_eq(d.weapon, Content.item(String(Content.class_def(d.class_id)["weapon"])), "%s weapon is its class's" % id)
		_eq(Delver.base_hp(sheet["stats"]), w[0], "%s HP before essences" % id)
		_eq(Delver.from_sheet(0, sheet).max_hp, {"vanguard_b1": 192, "striker_b1": 168, "ranger_b1": 159}[id], "%s HP with its essence lines (Party Roles full-sheet check)" % id)
		# The full sheet survives exactly three benchmark heavy hits of 52, and dies to the fourth.
		var sim := Sim.create({"seed": _seed(1), "rift": 0, "party": [{"slot": 0, "sheet": sheet}]})
		var hero := sim.delvers[0]
		for _k in 3:
			sim.hurt_delver(hero, 52, sim.monsters[0])
		_check(hero.alive(), "%s survives three heavy hits (%d HP left)" % [id, hero.hp])
		sim.hurt_delver(hero, 52, sim.monsters[0])
		_check(not hero.alive(), "%s dies to the fourth" % id)
	var trained := _bare("ranger_b1")
	trained["stats"]["BON"] = int(trained["stats"]["BON"]) + 1
	_eq(Delver.from_sheet(0, trained).max_hp, 162, "one trained BON point adds 3 HP")
	var quick := _bare("striker_b1")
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
	var replayed: Array = (res.get("delvers", []) as Array).duplicate(true)
	for e: Dictionary in replayed:
		_check(e.get("reactions") is Array, "resim adds each delver's reactions")
		e.erase("reactions")
	_eq(replayed, sim.result()["delvers"], "C11 delvers (beside resim's reactions)")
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
	var keys: Array = ["slot", "asset", "xpGained", "xp", "level", "firstKills", "essences", "alive", "death", "curses", "rifts", "shards", "portals", "contribution", "idle", "goods", "marks", "rites", "rawServed"]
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
	var party: Array = []
	for slot in ids.size():
		party.append({"slot": slot, "sheet": _bare(ids[slot])})
	var sim := Sim.create({"seed": _seed(30), "rift": 990, "party": party})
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
	_eq(_count(sim, "active"), 0, "a lone Mender's Mend has no ally to heal")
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
	d.stamina100 = 50 * 100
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
	_eq(bash.monsters[0].state, Monster.ST_STAGGER, "the normal Goblin's telegraph is interrupted: a 10-tick stagger")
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
	while m.st.left("root") > 0 and rooted < 100:
		_press(sim, 0)
		rooted += 1
	_eq(rooted, 45, "the monster is rooted on exactly 45 of its ticks")
	_eq(m.afflict("root", 45, 0)[1], 0, "and cannot root again for 90 ticks")
	var boss := _arena(["ranger_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(150, 100, "warden")])
	_press(boss, Delver.ACTIVE_KEY)
	for _k in 10:
		_press(boss, 0)
	_eq(boss.monsters[0].st.left("root"), 0, "a warden is not rooted")
	_check(boss.monsters[0].st.left("numb") > 0 and boss.monsters[0].st.left("numb") <= 45, "it is Numbed instead")
	var goblin := Monster.spawn(99, "goblin", 0, 0, 1, "warden")
	goblin.afflict("numb", 45, 0)
	_eq(goblin.move_speed(), 64 * 90 / 100, "a warden takes Numb at half strength")
	var normal := Monster.spawn(98, "goblin", 0, 0, 1, "normal")
	normal.afflict("numb", 45, 0)
	_eq(normal.st.left("numb"), 22, "goblins resist poison: Numb for half as long")
	_eq(normal.move_speed(), 64 * 80 / 100, "Numb is -20% move speed")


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
	d.stamina100 = 13 * 100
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
	d.stamina100 = 32 * 100
	_press(sim, 0)
	_check(d.winded, "still exhausted below 25%")
	d.stamina100 = 33 * 100
	_press(sim, 0)
	_check(not d.winded, "recovered at 25% (33 of 132)")


## A Baseline sheet without its essences: the bare 900 bp numbers of Party Roles.
static func _bare(id: String) -> Dictionary:
	var s := Content.baseline(id).duplicate(true)
	s["essences"] = []
	return s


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


## Puts the delver on the orb, then holds Interact for an absorb's 20 ticks (T-111).
static func _touch(sim: Sim, slot: int, o: Orb) -> void:
	sim.delvers[slot].x = o.x
	sim.delvers[slot].y = o.y
	_hold(sim, slot, Orb.HOLD_TICKS)


## `ticks` steps with `slot` holding Interact and standing still, every other slot neutral.
static func _hold(sim: Sim, slot: int, ticks: int) -> void:
	for _k in ticks:
		var row := SimInput.neutral_row(sim.delvers.size())
		row[slot * SimInput.SIZE + 2] = SimInput.INTERACT
		sim.step(row)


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
	dup.alive = false
	_wait(sim, 1)
	var yeti := Orb.drop(901, "yeti", "white", -1, 100 << 16, 100 << 16)
	sim.orbs.append(yeti)
	_hold(sim, 0, Orb.HOLD_TICKS)
	_check(not yeti.alive, "a new essence fills the free slot")
	_eq(d.absorbed[0]["slot"], 2, "slot 2")
	_eq(Sim._skills("hoarfang", "rainbow"), ["tyrants_hide", "winter_howl", "glacier_charge"] as Array[String], "a rainbow orb grants every active")


func _test_absorb_hold() -> void:
	# Essence Rules and C1 as amended (CR-010, P8): touch plus 20 ticks of Interact, in a row.
	var sim := _arena_sheets([_fresh("striker_b1"), _fresh("vanguard_b1")], [{"x": 100, "y": 100}, {"x": 300, "y": 300}], [_dummy(400, 250)])
	var d := sim.delvers[0]
	var orb := Orb.drop(900, "yeti", "white", -1, d.x, d.y)
	sim.orbs.append(orb)
	_wait(sim, 3)
	_check(orb.alive and d.absorbed.is_empty(), "touching an orb no longer absorbs it")
	var seen: Array = []
	for _k in Orb.HOLD_TICKS - 1:
		_hold(sim, 0, 1)
		seen.append_array(sim.events)
	var starts := _of(seen, "absorb_start")
	_eq(starts.size(), 1, "holding Interact on it starts one hold")
	_eq([int(starts[0]["slot"]), int(starts[0]["orb"])] if not starts.is_empty() else [], [0, 900], "absorb_start names the slot and the orb")
	_check(orb.alive and _of(seen, "absorb").is_empty(), "19 ticks do not absorb it")
	_hold(sim, 0, 1)
	_eq(_of(sim.events, "absorb").size(), 1, "the 20th tick absorbs it")
	_check(not orb.alive and d.absorb_orb == -1 and d.absorb_ticks == 0, "and the hold is spent")
	# Letting go, moving off, and a hit each cancel, and the count starts again.
	var o2 := Orb.drop(901, "goblin", "green", -1, d.x, d.y)
	sim.orbs.append(o2)
	d.level = 2
	_hold(sim, 0, 10)
	_wait(sim, 1)
	var cancel := _of(sim.events, "absorb_cancel")
	_eq([cancel.size(), String(cancel[0]["why"]) if not cancel.is_empty() else "", int(cancel[0]["orb"]) if not cancel.is_empty() else -1], [1, "released", 901], "letting go cancels it: released")
	_hold(sim, 0, 10)
	_eq(d.absorb_ticks, 10, "a new hold counts from one")
	d.x = o2.x + ((Orb.RADIUS + Delver.RADIUS + 2) << 16)
	_hold(sim, 0, 1)
	cancel = _of(sim.events, "absorb_cancel")
	_eq(String(cancel[0]["why"]) if not cancel.is_empty() else "", "moved", "stepping off the orb cancels it: moved")
	d.x = o2.x
	_hold(sim, 0, 15)
	sim._hurt(d, 5, -1, "test", d.x + (20 << 16), d.y, "slashing")
	_hold(sim, 0, 1)
	cancel = _of(sim.events, "absorb_cancel")
	_eq(String(cancel[0]["why"]) if not cancel.is_empty() else "", "damage", "a hit cancels it: damage")
	_check(o2.alive and d.absorbed.size() == 1, "and the orb is still there")
	_hold(sim, 0, 1)
	_eq(d.absorb_ticks, 1, "a hold starts again on the next tick")
	# A blocked orb (No Duplicates) shows no prompt: no hold starts.
	var dup := Orb.drop(902, "yeti", "white", -1, d.x, d.y)
	sim.orbs.erase(o2)
	o2.alive = false
	d.absorb_orb = -1
	d.absorb_ticks = 0
	sim.orbs.append(dup)
	seen.clear()
	for _k in Orb.HOLD_TICKS + 5:
		_hold(sim, 0, 1)
		seen.append_array(sim.events)
	_check(dup.alive and _of(seen, "absorb_start").is_empty() and _of(seen, "absorb").is_empty(), "a blocked orb starts no hold and passes through")
	# Two delvers on an orb anyone may take: the first to finish takes it, the other's hold is "gone".
	var two := _arena_sheets([_fresh("striker_b1"), _fresh("vanguard_b1")], [{"x": 100, "y": 100}, {"x": 104, "y": 100}], [_dummy(400, 250)])
	var shared := Orb.drop(903, "yeti", "white", -1, 102 << 16, 100 << 16)
	two.orbs.append(shared)
	var both := SimInput.pack(0, 0, SimInput.INTERACT, 0) + SimInput.pack(0, 0, SimInput.INTERACT, 0)
	seen.clear()
	for _k in Orb.HOLD_TICKS:
		two.step(both)
		seen.append_array(two.events)
	var took := _of(seen, "absorb")
	var gone := _of(seen, "absorb_cancel")
	_eq([took.size(), int(took[0]["slot"]) if not took.is_empty() else -1], [1, 0], "on the same tick the lower slot takes it")
	_eq([gone.size(), int(gone[0]["slot"]) if not gone.is_empty() else -1, String(gone[0]["why"]) if not gone.is_empty() else ""], [1, 1, "gone"], "and the other's hold ends: gone")
	# Holding Interact over an orb does not work the torch.
	_eq(two.delvers[1].torch_hold, 0, "the hold takes Interact before the torch")


## A Baseline as a Barbarian with the given blood (C9 M4); the Baseline's stats pass the audit.
static func _barbarian(blood: Dictionary, id: String = "vanguard_b1") -> Dictionary:
	var s := _bare(id)
	s["race"] = "barbarian"
	if not blood.is_empty():
		s["blood"] = blood
	return s


func _test_barbarian_marks() -> void:
	# Sheet.check (C9 M4 blood): the race's own keys, in range, a branch exactly from stage 3.
	_eq(Sheet.check(_barbarian({"marks": 3, "branch": "iron", "raw": 21400})), "", "the contract's example Barbarian blood passes")
	_check(not Sheet.check(_barbarian({"marks": 2, "branch": "iron"})).is_empty(), "no branch before stage 3")
	_check(not Sheet.check(_barbarian({"marks": 3})).is_empty(), "stage 3 needs its branch")
	_check(not Sheet.check(_barbarian({"marks": 7, "branch": "iron"})).is_empty(), "six stages at most")
	_check(not Sheet.check(_barbarian({"marks": 1, "raw": 18001})).is_empty(), "raw at most the newest stage's pain")
	_check(not Sheet.check(_barbarian({"marks": 1, "raw": 0})).is_empty(), "a raw of 0 is omitted, not written")
	_check(not Sheet.check(_barbarian({"marks": 1, "clan": "tar_bear"})).is_empty(), "another race's key is refused")
	var empty := _barbarian({})
	empty["blood"] = {}
	_check(not Sheet.check(empty).is_empty(), "an empty blood is omitted, not written")
	var human := _bare("vanguard_b1")
	human["blood"] = {"marks": 1}
	_check(not Sheet.check(human).is_empty(), "a Human has no blood in M4")
	var beast := _bare("vanguard_b1")
	beast["race"] = "beastfolk"
	beast["blood"] = {"clan": "snow_hare", "called": true, "pact": "summon", "beast": 1}
	_eq(Sheet.check(beast), "", "the contract's example Beastfolk blood passes")
	beast["blood"] = {"clan": "snow_hare", "pact": "summon"}
	_check(not Sheet.check(beast).is_empty(), "a pact only on a Called roll")
	beast["blood"] = {"clan": "snow_hare", "called": true, "beast": 1}
	_check(not Sheet.check(beast).is_empty(), "a beast only with a pact")
	var drake := _bare("vanguard_b1")
	drake["race"] = "dragonkin"
	drake["blood"] = {"heart": "body", "words": ["burn"]}
	_eq(Sheet.check(drake), "", "the contract's example Dragonkin blood passes")
	drake["blood"] = {"heart": "body", "words": ["burn", "burn"]}
	_check(not Sheet.check(drake).is_empty(), "each Word once")
	# The packets (Barbarians, worked example: iron at stage 4 is STR +1, PAIN +2, BON +2, PR +2).
	var plain := Delver.from_sheet(0, _barbarian({}))
	var iron := Delver.from_sheet(0, _barbarian({"marks": 4, "branch": "iron"}))
	var codes: Array[String] = ["STR", "PAIN", "BON", "PR", "AGI", "END", "SEN_FIRE"]
	var gain: Array = []
	for c in codes:
		gain.append(iron.stat(c) - plain.stat(c))
	_eq(gain, [1, 2, 2, 2, 0, 0, 0], "iron at stage 4: STR +1, PAIN +2, BON +2, PR +2")
	_eq(iron.max_hp - plain.max_hp, 2 * Delver.HP_PER_BON, "and the BON raises maximum health")
	var feral := Delver.from_sheet(0, _barbarian({"marks": 3, "branch": "feral"}))
	_eq([feral.stat("AGI") - plain.stat("AGI"), feral.stat("END") - plain.stat("END")], [2, 2], "a feral step: AGI +2, END +2")
	var ember := Delver.from_sheet(0, _barbarian({"marks": 3, "branch": "ember"}))
	_eq([ember.stat("SEN_FIRE") - plain.stat("SEN_FIRE"), ember.stat("RES_FIRE") - plain.stat("RES_FIRE")], [2, 2], "an ember step: SEN-fire +2, RES-fire +2")
	_eq(ember.passives_of("kindled").size(), 1, "stage 3 set wakes the branch passive")
	# Raw Mark: the newest stage gives nothing yet, max stamina -15%, hit-stun +2.
	var raw := Delver.from_sheet(0, _barbarian({"marks": 4, "branch": "iron", "raw": 100}))
	_eq([raw.set_marks(), raw.stat("PR") - plain.stat("PR"), raw.stat("BON") - plain.stat("BON")], [3, 1, 2], "a raw stage 4 gives nothing yet")
	_eq(raw.max_stamina, plain.max_stamina * 85 / 100, "Raw Mark: max stamina x85 / 100")
	var raw3 := Delver.from_sheet(0, _barbarian({"marks": 3, "branch": "ember", "raw": 100}))
	_eq(raw3.passives_of("kindled").size(), 0, "the passive waits until stage 3 has set")
	var arena := _arena_sheets([_barbarian({"marks": 4, "branch": "iron", "raw": 100}), _barbarian({})], [{"x": 100, "y": 100}, {"x": 300, "y": 300}], [_dummy(400, 250)])
	var rd := arena.delvers[0]
	var pd := arena.delvers[1]
	arena._stagger_delver(rd, "heavy", rd.x - (20 << 16), rd.y, 0)
	arena._stagger_delver(pd, "heavy", pd.x - (20 << 16), pd.y, 0)
	_eq(rd.hitstun_ticks - pd.hitstun_ticks, 2, "Raw Mark: hit-stun taken +2 ticks")
	_wait(arena, 30)
	_eq([rd.raw_left, rd.raw_served, int(arena.result()["delvers"][0]["rawServed"])], [100, 0, 0], "outside a Bell descent nothing is served")
	# Serving in a Bell descent: a tick for each tick alive; raw_mark at the start and when it sets.
	var bell := Sim.create(_bell_config([_barbarian({"marks": 4, "branch": "iron", "raw": 5})], 0))
	bell.monsters.clear()
	var bd := bell.delvers[0]
	var low_stamina := bd.max_stamina
	var seen: Array = []
	for _k in 6:
		bell.step(SimInput.neutral())
		seen.append_array(bell.events)
	var told := _of(seen, "raw_mark")
	_eq(told.map(func(e: Dictionary) -> int: return int(e["left"])), [5, 0], "raw_mark tells 5 left, then 0 when the stage sets")
	_eq([bd.raw_left, bd.raw_served, int(bell.result()["delvers"][0]["rawServed"])], [0, 5, 5], "five ticks served, in C11 rawServed")
	_eq([bd.set_marks(), bd.stat("PR") - plain.stat("PR")], [4, 2], "the set stage's step applies")
	_eq([low_stamina, bd.max_stamina], [plain.max_stamina * 85 / 100, plain.max_stamina], "and the stamina cut lifts")
	# Set Jaw (iron): knockback taken -10%, inside the 50% cap with WGT.
	var jaw := _arena_sheets([_barbarian({"marks": 3, "branch": "iron"}), _barbarian({})], [{"x": 100, "y": 100}, {"x": 100, "y": 160}], [])
	var jd := jaw.delvers[0]
	var nd := jaw.delvers[1]
	var x0 := [jd.x, nd.x]
	jaw.knock_back(jd, 0, 40)
	jaw.knock_back(nd, 0, 40)
	var wgt := clampi(nd.stat("WGT"), 0, 50)
	_eq([(nd.x - x0[1]) >> 16, (jd.x - x0[0]) >> 16], [40 * (100 - wgt) / 100, 40 * (100 - mini(50, wgt + 10)) / 100], "Set Jaw takes 10 more percent of a push")
	# Blooded (feral): +5% move speed for 90 ticks after a kill, inside the +30% cap.
	var run := _arena_sheets([_barbarian({"marks": 3, "branch": "feral"}), _barbarian({"marks": 3, "branch": "feral"})], [{"x": 100, "y": 100}, {"x": 100, "y": 160}], [_dummy(160, 100)])
	var killer := run.delvers[0]
	var other := run.delvers[1]
	_kill(run, 0, run.monsters[0])
	_eq(killer.blooded_until, run.tick + 90, "a kill wakes Blooded for 90 ticks")
	var ax := [killer.x, other.x]
	var east := SimInput.pack(1, 0, 0, 0)
	run.step(east + east)
	var fast := mini(killer.speed * 105 / 100, Delver.BASE_SPEED * Delver.SPEED_CAP_PCT / 100)
	_eq([killer.x - ax[0], other.x - ax[1]], [(fast << 16) / Fx.TICKS, (other.speed << 16) / Fx.TICKS], "the killer walks 5% faster, the other at its speed")
	# Kindled (ember): every 5th landed melee hit adds a fire hit of 20% of the weapon's base.
	var kin := _arena_sheets([_barbarian({"marks": 3, "branch": "ember"})], [{"x": 100, "y": 100}], [_dummy(120, 100)])
	var kd := kin.delvers[0]
	var dummy := kin.monsters[0]
	dummy.hp = 100000
	var fires: Array = []
	for k in 10:
		kin.events.clear()
		kin._hit_monster(kd, dummy, 100)
		fires.append(_of(kin.events, "hit").filter(func(e: Dictionary) -> bool: return String(e.get("dtype", "")) == "fire").size())
	_eq(fires, [0, 0, 0, 0, 1, 0, 0, 0, 0, 1], "a fire hit on the 5th and 10th landed melee hits")
	# ERR_BLOOD: above the band's cap only in a sealed rift (band I: mark stage 2).
	var band1: Dictionary = Content.table("bands")["1"]
	_eq(Budget.audit(_barbarian({"marks": 2}), 1, true), "", "stage 2 enters a band I pool")
	_eq(Budget.audit(_barbarian({"marks": 3, "branch": "iron"}), 1, true), "ERR_BLOOD", "stage 3 is above band I's 40 bp")
	_eq(Budget.audit(_barbarian({"marks": 3, "branch": "iron"}), 1), "", "outside a sealed rift the cap does not bind")
	_eq(int((band1["blood"] as Dictionary)["cap_bp"]), 20 + 20, "band I's cap is the first two stages' 40 bp")
	var pool := {"seed": _seed(77), "rift": 1, "party": [{"slot": 0, "sheet": _barbarian({"marks": 3, "branch": "iron"})}]}
	_check(Sim.config_error(pool).contains("ERR_BLOOD"), "Sim.create refuses it in the Rimehollow")
	# A Last Gift: the gifted essence is slot 0 of a level-1 sheet, so nothing is absorbed before level 2.
	var heir := _fresh("striker_b1")
	heir["essences"] = [{"slot": 0, "id": "yeti", "colour": "white", "grade": 7}]
	_eq([Sheet.check(heir), Budget.audit(heir, 1)], ["", ""], "a level-1 sheet holding a gifted essence is legal")
	var gift := _arena_sheets([heir], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var gd := gift.delvers[0]
	var orb := Orb.drop(900, "goblin", "green", -1, gd.x, gd.y)
	gift.orbs.append(orb)
	_hold(gift, 0, Orb.HOLD_TICKS)
	_check(orb.alive and _of(gift.events, "absorb").is_empty() and gd.absorb_ticks == 0, "at level 1 every other orb passes through")
	gd.level = 2
	_hold(gift, 0, Orb.HOLD_TICKS)
	_check(not orb.alive and gd.absorbed.size() == 1 and int(gd.absorbed[0]["slot"]) == 1, "at level 2 it fills slot 1")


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


## Shipped monster numbers: on chain they are first-kill bits and death causes, so they never
## change and are never reused, even if a monster is removed. Add new monsters here; never edit.
const SHIPPED_NUMBERS := {
	"training_dummy": 1, "goblin": 2, "goblin_slinger": 3, "razorhound": 4, "yeti": 5, "hoarfang": 6,
}


## Steps with every delver still; returns the events of each tick, in order.
static func _run_events(sim: Sim, ticks: int) -> Array:
	var all: Array = []
	for _k in ticks:
		sim.step(SimInput.neutral_row(sim.delvers.size()))
		all.append_array(sim.events)
	return all


static func _of(events: Array, type: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


## Ticks between successive telegraphs of one monster.
static func _gaps(events: Array, monster_id: int) -> Array[int]:
	var ticks: Array[int] = []
	for e: Dictionary in _of(events, "telegraph_start"):
		if int(e["monster"]) == monster_id:
			ticks.append(int(e["tick"]))
	var out: Array[int] = []
	for k in range(1, ticks.size()):
		out.append(ticks[k] - ticks[k - 1])
	return out


static func _hits_on(events: Array, slot: int) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in _of(events, "hit"):
		if int(e["target"]) == slot and not e.has("fixed"):
			out.append(int(e["amount"]))
	return out


func _test_monster_numbers() -> void:
	var table := Content.table("monsters")
	var seen := {}
	for id: String in table:
		var n := int(table[id].get("number", 0))
		_check(n >= 1 and n <= 511, "%s has a number from 1 to 511" % id)
		_check(not seen.has(n), "number %d is used once" % n)
		seen[n] = id
	for id: String in SHIPPED_NUMBERS:
		_eq(int(Content.monster(id).get("number", 0)), int(SHIPPED_NUMBERS[id]), "%s keeps its shipped number" % id)
	for id: String in table:
		if not SHIPPED_NUMBERS.has(id):
			_check(not SHIPPED_NUMBERS.values().has(int(table[id]["number"])), "%s does not reuse a shipped number" % id)
	for id: String in ["goblin", "goblin_slinger", "razorhound", "yeti"]:
		_check(not Content.essence(String(Content.monster(id).get("essence", ""))).is_empty(), "%s drops its own essence" % id)


func _test_pack_sizes() -> void:
	var rows := {1: [1, 1, 2, 2, 3], 2: [2, 3, 4, 5, 6], 3: [3, 4, 6, 7, 9]}
	for base: int in rows:
		var got: Array = []
		for players in range(1, 6):
			got.append(Sim.pack_size(base, players))
		_eq(got, rows[base], "pack row for a base of %d" % base)
	var sheets: Array = []
	for _k in 3:
		sheets.append(_bare("vanguard_b1"))
	var sim := _arena_sheets(sheets, [{"x": 20, "y": 20}, {"x": 20, "y": 40}, {"x": 20, "y": 60}],
			[{"kind": "goblin_slinger", "x": 300, "y": 150, "role": "normal", "count": 2}, _dummy(400, 250, "warden")])
	_eq(sim.monsters.size(), 4 + 1, "2 Slingers become 4 for three delvers; a warden is one")
	_eq(sim.monsters[0].max_hp, 70, "a normal monster's health does not scale")
	_eq(sim.monsters[4].max_hp, 300 * 260 / 100, "a warden's does")


func _test_goblin() -> void:
	var def := Content.monster("goblin")
	_eq([int(def["hp"]), int(def["speed"]), int(def["aggro"]), int(def["leash"]), int(def["radius"]), int(def["hold"])],
			[70, 64, 112, 320, 6, 20], "the Goblin's table")
	# Detection: 112 px with a clear line, on a think tick only; then 12 ticks of alert.
	var far := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 213, "y": 100, "role": "normal"}])
	_of(_run_events(far, 30), "alert")
	_eq(far.monsters[0].state, Monster.ST_IDLE, "113 px is out of sight")
	var near := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 212, "y": 100, "role": "normal", "pack": 1},
			{"kind": "goblin", "x": 260, "y": 220, "role": "normal", "pack": 1},
			{"kind": "goblin", "x": 470, "y": 280, "role": "normal", "pack": 1}])
	var ev := _run_events(near, 16)
	var alerts := _of(ev, "alert")
	_check(alerts.size() >= 2, "112 px is noticed, and a pack-mate within 160 px wakes")
	if alerts.size() >= 2:
		var g: Monster = near.monsters[0]
		_eq((int(alerts[0]["tick"]) + g.id) % 15, 0, "noticing happens on a think tick")
		_eq(int(alerts[1]["tick"]), int(alerts[0]["tick"]) + 1, "the pack-mate alerts on the next tick")
	_eq(near.monsters[2].state, Monster.ST_IDLE, "a pack-mate beyond 160 px sleeps on")
	# The pattern, in reach and engaged: Jab, Jab, Lunging Stab = 38 + 38 + 54 = 130 ticks.
	var sim := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 115, "y": 100, "role": "normal", "engaged": true}])
	var g := sim.monsters[0]
	var events: Array = []
	for _k in 280:      # the rhythm is the pattern in reach: hold the delver where it stands
		sim.delvers[0].x = 100 << 16
		sim.delvers[0].y = 100 << 16
		sim.step(SimInput.neutral())
		events.append_array(sim.events)
	_eq(_gaps(events, g.id).slice(0, 4), [38, 38, 54, 38] as Array[int], "Jab, Jab, Lunging Stab, repeat: 130 ticks a pattern")
	var tele := _of(events, "telegraph_start")
	_eq([String(tele[0]["attack"]), String(tele[1]["attack"]), String(tele[2]["attack"])], ["jab", "jab", "lunging_stab"], "in order")
	_eq(_hits_on(events, 0).slice(0, 3), [14 * 100 / 106, 14 * 100 / 106, 45 * 100 / 106] as Array[int], "14, 14 and 45 before the Vanguard's PR")
	var numbs := _of(events, "status").filter(func(e: Dictionary) -> bool: return e["status"] == "numb")
	_check(not numbs.is_empty() and int(numbs[0]["ticks"]) == 45, "a Jab that lands numbs for 45 ticks")
	_eq(int(tele[0]["tick"]) - 0, 6, "the first warning shows after 6 ticks of intent")


func _test_attack_slots() -> void:
	var spawns: Array = []
	for k in 3:
		spawns.append({"kind": "goblin", "x": 112 + k, "y": 96 + 4 * k, "role": "normal", "engaged": true})
	var sim := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}], spawns)
	var d := sim.delvers[0]
	var most := 0
	var heavy_ok := true
	for _k in 300:
		sim.step(SimInput.neutral())
		most = maxi(most, d.attackers.size())
		var heavies := 0
		for m in sim.monsters:
			if m.holds_slot == 0 and String(m.attack().get("hit", "")) == "heavy":
				heavies += 1
		heavy_ok = heavy_ok and heavies <= 1
	_eq(most, 2, "three Goblins: at most two attack at once")
	_check(heavy_ok, "and only one with a heavy")


func _test_goblin_snare() -> void:
	var sim := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 140, "y": 100, "role": "normal", "engaged": true}])
	var g := sim.monsters[0]
	g.hp = 35
	var events := _run_events(sim, 40)
	_eq(_of(events, "snare").size(), 1, "at 35 health the Goblin lays its snare")
	_eq(sim.snares.size(), 1, "one snare")
	var s := sim.snares[0]
	_eq(s.life_left, 900, "it lasts 900 ticks once armed")
	_check(g.snare_used, "once per life")
	var d := sim.delvers[0]
	d.x = s.x
	d.y = s.y
	_run_events(sim, 1)
	_check(sim.snares.size() == 1 or s.arm_left > 0, "an unarmed snare does not spring")
	d.x = 300 << 16
	_run_events(sim, 30)
	_check(s.armed(), "it arms 30 ticks after it is placed")
	d.x = s.x
	d.y = s.y
	var stepped := _run_events(sim, 1)
	_eq(_of(stepped, "snare_triggered").size(), 1, "stepped on, an armed snare warns")
	var sprung := _run_events(sim, 15)
	_eq(_of(sprung, "snare_sprung").size(), 1, "and springs 15 ticks later on a delver still in it")
	_eq(d.st.left("root"), 60, "and roots for 60 ticks")
	var x0 := d.x
	sim.step(SimInput.pack(1, 0, 0, 0))
	_eq(d.x, x0, "a rooted delver cannot walk")
	var disarm := _arena_sheets([_bare("ranger_b1")], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var snare := Snare.lay(500, Monster.spawn(499, "goblin", 120, 100, 1, "normal"), Content.monster("goblin")["snare"])
	snare.arm_left = 0
	snare.laid_at = -1
	disarm.snares.append(snare)
	for _k in 44:
		disarm.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_check(snare.alive, "not yet disarmed after 44 ticks")
	disarm.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_check(not snare.alive, "45 ticks of Interact from beside it disarm it")


func _test_leash_search_return() -> void:
	var sim := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 130, "y": 100, "role": "normal"}])
	var g := sim.monsters[0]
	_run_events(sim, 30)
	_check(g.state != Monster.ST_IDLE and g.in_table(0), "the Goblin engages")
	g.home_x = 40 << 16
	g.x = 460 << 16
	g.state = Monster.ST_ENGAGE
	g.hp = 35
	g.snare_used = true
	for _k in 15:
		sim.step(SimInput.neutral())
		if g.state == Monster.ST_RETURN:
			break
	_eq(g.state, Monster.ST_RETURN, "beyond its 320 px leash on a think tick it returns")
	_eq([g.table, g.target, g.threat[0]], [0, -1, 0], "its table is cleared")
	var hp := g.hp
	for _k in 30:
		sim.step(SimInput.neutral())
	_eq(g.hp, hp + 7, "it regains 10% of its health every 30 ticks")
	var walked := 0
	while g.state == Monster.ST_RETURN and walked < 400:
		sim.step(SimInput.neutral())
		walked += 1
	_eq(g.state, Monster.ST_IDLE, "and at its anchor stands idle")
	_check(Geo.dist2_px(g.x, g.y, g.home_x, g.home_y) <= 16, "at its anchor")
	_eq(g.quiet_ticks, 30, "noticing nothing for 30 ticks")
	# Its target falls and nobody else is in the table: SEARCH for 150 ticks, then RETURN.
	var lone := _arena_sheets([_bare("striker_b1"), _bare("ranger_b1")],
			[{"x": 100, "y": 100}, {"x": 460, "y": 270}],
			[{"kind": "goblin", "x": 115, "y": 100, "role": "normal"}])
	var m := lone.monsters[0]
	Ai.alert(lone, m, 0)
	while lone.delvers[0].alive():
		lone.hurt_delver(lone.delvers[0], 52, m)
	_eq(m.table, 0, "a fallen delver leaves the table at once")
	var waited := 0
	while m.state != Monster.ST_SEARCH and waited < 40:
		lone.step(SimInput.neutral_row(2))
		waited += 1
	_eq(m.state, Monster.ST_SEARCH, "no one left: it searches")
	var searched := 0
	while m.state == Monster.ST_SEARCH and searched < 400:
		lone.step(SimInput.neutral_row(2))
		searched += 1
	_eq(searched, 150, "for 150 ticks")
	_eq(m.state, Monster.ST_RETURN, "then gives up and returns")


func _test_goblin_slinger() -> void:
	var def := Content.monster("goblin_slinger")
	_eq([int(def["hp"]), int(def["speed"]), int(def["aggro"]), int(def["hold_min"]), int(def["hold_max"])], [70, 64, 144, 96, 144], "the Slinger's table")
	var sheet := _bare("ranger_b1")
	sheet["stats"]["RES_POISON"] = 4
	var sim := _arena_sheets([sheet], [{"x": 100, "y": 100}],
			[{"kind": "goblin_slinger", "x": 220, "y": 100, "role": "normal", "engaged": true}])
	var s := sim.monsters[0]
	var events := _run_events(sim, 60)
	_eq(sim.projectiles.size() + _hits_on(events, 0).size() > 0, true, "it shoots from 120 px")
	var first: Dictionary = _of(events, "telegraph_start")[0]
	_eq(String(first["attack"]), "tainted_shot", "Tainted Shot first")
	var hits := _hits_on(events, 0)
	_check(not hits.is_empty() and hits[0] == 14 * 100 / 102, "a stone of 14 piercing, 13 after PR 2")
	var land := int(_of(events, "hit")[0]["tick"])
	_eq(land - int(first["tick"]), 18 + (120 - Delver.RADIUS + 4) / 5, "it reaches the delver's body 18 + 114 / 5 ticks after the warning (5 px a tick)")
	var poison := _of(events, "status").filter(func(e: Dictionary) -> bool: return e["status"] == "poison")
	_check(not poison.is_empty() and int(poison[0]["ticks"]) == 144, "light poison for 150 x 96 / 100 = 144 ticks with RES-poison 4")
	var lone := _arena_sheets([sheet.duplicate(true)], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	lone.delvers[0].afflict("poison", 150, "goblin_slinger")
	var pulses := _of(_run_events(lone, 160), "hit").filter(func(e: Dictionary) -> bool: return e.has("fixed"))
	_eq(pulses.size(), 9, "9 pulses of 2")
	_eq(int(pulses[0]["amount"]), 2, "of 2 fixed damage")
	# Too close: it backs away once per 120 ticks, and cuffs a delver within 24 px.
	var close := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "goblin_slinger", "x": 140, "y": 100, "role": "normal", "engaged": true}])
	var k := close.monsters[0]
	var start := k.x
	var furthest := start
	for _t in 150:
		close.step(SimInput.neutral())
		furthest = maxi(furthest, k.x)
	_check(furthest > start + (20 << 16), "a delver within 56 px makes it back away")
	var cuffed := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "goblin_slinger", "x": 112, "y": 100, "role": "normal", "engaged": true}])
	var cev := _run_events(cuffed, 40)
	_eq(String(_of(cev, "telegraph_start")[0]["attack"]), "rap", "a delver within 24 px is cuffed")
	_eq(_hits_on(cev, 0)[0], 7 * 100 / 106, "the Rap: 7 blunt")


func _test_razorhound() -> void:
	var def := Content.monster("razorhound")
	_eq([int(def["speed"]), int(def["ring"]), int(def["aggro_wounded"])], [80, 56, 224], "the Razorhound's table")
	var sim := _arena_sheets([_bare("vanguard_b1")], [{"x": 200, "y": 150}],
			[{"kind": "razorhound", "x": 260, "y": 150, "role": "normal", "engaged": true}])
	var h := sim.monsters[0]
	var events: Array = []
	var lunge_d2 := -1
	for _k in 200:
		sim.step(SimInput.neutral())
		events.append_array(sim.events)
		if h.state == Monster.ST_RECOVER and h.state_ticks == 0 and String(h.attack()["id"]) == "lunge":
			lunge_d2 = Geo.dist2_px(h.lock_x, h.lock_y, h.x, h.y)
	var tele := _of(events, "telegraph_start")
	_eq([String(tele[0]["attack"]), String(tele[1]["attack"]), String(tele[2]["attack"])], ["lunge", "bite", "bite"], "Lunge, Bite, Bite")
	_eq(lunge_d2, 64 * 64, "the Lunge travels 16 px on each of its 4 active ticks")
	_eq(_hits_on(events, 0)[0], 45 * 100 / 106, "and hits for 45")
	# Bloodscent: a delver under half health is noticed at 224 px.
	var scent := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "razorhound", "x": 300, "y": 100, "role": "normal"}])
	_run_events(scent, 16)
	_eq(scent.monsters[0].state, Monster.ST_IDLE, "200 px away and healthy: unnoticed")
	scent.delvers[0].hp = 90
	_run_events(scent, 16)
	_check(scent.monsters[0].state != Monster.ST_IDLE, "under half health: noticed at 200 px")


func _test_yeti() -> void:
	var def := Content.monster("yeti")
	_eq([int(def["hp"]), int(def["speed"]), int(def["radius"])], [160, 60, 10], "the Yeti's table")
	var sim := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "yeti", "x": 120, "y": 100, "role": "normal", "engaged": true}])
	var y := sim.monsters[0]
	var events: Array = []
	for _k in 330:      # in reach: hold the delver where it stands
		sim.delvers[0].x = 100 << 16
		sim.delvers[0].y = 100 << 16
		sim.step(SimInput.neutral())
		events.append_array(sim.events)
	_eq(_gaps(events, y.id).slice(0, 3), [40, 30, 80] as Array[int], "Claw, Claw, Frost Slam: the 150-tick rhythm")
	var hits := _hits_on(events, 0)
	_eq(hits.slice(0, 3), [19 * 100 / 106, 19 * 100 / 106, 60] as Array[int], "Claws of 19 slashing; Frost Slam 60 cold (MR 0)")
	var chill := _of(events, "status").filter(func(e: Dictionary) -> bool: return e["status"] == "chill")
	_check(not chill.is_empty() and int(chill[0]["ticks"]) == 60, "Frost Slam chills for 60 ticks")
	_check(y.never_leash, "an arena Yeti spawned engaged never leashes")
	var slam := {"shape": "circle", "radius": 40, "ahead": 0}
	y.lock_x = 100 << 16
	y.lock_y = 100 << 16
	_check(Ai.in_shape(y, slam, 139 << 16, 100 << 16), "Frost Slam reaches 39 px all round")
	_check(not Ai.in_shape(y, slam, 141 << 16, 100 << 16), "not 41")


func _test_staggers() -> void:
	var sim := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 115, "y": 100, "role": "normal", "engaged": true}])
	var g := sim.monsters[0]
	while g.state != Monster.ST_WINDUP:
		sim.step(SimInput.neutral())
	sim._hit_monster(sim.delvers[0], g, 100)
	_eq([g.state, g.stagger_len], [Monster.ST_STAGGER, 4], "a light hit on a grade-9 light wind-up staggers for 4")
	_eq(sim.delvers[0].attackers.size(), 0, "a staggered monster gives up its slot")
	var pattern := g.pattern
	for _k in 5:
		sim.step(SimInput.neutral())
	_eq(g.pattern, pattern + 1 if g.state == Monster.ST_INTENT else pattern, "the lost attack is not repeated")
	var skill := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 115, "y": 100, "role": "normal", "engaged": true}])
	var g2 := skill.monsters[0]
	while g2.state != Monster.ST_INTENT:
		skill.step(SimInput.neutral())
	skill._hit_monster(skill.delvers[0], g2, 120, true)
	_eq([g2.state, g2.stagger_len], [Monster.ST_STAGGER, 10], "a skill staggers for 10, in intent too")
	var act := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 115, "y": 100, "role": "normal", "engaged": true}])
	var g3 := act.monsters[0]
	while g3.state != Monster.ST_ACTIVE:
		act.step(SimInput.neutral())
	act._hit_monster(act.delvers[0], g3, 120, true)
	_eq(g3.state, Monster.ST_ACTIVE, "nothing cancels active ticks")
	var boss := Monster.spawn(700, "goblin", 0, 0, 1, "warden")
	boss.state = Monster.ST_WINDUP
	_check(not Ai.stagger(act, boss, true), "a warden is never staggered")


func _test_walls_and_paths() -> void:
	var g := Grid.from_rift({"walls": [[2, 0], [2, 1], [2, 2]]}, 96, 64)
	var path := g.find_path(0, 0, 4, 0)
	_check(not path.is_empty(), "a way round the wall")
	for k in path:
		_check(g.wall[k] == 0, "never through it")
	_eq(path[-1], g.key(4, 0), "to the goal")
	_eq(path.size(), 10, "the shortest way: down to row 3 and back up")
	_check(not g.clear_line(8 << 16, 8 << 16, 72 << 16, 8 << 16), "the wall blocks the line")
	_check(g.clear_line(8 << 16, 56 << 16, 72 << 16, 56 << 16), "below it the line is clear")
	var rifts := Content.table("rifts")
	var walls: Array = []
	for ty in range(0, 18):
		walls.append([10, ty])
	rifts["test_walls"] = {
		"number": 904, "name": "Test", "kind": "training", "floor": 1, "band": 1, "time_limit": 100000,
		"arena": {"w": 480, "h": 288}, "starts": [{"x": 140, "y": 100}], "walls": walls,
		"monsters": [{"kind": "goblin", "x": 200, "y": 100, "role": "normal"}],
	}
	var sim := Sim.create({"seed": _seed(34), "rift": 904, "party": [{"slot": 0, "sheet": _bare("vanguard_b1")}]})
	rifts.erase("test_walls")
	_run_events(sim, 30)
	_eq(sim.monsters[0].state, Monster.ST_IDLE, "a wall between hides a delver 60 px away")
	sim.delvers[0].x = 172 << 16
	_run_events(sim, 16)
	_check(sim.monsters[0].state != Monster.ST_IDLE, "within 32 px it is noticed through anything")


## A bare Baseline holding `essences` ([id, colour] pairs, slots in order), at least that level.
static func _holding(id: String, essences: Array) -> Dictionary:
	var s := _bare(id)
	var list: Array = []
	for k in essences.size():
		var pair: Array = essences[k]
		list.append({"slot": k, "id": pair[0], "colour": pair[1], "grade": int(Content.essence(String(pair[0]))["grade"])})
	s["essences"] = list
	s["level"] = maxi(int(s["level"]), list.size())
	s["xp"] = maxi(int(s["xp"]), Delver.XP_TABLE[int(s["level"]) - 2] if int(s["level"]) >= 2 else 0)
	return s


static func _press_bar(sim: Sim, place: int, aim: int = 0) -> void:
	var page := SimInput.SKILL_PAGE if place >= 3 else 0
	sim.step(SimInput.pack(0, aim, Delver.BAR_KEYS[place % 3], page))


## The canon slice table (section 13) and each line's budget (Stat Budget: net bp by grade).
func _test_essence_table() -> void:
	var want := {
		"goblin": ["numbing_edge", "green", [["snare_trap", 15, 300]]],
		"goblin_slinger": ["tainted_shot", "grey", [["soft_step", 20, 450]]],
		"razorhound": ["bloodscent", "red", [["lunge", 15, 240]]],
		"yeti": ["thick_pelt", "white", [["frost_slam", 25, 360]]],
		"hoarfang": ["tyrants_hide", "rainbow", [["winter_howl", 40, 900], ["glacier_charge", 30, 600]]],
	}
	var net := {9: 60, 8: 80, 7: 100}
	var bp := {}
	for row: Dictionary in Content.table("stats")["stats"]:
		bp[String(row["code"])] = int(row["bp"])
	for id: String in want:
		var e := Content.essence(id)
		var w: Array = want[id]
		_eq(String(e["passive"]["id"]), w[0], "%s passive" % id)
		var got: Array = []
		for a: Dictionary in e["actives"][w[1]]:
			got.append([String(a["id"]), int(a["cost"]), int(a["cooldown"])])
		_eq(got, w[2], "%s actives, costs and cooldowns" % id)
		var total := 0
		var positives := 0
		for code: String in e["line"]:
			var v := int(bp[code]) * int(e["line"][code])
			total += v
			positives += maxi(0, v)
		var budget: int = int(net[int(e["grade"])]) * (3 if String(e["kind"]) == "warden" else 2) / 2
		_eq(total, budget, "%s line spends its net budget" % id)
		_check(positives <= 2 * budget, "%s positives are at most twice the net" % id)


func _test_essence_lines() -> void:
	# The catalogue's worked examples: the Baseline sheets with their two essences.
	var v := Delver.from_sheet(0, Content.baseline("vanguard_b1"))
	_eq([v.stat("STR"), v.stat("CUT"), v.stat("SEN_COLD"), v.stat("RES_COLD")], [12, 3, 3, 5], "Vanguard + Yeti + Goblin: STR 12, CUT 3")
	var s := Delver.from_sheet(0, Content.baseline("striker_b1"))
	_eq([s.stat("STR"), s.stat("CUT")], [17, 12], "Striker + Razorhound + Goblin: STR 17, CUT 12")
	var r := Delver.from_sheet(0, Content.baseline("ranger_b1"))
	_eq(r.stat("STR"), 14, "Ranger + Slinger + Razorhound: STR 14")
	_eq(v.base_stats["STR"], 10, "the sheet's own points are kept apart")
	# An absorbed orb's line applies on the next tick, and health is not refilled.
	var sim := _arena_sheets([_fresh("striker_b1")], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var d := sim.delvers[0]
	d.hp -= 10
	var orb := Orb.drop(800, "yeti", "white", -1, d.x, d.y)
	sim.orbs.append(orb)
	_hold(sim, 0, Orb.HOLD_TICKS)
	_check(not orb.alive, "absorbed")
	_eq(d.stat("BON"), 16, "its line is not there on the tick it is absorbed")
	_eq(d.max_hp, 168, "nor its health")
	sim.step(SimInput.neutral())
	_eq(d.stat("BON"), 19, "the next tick adds BON +3")
	_eq(d.max_hp, 177, "maximum health rises")
	_eq(d.hp, 158, "current health stays")


func _test_essence_bar() -> void:
	var v := Delver.from_sheet(0, Content.baseline("vanguard_b1"))
	_eq([String(v.bar[0]["active"]["id"]), String(v.bar[1]["active"]["id"])], ["frost_slam", "snare_trap"], "slot order: Q Frost Slam, E Snare Trap")
	var h := Delver.from_sheet(0, _holding("vanguard_b1", [["hoarfang", "rainbow"]]))
	var ids: Array = []
	for b: Dictionary in h.bar:
		ids.append(String(b["active"]["id"]))
	_eq(ids, ["winter_howl", "glacier_charge"], "a rainbow essence binds every active")
	var five := _holding("striker_b1", [["goblin", "green"], ["goblin_slinger", "grey"], ["razorhound", "red"], ["yeti", "white"], ["hoarfang", "rainbow"]])
	var many := Delver.from_sheet(0, five)
	_eq(many.bar.size(), 6, "six places on two pages")
	var sim := _arena_sheets([five], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	_press_bar(sim, 3)
	_eq(sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "active")[0]["id"], "frost_slam", "Q with the page held uses the fourth place")


func _test_snare_trap() -> void:
	var sim := _arena_sheets([_holding("striker_b1", [["goblin", "green"]])], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 300, "y": 100, "role": "normal"}, _dummy(400, 250)])
	var d := sim.delvers[0]
	var soul := d.soul
	_press_bar(sim, 0)
	_eq(d.soul, soul - 15, "Snare Trap costs 15 soul power")
	_eq(d.bar_cd[0], 300, "and waits 300 ticks")
	_eq(sim.snares.size(), 1, "a trap at your feet")
	var s := sim.snares[0]
	_eq([s.owner_slot, s.arm_left, s.radius, s.root, s.life_left], [0, 30, 16, 60, 900], "arms in 30, 16 px, roots 60, lasts 900")
	var g := sim.monsters[0]
	g.x = s.x
	g.y = s.y
	_run_events(sim, 29)
	_eq(g.st.left("root"), 0, "not before it arms")
	var ev := _run_events(sim, 2)
	_eq(_of(ev, "snare_sprung").size(), 1, "the first enemy to touch it springs it")
	_check(g.st.left("root") > 0 and g.st.left("root") <= 60, "and is rooted for 60 ticks")
	var boss := _arena_sheets([_holding("striker_b1", [["goblin", "green"]])], [{"x": 100, "y": 100}], [_dummy(100, 100, "warden")])
	_press_bar(boss, 0)
	_run_events(boss, 32)
	_check(boss.monsters[0].st.left("root") == 0 and boss.monsters[0].st.left("numb") > 0, "a warden is Numbed instead")
	var two := _arena_sheets([_holding("striker_b1", [["goblin", "green"]])], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	_press_bar(two, 0)
	two.delvers[0].bar_cd[0] = 0
	two.delvers[0].x = 200 << 16
	_press_bar(two, 1)
	_press_bar(two, 0)
	_eq(two.snares.size(), 1, "one trap out: a new one replaces the old")
	_eq(two.snares[0].x, 200 << 16, "the new one")


func _test_soft_step() -> void:
	var sim := _arena_sheets([_holding("ranger_b1", [["goblin_slinger", "grey"]]), _bare("vanguard_b1")],
			[{"x": 100, "y": 100}, {"x": 160, "y": 100}],
			[{"kind": "goblin", "x": 112, "y": 100, "role": "normal"}])
	var g := sim.monsters[0]
	Ai.alert(sim, g, 0)
	g.threat[0] = 50
	g.table |= 2
	var d := sim.delvers[0]
	var soul := d.soul
	_press_bar(sim, 0)
	_eq(d.soul, soul - 20, "Soft Step costs 20 soul power")
	_eq(d.bar_cd[0], 450, "and waits 450 ticks")
	_eq(d.unseen_ticks, 90, "unseen for 90 ticks")
	_eq(g.threat[0], 0, "threat cleared")
	_eq(g.target, 1, "the monster chooses another delver at once")
	_eq(Ai._detect(sim, g), 1, "an unseen delver is never noticed")
	sim.step(SimInput.pack(0, 0, SimInput.ATTACK, 0))
	_eq(d.unseen_ticks, 0, "it ends on an attack")


func _test_lunge() -> void:
	var sim := _arena_sheets([Content.baseline("striker_b1").duplicate(true)], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 150, "y": 100, "role": "normal"}, {"kind": "goblin", "x": 160, "y": 100, "role": "normal"}])
	var d := sim.delvers[0]
	for m in sim.monsters:
		m.aim = 128          # facing the Striker, so Rear Arc does not apply
	var soul := d.soul
	_press_bar(sim, 0)
	_eq(d.state, Delver.ST_LUNGE, "Q is this sheet's Lunge (slot 0, Razorhound)")
	_eq(d.soul, soul - 15, "Lunge costs 15 soul power")
	_eq(d.bar_cd[0], 240, "and waits 240 ticks")
	var ev := _run_events(sim, 8)
	_eq(sim.monsters[0].hp, 70 - 12, "150% to the first enemy hit: 7 x 150 / 100 = 10, x 129 / 100 = 12")
	_eq(sim.monsters[1].hp, 70, "and only the first")
	_check(d.x < (150 << 16), "it stops at the enemy")
	var open := _arena_sheets([_holding("striker_b1", [["razorhound", "red"]])], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	_press_bar(open, 0)
	_run_events(open, 8)
	_eq(open.delvers[0].x, 164 << 16, "in the open: 64 px in 8 ticks")


func _test_frost_slam() -> void:
	var sim := _arena_sheets([Content.baseline("vanguard_b1").duplicate(true)], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 130, "y": 100, "role": "normal"}, {"kind": "yeti", "x": 100, "y": 135, "role": "normal"},
			{"kind": "goblin", "x": 145, "y": 100, "role": "normal"}])
	var d := sim.delvers[0]
	var soul := d.soul
	_press_bar(sim, 0)
	_eq(d.soul, soul - 25, "Frost Slam costs 25 soul power")
	_eq(d.bar_cd[0], 360, "and waits 360 ticks")
	_eq(sim.monsters[0].hp, 70 - 12, "120% as cold to a Goblin: 12 x 103 / 100 = 12")
	_eq(sim.monsters[1].hp, 160 - 6, "a rime Yeti takes half: 6")
	_eq(sim.monsters[2].hp, 70, "nothing beyond 40 px")
	_eq(sim.monsters[0].st.left("chill"), 60 - 1, "Chill for 60 ticks")
	_eq(sim.monsters[1].st.left("chill"), 30 - 1, "a rime Yeti for 30")
	_eq(sim.monsters[0].move_speed(), 64 * 70 / 100, "Chill is -30% move speed")


func _test_winter_howl() -> void:
	var sim := _arena_sheets([_holding("vanguard_b1", [["hoarfang", "rainbow"]])], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 130, "y": 100, "role": "normal"}, {"kind": "goblin", "x": 100, "y": 140, "role": "warden"},
			{"kind": "goblin", "x": 160, "y": 100, "role": "normal"}])
	var w := sim.monsters[1]
	w.state = Monster.ST_WINDUP
	w.target = 0
	var d := sim.delvers[0]
	var soul := d.soul
	_press_bar(sim, 0)
	_eq(d.soul, soul - 40, "Winter Howl costs 40 soul power")
	_eq(d.bar_cd[0], 900, "and waits 900 ticks")
	_eq([sim.monsters[0].state, sim.monsters[0].stagger_len], [Monster.ST_STAGGER, 60], "a normal monster within 48 px is stunned for 60 ticks")
	_check(w.state != Monster.ST_WINDUP and w.state != Monster.ST_STAGGER, "a warden's telegraph is interrupted, not stunned")
	_eq(sim.monsters[2].state, Monster.ST_IDLE, "nothing beyond 48 px")
	_eq(sim.monsters[0].afflict("stun", 60, 0)[1], 0, "no new stun soon after")


func _test_glacier_charge() -> void:
	var sim := _arena_sheets([_holding("vanguard_b1", [["hoarfang", "rainbow"]])], [{"x": 100, "y": 100}],
			[{"kind": "goblin", "x": 130, "y": 100, "role": "normal"}, {"kind": "goblin", "x": 160, "y": 102, "role": "normal"}])
	var d := sim.delvers[0]
	var soul := d.soul
	_press_bar(sim, 1)
	_eq(d.state, Delver.ST_CHARGE, "E is Glacier Charge")
	_eq(d.soul, soul - 30, "it costs 30 soul power")
	_eq(d.bar_cd[1], 600, "and waits 600 ticks")
	var x0 := sim.monsters[0].x
	_run_events(sim, 12)
	_eq(sim.monsters[0].hp, 70 - 23, "200% to each enemy on the line: 20 x 117 / 100 = 23")
	_eq(sim.monsters[1].hp, 70 - 23, "every enemy on it, once")
	_check(sim.monsters[0].x >= x0 + (32 << 16), "a 32 px knockback")
	_eq(d.x, 196 << 16, "96 px in 12 ticks")


func _test_essence_passives() -> void:
	# Numbing Edge: every 4th melee hit numbs, counted across all targets.
	var edge := _arena_sheets([_holding("vanguard_b1", [["goblin", "green"]])], [{"x": 100, "y": 100}], [_dummy(115, 100), _dummy(400, 250)])
	var dummy := edge.monsters[0]
	for k in 3:
		edge._hit_monster(edge.delvers[0], dummy, 100)
	_eq(dummy.st.left("numb"), 0, "three hits: no Numb")
	edge._hit_monster(edge.delvers[0], dummy, 100)
	_eq(dummy.st.left("numb"), 45, "the 4th melee hit numbs for 45 ticks")
	# Tainted Shot: ranged hits poison, 2 fixed every 15 ticks for 150; goblins for half.
	var shot := _arena_sheets([_holding("ranger_b1", [["goblin_slinger", "grey"]])], [{"x": 100, "y": 100}],
			[_dummy(150, 100), {"kind": "goblin", "x": 100, "y": 150, "role": "normal"}])
	shot._arrow_hits(Projectile.loose(900, shot.delvers[0], 0, 100, false), shot.monsters[0])
	_eq(shot.monsters[0].st.left("poison"), 150, "Tainted Shot poisons for 150 ticks")
	var hp := shot.monsters[0].hp
	_run_events(shot, 150)
	_eq(shot.monsters[0].hp, hp - 20, "10 pulses of 2")
	shot._arrow_hits(Projectile.loose(901, shot.delvers[0], 64, 100, false), shot.monsters[1])
	_eq(shot.monsters[1].st.left("poison"), 75, "goblins resist poison: 75 ticks")
	# Thick Pelt: the catalogue's example, a cold heavy of 52 on the Vanguard sheet.
	var pelt := _arena_sheets([Content.baseline("vanguard_b1").duplicate(true)], [{"x": 100, "y": 100}], [_dummy(130, 100)])
	var pd := pelt.delvers[0]
	var before := pd.hp
	pelt.hurt_delver(pd, 52, pelt.monsters[0], "cold")
	_eq(before - pd.hp, 39, "52 x 95 / 100 = 49, x 80 / 100 = 39")
	# Tyrant's Hide: -10% physical above 70% health, off below.
	var hide := _arena_sheets([_holding("vanguard_b1", [["hoarfang", "rainbow"]])], [{"x": 100, "y": 100}], [_dummy(130, 100)])
	var hd := hide.delvers[0]
	var full := hd.hp
	hide.hurt_delver(hd, 52, hide.monsters[0])
	_eq(full - hd.hp, 49 * 90 / 100, "above 70%: 49 x 90 / 100")
	hd.hp = hd.max_hp / 2
	var half := hd.hp
	hide.hurt_delver(hd, 52, hide.monsters[0])
	_eq(half - hd.hp, 49, "below 70%: the full 49")
	# Bloodscent: a view of the wounded within 160 px.
	var scent := _arena_sheets([_holding("striker_b1", [["razorhound", "red"]])], [{"x": 100, "y": 100}], [_dummy(200, 100), _dummy(300, 100)])
	_eq(scent.bloodscent_for(0).size(), 0, "nobody wounded")
	scent.monsters[0].hp = 100
	scent.monsters[1].hp = 100
	_eq(scent.bloodscent_for(0), [scent.monsters[0]] as Array[Monster], "under 50% and within 160 px")


func _test_soul_power() -> void:
	var sim := _arena_sheets([Content.baseline("vanguard_b1").duplicate(true)], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var d := sim.delvers[0]
	_eq(d.max_soul, 40, "20 + SOUL 10 + 10 for level 2")
	_press_bar(sim, 0)
	_eq(d.soul100, (40 - 25) * 100, "Frost Slam spent 25")
	while sim.tick % 60 != 0:
		sim.step(SimInput.neutral())
	sim.step(SimInput.neutral())
	_eq(d.soul100, 1500 + 40, "every 60 ticks: max x (100 + SRG) / 100 = 40 hundredths")
	d.bar_cd[0] = 0
	d.soul100 = 2499
	_press_bar(sim, 0)
	_eq(sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "active").size(), 0, "refused without the full cost")


## Every slice active, used in the training yard next to its dummy.
func _test_actives_in_the_yard() -> void:
	var cases := [["goblin", "green", 0], ["goblin_slinger", "grey", 0], ["razorhound", "red", 0], ["yeti", "white", 0],
			["hoarfang", "rainbow", 0], ["hoarfang", "rainbow", 1]]
	for c: Array in cases:
		var sheet := _holding("vanguard_b1", [[c[0], c[1]]])
		var sim := Sim.create({"seed": _seed(40), "rift": 0, "party": [{"slot": 0, "sheet": sheet}]})
		var d := sim.delvers[0]
		d.x = (240 - 20) << 16
		d.y = 144 << 16
		var id := String(d.bar[int(c[2])]["active"]["id"])
		var hp := sim.monsters[0].hp
		_press_bar(sim, int(c[2]))
		_run_events(sim, 40)
		_check(d.bar_cd[int(c[2])] > 0, "%s works in the training yard" % id)
		if id in ["lunge", "frost_slam", "glacier_charge"]:
			_check(sim.monsters[0].hp < hp, "%s strikes the dummy" % id)


static func _sha(parts: Array) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for part: Variant in parts:
		ctx.update(part if part is PackedByteArray else String(part).to_utf8_buffer())
	return ctx.finish()


const CAVES := 2


static func _cave_seed(k: int) -> PackedByteArray:
	var s := PackedByteArray()
	s.resize(32)
	for i in 32:
		s[i] = (k * 37 + i * 11) & 0xFF
	return s


## Seeded Generation's worked example: the zone seed of "noonfall example bell" walks
## 10, 9, 8, 4, 0, 1, and Floor 1's slice table names the rooms.
func _test_caves_example_walk() -> void:
	var zone := _sha([_sha([_sha(["noonfall example bell"]), "floor:1"]), "zone:north"])
	var probe := Rng.stream(zone, Rng.STREAM_LAYOUT)
	_eq([probe.next_u32(), probe.next_u32()], [393364202, 1765021958], "the example's first two layout draws")
	var spec: Dictionary = Content.rift_by_number(CAVES)["layout"]
	var built := Rooms.build(spec, Rng.stream(zone, Rng.STREAM_LAYOUT))
	_eq(built["order"], [10, 9, 8, 4, 0, 1] as Array[int], "the walk is 10, 9, 8, 4, 0, 1")
	var roles := Rooms.roles(built)
	_eq([roles[10], roles[9], roles[8], roles[4], roles[0], roles[1]],
			["entry", "first_fight", "gallery", "kennel", "cache", "rift_chamber"],
			"cell 10 Entry, 9 First fight, 8 Gallery, 4 Kennel, 0 Cache, 1 Rift chamber")


func _test_caves_layouts() -> void:
	var spec: Dictionary = Content.rift_by_number(CAVES)["layout"]
	var a := Rooms.build(spec, Rng.stream(_cave_seed(1), Rng.STREAM_LAYOUT))
	var b := Rooms.build(spec, Rng.stream(_cave_seed(1), Rng.STREAM_LAYOUT))
	_eq(a, b, "one seed always gives the same six rooms")
	var differ := false
	for k in range(2, 12):
		if Rooms.build(spec, Rng.stream(_cave_seed(k), Rng.STREAM_LAYOUT))["order"] != a["order"]:
			differ = true
	_check(differ, "other seeds give other walks")
	var ok_all := true
	for k in 50:
		var sim := Sim.create({"seed": _cave_seed(100 + k), "rift": CAVES, "party": [{"slot": 0, "sheet": _bare("striker_b1")}]})
		var rooms: Array = sim.layout["rooms"]
		var okay: bool = rooms.size() == 6
		for r: Dictionary in rooms:
			var tw := int(r["w"]) / 16
			var th := int(r["h"]) / 16
			okay = okay and tw >= 16 and tw <= 28 and th >= 10 and th <= 16
		# The guard: a flood fill from the entry reaches every room.
		var g := sim.grid
		var start := g.key(Grid.tile_of(sim.delvers[0].x), Grid.tile_of(sim.delvers[0].y))
		var seen := {start: true}
		var queue: Array[int] = [start]
		while not queue.is_empty():
			var node: int = queue.pop_back()
			for step: Array in [[0, -1], [1, 0], [0, 1], [-1, 0]]:
				var tx: int = node % g.w + int(step[0])
				var ty: int = node / g.w + int(step[1])
				if not g.blocked(tx, ty) and not seen.has(g.key(tx, ty)):
					seen[g.key(tx, ty)] = true
					queue.append(g.key(tx, ty))
		for r: Dictionary in rooms:
			okay = okay and seen.has(g.key((int(r["x"]) + int(r["w"]) / 2) / 16, (int(r["y"]) + int(r["h"]) / 2) / 16))
		var roles: Array = []
		for r: Dictionary in rooms:
			roles.append(String(r["role"]))
		roles.sort()
		okay = okay and roles == ["cache", "entry", "first_fight", "gallery", "kennel", "rift_chamber"]
		ok_all = ok_all and okay
	_check(ok_all, "on 50 seeds: six rooms of canon size, all six roles, every room reached from the entry")


func _test_caves_packs() -> void:
	var solo := Sim.create({"seed": _cave_seed(3), "rift": CAVES, "party": [{"slot": 0, "sheet": _bare("striker_b1")}]})
	_eq(solo.monsters.size(), 12, "solo: 12 monsters")
	_eq([solo.arena_w, solo.arena_h], [4 * 32 * 16, 3 * 20 * 16], "a 4 x 3 grid of 32 x 20 tile cells")
	var by_role := {}
	for m in solo.monsters:
		var role := String(solo.layout["roles"][m.pack])
		if not by_role.has(role):
			by_role[role] = []
		(by_role[role] as Array).append(m.kind)
	for role: String in by_role:
		(by_role[role] as Array).sort()
	_eq(by_role, {"first_fight": ["goblin", "goblin"], "gallery": ["goblin", "goblin_slinger", "goblin_slinger"],
			"kennel": ["razorhound", "razorhound", "razorhound"],
			"rift_chamber": ["goblin", "goblin", "goblin_slinger", "razorhound"]}, "each room holds its slice pack")
	_eq(solo.snares.size(), 1, "one goblin snare, in the Cache")
	_check(solo.snares[0].armed(), "laid and armed")
	_eq(int(solo.layout["rift_mouth"]["rift"]), 1, "the Rift chamber holds the mouth of the Rimehollow")
	_eq(int(solo.time_limit), 18000, "a 10-minute timer")
	var sheets: Array = []
	for _k in 3:
		sheets.append(_bare("striker_b1"))
	var party: Array = []
	for k in 3:
		party.append({"slot": k, "sheet": sheets[k]})
	var trio := Sim.create({"seed": _cave_seed(3), "rift": CAVES, "party": party})
	_eq(trio.monsters.size(), 24, "a party of three meets 24")


## A solo explorer walks the rooms in depth order (never attacking) and records which monster
## types notice it: the layout always lets a delver meet all three.
func _test_caves_meet_all_three() -> void:
	var all_ok := true
	for k in 10:
		var sim := Sim.create({"seed": _cave_seed(k), "rift": CAVES, "party": [{"slot": 0, "sheet": _bare("vanguard_b1")}]})
		var rooms: Array = (sim.layout["rooms"] as Array).duplicate()
		rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["depth"]) < int(b["depth"]) or (int(a["depth"]) == int(b["depth"]) and int(a["cell"]) < int(b["cell"])))
		var kinds := {}
		for m in sim.monsters:
			kinds[m.id] = m.kind
		var met := {}
		var goal := 0
		var path: Array[int] = []
		var d := sim.delvers[0]
		while not sim.is_over() and sim.tick < 18000 and met.size() < 3 and goal < rooms.size():
			var r: Dictionary = rooms[goal]
			var gx := (int(r["x"]) + int(r["w"]) / 2) << 16
			var gy := (int(r["y"]) + int(r["h"]) / 2) << 16
			if Geo.dist2_px(d.x, d.y, gx, gy) <= 24 * 24:
				goal += 1
				path.clear()
				continue
			if path.is_empty() or sim.tick % 30 == 0:
				path = sim.grid.find_path(Grid.tile_of(d.x), Grid.tile_of(d.y), Grid.tile_of(gx), Grid.tile_of(gy))
			var tx := gx
			var ty := gy
			while not path.is_empty():
				var c := sim.grid.centre(path[0])
				if Geo.dist2_px(d.x, d.y, c[0], c[1]) > 64:
					tx = c[0]
					ty = c[1]
					break
				path.remove_at(0)
			var heading := Geo.heading(d.x, d.y, tx, ty)
			sim.step(SimInput.pack(Geo.move_for(heading), heading, 0, 0))
			for e: Dictionary in sim.events:
				if e["type"] == "alert" and int(e["slot"]) == 0:
					met[kinds[int(e["monster"])]] = true
		var ok := met.has("goblin") and met.has("goblin_slinger") and met.has("razorhound")
		if not ok:
			print("      seed %d met %s by tick %d" % [k, str(met.keys()), sim.tick])
		all_ok = all_ok and ok
	_check(all_ok, "on 10 seeds a solo delver meets Goblins, Goblin Slingers and Razorhounds")


## The floor's timer: no exit; at tick 18,000 the run ends ("timeout") and every living delver
## returns. The pilot fights and may fall; a second delver waits in the Entry room.
func _test_caves_timer() -> void:
	var party := [{"slot": 0, "sheet": _fresh("striker_b1")}, {"slot": 1, "sheet": _fresh("ranger_b1")}]
	var sim := Sim.create({"seed": _cave_seed(4), "rift": CAVES, "party": party})
	while not sim.is_over() and sim.tick < 20000:
		var row := Pilot.record(sim, 0) + SimInput.neutral()
		sim.step(row)
	var res := sim.result()
	_eq(String(res["outcome"]), "timeout", "the run ends at the timer")
	_eq(int(res["ticks"]), 18000, "at tick 18,000")
	var waiter: Dictionary = res["delvers"][1]
	_check(bool(waiter["alive"]) and waiter["death"] == null, "the living delver returns")
	var fighter: Dictionary = res["delvers"][0]
	_eq(bool(fighter["alive"]), sim.delvers[0].alive(), "C11 says whether the fighter stands")
	_check(bool(fighter["alive"]) or (int(fighter["death"]["tick"]) > 0 and not String(fighter["death"]["cause"]).is_empty()), "a fall has its tick and cause")
	_eq(int(fighter["xpGained"]), sim.delvers[0].xp, "C11 XP: a fresh character's gain is all its XP")
	_eq((fighter["firstKills"] as Array).size(), sim.delvers[0].first_kills_run.size(), "C11 first kills")


const RIME := 1


## Raises a created delver's sub-stat past what a legal sheet could hold (deep health for route tests,
## luck for crit tests): the audit refuses such a sheet at Sim.create, so tests set it afterwards.
static func _raise(sim: Sim, slot: int, code: String, value: int) -> void:
	var d := sim.delvers[slot]
	d.base_stats = d.base_stats.duplicate()
	d.base_stats[code] = value
	d.recompute()
	d.hp = d.max_hp


static func _rime(ids: Array[String], seed_tag: int, bare: bool = true) -> Sim:
	var party: Array = []
	for slot in ids.size():
		party.append({"slot": slot, "sheet": _bare(ids[slot]) if bare else Content.baseline(ids[slot]).duplicate(true)})
	return Sim.create({"seed": _seed(seed_tag), "rift": RIME, "party": party})


static func _brazier(sim: Sim, name: String) -> Brazier:
	for z in sim.braziers:
		if z.name == name:
			return z
	return null


static func _door(sim: Sim, id: String) -> Dictionary:
	for d in sim.doors:
		if String(d["id"]) == id:
			return d
	return {}


func _test_rimehollow_map() -> void:
	var sim := _rime(["vanguard_b1"] as Array[String], 50)
	_eq([sim.arena_w, sim.arena_h], [512, 1312], "32 x 82 tiles")
	_check(sim.sealed(), "a sealed rift")
	var d := sim.delvers[0]
	_eq(Grid.tile_of(d.y), 79, "the party spawns on row 79")
	_check(sim._in_room(d.x, d.y, "tunnel"), "in the entry tunnel")
	_check(bool(_door(sim, "tunnel_hall")["open"]), "tunnel to hall is always open")
	_check(not bool(_door(sim, "hall_den")["open"]) and not bool(_door(sim, "den_arena")["open"]), "the other doors start shut")
	_check(sim.grid.blocked(15, 39) and sim.grid.blocked(16, 22), "a shut door is wall")
	_eq(sim.braziers.size(), 7, "seven braziers")
	_check(sim.grid.blocked(10, 47) and sim.grid.blocked(6, 4), "a brazier is one solid tile")
	for p: Array in [[15, 5], [21, 10], [15, 15], [9, 10]]:
		_check(sim.grid.blocked(int(p[0]) + 1, int(p[1]) + 1), "pillar at %s is solid 2 x 2" % str(p))
	_check(not sim.grid.clear_line((15 * 16 - 40) << 16, (6 * 16) << 16, (17 * 16 + 40) << 16, (6 * 16) << 16), "a pillar blocks the line")
	var counts := {}
	for m in sim.monsters:
		var room := String(m.def.get("room", "arena" if m.role == "warden" else ""))
		counts[room] = int(counts.get(room, 0)) + 1
	_eq(counts, {"hall": 1, "den": 2, "arena": 1}, "solo: 1 hall Yeti, 2 den Yetis, the warden")
	var warden := sim.monsters[-1]
	_eq([warden.kind, warden.role, warden.x >> 16, warden.y >> 16, warden.max_hp], ["hoarfang", "warden", 256, 176, 3300], "Hoarfang at (256, 176), 3,300 HP")
	var trio := _rime(["vanguard_b1", "striker_b1", "ranger_b1"] as Array[String], 50)
	var tc := {}
	for m in trio.monsters:
		tc[String(m.def.get("room", "arena"))] = int(tc.get(String(m.def.get("room", "arena")), 0)) + 1
	_eq(tc, {"hall": 2, "den": 4, "arena": 1}, "for three: 2 and 4 Yetis")
	_eq(trio.monsters[-1].max_hp, 8580, "Hoarfang for three: 8,580")
	var fires := {}
	var points := {}
	for k in 40:
		var s := _rime(["vanguard_b1"] as Array[String], 60 + k)
		fires[s.braziers[s.first_fire].name] = true
		points[[s.monsters[0].x, s.monsters[0].y]] = true
		_check(s.braziers[s.first_fire].room == "arena", "the first fire is an arena brazier")
	_eq(fires.size(), 4, "the seed chooses each of A1 to A4")
	_eq(points.size(), 3, "the hall Yeti takes each of its three seeded points")


func _test_hypothermia() -> void:
	var sim := _rime(["vanguard_b1", "striker_b1"] as Array[String], 51)
	var s := sim.delvers[1]
	var pelted := _rime(["vanguard_b1"] as Array[String], 51, false)
	for _k in 154:
		sim.step(SimInput.neutral_row(2))
		pelted.step(SimInput.neutral())
	_eq(s.cold, 308, "154 ticks in the tunnel: 308 stacks")
	_eq(String(sim.cold_stage(s)["name"]), "shivering", "Shivering")
	_eq(pelted.delvers[0].cold, 154, "with Thick Pelt: 154")
	_eq(String(pelted.cold_stage(pelted.delvers[0])["name"]), "warm", "still Warm")
	var stages := {0: ["warm", 100, 0, 100, 25], 300: ["shivering", 90, 0, 100, 25], 600: ["stiff", 80, 2, 125, 25],
			900: ["frostbitten", 70, 4, 150, 35], 1200: ["frozen", 70, 4, 150, 35]}
	for stacks: int in stages:
		s.cold = stacks
		var st := sim.cold_stage(s)
		_eq([String(st["name"]), int(st["speed"]), int(st["recovery"]), int(st["cold_taken"]), sim.dodge_cost(s)], stages[stacks], "stage at %d stacks" % stacks)
	s.cold = 899
	_eq(String(sim.cold_stage(s)["name"]), "stiff", "899 is still Stiff")
	# A cold heavy of 52 on a Frostbitten delver: 78 before armour (MR 0 here).
	s.cold = 900
	var hp := s.hp
	sim.hurt_delver(s, 52, sim.monsters[0], "cold")
	_eq(hp - s.hp, 78, "52 x 150 / 100 = 78")
	# Frozen: 3 fixed damage every 30 ticks.
	s.cold = 1200
	hp = s.hp
	var fixed := 0
	for _k in 60:
		sim.step(SimInput.neutral_row(2))
		fixed += sim.events.filter(func(e: Dictionary) -> bool: return e.has("fixed") and int(e["target"]) == 1).size()
	_eq(fixed, 2, "Frozen: 3 fixed every 30 ticks")
	_eq(hp - s.hp, 6, "6 in 60 ticks")
	# Slows do not add: the larger applies.
	s.cold = 600
	var y_stiff := s.y
	sim.step(SimInput.neutral() + SimInput.pack(13, 192, 0, 0))
	_eq(y_stiff - s.y, ((s.speed * 80 / 100) << 16) / Fx.TICKS, "Stiff alone: 80% speed")
	s.st.ticks[Status.index("chill")] = 60
	var y0 := s.y
	sim.step(SimInput.neutral() + SimInput.pack(13, 192, 0, 0))
	_eq(y0 - s.y, ((s.speed * 70 / 100) << 16) / Fx.TICKS, "Chill (-30%) beats Stiff (-20%), and they do not add")


func _test_braziers() -> void:
	var sim := _rime(["vanguard_b1"] as Array[String], 52)
	var d := sim.delvers[0]
	var h1 := _brazier(sim, "H1")
	d.x = (10 * 16 + 8) << 16
	d.y = (48 * 16 + 8) << 16
	for _k in 23:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_check(not h1.lit(), "not lit after 23 ticks")
	sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_check(h1.lit(), "a 24-tick channel lights it")
	_eq(h1.ticks_left, 1800, "it burns 1,800 ticks")
	var cold := 300
	d.cold = cold
	sim.step(SimInput.neutral())
	_eq(d.cold, cold - 6, "within 64 px of fire: -6 a tick")
	# Moving breaks a channel.
	var h2 := _brazier(sim, "H2")
	d.x = (21 * 16 + 8) << 16
	d.y = (48 * 16 + 8) << 16
	for _k in 20:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	sim.step(SimInput.pack(1, 0, SimInput.INTERACT, 0))
	_eq(h2.channel_ticks, 0, "moving breaks the channel")
	# Burnt out: spent for 900 ticks, then it can be lit again.
	h1.ticks_left = 1
	sim.step(SimInput.neutral())
	_eq(h1.state, Brazier.SPENT, "after 1,800 ticks it is spent")
	_eq(h1.ticks_left, 900, "for 900 ticks")
	d.x = (10 * 16 + 8) << 16
	d.y = (48 * 16 + 8) << 16
	for _k in 30:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_eq(h1.state, Brazier.SPENT, "a spent brazier cannot be lit")
	h1.ticks_left = 1
	sim.step(SimInput.neutral())
	_eq(h1.state, Brazier.UNLIT, "then it is unlit again")
	# Heat from two braziers does not add.
	var both := _rime(["vanguard_b1"] as Array[String], 53)
	_brazier(both, "A1").light(1800)
	_brazier(both, "A4").light(1800)
	var bd := both.delvers[0]
	bd.x = (6 * 16 + 8) << 16
	bd.y = (10 * 16 + 8) << 16
	bd.cold = 600
	both.step(SimInput.neutral())
	_check(bd.cold == 594 or bd.cold == 602, "two fires warm no faster than one")


func _test_doors_and_seal() -> void:
	var sim := _rime(["vanguard_b1"] as Array[String], 54)
	var hall: Array[Monster] = []
	var den: Array[Monster] = []
	for m in sim.monsters:
		if String(m.def.get("room", "")) == "hall":
			hall.append(m)
		elif String(m.def.get("room", "")) == "den":
			den.append(m)
	_brazier(sim, "H1").light(1800)
	_brazier(sim, "H2").light(1800)
	sim.step(SimInput.neutral())
	_check(not bool(_door(sim, "hall_den")["open"]), "both fires burning is not enough while a Yeti lives")
	for m in hall:
		_kill(sim, 0, m)
	_brazier(sim, "H1").state = Brazier.UNLIT
	sim.step(SimInput.neutral())
	_check(not bool(_door(sim, "hall_den")["open"]), "nor is a clear hall with one fire out")
	_brazier(sim, "H1").light(1800)
	sim.step(SimInput.neutral())
	_check(bool(_door(sim, "hall_den")["open"]), "the hall clear and both braziers burning on one tick: the den door opens")
	_check(not sim.grid.blocked(15, 39), "and is floor")
	for m in den:
		_kill(sim, 0, m)
	sim.step(SimInput.neutral())
	_check(bool(_door(sim, "den_arena")["open"]), "the den clear: the arena door opens")
	var d := sim.delvers[0]
	d.x = (15 * 16 + 8) << 16
	d.y = (18 * 16 + 8) << 16
	sim.step(SimInput.neutral())
	var entered := sim.first_in
	_check(entered >= 0, "the first delver steps into the arena")
	while sim.seal_tick < 0 and sim.tick < entered + 200:
		sim.step(SimInput.neutral())
	_eq(sim.seal_tick, entered + 90, "it seals 90 ticks later")
	_check(not bool(_door(sim, "den_arena")["open"]) and sim.grid.blocked(15, 21), "the arena door shuts")
	_check(sim.braziers[sim.first_fire].lit(), "and the seeded arena brazier burns from the seal")
	_eq(sim.enrage_tick(), sim.seal_tick + 10800, "the enrage clock starts at the seal")
	var late := _rime(["vanguard_b1"] as Array[String], 55)
	_eq(late.enrage_tick(), 3600 + 10800, "unsealed, it starts at tick 3,600: 14,400 at most")


func _test_rimehollow_spoils() -> void:
	var sim := _rime(["vanguard_b1", "striker_b1"] as Array[String], 56)
	var yeti: Monster = null
	for m in sim.monsters:
		if m.kind == "yeti":
			yeti = m
			break
	sim._drop_orb(yeti, 1)
	_eq(sim.orbs.size(), 1, "a Yeti orb for the killing blow")
	_check(sim.orbs[0].held, "held")
	_eq([sim.orbs_for(0).size(), sim.orbs_for(1).size()], [0, 0], "nobody sees it before the warden falls")
	var warden := sim.monsters[-1]
	_kill(sim, 0, warden)
	var clear := sim.tick
	sim.step(SimInput.neutral_row(2))
	_eq(String(sim.result()["outcome"]), "clear", "the warden falls: clear")
	_eq(int(sim.result()["clearTick"]), clear + 1, "clearTick is its fall")
	_eq([sim.orbs_for(0).size(), sim.orbs_for(1).size()], [0, 1], "the orb appears for its killer alone")
	while not sim.is_over() and sim.tick < clear + 2000:
		sim.step(SimInput.neutral_row(2))
	_eq(sim.tick, int(sim.result()["clearTick"]) + 900, "is_over() at clearTick + 900")
	# 5% a Yeti kill inside the rift.
	var drops := 0
	for k in 400:
		var s := _rime(["vanguard_b1"] as Array[String], 200 + k)
		var y: Monster = s.monsters[0]
		_kill(s, 0, y)
		drops += s.orbs.size()
	_check(drops >= 8 and drops <= 34, "about 5%% of Yeti kills drop an orb (%d of 400)" % drops)


## A record that walks a delver towards a point, by A* round walls.
static func _walker(sim: Sim, d: Delver, gx: int, gy: int) -> PackedByteArray:
	var tx := gx
	var ty := gy
	var step := (d.speed << 16) / Fx.TICKS
	var direct := Geo.heading(d.x, d.y, gx, gy)
	var units := SimInput.move_units(Geo.move_for(direct))
	if not (sim.grid.clear_line(d.x, d.y, gx, gy) and sim.body_fits(d.x + Fx.mul(Geo.cos_u(units), step), d.y + Fx.mul(Geo.sin_u(units), step), Delver.RADIUS)):
		var path := sim.grid.find_path(Grid.tile_of(d.x), Grid.tile_of(d.y), Grid.tile_of(gx), Grid.tile_of(gy))
		while not path.is_empty():
			var c := sim.grid.centre(path[0])
			if Geo.dist2_px(d.x, d.y, c[0], c[1]) > 64:
				tx = c[0]
				ty = c[1]
				break
			path.remove_at(0)
	var heading := Geo.heading(d.x, d.y, tx, ty)
	return SimInput.pack(Geo.move_for(heading), heading, 0, 0)


## A Rimehollow run with the party already in the arena (the fight clock running). `bon`
## gives the test delvers deep health so the pattern can be watched; the rest is the Baseline.
static func _hall(ids: Array[String], seed_tag: int, bon: int = 0) -> Sim:
	var party: Array = []
	for slot in ids.size():
		party.append({"slot": slot, "sheet": _bare(ids[slot])})
	var sim := Sim.create({"seed": _seed(seed_tag), "rift": RIME, "party": party})
	if bon > 0:
		for slot in ids.size():
			_raise(sim, slot, "BON", bon)
	for d in sim.delvers:
		d.x = (32 + 200 + 16 * d.slot) << 16
		d.y = (16 + 300) << 16
	return sim


static func _warden(sim: Sim) -> Monster:
	for m in sim.monsters:
		if m.role == "warden":
			return m
	return null


## The tick each move's warning starts, relative to the fight clock's first tick.
static func _warnings(sim: Sim, ticks: int, keep: Callable = Callable()) -> Array:
	var w := _warden(sim)
	var start := -1
	var out: Array = []
	for _k in ticks:
		sim.step(SimInput.neutral_row(sim.delvers.size()))
		if keep.is_valid():
			keep.call(sim)
		if start < 0 and w.w_started:
			start = sim.tick - 1
		for e: Dictionary in sim.events:
			if e["type"] == "telegraph_start" and int(e["monster"]) == w.id and String(e["attack"]) != "volley":
				out.append([int(e["tick"]) - start, String(e.get("kind", e["attack"]))])
	return out


static func _no_pillars(sim: Sim) -> void:
	for k in sim.pillars.size():
		if bool(sim.pillars[k]["standing"]):
			sim.shatter_pillar(k)


func _test_hoarfang_health() -> void:
	var want := [3300, 5940, 8580, 11220, 13860]
	for players in range(1, 6):
		var ids: Array[String] = []
		for _k in players:
			ids.append("vanguard_b1")
		_eq(_warden(_rime(ids, 70)).max_hp, want[players - 1], "Hoarfang for %d" % players)
	var h := Content.monster("hoarfang")
	_eq([int(h["radius"]), int(h["speed"]) / 30], [31, 2], "body radius 31 (the 128 px redraw, from 16), walks 2 px a tick")
	_eq(int(h["moves"]["charge"]["speed"]), 8, "charges 8 px a tick")


func _test_hoarfang_rotation() -> void:
	var sim := _hall(["vanguard_b1"] as Array[String], 71, 600)
	_no_pillars(sim)          # no pillar to Daze him: the bare rotation
	var heal := func(s: Sim) -> void:
		for d in s.delvers:
			d.hp = d.max_hp
			d.cold = 0
	var got := _warnings(sim, 640, heal)
	_eq(got.slice(0, 6), [[40, "cone"], [110, "cone"], [150, "charge"], [340, "cone"], [410, "cone"], [450, "charge"]],
			"phase 1: Cleave at 40 and 110, Charge mark at 150, looping every 300")
	# The Cleave: a 90 degree cone of 72 px aimed at the nearest delver, landing 20 ticks later for 52.
	var c := _hall(["vanguard_b1", "striker_b1"] as Array[String], 72)
	_no_pillars(c)
	var w := _warden(c)
	w.x = (32 + 224) << 16
	w.y = (16 + 160) << 16
	c.delvers[0].x = w.x + (40 << 16)
	c.delvers[0].y = w.y
	c.delvers[1].x = w.x - (100 << 16)
	c.delvers[1].y = w.y
	var hits: Array = []
	var aimed := -1
	for _k in 70:
		c.delvers[0].x = w.x + (40 << 16)
		c.delvers[0].y = w.y
		c.step(SimInput.neutral_row(2))
		for e: Dictionary in c.events:
			if e["type"] == "telegraph_start" and String(e.get("kind", e["attack"])) == "cone":
				aimed = w.aim
			if e["type"] == "hit" and int(e["target"]) <= 1 and int(e["by"]) == w.id:
				hits.append([int(e["target"]), int(e["amount"])])
	_eq(aimed, Geo.heading(w.lock_x, w.lock_y, c.delvers[0].x, c.delvers[0].y), "the Cleave aims at the nearest delver")
	_eq(hits, [[0, 52 * 100 / 106]], "it hits that delver for 52 (49 after PR) and nobody behind him")


func _test_hoarfang_phases() -> void:
	var sim := _hall(["vanguard_b1", "striker_b1", "ranger_b1"] as Array[String], 73, 600)
	_no_pillars(sim)
	var w := _warden(sim)
	var events: Array = []
	for k in 2400:
		for d in sim.delvers:
			d.hp = d.max_hp
			d.cold = 0
		if k == 100:
			w.hp = w.max_hp * 70 / 100 + 1
		if k == 400:
			w.hp = w.max_hp * 70 / 100
		if k == 1100:
			w.hp = w.max_hp * 35 / 100
		sim.step(SimInput.neutral_row(3))
		events.append_array(sim.events)
	var roars := _of(events, "roar")
	_eq(roars.size(), 2, "two phase changes")
	_check(int(roars[0]["tick"]) > 400, "nothing changes above 70%")
	_eq(int(_of(events, "phase")[0]["tick"]) - int(roars[0]["tick"]), 60, "a 60-tick roar")
	var adds := _of(events, "add")
	_eq(adds.size(), Sim.pack_size(2, 3), "Yetis follow the pack row: 4 for three")
	_eq(int(adds[0]["tick"]) - int(roars[0]["tick"]), 30, "bursting from the wall on tick 30 of the first roar")
	_eq([int(adds[0]["x"]) >> 16, int(adds[0]["y"]) >> 16], [32 + 64, 16 + 16], "the first at (64, 16)")
	_eq([int(adds[3]["x"]) >> 16, int(adds[3]["y"]) >> 16], [32 + 288, 16 + 16], "the fourth at (288, 16)")
	_eq(w.w_phase, 2, "phase 3 at 35%")
	# A threshold is checked when an action ends: never inside a telegraph.
	for r: Dictionary in roars:
		var at := int(r["tick"])
		_check(not events.any(func(e: Dictionary) -> bool: return e["type"] == "telegraph_start" and int(e["monster"]) == w.id and int(e["tick"]) == at), "a roar never starts in a telegraph")
	# Phases are never skipped: from 100% straight to 10% still goes through phase 2.
	var skip := _hall(["vanguard_b1"] as Array[String], 74, 600)
	var sw := _warden(skip)
	var phases: Array[int] = []
	for k in 1200:
		skip.delvers[0].hp = skip.delvers[0].max_hp
		if k == 50:
			sw.hp = sw.max_hp / 10
		skip.step(SimInput.neutral())
		for e: Dictionary in skip.events:
			if e["type"] == "phase":
				phases.append(int(e["phase"]))
	_eq(phases, [2, 3], "10% health: phase 2, then phase 3 at the next action's end")
	# The Yetis die with Hoarfang.
	_kill(sim, 0, w)
	for m in sim.monsters:
		if int(m.def.get("add_of", -1)) == w.id:
			_check(not m.alive(), "an add dies with its warden")


func _test_hoarfang_charge() -> void:
	var sim := _hall(["vanguard_b1", "striker_b1"] as Array[String], 75)
	var w := _warden(sim)
	w.x = (32 + 224) << 16
	w.y = (16 + 160) << 16
	# Slot 1 is farthest, straight through the eastern pillar at (320, 160).
	sim.delvers[0].x = w.x
	sim.delvers[0].y = w.y + (40 << 16)
	sim.delvers[1].x = (32 + 420) << 16
	sim.delvers[1].y = w.y
	w.w_started = true
	w.w_clock = 150
	w.w_act = 3
	var events: Array = []
	for _k in 200:
		sim.delvers[0].hp = sim.delvers[0].max_hp
		sim.step(SimInput.neutral_row(2))
		events.append_array(sim.events)
	_eq(int(_of(events, "mark")[0]["slot"]), 1, "the Charge marks the farthest delver")
	var shattered := _of(events, "pillar_shattered")
	_eq(shattered.size(), 1, "a Charge that meets a pillar shatters it")
	_eq(int(shattered[0]["pillar"]), 1, "the eastern pillar")
	_check(not bool(sim.pillars[1]["standing"]) and not sim.grid.blocked(21, 10), "for the rest of the attempt; its tiles are floor")
	var dazed := _of(events, "dazed")
	_check(dazed.size() == 1 and int(dazed[0]["ticks"]) == 90, "and Dazes him for 90 ticks")
	var frozen := _hall(["vanguard_b1", "striker_b1"] as Array[String], 75)
	var fw := _warden(frozen)
	fw.w_started = true
	fw.w_daze = 90
	var clock_before := fw.w_clock
	for _k in 89:
		frozen.step(SimInput.neutral_row(2))
	_eq(fw.w_clock, clock_before, "the rotation clock is frozen while he is Dazed")
	frozen.step(SimInput.neutral_row(2))
	frozen.step(SimInput.neutral_row(2))
	_eq(fw.w_clock, clock_before + 1, "and runs on after 90 ticks")
	# Charge along an open line: delvers within 20 px of his centre take 52 blunt and 48 px knockback.
	var open := _hall(["vanguard_b1", "striker_b1"] as Array[String], 76)
	_no_pillars(open)
	var ow := _warden(open)
	ow.x = (32 + 100) << 16
	ow.y = (16 + 100) << 16
	open.delvers[1].x = (32 + 400) << 16
	open.delvers[1].y = ow.y
	open.delvers[0].x = (32 + 200) << 16
	open.delvers[0].y = ow.y + (10 << 16)
	ow.w_started = true
	ow.w_clock = 150
	ow.w_act = 3
	var y0 := open.delvers[0].y
	var hits: Array = []
	for _k in 60:
		open.step(SimInput.neutral_row(2))
		for e: Dictionary in open.events:
			if e["type"] == "hit" and int(e["target"]) == 0:
				hits.append(int(e["amount"]))
	_eq(hits, [52 * 100 / 106], "a delver beside the line is hit once for 52 blunt (49 after PR)")
	_check(open.delvers[0].x != (32 + 200) << 16 or open.delvers[0].y != y0, "and knocked back")


func _test_hoarfang_icefall() -> void:
	var sim := _hall(["vanguard_b1", "striker_b1"] as Array[String], 77)
	_no_pillars(sim)
	var w := _warden(sim)
	w.w_started = true
	w.w_phase = 1
	w.w_clock = 70
	w.w_act = 1
	var fire := sim.braziers[sim.first_fire]
	for z in sim.braziers:
		if z.room == "arena":
			fire = z
			break
	fire.light(1800)
	sim.delvers[1].x = fire.x() + (20 << 16)
	sim.delvers[1].y = fire.y()
	var events: Array = []
	for _k in 90:
		for d in sim.delvers:
			d.hp = d.max_hp
		sim.step(SimInput.neutral_row(2))
		events.append_array(sim.events)
	var volleys := events.filter(func(e: Dictionary) -> bool: return e["type"] == "telegraph_start" and String(e.get("attack", "")) == "volley")
	_eq(volleys.size(), 6, "three volleys, one circle on each of two delvers")
	_eq([int(volleys[2]["tick"]) - int(volleys[0]["tick"]), int(volleys[4]["tick"]) - int(volleys[0]["tick"])], [24, 48], "24 ticks apart")
	var cold_hits := events.filter(func(e: Dictionary) -> bool: return e["type"] == "hit" and int(e["target"]) == 1 and int(e["by"]) == w.id)
	_check(not cold_hits.is_empty() and int(cold_hits[0]["tick"]) - int(volleys[0]["tick"]) == 36, "a circle lands 36 ticks after its mark")
	_eq(int(cold_hits[0]["amount"]), 52, "52 cold (an element: MR 0, not PR)")
	_eq(fire.state, Brazier.SPENT, "a circle over a burning brazier puts it out")
	_check(fire.ticks_left > 0 and fire.ticks_left <= 300, "spent for 300 ticks instead of 900")


func _test_hoarfang_howl() -> void:
	var sim := _hall(["vanguard_b1", "striker_b1"] as Array[String], 78, 600)
	var w := _warden(sim)
	var centre := [(32 + 224) << 16, (16 + 160) << 16]
	w.w_started = true
	w.w_phase = 2
	w.w_clock = 0
	w.w_act = -1
	# Slot 0 shelters behind the western pillar (centre (128, 160)) at its shelter point (88, 160).
	var events: Array = []
	for _k in 100:
		sim.delvers[0].x = (32 + 88) << 16
		sim.delvers[0].y = (16 + 160) << 16
		sim.delvers[1].x = (32 + 300) << 16
		sim.delvers[1].y = (16 + 290) << 16
		for d in sim.delvers:
			d.hp = d.max_hp
		sim.step(SimInput.neutral_row(2))
		events.append_array(sim.events)
	_eq([w.x, w.y], centre, "phase 3 opens with a leap to the centre")
	var tele := events.filter(func(e: Dictionary) -> bool: return e["type"] == "telegraph_start" and String(e["attack"]) == "howl" and String(e["shape"]) == "all")
	_eq(tele.size(), 1, "Winter Howl")
	var stuns := events.filter(func(e: Dictionary) -> bool: return e["type"] == "status" and String(e["status"]) == "stun")
	_eq(stuns.size(), 1, "one stun")
	_eq([int(stuns[0]["target"]), int(stuns[0]["ticks"])], [1, 60], "the delver in the open is stunned for 60 ticks")
	_eq(int(stuns[0]["tick"]) - int(tele[0]["tick"]), 48, "48 ticks after the warning")
	_eq(sim.delvers[0].st.left("stun"), 0, "a standing pillar on the segment to his centre blocks the stun")
	var d := sim.delvers[1]
	var x0 := d.x
	sim.step(SimInput.neutral() + SimInput.pack(1, 0, 0, 0))
	_eq(d.x, x0, "a stunned delver accepts no input")


func _test_hoarfang_enrage() -> void:
	var sim := _hall(["vanguard_b1"] as Array[String], 79, 900)
	while not sim.is_over() and sim.tick < 15000:
		sim.delvers[0].hp = sim.delvers[0].max_hp
		sim.delvers[0].cold = 0
		sim.step(SimInput.neutral())
	_check(sim.seal_tick > 0, "the arena sealed")
	_eq(String(sim.result()["outcome"]), "enrage", "the attempt ends in an enrage")
	_eq(int(sim.result()["ticks"]), sim.seal_tick + 10800, "10,800 ticks after the seal")
	_eq(int(sim.result()["clearTick"]), 0, "with no clear")
	_eq(sim.result()["items"], [], "and no items")


func _test_hoarfang_loot() -> void:
	var counts := [0, 0]
	var seen_relic: Sim = null
	var seen_key: Sim = null
	for k in 300:
		var sim := _rime(["vanguard_b1", "striker_b1"] as Array[String], 400 + k)
		var w := _warden(sim)
		for d in sim.delvers:
			d.x = w.x + ((30 + 20 * d.slot) << 16)
			d.y = w.y
		var replica := Rng.stream(_seed(400 + k), Rng.STREAM_LOOT)
		_kill(sim, 1, w)
		var loot: Dictionary = sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "loot")[0]
		var r := [replica.below(100), replica.below(100), replica.below(100)]
		if [bool(loot["essence"]), bool(loot["relic"]), bool(loot["riftkey"])] != [r[0] < 33, r[1] < 33, r[2] < 66]:
			_check(false, "loot draws: essence < 33, relic < 33, riftkey < 66 on the loot stream")
			return
		counts[0] += 1 if bool(loot["essence"]) else 0
		counts[1] += 1 if bool(loot["relic"]) else 0
		if bool(loot["relic"]) and not bool(loot["riftkey"]) and seen_relic == null:
			seen_relic = sim
		if bool(loot["riftkey"]) and not bool(loot["relic"]) and seen_key == null:
			seen_key = sim
	_check(counts[0] > 60 and counts[0] < 140, "about a third drop the essence (%d of 300)" % counts[0])
	_check(seen_relic != null, "a relic drops on some seed")
	var sim := seen_relic
	_check(sim.orbs_for(1).is_empty() and sim.items.size() == 1 and sim.items[0].held, "held for the killing blow until the spoils")
	sim.step(SimInput.neutral_row(2))
	var it := sim.items[0]
	_check(not it.held and it.owner == 1, "the Rimeseal Ring appears beside its killer")
	_eq(sim.result()["items"], [{"id": "rimeseal_ring", "asset": null, "from": -1, "index": -1, "holder": -1, "taken": -1, "wear": 80, "wearSpent": 0}],
			"C11: in remains until picked up, a find with its full 80 uses")
	sim.delvers[1].x = it.x
	sim.delvers[1].y = it.y
	sim.step(SimInput.neutral_row(2))
	_eq(sim.result()["items"], [{"id": "rimeseal_ring", "asset": null, "from": -1, "index": -1, "holder": 1, "taken": -1, "wear": 80, "wearSpent": 0}],
			"C11: held by the slot that took it")
	var xp := sim.result()["delvers"] as Array
	_eq([int(xp[0]["xpGained"]), int(xp[1]["xpGained"])], [3, 3], "+3 warden XP to each delver within 240 px")
	_check(seen_key != null and seen_key.items.size() == 1 and seen_key.items[0].item == "riftkey" and seen_key.items[0].held,
			"a riftkey drops as an item, held for the killing blow")
	_eq(seen_key.result()["items"], [{"id": "riftkey", "rift": "rimehollow", "asset": null, "from": -1, "index": -1, "holder": -1, "taken": -1}],
			"C11: a riftkey names its rift and never wears")


## The note's never-dodges pilot: walks straight at its target (the adds first), attacks, uses
## its actives on cooldown, never rolls, never leaves a telegraph.
static func _reckless(sim: Sim, slot: int) -> PackedByteArray:
	var d := sim.delvers[slot]
	if not d.alive():
		return SimInput.neutral()
	var t: Monster = null
	for m in sim.monsters:
		if m.alive() and (int(m.def.get("add_of", -1)) >= 0 or m.role == "warden"):
			if t == null or (t.role == "warden" and m.role != "warden"):
				t = m
	if t == null:
		return SimInput.neutral()
	var aim := Geo.heading(d.x, d.y, t.x, t.y)
	var low := 0
	if sim.tick % 2 == 0:
		if d.active_cd == 0:
			low |= Delver.ACTIVE_KEY
		for k in mini(d.bar.size(), 3):
			if d.bar_cd[k] == 0:
				low |= Delver.BAR_KEYS[k]
	var reach := int(d.weapon.get("range", 24)) - 4 + t.radius
	if Geo.dist2_px(d.x, d.y, t.x, t.y) <= reach * reach or int(d.weapon.get("speed", 0)) > 0 and Geo.dist2_px(d.x, d.y, t.x, t.y) <= 120 * 120:
		return SimInput.pack(0, aim, SimInput.ATTACK | low, 0)
	return SimInput.pack(Geo.move_for(aim), aim, low, 0)


## With the Baseline sheets the never-dodging pilot does not clear (the flawless pilot that
## does is T-029's reference pilot).
func _test_hoarfang_never_dodging() -> void:
	var party: Array = []
	var ids: Array[String] = ["vanguard_b1", "striker_b1", "ranger_b1"]
	for k in 3:
		party.append({"slot": k, "sheet": Content.baseline(ids[k]).duplicate(true)})
	var sim := Sim.create({"seed": _seed(80), "rift": RIME, "party": party})
	for d in sim.delvers:
		d.x = (32 + 200 + 16 * d.slot) << 16
		d.y = (16 + 300) << 16
	while not sim.is_over() and sim.tick < 15000:
		var row := PackedByteArray()
		for d in sim.delvers:
			row.append_array(_reckless(sim, d.slot))
		sim.step(row)
	_check(String(sim.result()["outcome"]) != "clear", "a never-dodging Baseline party does not clear (%s at %d)" % [String(sim.result()["outcome"]), sim.tick])
	_eq(int(sim.result()["clearTick"]), 0, "no clear tick")


func _test_heavy_attacks() -> void:
	# Twin blades: HEAVY_GUARD is the heavy. 8 + 3 + 16 ticks (recovery after AGI 14: 14), 15 stamina.
	var sim := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(120, 100), _dummy(400, 250)])
	var d := sim.delvers[0]
	sim.monsters[0].aim = 128
	var starts: Array[int] = []
	var strikes: Array[int] = []
	for k in 30:
		sim.step(SimInput.pack(0, 0, SimInput.HEAVY_GUARD if k == 0 else 0, 0))
		for e: Dictionary in sim.events:
			if e["type"] == "attack_start":
				starts.append(k)
				_check(bool(e["heavy"]), "a heavy")
			if e["type"] == "attack_strike":
				strikes.append(k)
	_eq(strikes, [8] as Array[int], "a heavy lands after its doubled wind-up of 8")
	_eq(d.stamina(), 132 - 15, "a heavy costs 15 stamina")
	_eq(sim.monsters[0].hp, 300 - 17, "base x 2: 14 x 126 / 100 = 17, the canon's Striker heavy")
	_eq(d.heavy_recovery, 16 * (200 - 14) / 200, "its recovery is doubled (16, then Agility)")
	# Vanguard: attack pressed while Guard is up is the heavy, and lowers the shield.
	var v := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(120, 100), _dummy(400, 250)])
	var vd := v.delvers[0]
	v.monsters[0].aim = 128
	for _k in 3:
		v.step(SimInput.pack(0, 0, SimInput.HEAVY_GUARD, 0))
	_check(vd.guarding, "Guard up")
	v.step(SimInput.pack(0, 0, SimInput.HEAVY_GUARD | SimInput.ATTACK, 0))
	_check(vd.heavy and vd.state == Delver.ST_WINDUP and not vd.guarding, "attack in Guard is the heavy; the shield is down")
	for _k in 14:
		v.step(SimInput.pack(0, 0, SimInput.HEAVY_GUARD, 0))
	_eq(v.monsters[0].hp, 300 - 22, "the Vanguard's heavy: 20 x 113 / 100 = 22")
	_check(not vd.guarding, "and the shield stays down for the heavy's whole length")
	# The bow's heavy arrow: 200% of base.
	var r := _arena(["ranger_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(160, 100), _dummy(400, 250)])
	r.step(SimInput.pack(0, 0, SimInput.HEAVY_GUARD, 0))
	for _k in 40:
		r.step(SimInput.neutral())
	_eq(r.monsters[0].hp, 300 - 22, "a heavy arrow: 20 x 114 / 100 = 22")
	# Exhausted: no heavy. A heavy staggers a monster's wind-up for 10 ticks.
	var w := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	w.delvers[0].stamina100 = 1000
	w.step(SimInput.neutral())
	w.step(SimInput.pack(0, 0, SimInput.HEAVY_GUARD, 0))
	_eq(w.delvers[0].state, Delver.ST_IDLE, "no heavy while exhausted")
	var g := _arena_sheets([_bare("striker_b1")], [{"x": 100, "y": 100}], [{"kind": "goblin", "x": 115, "y": 100, "role": "normal", "engaged": true}])
	var gob := g.monsters[0]
	while gob.state != Monster.ST_WINDUP:
		g.step(SimInput.neutral())
	g._hit_monster(g.delvers[0], gob, 200, true)
	_eq([gob.state, gob.stagger_len], [Monster.ST_STAGGER, 10], "a heavy staggers for 10")


func _test_critical_hits() -> void:
	var lucky := _bare("striker_b1")
	var sim := _arena_sheets([lucky.duplicate(true)], [{"x": 100, "y": 100}], [_dummy(115, 100)])
	_raise(sim, 0, "LCK", 60)
	lucky["stats"]["LCK"] = 60
	var d := sim.delvers[0]
	_eq(d.crit_chance(), 15, "LCK 60: 15%")
	lucky["stats"]["LCK"] = 200
	_eq(Delver.from_sheet(0, lucky).crit_chance(), 15, "capped at 15")
	lucky["stats"]["LCK"] = 30
	_eq(Delver.from_sheet(0, lucky).crit_chance(), 7, "LCK 30: 30 / 4 = 7")
	_eq(Delver.from_sheet(0, _bare("striker_b1")).crit_chance(), 0, "the Baselines never crit (LCK 0)")
	var replica := Rng.slot_stream(_seed(32), Rng.STREAM_CRIT, 0)
	var m := sim.monsters[0]
	m.aim = 128
	var crits := 0
	var want := 0
	var amounts := {}
	for _k in 400:
		m.hp = 300
		sim.events.clear()
		sim._hit_monster(d, m, 100)
		var e: Dictionary = sim.events.filter(func(ev: Dictionary) -> bool: return ev["type"] == "hit")[0]
		if e.has("crit"):
			crits += 1
		if replica.below(100) < 15:
			want += 1
		amounts[int(e["amount"])] = true
	_eq(crits, want, "one draw per hit from the slot's own stream (%d crits)" % crits)
	_check(amounts.has(8) and amounts.has(12), "a light hit of 8 crits for 8 x 150 / 100 = 12")


func _test_hit_stun() -> void:
	var sim := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(130, 100), _dummy(400, 250)])
	var d := sim.delvers[0]
	var m := sim.monsters[0]
	sim.hurt_delver(d, 14, m, "slashing", "light")
	_eq(d.hitstun_ticks, 6 - 1, "a light hit stuns 6 ticks, less 1 for PAIN 10")
	var x0 := d.x
	sim.step(SimInput.pack(1, 0, 0, 0))
	_eq(d.x, x0, "a hit-stunned delver cannot act")
	for _k in 5:
		sim.step(SimInput.neutral())
	_eq([d.hitstun_ticks, d.steady_ticks], [0, 19], "then it is steady for 20 ticks (one has passed)")
	sim.hurt_delver(d, 45, m, "piercing", "heavy")
	_eq(d.hitstun_ticks, 0, "a steady delver takes no stun")
	for _k in 20:
		sim.step(SimInput.neutral())
	var px := d.x
	sim.hurt_delver(d, 45, m, "piercing", "heavy")
	_eq(d.hitstun_ticks, 12 - 1, "a heavy hit stuns 12, less 1")
	_eq(px - d.x, (24 * 90 / 100) << 16, "and pushes 24 px along the hit, less 10% for WGT 10")
	var crush := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(130, 100)])
	crush.hurt_delver(crush.delvers[0], 10, crush.monsters[0], "blunt", "crushing")
	_eq(crush.delvers[0].hitstun_ticks, 18 - 1, "a crushing hit stuns 18, less 1 (PAIN 10)")


func _test_fixed_roll() -> void:
	for id: String in ["vanguard_b1", "striker_b1"]:
		var sim := _arena([id] as Array[String], [{"x": 100, "y": 100}], [_dummy(400, 250)])
		var d := sim.delvers[0]
		var chilled := id == "striker_b1"
		if chilled:
			d.st.ticks[Status.index("chill")] = 100
		var x0 := d.x
		sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
		var n := d.roll_ticks
		for _k in n:
			sim.step(SimInput.neutral())
		_eq(d.x - x0, 56 << 16, "%s: the roll covers 56 px%s" % [id, " even Chilled" if chilled else ""])
		_eq(n, 14 if id == "vanguard_b1" else 13, "%s: FLX %d leaves a roll of %d ticks" % [id, d.stat("FLX"), n])
	var gap := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var g := gap.delvers[0]
	gap.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
	var refused := true
	var taken := false
	for k in range(1, 22):
		gap.step(SimInput.pack(1, 0, SimInput.DODGE, 0) if k == 19 or k == 21 else SimInput.neutral())
		var rolled := gap.events.any(func(e: Dictionary) -> bool: return e["type"] == "dodge")
		if k == 19:
			refused = not rolled
		if k == 21:
			taken = rolled
	_check(refused, "a press 19 ticks after the first roll is refused")
	_check(taken and g.stamina() >= 0, "21 ticks after it (10 after immunity ends), a new roll starts")


func _test_stamina_hundredths() -> void:
	var sim := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var d := sim.delvers[0]
	_eq(Delver.STAMINA_PULSE * (100 + d.stat("END")) / 100, 232, "the Vanguard's pulse: 200 x 116 / 100 = 232 hundredths")
	d.stamina100 = 3000
	sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
	_eq(d.stamina(), 5, "it rolls at 30 and lands on 5")
	var winded := 1
	while d.winded and winded < 200:
		sim.step(SimInput.neutral())
		winded += 1
	_eq(winded - 1, 69, "winded for 69 ticks: 30 idle, then 13 pulses of 3")
	d.stamina100 = 0
	d.idle_ticks = 0
	var full := 0
	while d.stamina100 < d.max_stamina * 100 and full < 400:
		sim.step(SimInput.neutral())
		full += 1
	_eq(full, 30 + 57 * 3, "a full bar from 0: 30 idle ticks and 57 pulses")


func _test_sprint() -> void:
	var sim := _arena(["vanguard_b1"] as Array[String], [{"x": 60, "y": 100}], [_dummy(460, 270)])
	var d := sim.delvers[0]
	sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
	for _k in d.roll_ticks:
		sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
	var x0 := d.x
	var st := d.stamina100
	sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
	_check(d.idle_ticks == 0, "holding the roll button while moving sprints (and is not idle)")
	_eq(d.x - x0, (96 << 16) / Fx.TICKS, "at 96 px a second")
	_eq(st - d.stamina100, 50, "for 1 stamina every 2 ticks")
	d.stamina100 = 1000
	sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
	var x1 := d.x
	sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
	_eq(d.x - x1, ((72 / 2) << 16) / Fx.TICKS, "no sprint while exhausted: half a walk")


func _test_fifth_hit_floor() -> void:
	var sheet := _bare("vanguard_b1")
	var rift := Sim.create({"seed": _seed(90), "rift": RIME, "party": [{"slot": 0, "sheet": sheet}]})
	_raise(rift, 0, "BON", 200)
	var d := rift.delvers[0]
	var hp := d.hp
	rift.hurt_delver(d, 52, rift.monsters[0], "slashing", "heavy")
	_eq(hp - d.hp, (d.max_hp + 4) / 5, "in a sealed rift a heavy-class hit removes at least max HP / 5")
	d.steady_ticks = 0
	d.hitstun_ticks = 0
	hp = d.hp
	rift.hurt_delver(d, 14, rift.monsters[0], "slashing", "light")
	_eq(hp - d.hp, 14 * 100 / 106, "a light hit does not")
	var yard := Sim.create({"seed": _seed(90), "rift": 0, "party": [{"slot": 0, "sheet": sheet}]})
	var yd := yard.delvers[0]
	hp = yd.hp
	yard.hurt_delver(yd, 52, yard.monsters[0], "slashing", "heavy")
	_eq(hp - yd.hp, 52 * 100 / 106, "outside sealed rifts there is no floor")


## The deal (C10, Character Creation) on 300 creation seeds: always 900 bp, inside every
## creation cap, every floor met, the edge from 10 to 19, and the level-1 ranges the note promises.
func _test_deal_invariants() -> void:
	var seed := _sha(["noonfall deal test"])
	_eq(Deal.deal(seed), Deal.deal(seed), "one creation seed always deals the same character")
	var rows: Array = Content.table("stats")["stats"]
	var bp := {}
	var caps := {}
	var floors := {}
	for row: Dictionary in rows:
		bp[String(row["code"])] = int(row["bp"])
		caps[String(row["code"])] = int(row["cap"])
		floors[String(row["code"])] = int(row["floor"])
	var counts := {}
	var bad := 0
	for k in 300:
		var dealt := Deal.deal(_sha(["deal", str(k)]))
		var stats: Dictionary = dealt["stats"]
		var race := Content.race(String(dealt["race"]))
		var total := 0
		var ok := not race.is_empty()
		for code: String in stats:
			total += int(bp[code]) * int(stats[code])
			ok = ok and int(stats[code]) <= int(caps[code])
		for code: String in floors:
			var need := maxi(int(floors[code]), int((race.get("floors", {}) as Dictionary).get(code, 0)))
			ok = ok and int(stats.get(code, 0)) >= need
		var edge := int(stats.get("STR", 0)) + maxi(int(stats.get("CUT", 0)), int(stats.get("WGT", 0)))
		var hp := 120 + 3 * int(stats.get("BON", 0))
		var stamina := 100 + 2 * int(stats.get("END", 0))
		ok = ok and total == 900 and edge >= 10 and edge <= 19
		ok = ok and hp >= 150 and hp <= 210 and stamina >= 120 and stamina <= 180
		ok = ok and int(stats.get("AGI", 0)) >= 4 and int(stats.get("AGI", 0)) <= 16 and int(stats.get("LCK", 0)) / 4 <= 4
		ok = ok and 10 * (100 + edge) / 100 == 11
		ok = ok and Sheet.ELEMENTS.has(dealt["attuned"]) and Sheet.ELEMENTS.has(dealt["warded"]) and Sheet.ZONES.has(dealt["zone"])
		if not ok:
			bad += 1
			if bad == 1:
				print("      bad deal %d: %s" % [k, str(dealt)])
		counts[dealt["race"]] = int(counts.get(dealt["race"], 0)) + 1
	_eq(bad, 0, "every deal: 900 bp, caps, floors, edge 10 to 19, HP 150 to 210, stamina 120 to 180, a light hit of 11")
	_check(int(counts.get("human", 0)) > 60 and int(counts.get("human", 0)) < 120, "about 30 in 100 are Humans (%d of 300)" % int(counts.get("human", 0)))
	_check(int(counts.get("dragonkin", 0)) < 35, "about 5 in 100 are Dragonkin (%d of 300)" % int(counts.get("dragonkin", 0)))
	_eq(counts.size(), 6, "all six races are dealt")
	# A dealt character takes a class and plays: its sheet is a C9 sheet.
	var d := Deal.deal(seed)
	var sheet := {"asset": "dealt", "name": "Dealt", "race": d["race"], "class": "striker", "look": 0, "level": 1, "xp": 0,
			"stats": d["stats"], "attuned": d["attuned"], "warded": d["warded"], "zone": d["zone"], "firstKills": [], "essences": [],
			"items": [{"id": "twin_blades", "count": 1}]}
	_eq(Sheet.check(sheet), "", "a dealt character with a class is a C9 sheet")


## The deal port against docs/vectors/deal.json (C10), written by the chain lane from the
## TypeScript port and checked against the Rust deal on chain: 24 cases in the Deal.deal form and
## 200 rows [creation seed, race number, attuned, warded, zone, the 37 sub-stats in index order].
func _test_deal_vectors() -> void:
	var path := ProjectSettings.globalize_path("res://").path_join("../docs/vectors/deal.json").simplify_path()
	var text := FileAccess.get_file_as_string(path)
	_check(not text.is_empty(), "docs/vectors/deal.json is there")
	if text.is_empty():
		return
	var vectors: Dictionary = JSON.parse_string(text)
	var cases: Array = vectors["cases"]
	var bad := 0
	for c: Dictionary in cases:
		var got := Deal.deal(String(c["creationSeed"]).hex_decode())
		if got != Content.ints(c["deal"]):
			bad += 1
			if bad == 1:
				print("      case %d: got %s want %s" % [int(c["i"]), str(got), str(c["deal"])])
	_eq(bad, 0, "the %d cases deal as on chain" % cases.size())
	var numbers := {}
	var races := Content.table("races")
	for id: String in races:
		numbers[int(races[id]["number"])] = id
	var conf: Dictionary = Content.table("stats")["deal"]
	var elements: Array = conf["elements"]
	var zones: Array = conf["zones"]
	var order := Content.stat_order()
	var rows: Array = vectors["seeds"]
	bad = 0
	for row: Array in rows:
		var got := Deal.deal(String(row[0]).hex_decode())
		var stats: Array = row[5]
		var ok: bool = got["race"] == numbers.get(int(row[1]), "") and got["attuned"] == elements[int(row[2])] \
				and got["warded"] == elements[int(row[3])] and got["zone"] == zones[int(row[4])] and stats.size() == order.size()
		for k in mini(stats.size(), order.size()):
			ok = ok and int((got["stats"] as Dictionary).get(order[k], 0)) == int(stats[k])
		if not ok:
			bad += 1
			if bad == 1:
				print("      seed %s: got %s" % [String(row[0]), str(got)])
	_eq(bad, 0, "the %d seed rows deal as on chain" % rows.size())
	_eq(cases.size() + rows.size(), 224, "all 224 vectors are checked")


## The Margin Rule, M2's hit window for band I (The Margin Rule): every Baseline sheet survives
## exactly three benchmark heavy hits; every legal character (corners and 200 dealt, trained and
## essenced) survives two to four. The clear-time bounds wait for T-029's flawless pilot.
func _test_margin_hits() -> void:
	var b := Margin.band(1)
	_eq([int(b["heavy"]), int(b["entry_level"]), int(b["level_cap"]), int(b["best_grade"])], [52, 2, 3, 7], "band I: heavy 52, levels 2 to 3, essences to grade 7")
	_eq(Margin.legal_essences(b), ["burrow_gnome", "cairn_golem", "charnel_golem", "goblin", "goblin_slinger", "gravefiend", "hollow_mail", "mimic",
			"orc_shaman", "ossuary_knight", "ramhorn", "razorhound", "ridge_stalker", "rimefox", "saurian_scout", "slime", "yeti"] as Array[String], "band I: every essence of grade 9 to 7; Hoarfang's rates 6: band II")
	_eq(Margin.classes(), ["caster", "mender", "ranger", "striker", "vanguard"] as Array[String], "the test set covers all five classes")
	for cls in Margin.classes():
		var id := "%s_b1" % cls
		for size: int in [1, 3, 5]:
			_eq(Margin.hits_survived(Content.baseline(id), b, size), 3, "%s survives exactly three heavy hits of 52 in a party of %d" % [id, size])
	var strong := Content.baseline("vanguard_b1").duplicate(true)
	strong["stats"]["BON"] = int(strong["stats"]["BON"]) + 10
	_check(Margin.hits_survived(strong, b) != 3, "a Baseline made too strong breaks the three-hit rule")
	for cls in Margin.classes():
		var corners := Margin.corners(b, cls)
		for kind: String in corners:
			var s: Dictionary = corners[kind]
			_eq(Sheet.check(s), "", "%s %s corner is a C9 sheet" % [cls, kind])
			_eq(Margin.bp_total(s), 900 + 30 * (int(s["level"]) - 1), "%s %s corner: 900 bp dealt plus its training" % [cls, kind])
			var h := Margin.hits_survived(s, b)
			_check(h >= 2 and h <= 4, "%s %s corner survives 2 to 4 heavy hits (%d)" % [cls, kind, h])
	_eq(Margin.hits_survived(Margin.corners(b, "vanguard")["floor"], b), 2, "the floor (BON 10, 150 HP) survives exactly two")
	_eq(Margin.hits_survived(Margin.corners(b, "vanguard")["health"], b), 4, "the health corner (BON 33, PR 6) survives four")
	var bad := 0
	for s: Dictionary in Margin.random_set(b, 200):
		var h := Margin.hits_survived(s, b)
		var ok := Sheet.check(s).is_empty() and h >= 2 and h <= 4 and Margin.bp_total(s) <= 900 + 30 * (int(s["level"]) - 1)
		ok = ok and int(s["level"]) >= 2 and int(s["level"]) <= 3 and (s["essences"] as Array).size() <= int(s["level"])
		if not ok:
			bad += 1
			if bad == 1:
				print("      illegal or out of the window (%d hits): %s" % [h, str(s)])
	_eq(bad, 0, "200 random legal band I characters all survive 2 to 4 heavy hits")


## The scope of 2026-11-27: mechanics are data. No simulation file names a content id (a class
## or essence skill, an essence or monster, a race, a rift room) as a string; the reference pilot
## (a player policy, T-029) and the tests are exempt.
func _test_no_slice_ids() -> void:
	var ids := {}
	for table: String in ["classes", "essences"]:
		var data := Content.table(table)
		for key: String in data:
			var entry: Dictionary = data[key]
			ids[key] = true
			for field: String in ["passive", "active"]:
				var skill: Dictionary = entry.get(field, {})
				if skill.has("id"):
					ids[String(skill["id"])] = true
			for colour: String in entry.get("actives", {}):
				for skill: Dictionary in entry["actives"][colour]:
					ids[String(skill["id"])] = true
	for key: String in Content.table("monsters"):
		ids[key] = true
	for key: String in Content.table("races"):
		ids[key] = true
	var rifts := Content.table("rifts")
	for key: String in rifts:
		for room: Dictionary in (rifts[key].get("map", {}) as Dictionary).get("rooms", []):
			ids[String(room["id"])] = true
	for key in Sheet.KEYS:
		ids.erase(key)          # C9's field names ("attuned") are the contract's words, not content
	ids.erase("mimic")          # and C1 M3's chest event field
	var dir := DirAccess.open("res://sim")
	var found: Array[String] = []
	for file in dir.get_files():
		if not file.ends_with(".gd") or file == "pilot.gd" or file == "pilot_run.gd":
			continue
		var lines := FileAccess.get_file_as_string("res://sim/" + file).split("\n")
		for n in lines.size():
			var code := lines[n].split("#")[0]
			for id: String in ids:
				var quoted := "\"" + id + "\""
				if not code.contains(quoted):
					continue
				# A dictionary key of the same spelling (.get("x", ...), ["x"], has("x")) is a field name.
				var keyed := code.contains("get(" + quoted) or code.contains("[" + quoted + "]") or code.contains("has(" + quoted)
				if not keyed:
					found.append("%s:%d names %s" % [file, n + 1, quoted])
	_eq(found, [] as Array[String], "no simulation file names a content id")


static func _mender_sheet() -> Dictionary:
	var s := _bare("ranger_b1")
	s["class"] = "mender"
	s["items"] = [{"id": "hammer", "count": 1}]
	return s


## The Mender (Classes, Non-essence Powers, Threat): Mend heals one ally within 64 px for 30,
## raised by Lampbearer to 36, then by the receiver's RST (at most +50%); 20 soul power, 600 ticks;
## healing adds healed / 2 / engaged threat on every engaged monster.
func _test_mender() -> void:
	var striker := _bare("striker_b1")
	var sim := _arena_sheets([_mender_sheet(), striker, _bare("vanguard_b1")],
			[{"x": 100, "y": 100}, {"x": 140, "y": 100}, {"x": 100, "y": 200}],
			[{"kind": "goblin", "x": 300, "y": 100, "role": "normal"}, {"kind": "goblin", "x": 300, "y": 200, "role": "normal"}, _dummy(460, 270)])
	_raise(sim, 1, "RST", 20)
	var mender := sim.delvers[0]
	var hurt := sim.delvers[1]
	_eq(String(mender.weapon["id"] if mender.weapon.has("id") else Content.class_def("mender")["weapon"]), "hammer", "the Mender wields the hammer")
	_eq([int(mender.weapon["base"]), int(mender.weapon["type"])], [14, Combat.TYPE_BLUNT], "base 14, blunt")
	hurt.hp = 50
	for m in sim.monsters.slice(0, 2):
		m.table = 1 << 1
	var soul := mender.soul
	sim.step(SimInput.pack(0, 0, Delver.ACTIVE_KEY, 0) + SimInput.neutral() + SimInput.neutral())
	var heals := sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "heal")
	_eq(heals.size(), 1, "Mend heals one ally")
	_eq([int(heals[0]["slot"]), int(heals[0]["amount"])], [1, 36 * 120 / 100], "the one ahead: 30 x 120 / 100 = 36, then x 120 / 100 for RST 20 = 43")
	_eq(mender.soul, soul - 20, "for 20 soul power")
	_eq(mender.active_cd, 600, "and a 600-tick cooldown")
	_eq([sim.monsters[0].threat[0], sim.monsters[1].threat[0], sim.monsters[2].threat[0]], [43 / 2 / 2, 43 / 2 / 2, 0], "healed / 2 / 2 engaged monsters on each engaged monster")
	# Range and targets: nobody within 64 px, nothing happens; the Mender never heals itself.
	var far := _arena_sheets([_mender_sheet(), _bare("striker_b1")], [{"x": 100, "y": 100}, {"x": 200, "y": 100}], [_dummy(460, 270)])
	far.delvers[1].hp = 50
	far.delvers[0].hp = 50
	far.step(SimInput.pack(0, 0, Delver.ACTIVE_KEY, 0) + SimInput.neutral())
	_eq(far.events.filter(func(e: Dictionary) -> bool: return e["type"] == "heal").size(), 0, "no ally within 64 px: no heal, and never itself")
	# RST adds at most 50%; healing stops at the maximum.
	var rich := _bare("striker_b1")
	var cap := _arena_sheets([_mender_sheet(), rich], [{"x": 100, "y": 100}, {"x": 140, "y": 100}], [_dummy(460, 270)])
	_raise(cap, 1, "RST", 90)
	cap.delvers[1].hp = 10
	_eq(cap.heal(cap.delvers[1], 30, cap.delvers[0]), 36 * 150 / 100, "RST 90 counts as 50: 36 x 150 / 100 = 54")
	cap.delvers[1].hp = cap.delvers[1].max_hp - 5
	_eq(cap.heal(cap.delvers[1], 30, cap.delvers[0]), 5, "no healing past the maximum")


## Threat rule 7: a taunt lifts the user's stored threat to the top and pins the monster for 90.
## Status Effects as one table (status.gd, statuses.json): lengths, the 25% floor, refresh and
## stacks, hard control and its 90 ticks of immunity, Pin, Paralysis, damage over time, heavy
## poison, Adaptability and the slow cap, on delvers and on monsters.
func _test_status_table() -> void:
	var sim := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var d := sim.delvers[0]
	var by := sim.monsters[0]
	for code: String in ["MR", "PR", "ADP", "RES_POISON", "RES_COLD", "RST"]:
		d.stats[code] = 0
	# Lengths (worked examples): Winter Howl's 60-tick Stun on MR 20 is 54 ticks.
	d.stats["MR"] = 20
	_eq(d.afflict("stun", 60, "hoarfang"), ["stun", 54], "a 60-tick Stun on MR 20: 60 x 90 / 100 = 54")
	_eq(d.afflict("stun", 60, "hoarfang"), ["", 0], "a Stun does not land again while it runs")
	d.stats["MR"] = 0
	d.st = Status.new()
	d.stats["RES_POISON"] = 90
	_eq(d.afflict("poison", 150, "goblin_slinger")[1], 37, "no length falls below 25% of its base (RES-poison caps at 75%)")
	# Tainted Shot's light poison with RES-poison 40: 90 ticks, 6 pulses, 12 damage.
	d.st = Status.new()
	d.stats["RES_POISON"] = 40
	_eq(d.afflict("poison", 150, "goblin_slinger"), ["poison", 90], "light poison with RES-poison 40: 150 x 60 / 100 = 90 ticks")
	var hp := d.hp
	var pulses := _of(_run_events(sim, 100), "hit").filter(func(e: Dictionary) -> bool: return e.has("fixed"))
	_eq([pulses.size(), hp - d.hp], [6, 12], "6 pulses of 2: 12 damage")
	# Refresh keeps the longer; a third light dose while poisoned makes it heavy.
	d.stats["RES_POISON"] = 0
	d.afflict("poison", 150, "goblin_slinger")
	_eq(d.afflict("poison", 60, "goblin_slinger"), ["poison", 150], "the same status refreshes to the longer length")
	_eq(d.afflict("poison", 150, "goblin_slinger"), ["heavy_poison", 300], "a third application while poisoned makes it heavy, 300 ticks")
	_check(not d.st.has("poison"), "and the light poison is gone")
	_eq(d.afflict("poison", 150, "goblin_slinger"), ["heavy_poison", 300], "a light dose on heavy poison refreshes the heavy one")
	hp = d.hp
	pulses = _of(_run_events(sim, 15), "hit").filter(func(e: Dictionary) -> bool: return e.has("fixed"))
	_eq([pulses.size(), hp - d.hp], [1, 4], "heavy poison in band I: band + 3 = 4 a pulse")
	d.hp = d.max_hp - 40
	_eq(sim.heal(d, 20, d), 10, "heavy poison halves healing received")
	d.st = Status.new()
	d.stats["RES_POISON"] = 50
	_eq(d.afflict("heavy_poison", 300, "x")[0], "poison", "with RES-poison 50 or more heavy poison arrives light")
	d.stats["RES_POISON"] = 0
	# Bleeding stacks to 5, each refreshing; 1 a pulse per stack; PR resists at PR / 2.
	d.st = Status.new()
	d.stats["PR"] = 40
	for _k in 7:
		d.afflict("bleeding", 180, "razorhound")
	_eq([d.st.left("bleeding"), d.st.count("bleeding")], [144, 5], "Bleeding: 180 x 80 / 100 = 144 ticks, at most 5 stacks")
	d.hp = d.max_hp
	pulses = _of(_run_events(sim, 15), "hit").filter(func(e: Dictionary) -> bool: return e.has("fixed"))
	_eq(d.max_hp - d.hp, 5, "1 fixed damage a pulse per stack")
	d.stats["PR"] = 0
	# Hard control: when it ends, no more of the same for 90 ticks; other hard control still lands.
	d.st = Status.new()
	_eq(d.afflict("root", 30, "goblin"), ["root", 30], "Root for 30")
	_run_events(sim, 30)
	_check(not d.st.has("root"), "Root ends after 30 ticks")
	_eq(d.afflict("root", 30, "goblin"), ["", 0], "then no Root for 90 ticks")
	_eq(d.afflict("stun", 10, "goblin"), ["stun", 10], "but a Stun still lands")
	_run_events(sim, 89)
	_eq(d.afflict("root", 30, "goblin"), ["", 0], "still immune on the 89th tick")
	_run_events(sim, 1)
	_eq(d.afflict("root", 30, "goblin"), ["root", 30], "and rootable again after 90")
	# Pin: no input until any damage lands, at most 150 ticks, none at MR 80.
	d.st = Status.new()
	d.stats["MR"] = 80
	_eq(d.afflict("pin", 150, "x"), ["", 0], "MR 80 is immune to Pin")
	d.stats["MR"] = 0
	_eq(d.afflict("pin", 300, "x"), ["pin", 150], "a Pin lasts 150 ticks at most")
	var x0 := d.x
	sim.step(SimInput.pack(1, 0, 0, 0))
	_eq(d.x, x0, "a pinned delver accepts no input")
	sim.hurt_delver(d, 5, by)
	_check(not d.st.has("pin") and d.st.immune_to("pin"), "any damage ends the Pin, and it cannot be pinned again for 90 ticks")
	# Paralysis: no attack, guard, roll or skill; moves at 50%.
	d.st = Status.new()
	d.hitstun_ticks = 0
	d.steady_ticks = 0
	d.afflict("paralysis", 60, "x")
	sim.step(SimInput.pack(0, 0, SimInput.ATTACK, 0))
	_eq(d.state, Delver.ST_IDLE, "a paralysed delver cannot attack")
	sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0))
	_check(d.state != Delver.ST_DODGE, "nor roll")
	_eq(d.slowed(72), 36, "and walks at half speed")
	# Slows add to -50% at most; Adaptability fades them: ADP 30 on Chill, two seconds on, 28%.
	d.st = Status.new()
	d.afflict("numb", 45, "goblin")
	d.afflict("chill", 60, "yeti")
	_eq(d.slowed(72), 36, "Numb and Chill add, to -50% at most")
	d.st = Status.new()
	d.stats["ADP"] = 30
	d.afflict("chill", 600, "yeti")
	for _k in 60:
		d.st.tick(Status.ALL, 1, 30)
	_eq(d.slowed(100), 72, "ADP 30 on Chill after two seconds: 30 x 94 / 100 = 28%")
	# Monsters use the same table.
	var normal := Monster.spawn(90, "goblin", 0, 0, 1, "normal")
	var variant := Monster.spawn(91, "goblin", 0, 0, 1, "variant")
	var warden := Monster.spawn(92, "goblin", 0, 0, 1, "warden")
	_eq(normal.afflict("root", 60, 0), ["root", 60], "Root on a normal monster: 60")
	_eq(variant.afflict("root", 60, 0), ["root", 30], "a variant takes hard control for half")
	_eq(warden.afflict("stun", 60, 0), ["", 0], "a warden is immune to hard control")
	_eq(normal.afflict("poison", 150, 0), ["poison", 75], "a family that resists poison halves it")
	normal.aff["poison"] = 0
	normal.st = Status.new()
	_eq(normal.afflict("poison", 150, 0), ["", 0], "and one immune to poison never receives it")
	_eq(Status.rows().size(), Content.table("statuses").size(), "every row of statuses.json is in the table")


const EXAMPLE_SECRET := "noonfall example secret"
const EXAMPLE_BELL := 987654


## A Bell descent's config on floor 1 of the example Bell: the floor seed and the party seed of
## the slot-0 sheet's asset, as the relay would send them (C12).
static func _bell_config(sheets: Array, offset: int, cooldown: int = 0) -> Dictionary:
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	var party: Array = []
	for slot in sheets.size():
		party.append({"slot": slot, "sheet": sheets[slot]})
	return {"seed": Seeds.floor_seed(bs, 1), "party_seed": Seeds.party_seed(bs, String(sheets[0]["asset"])), "floor": 1,
			"bell": EXAMPLE_BELL, "bell_offset": offset, "tether": true, "rift_cooldown": cooldown,
			"next_seeds": [Seeds.floor_seed(bs, 2)], "party": party}


## C1's Bell config: exactly one of rift and floor, all six Bell keys, an offset before the close.
func _test_bell_config() -> void:
	var good := _bell_config([_bare("vanguard_b1")], 0)
	_eq(Sim.config_error(good), "", "a Bell descent's config is valid")
	var both := good.duplicate()
	both["rift"] = 0
	_check(not Sim.config_error(both).is_empty(), "rift and floor together are refused")
	for key: String in Sim.BELL_KEYS:
		var short := good.duplicate()
		short.erase(key)
		_check(not Sim.config_error(short).is_empty(), "a Bell descent without %s is refused" % key)
	var late := _bell_config([_bare("vanguard_b1")], 21600)
	_check(not Sim.config_error(late).is_empty(), "an offset at the close tick is refused")
	var mixed := {"seed": _seed(1), "rift": 0, "party": good["party"], "bell": 1}
	_check(not Sim.config_error(mixed).is_empty(), "a rift run with a Bell key is refused")
	var sim := Sim.create(good)
	_eq([sim.bell, sim.bell_offset, sim.floor, sim.close_tick, sim.rift_now], [EXAMPLE_BELL, 0, 1, 21600, 0], "the Bell views")
	_eq(int(sim.rift.get("band", 0)), 1, "Floor 1 is band I")
	var rift_run := Sim.create({"seed": _seed(1), "rift": 0, "party": good["party"]})
	_eq([rift_run.bell, rift_run.floor, rift_run.close_tick], [0, 0, 0], "a rift run has no Bell")
	var res := rift_run.result()
	_eq([res["bell"], res["floor"], res["opening"], res["rifts"], res["idle"], res["ignoredStamps"]], [0, 0, null, [], false, 0],
			"a rift run's result carries the Bell keys at their defaults")


## Seeded Generation rule 6: every party of a Bell walks the same rooms and meets the same packs;
## loot, crit and ai are each party's own.
func _test_bell_streams() -> void:
	var a_sheet := _bare("vanguard_b1")
	var b_sheet := _bare("vanguard_b1")
	b_sheet["asset"] = "another_party_leader"
	var a := Sim.create(_bell_config([a_sheet], 0))
	var b := Sim.create(_bell_config([b_sheet], 0))
	_eq(a.layout["rooms"], b.layout["rooms"], "two parties of one Bell get the same rooms")
	var spawns := func(s: Sim) -> Array:
		return s.monsters.map(func(m: Monster) -> Array: return [m.kind, m.x, m.y, m.role])
	_eq(spawns.call(a), spawns.call(b), "and the same packs in the same places")
	_check(a.rng(Rng.STREAM_LOOT).state != b.rng(Rng.STREAM_LOOT).state, "but different loot")
	_check(a.crit_rng(0).state != b.crit_rng(0).state and a.rng(Rng.STREAM_AI).state != b.rng(Rng.STREAM_AI).state, "and their own crit and ai")
	var east := _bare("vanguard_b1")
	east["zone"] = "east" if String(a_sheet["zone"]) != "east" else "west"
	_eq(Sim.create(_bell_config([east], 0)).layout["rooms"], a.layout["rooms"], "a party from another zone walks the same floor")


## Noonfall (Noonfall and Extraction rule 4): at the start of the floor's closing tick every
## delver with 1 HP or more returns; one dead a tick earlier stays dead; the outcome is "timeout".
func _test_noonfall() -> void:
	var sim := Sim.create(_bell_config([_bare("vanguard_b1"), _bare("striker_b1")], 21600 - 10))
	var by := sim.monsters[0]
	for _k in 8:
		sim.step(SimInput.neutral_row(2))
	sim.delvers[0].hp = 1
	sim.hurt_delver(sim.delvers[1], 100000, by)
	_check(not sim.delvers[1].alive() and sim.delvers[0].alive(), "a tick before the close: one at 1 HP, one dead")
	sim.step(SimInput.neutral_row(2))
	_check(not sim.is_over(), "the ninth tick still plays")
	sim.step(SimInput.neutral_row(2))
	var fall := _of(sim.events, "noonfall")
	_eq(fall.size(), 1, "the tenth is Noonfall")
	_eq(fall[0]["slots"], [0] as Array[int], "the delver at 1 HP returns; the dead one does not")
	_eq([sim.is_over(), String(sim.result()["outcome"]), sim.tick, sim.delvers[0].hp], [true, "timeout", 10, 1],
			"the run ends at close_tick - bell_offset with the outcome timeout")
	_eq(_of(sim.events, "hit").size(), 0, "nothing lands on the closing tick")
	var full := Sim.create(_bell_config([_bare("vanguard_b1")], 7200))
	_eq(full.close_tick - full.bell_offset, 14400, "through the gate at 4:00 a party plays 14,400 ticks of Floor 1")


## Stamps (C13): the salt re-seeds loot and crit on their first draw in the tick; absent marks a
## slot (no XP); a warden roll waits for open rifts; anything the state refuses is counted.
func _test_bell_stamps() -> void:
	var sim := Sim.create(_bell_config([_bare("vanguard_b1"), _bare("striker_b1")], 0))
	var salt := PackedByteArray([1, 2, 3, 4])
	var pf := Seeds.party_floor_seed(sim.party_seed, 1)
	sim._apply_stamps(PackedByteArray([Sim.STAMP_SALT, 4]) + salt)
	var want := Seeds.salted(pf, "loot", 1, salt, Rng.STREAM_LOOT)
	_eq([sim.rng(Rng.STREAM_LOOT).state, sim.rng(Rng.STREAM_LOOT).inc], [want.state, want.inc], "a salted tick re-seeds loot on its first draw")
	sim.rng(Rng.STREAM_LOOT).next_u32()
	var drawn := sim.rng(Rng.STREAM_LOOT).state
	_eq(sim.rng(Rng.STREAM_LOOT).state, drawn, "and only on the first")
	_eq(sim.crit_rng(1).state, Seeds.salted(pf, "crit:1", 1, salt, Rng.STREAM_CRIT).state, "each slot's crit stream too")
	var plain := Sim.create(_bell_config([_bare("vanguard_b1"), _bare("striker_b1")], 0))
	sim.step(SimInput.neutral_row(2), PackedByteArray([Sim.STAMP_SALT, 4]) + salt)
	plain.step(SimInput.neutral_row(2))
	_check(sim.state_hash() != plain.state_hash(), "a salted step's loot differs from an unsalted one")
	sim.step(SimInput.neutral_row(2), PackedByteArray([Sim.STAMP_ABSENT, 2, 1, 1]))
	_check(sim.delvers[1].absent, "absent marks slot 1")
	var xp := sim.delvers[1].xp
	sim._gain_xp(sim.delvers[1], 5, "test")
	_eq(sim.delvers[1].xp, xp, "an absent slot earns no XP")
	sim.step(SimInput.neutral_row(2), PackedByteArray([Sim.STAMP_ABSENT, 2, 1, 0]))
	_check(not sim.delvers[1].absent, "and the mark is lifted")
	sim.step(SimInput.neutral_row(2), PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 1, 0, 0, 10, 20, 30]))
	_eq([sim.ignored_stamps, _of(sim.events, "stamp_ignored").size()], [1, 1], "a warden roll with no dead warden is ignored and counted")
	sim.step(SimInput.neutral_row(2), PackedByteArray([9, 1, 0, Sim.STAMP_ABSENT, 2, 7, 1]))
	_eq(sim.ignored_stamps, 3, "an unknown kind and an absent mark for no slot are ignored")
	var rift_run := Sim.create({"seed": _seed(1), "rift": 0, "party": [{"slot": 0, "sheet": _bare("vanguard_b1")}]})
	rift_run.step(SimInput.neutral(), PackedByteArray([Sim.STAMP_SALT, 4]) + salt)
	_eq(rift_run.ignored_stamps, 1, "a rift run is never salted")


## The log v2 (C3): the Bell header, stamp groups before their tick, and the stamped input hash.
func _test_nfl_v2() -> void:
	var cfg := _bell_config([_bare("vanguard_b1")], 1234, 2)
	var log := Nfl.new()
	log.version = 2
	log.sim_version = Sim.SIM_VERSION
	log.players = 1
	log.seed = cfg["seed"]
	log.rift = 1
	log.flags = Nfl.FLAG_BELL | Nfl.FLAG_TETHERED | Nfl.FLAG_SALTED
	log.bell = EXAMPLE_BELL
	log.bell_offset = 1234
	log.party_seed = cfg["party_seed"]
	log.rift_cooldown = 2
	log.sheet_hashes.append(Content.sheet_hash(_bare("vanguard_b1"), Sim.SIM_VERSION))
	var plain := Nfl.from_bytes(PackedByteArray())
	_check(not plain.error.is_empty(), "an empty file is refused")
	for t in 20:
		if t == 5:
			log.add_stamp(PackedByteArray([Sim.STAMP_ABSENT, 2, 0, 1]))
			log.add_stamp(PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 1, 0, 0, 1, 2, 3]))
		log.add_row(SimInput.neutral())
	_eq(log.header_bytes().size(), 88 + 32, "the v2 header is 88 + 32 x players bytes")
	var bytes := log.to_bytes()
	var back := Nfl.from_bytes(bytes)
	_eq(back.error, "", "a v2 log parses")
	_eq([back.version, back.flags, back.bell, back.bell_offset, back.rift_cooldown, back.rift, back.party_seed, back.ticks()],
			[2, 7, EXAMPLE_BELL, 1234, 2, 1, log.party_seed, 20], "its header round-trips")
	_eq([back.stamps.keys(), back.stamps_at(5)], [[5], log.stamps_at(5)], "the stamps belong to their tick")
	_eq(back.to_bytes(), bytes, "re-encoding gives the identical bytes")
	_eq(back.input_hash(), log.input_hash(), "and the same input hash")
	var unstamped := Nfl.from_bytes(bytes)
	unstamped.stamps.clear()
	_check(unstamped.input_hash() != log.input_hash(), "the written stamps are in the input hash")
	var salted := bytes.duplicate()
	var at := 88 + 32 + 2 + 4
	salted.insert(at, 0)
	salted.insert(at + 1, Sim.STAMP_SALT)
	salted.insert(at + 2, 4)
	for k in 4:
		salted.insert(at + 3, 9)
	_check(not Nfl.from_bytes(salted).error.is_empty(), "a written salt is refused")
	var v1 := Nfl.new()
	v1.sim_version = Sim.SIM_VERSION
	v1.players = 1
	v1.seed = _seed(1)
	v1.sheet_hashes = log.sheet_hashes
	v1.add_row(SimInput.neutral())
	_eq(v1.to_bytes().slice(0, 4).get_string_from_ascii(), "NFL1", "rift runs still write NFL1 until net reads v2")
	_eq(Nfl.from_bytes(v1.to_bytes()).error, "", "and NFL1 still reads")


## The verifier's Bell re-run (C5): the floor and party seeds checked against --bell-seed, salts
## derived each tick, every warden roll checked; the result is the live run's.
func _test_bell_resim() -> void:
	var sheets: Array = [_bare("vanguard_b1"), _bare("ranger_b1")]
	var cfg := _bell_config(sheets, 6000)
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	var party_id := String(sheets[0]["asset"])
	var key := Seeds.salt_key(bs, party_id)
	var draws := Seeds.warden_draws(bs, 1, 0, party_id)
	var roll := PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 1, 0, 0, draws[0], draws[1], draws[2]])
	var live := Sim.create(cfg)
	var log := Nfl.new()
	log.version = 2
	log.sim_version = Sim.SIM_VERSION
	log.players = 2
	log.seed = cfg["seed"]
	log.rift = 1
	log.flags = Nfl.FLAG_BELL | Nfl.FLAG_TETHERED | Nfl.FLAG_SALTED
	log.bell = EXAMPLE_BELL
	log.bell_offset = 6000
	log.party_seed = cfg["party_seed"]
	log.sheet_hashes = live.sheet_hashes()
	for t in 400:
		var written := PackedByteArray()
		if t == 100:
			written = PackedByteArray([Sim.STAMP_ABSENT, 2, 1, 1])
		elif t == 200:
			written = roll
		if not written.is_empty():
			log.add_stamp(written)
		var r := Pilot.row(live)
		log.add_row(r)
		live.step(r, PackedByteArray([Sim.STAMP_SALT, 4]) + Seeds.salt(key, t + 1) + written)
	var res := Resim.replay(Nfl.from_bytes(log.to_bytes()), sheets, bs)
	_check(not res.has("error"), "the Bell log replays: %s" % str(res.get("error", "")))
	_check((res.get("delvers", []) as Array).all(func(e: Dictionary) -> bool: return e.get("reactions") is Array), "each delver entry carries its reactions")
	_eq(String(res.get("stateHash", "")), live.state_hash().hex_encode(), "to the live run's state hash")
	_eq([int(res.get("bell", 0)), int(res.get("floor", 0)), int(res.get("ignoredStamps", -1))], [EXAMPLE_BELL, 1, 1],
			"with its Bell, its floor and the warden roll counted as ignored")
	_check(Resim.replay(log, sheets).has("error"), "a Bell log without --bell-seed is refused")
	_check(Resim.replay(log, sheets, Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL + 1)).has("error"), "and with another Bell's seed")
	var forged := Nfl.from_bytes(log.to_bytes())
	forged.stamps[200] = PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 1, 0, 0, (draws[0] + 1) % 100, draws[1], draws[2]])
	_check(String(Resim.replay(forged, sheets, bs).get("error", "")).contains("warden_roll"), "a forged warden roll is refused")
	var stolen := sheets.duplicate(true)
	stolen[0]["asset"] = "someone_else"
	_check(Resim.replay(log, stolen, bs).has("error"), "another party's sheets do not fit its party seed")


## The Bell's numbers (C12) as docs/vectors/bell.json holds them: the seed tree, the salt and
## the Floor-1 opening, which a cooldown bit removes.
func _test_bell_seeds() -> void:
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	_eq(bs.size(), 32, "the bell seed is 32 bytes")
	_eq(Seeds.commitment(bs), Seeds.sha256(bs), "its commitment is its SHA-256")
	_eq(Seeds.floor_seed(bs, 1), _sha([bs, "floor:1"]), "floor:1 is SHA-256(bell seed + floor:1)")
	_check(Seeds.salt(Seeds.salt_key(bs, "p"), 1) != Seeds.salt(Seeds.salt_key(bs, "p"), 2), "each tick has its own salt")
	var f := Content.floor_by_number(1)
	var counts := {}
	var quakes_ok := true
	for k in 200:
		var o := Seeds.opening(_sha(["opening", str(k)]), f, 0)
		counts[o["rift"]] = int(counts.get(o["rift"], 0)) + 1
		if String(o["rift"]) != "":
			quakes_ok = quakes_ok and int(o["quake_tick"]) >= 2160 and int(o["quake_tick"]) <= 6480
		if String(o["rift"]) != "" and k < 3:
			_eq(Seeds.opening(_sha(["opening", str(k)]), f, 1 << int(o["number"]))["rift"], "", "with the Rimehollow's bit set nothing else opens on Floor 1")
	_check(quakes_ok, "every quake falls on Bell ticks 2,160 to 6,480")
	_check(int(counts.get("rimehollow", 0)) > 90 and int(counts.get("rimehollow", 0)) < 150, "about 60 in 100 Bells open a rift on Floor 1 (%d of 200)" % int(counts.get("rimehollow", 0)))


## Floor 1 whole (T-049, Floor 1 - The Lantern Caves, Seeded Generation): the flood-fill guard on
## 1,000 seeds over the rooms and corridors (every room, the portal and every rift anchor reached
## from every zone's edge rooms), the shape, and no corridor through a room it does not join.
func _test_floor_whole() -> void:
	var f := Content.floor_by_number(1)
	var bad_reach := 0
	var bad_shape := 0
	var bad_cross := 0
	for k in 1000:
		var built := Floorgen.build(f, _sha(["floor", str(k)]))
		var rects: Array = []
		for r: Dictionary in built["rooms"]:
			rects.append([int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])])
		var n_rooms := rects.size()
		for c: Array in built["corridors"]:
			rects.append(c)
		var zones: Dictionary = built["zones"]
		var counts_ok: bool = (built["centre"] as Array).size() == 5 and (built["ring"] as Array).size() == 8 \
				and (built["anchors"] as Array).size() == 4 and n_rooms >= 37 and n_rooms <= 45
		var cells := {}
		for r: Dictionary in built["rooms"]:
			var key := "%d,%d" % [int(r["cell"][0]), int(r["cell"][1])]
			counts_ok = counts_ok and not cells.has(key) and int(r["cell"][0]) >= 0 and int(r["cell"][0]) < int(built["cols"]) \
					and int(r["cell"][1]) >= 0 and int(r["cell"][1]) < int(built["rows"])
			cells[key] = true
		for z: String in Floorgen.ZONES:
			var nz := (zones[z]["rooms"] as Array).size()
			counts_ok = counts_ok and nz >= 6 and nz <= 8 and not (zones[z]["edge"] as Array).is_empty()
		if not counts_ok:
			bad_shape += 1
		for c: Array in built["corridors"]:
			var hits := 0
			for q in n_rooms:
				if _overlap(c, rects[q]):
					hits += 1
			if hits > 0:
				bad_cross += 1
		var reach := _rect_reach(rects, int((zones["north"]["edge"] as Array)[0]))
		var ok := reach.size() == rects.size()
		for z: String in Floorgen.ZONES:
			for e: int in zones[z]["edge"]:
				ok = ok and reach.has(e)
		ok = ok and reach.has(int(built["portal"]["room"]))
		for a: int in built["anchors"]:
			ok = ok and reach.has(a)
		if not ok:
			bad_reach += 1
			if bad_reach == 1:
				print("      unreachable on floor seed %d" % k)
	_eq(bad_shape, 0, "1,000 floors: four zones of 6 to 8 rooms, a centre of 5, an outer edge of 8, 37 to 45 rooms, one room a cell")
	_eq(bad_cross, 0, "no corridor runs through a room")
	_eq(bad_reach, 0, "every room, the portal and every rift anchor is reachable from every zone's edge rooms")
	# The real grid, on a few seeds: a tile flood fill from a start reaches every room's centre.
	for k in 3:
		var sim := Sim.create(_bell_config([_bare("vanguard_b1")], 0))
		if k > 0:
			var cfg := _bell_config([_bare("vanguard_b1")], 0)
			cfg["seed"] = _sha(["grid floor", str(k)])
			sim = Sim.create(cfg)
		var seen := _tile_flood(sim.grid, Grid.tile_of(sim.delvers[0].x), Grid.tile_of(sim.delvers[0].y))
		var all_in := true
		for r: Dictionary in sim.layout["rooms"]:
			all_in = all_in and seen.has(sim.grid.key((int(r["x"]) + int(r["w"]) / 2) / Grid.TILE, (int(r["y"]) + int(r["h"]) / 2) / Grid.TILE))
		_check(all_in, "floor %d: the grid's flood fill from the start reaches every room" % k)
	var built := Floorgen.build(f, _sha(["floor", "0"]))
	var lit_ok := true
	for r: Dictionary in built["rooms"]:
		lit_ok = lit_ok and bool(r["lit"]) == (String(r["zone"]) != "edge")
	_check(lit_ok, "crystals light the zones and the centre; the outer edge is dark")
	_eq(String(built["rooms"][int(built["portal"]["room"])]["role"]), "portal", "the portal is in the outer edge")
	_eq(String(built["rooms"][int(built["portal"]["room"])]["zone"]), "edge", "beyond one zone")
	_eq(String(built["rooms"][int(built["stele"])]["role"]), "stele", "the Stele chamber is the centre's middle")


static func _overlap(a: Array, b: Array) -> bool:
	return int(a[0]) < int(b[0]) + int(b[2]) and int(b[0]) < int(a[0]) + int(a[2]) \
			and int(a[1]) < int(b[1]) + int(b[3]) and int(b[1]) < int(a[1]) + int(a[3])


## True when two rectangles share an edge for at least one tile (or overlap).
static func _rects_touch(a: Array, b: Array) -> bool:
	var ax0 := int(a[0])
	var ay0 := int(a[1])
	var ax1 := ax0 + int(a[2])
	var ay1 := ay0 + int(a[3])
	var bx0 := int(b[0])
	var by0 := int(b[1])
	var bx1 := bx0 + int(b[2])
	var by1 := by0 + int(b[3])
	var x_meet := ax0 <= bx1 and bx0 <= ax1
	var y_meet := ay0 <= by1 and by0 <= ay1
	var x_span := mini(ax1, bx1) - maxi(ax0, bx0)
	var y_span := mini(ay1, by1) - maxi(ay0, by0)
	return x_meet and y_meet and (x_span > 0 or y_span > 0) and not (x_span <= 0 and y_span <= 0)


static func _rect_reach(rects: Array, from: int) -> Dictionary:
	var seen := {from: true}
	var queue: Array[int] = [from]
	while not queue.is_empty():
		var at: int = queue.pop_front()
		for k in rects.size():
			if not seen.has(k) and _rects_touch(rects[at], rects[k]):
				seen[k] = true
				queue.append(k)
	return seen


static func _tile_flood(g: Grid, tx: int, ty: int) -> Dictionary:
	var seen := {g.key(tx, ty): true}
	var queue: Array[int] = [g.key(tx, ty)]
	while not queue.is_empty():
		var at: int = queue.pop_front()
		var x := at % g.w
		var y := at / g.w
		for step: Array in [[0, -1], [1, 0], [0, 1], [-1, 0]]:
			var nx: int = x + int(step[0])
			var ny: int = y + int(step[1])
			if not g.blocked(nx, ny) and not seen.has(g.key(nx, ny)):
				seen[g.key(nx, ny)] = true
				queue.append(g.key(nx, ny))
	return seen


## Starts (C12, Parties and Tether): a Tethered party in one edge room of slot 0's zone, within
## 48 px; untethered, each in an edge room of its own zone; the same party draws the same room.
func _test_floor_starts() -> void:
	var sheets: Array = []
	for zone: String in ["east", "west", "south"]:
		var s := _bare("vanguard_b1")
		s["zone"] = zone
		s["asset"] = "leader_" + zone if sheets.is_empty() else "member_" + zone
		sheets.append(s)
	var sim := Sim.create(_bell_config(sheets, 0))
	var room_of := func(sim_: Sim, d: Delver) -> Dictionary:
		for r: Dictionary in sim_.layout["rooms"]:
			if (d.x >> 16) >= int(r["x"]) and (d.x >> 16) < int(r["x"]) + int(r["w"]) and (d.y >> 16) >= int(r["y"]) and (d.y >> 16) < int(r["y"]) + int(r["h"]):
				return r
		return {}
	var spread := 0
	for a in sim.delvers:
		for b in sim.delvers:
			spread = maxi(spread, Geo.dist2_px(a.x, a.y, b.x, b.y))
	_check(spread <= 48 * 48, "a Tethered party arrives within 48 px of each other")
	var leader_room: Dictionary = room_of.call(sim, sim.delvers[0])
	_eq(String(leader_room.get("zone", "")), "east", "in its leader's zone")
	_check((sim.layout["zones"]["east"]["edge"] as Array).has(int(leader_room.get("id", -1))), "in one of its edge rooms")
	var again := Sim.create(_bell_config(sheets, 0))
	_eq([again.delvers[0].x, again.delvers[0].y], [sim.delvers[0].x, sim.delvers[0].y], "the same party draws the same start")
	var cfg := _bell_config(sheets, 0)
	cfg["tether"] = false
	var loose := Sim.create(cfg)
	var own := true
	for d in loose.delvers:
		var r: Dictionary = room_of.call(loose, d)
		own = own and String(r.get("zone", "")) == String(sheets[d.slot]["zone"]) and (loose.layout["zones"][String(sheets[d.slot]["zone"])]["edge"] as Array).has(int(r.get("id", -1)))
	_check(own, "without a Tether each member starts in an edge room of its own zone")
	var no_pack := true
	for m in sim.monsters:
		var r: Dictionary = room_of.call(sim, sim.delvers[0])
		no_pack = no_pack and m.pack != int(r.get("id", -2))
	_check(no_pack, "an edge room holds no pack")


## Packs (Monster Grades, Party Scaling): 4 or 6 points in a zone room (2 or 3 monsters solo), 6 or
## 8 at the centre gates, none in edge rooms, the Stele chamber or the outer edge; each type scales
## with the party; the zone's own family, the centre mixed.
func _test_floor_packs() -> void:
	var f := Content.floor_by_number(1)
	var built := Floorgen.build(f, _sha(["packs"]))
	var solo := Floorgen.packs(built, f, _sha(["packs"]), 1)
	var trio := Floorgen.packs(built, f, _sha(["packs"]), 3)
	var per_room := {}
	for p: Dictionary in solo:
		per_room[int(p["pack"])] = int(per_room.get(int(p["pack"]), 0)) + 1
	var ok := true
	var kinds_ok := true
	for r: Dictionary in built["rooms"]:
		var n := int(per_room.get(int(r["id"]), 0))
		var z := String(r["zone"])
		if z == "edge" or String(r["role"]) == "stele":
			ok = ok and n == 0
		elif z == "centre":
			ok = ok and (n == 3 or n == 4)
		elif (built["zones"][z]["edge"] as Array).has(int(r["id"])) or (f["zones"][z]["monsters"] as Array).is_empty():
			ok = ok and n == 0
		else:
			ok = ok and (n == 2 or n == 3)
	for p: Dictionary in solo:
		if int(p["pack"]) >= Floorgen.SINGLE_PACK:
			kinds_ok = kinds_ok and String(p["kind"]) == "slime"
			continue
		var z := String(built["rooms"][int(p["pack"])]["zone"])
		if z != "centre":
			kinds_ok = kinds_ok and (f["zones"][z]["monsters"] as Array).has(String(p["kind"]))
	_check(ok, "2 or 3 a zone room solo, 3 or 4 at a centre gate, none in edge rooms, the Stele chamber or the outer edge")
	_check(kinds_ok, "each zone's packs are its own family")
	_check(trio.size() > solo.size(), "a party of three meets bigger packs (%d against %d)" % [trio.size(), solo.size()])
	_eq(Floorgen.packs(built, f, _sha(["packs"]), 1), solo, "the same floor always holds the same packs")


## The affinity matrix as data (Damage Types and Affinities, families.json, traits.json): each
## family's row, the traits on top, a monster's own overrides; physical hits take it too.
func _test_affinities() -> void:
	var ghoul := Monster.spawn(90, "ghoul", 0, 0, 1, "normal")
	var slime := Monster.spawn(91, "slime", 0, 0, 1, "normal")
	var gnome := Monster.spawn(92, "burrow_gnome", 0, 0, 1, "normal")
	var yeti := Monster.spawn(93, "yeti", 0, 0, 1, "normal")
	var dummy := Monster.spawn(94, "training_dummy", 0, 0, 1, "normal")
	_eq([ghoul.affinity("blunt"), ghoul.affinity("piercing"), ghoul.affinity("cold"), ghoul.affinity("poison"), ghoul.affinity("holy"), ghoul.affinity("dark")],
			[150, 50, 50, 0, 150, 50], "undead: blunt 150, piercing 50, cold 50, poison 0, holy 150, dark 50")
	_eq([slime.affinity("slashing"), slime.affinity("blunt"), slime.affinity("piercing"), slime.affinity("poison")], [100, 50, 50, 50],
			"the Slime: slashing 100, blunt and piercing 50, poison 50")
	_eq([gnome.affinity("fire"), gnome.affinity("earth"), gnome.affinity("slashing")], [150, 50, 100], "fey: fire 150, earth 50")
	_eq([yeti.affinity("lightning"), yeti.affinity("cold"), yeti.affinity("fire")], [150, 50, 100], "rime on a beast: lightning 150, cold 50, fire only normal")
	var plain := true
	for t: String in Monster.DAMAGE_TYPES:
		plain = plain and dummy.affinity(t) == 100
	_check(plain, "the training dummy takes everything at 100")
	var sim := _arena(["ranger_b1"] as Array[String], [{"x": 100, "y": 100}], [])
	_eq([sim._affine(slime, 11, "piercing"), sim._affine(slime, 11, "slashing")], [5, 11], "an arrow of 11 on a Slime deals 5; an axe of 11 deals 11")
	_eq(sim._affine(gnome, 10, "fire"), 15, "a fire hit of 10 on a fey deals 15")
	_eq(ghoul.afflict("poison", 150, 0), ["", 0], "poison never lands on the undead")
	_eq(ghoul.afflict("numb", 45, 0), ["", 0], "nor its statuses")
	var eth := Monster.spawn(95, "ghoul", 0, 0, 1, "normal")
	eth.traits.append("ethereal")
	eth.aff.merge(Content.table("traits")["ethereal"]["affinity"], true)
	_eq(sim._affine(eth, 30, "slashing"), 0, "an ethereal body takes nothing from a blade")


## The core (Family - Undead): at 0 HP a Ghoul collapses for 90 ticks into a core of 20%; ignored
## it rises with half; a holy blow skips it; fire is x150 on the core; experience at true death only.
func _test_undead_core() -> void:
	var sim := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [{"kind": "ghoul", "x": 300, "y": 100, "role": "normal"}])
	var d := sim.delvers[0]
	var g := sim.monsters[0]
	g.hp = 1
	sim._hit_monster(d, g, 100)
	_eq([g.state, g.hp, g.alive()], [Monster.ST_COLLAPSED, 14, true], "at 0 HP it collapses into a core of 70 x 20 / 100 = 14")
	_eq([_of(sim.events, "death").size(), _of(sim.events, "collapsed").size(), g.table, d.first_kills_run.size()], [0, 1, 0, 0],
			"no death, no threat, no experience")
	_eq(sim._affine(g, 10, "fire"), 15, "fire on a core is x150")
	_run_events(sim, 89)
	_eq(g.state, Monster.ST_COLLAPSED, "it lies still for 90 ticks")
	var rose := _of(_run_events(sim, 1), "rise")
	_eq([rose.size(), g.hp, g.life_hp], [1, 35, 35], "then rises with half the health it last had")
	g.hp = 1
	sim._hit_monster(d, g, 100)
	_eq(g.state, Monster.ST_COLLAPSED, "it falls again")
	g.hp = 1
	sim._hit_monster(d, g, 100)
	_eq([g.state, d.first_kills_run], [Monster.ST_DEAD, ["ghoul"] as Array[String]], "breaking the core is the true death and the first kill")
	var holy := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [{"kind": "ghoul", "x": 300, "y": 100, "role": "normal"}])
	holy.monsters[0].hp = 1
	holy._hit_monster(holy.delvers[0], holy.monsters[0], 100, true, false, "holy")
	_eq(holy.monsters[0].state, Monster.ST_DEAD, "a holy killing blow skips the collapse")
	var last := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [{"kind": "ghoul", "x": 300, "y": 100, "role": "normal"}])
	var lg := last.monsters[0]
	lg.life_hp = 1
	lg.hp = 1
	last._hit_monster(last.delvers[0], lg, 100)
	_run_events(last, 90)
	_eq([lg.state, last.delvers[0].first_kills_run.size()], [Monster.ST_DEAD, 1], "when half its health would be 0 it stays down, and the kill is the last striker's")


## The Burrow Gnome (Family - Fey, Monster Behaviours): hidden while IDLE beside rock; it reveals
## within 40 px straight into a 15-tick Opening Strike (45 piercing); struck first it loses the
## strike and starts in STAGGER; it hides again 300 ticks after its last hurt; Glimmer blinks 48 px.
func _test_burrow_gnome() -> void:
	var sim := _arena(["striker_b1"] as Array[String], [{"x": 200, "y": 100}], [{"kind": "burrow_gnome", "x": 12, "y": 100, "role": "normal"}])
	var d := sim.delvers[0]
	var g := sim.monsters[0]
	_check(g.hidden and g.opening, "it starts hidden, holding its Opening Strike")
	_run_events(sim, 30)
	_check(g.hidden and g.state == Monster.ST_IDLE, "a delver 188 px away does not reveal it")
	d.x = 44 << 16
	var events := _run_events(sim, 16)
	var shown := _of(events, "reveal")
	var tg := _of(events, "telegraph_start")
	_check(not shown.is_empty() and not bool(shown[0]["struck"]), "within 40 px it reveals itself")
	_check(not tg.is_empty() and String(tg[0]["attack"]) == "ambush_stab" and int(tg[0]["ticks"]) == 15, "straight into the Opening Strike: 15 ticks, no intent")
	_eq(String(Content.monster("burrow_gnome")["opening"]["type"]) + str(int(Content.monster("burrow_gnome")["opening"]["damage"])), "piercing45", "45 piercing")
	var hit := _arena(["striker_b1"] as Array[String], [{"x": 200, "y": 100}], [{"kind": "burrow_gnome", "x": 12, "y": 100, "role": "normal"}])
	var hg := hit.monsters[0]
	hit._hit_monster(hit.delvers[0], hg, 10)
	_eq([hg.hidden, hg.opening, hg.state, hg.stagger_len], [false, false, Monster.ST_STAGGER, 10], "struck first: revealed, no Opening Strike, STAGGER")
	hit.delvers[0].x = 460 << 16
	hit.delvers[0].y = 270 << 16
	hg.state = Monster.ST_IDLE
	hg.target = -1
	hg.table = 0
	_run_events(hit, 315)
	_check(hg.hidden and hg.opening, "300 ticks after its last hurt, beside rock and alone, it hides again with its strike")
	var blink := _arena(["striker_b1"] as Array[String], [{"x": 150, "y": 144}], [{"kind": "burrow_gnome", "x": 200, "y": 144, "role": "normal"}])
	var bg := blink.monsters[0]
	bg.hidden = false
	bg.opening = false
	var x0 := bg.x
	# A hit between steps belongs to the step just run, so its blink comes with the second step.
	blink._hit_monster(blink.delvers[0], bg, 10)
	blink.step(SimInput.neutral())
	_eq(bg.x, x0, "the blink waits for the next tick")
	blink.step(SimInput.neutral())
	_eq((bg.x - x0) >> 16, 48, "Glimmer: 48 px straight away from the striker")
	var x1 := bg.x
	blink._hit_monster(blink.delvers[0], bg, 10)
	blink.step(SimInput.neutral())
	blink.step(SimInput.neutral())
	_check(absi(bg.x - x1) < (8 << 16), "at most once per 150 ticks")
	var wall := _arena(["striker_b1"] as Array[String], [{"x": 400, "y": 144}], [{"kind": "burrow_gnome", "x": 440, "y": 144, "role": "normal"}])
	var wg := wall.monsters[0]
	wg.hidden = false
	wall._hit_monster(wall.delvers[0], wg, 10)
	wall.step(SimInput.neutral())
	wall.step(SimInput.neutral())
	_check((wg.x >> 16) + wg.radius + 8 <= 480 and (wg.x >> 16) > 440, "against a wall it stops 8 px short")


## The Slime (Family - Aberrations): Corroded (-2 PR a stack, 5 at most, 150 ticks), slime tiles
## (-20% speed), and Split into two copies of 17 HP that give nothing.
func _test_slime() -> void:
	var sim := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [{"kind": "slime", "x": 300, "y": 100, "role": "normal"}])
	var d := sim.delvers[0]
	var s := sim.monsters[0]
	d.stats["PR"] = 10
	for _k in 6:
		d.steady_ticks = 0
		d.hitstun_ticks = 0
		sim.monster_hits(d, s, s.attacks()[0])
	_eq([d.st.count("corroded"), d.st.left("corroded"), d.armour_pr()], [5, 150, 0], "five Corroded stacks at most, 150 ticks: PR 10 becomes 0")
	_eq([Combat.armoured(45, 10), Combat.armoured(45, d.armour_pr())], [40, 45], "a Goblin's 45 then lands for 45, not 40")
	var walk := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [])
	var wd := walk.delvers[0]
	var y0 := wd.y
	walk.step(SimInput.pack(13, 192, 0, 0))
	var free := y0 - wd.y
	walk.trails[walk.grid.key(Grid.tile_of(wd.x), Grid.tile_of(wd.y))] = walk.tick + 300
	var y1 := wd.y
	walk.step(SimInput.pack(13, 192, 0, 0))
	_eq(y1 - wd.y, ((wd.speed * 80 / 100) << 16) / Fx.TICKS, "on a slime tile a delver walks 20% slower")
	_check(free > y1 - wd.y, "than off it")
	var trail := _arena(["vanguard_b1"] as Array[String], [{"x": 40, "y": 40}], [{"kind": "slime", "x": 300, "y": 200, "role": "normal"}])
	trail.step(SimInput.neutral())
	var key := trail.grid.key(Grid.tile_of(trail.monsters[0].x), Grid.tile_of(trail.monsters[0].y))
	_eq(int(trail.trails.get(key, 0)), trail.tick + 300, "a slime leaves its tile slick for 300 ticks")
	s.hp = 1
	sim._hit_monster(d, s, 100)
	var copies := sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "slime_copy")
	_eq(copies.size(), 2, "a Slime splits into two copies")
	_eq([copies[0].max_hp, copies[0].hp, copies[0].minion, copies[0].state], [17, 17, true, Monster.ST_ENGAGE],
			"of 70 x 25 / 100 = 17 HP, engaged at once")
	var kills := d.first_kills_run.size()
	copies[0].hp = 1
	sim._hit_monster(d, copies[0], 100)
	_eq([d.first_kills_run.size(), sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "slime_copy").size()], [kills, 2],
			"a copy gives no first kill and does not split")


## First kills and first-lesson orbs for the new grade-9 types (Levelling and Experience).
func _test_floor_one_first_kills() -> void:
	for kind: String in ["burrow_gnome", "slime"]:
		var sim := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [{"kind": kind, "x": 130, "y": 100, "role": "normal"}])
		var d := sim.delvers[0]
		var m := sim.monsters[0]
		m.hidden = false
		m.hp = 1
		sim._hit_monster(d, m, 100)
		var orbs := _of(sim.events, "orb")
		_check(d.first_kills_run.has(kind) and _of(sim.events, "first_kill").size() == 1, "%s: a first kill and its XP" % kind)
		_check(orbs.size() == 1 and String(orbs[0]["essence"]) == kind and int(orbs[0]["owner"]) == 0, "%s: its first-lesson orb, owned" % kind)


## Roaming packs (Monster Behaviours, Hazards): one a zone, members = min(base + 3, base + Bell ticks
## / G) with G = 21,600 / 6 = 3,600 and base 2, by the party's pack scaling; a horn 90 ticks before
## each step; the leader walks its route at half speed and pauses 90 ticks at each waypoint.
func _test_roaming_packs() -> void:
	var solo := Sim.create(_bell_config([_bare("vanguard_b1")], 0))
	_eq(solo.roams.size(), 4, "one roaming pack a zone")
	_eq([solo.roam_size(), _living_count(solo.roams[0])], [2, 2], "two members solo at the Bell")
	var late := Sim.create(_bell_config([_bare("vanguard_b1")], 7200))
	_eq(late.roam_size(), 4, "two steps later, four")
	var latest := Sim.create(_bell_config([_bare("vanguard_b1")], 18000))
	_eq(latest.roam_size(), 5, "at most base + 3")
	var trio := Sim.create(_bell_config([_bare("vanguard_b1"), _bare("striker_b1"), _bare("ranger_b1")], 0))
	_eq(trio.roam_size(), 4, "a party of three: 2 x 200 / 100")
	var horn := Sim.create(_bell_config([_bare("vanguard_b1")], 3500))
	var heard := _of(_run_events(horn, 12), "horn")
	_eq(heard.size(), 4, "every zone's horn sounds 90 ticks before Bell tick 3,600")
	_eq(int(heard[0]["tick"]), 10, "on tick 3,510 of the Bell")
	var r: Dictionary = solo.roams[0]
	var leader: Monster = r["members"][0]
	var goal := Floorgen.room_centre(solo._floor_built["rooms"][int((r["route"] as Array)[0])])
	_check(Geo.dist2_px(leader.x, leader.y, goal[0] << 16, goal[1] << 16) <= 30 * 30, "the pack starts at its first waypoint")
	r["pause"] = 1
	solo.step(SimInput.neutral())
	_eq(int(r["at"]), 1, "after its pause it moves on")
	var next := Floorgen.room_centre(solo._floor_built["rooms"][int((r["route"] as Array)[1])])
	var far0 := Geo.dist2_px(leader.x, leader.y, next[0] << 16, next[1] << 16)
	_run_events(solo, 60)
	_check(leader.state != Monster.ST_IDLE or Geo.dist2_px(leader.x, leader.y, next[0] << 16, next[1] << 16) < far0, "the leader walks towards the next waypoint")
	_eq(leader.home_x, next[0] << 16, "and its anchor is that waypoint")
	for m: Monster in r["members"]:
		solo.kill_monster(m, -1)
	solo.step(SimInput.neutral())
	r["dead_at"] = solo.tick - 5400
	solo.step(SimInput.neutral())
	_eq([int(r["at"]), _living_count(r)], [0, solo.roam_size()], "a wiped roaming pack returns at its route's start 5,400 ticks later")


static func _living_count(r: Dictionary) -> int:
	return (r["members"] as Array).filter(func(m: Monster) -> bool: return m.alive()).size()


## Respawn (Monster Drops): a room pack returns 3,600 ticks after its last member died if no
## delver is within 480 px of its anchor, else it checks again every 150 ticks; it pays no XP.
func _test_respawn() -> void:
	var sim := Sim.create(_bell_config([_bare("vanguard_b1")], 0))
	var p: Dictionary = {}
	for q in sim.room_packs:
		if int(q["pack"]) < Floorgen.SINGLE_PACK and not (q["makeup"] as Array).is_empty():
			p = q
			break
	for m: Monster in p["members"]:
		sim.kill_monster(m, -1)
	sim.step(SimInput.neutral())
	_eq(int(p["next"]), sim.tick - 1 + 3600, "3,600 ticks after the last member died")
	var d := sim.delvers[0]
	d.x = int(p["x"]) << 16
	d.y = int(p["y"]) << 16
	p["next"] = sim.tick
	sim.step(SimInput.neutral())
	_eq(int(p["next"]), sim.tick - 1 + 150, "a delver within 480 px puts it off by 150 ticks")
	d.x = (int(p["x"]) + 2000) << 16
	p["next"] = sim.tick
	sim.step(SimInput.neutral())
	var back: Array = p["members"]
	_check(back.size() == (p["makeup"] as Array).size() and (back[0] as Monster).alive() and (back[0] as Monster).respawned,
			"it returns with its original make-up")
	var xp := d.xp
	d.x = (back[0] as Monster).x
	d.y = (back[0] as Monster).y
	(back[0] as Monster).hp = 1
	(back[0] as Monster).hidden = false
	sim._hit_monster(d, back[0], 100)
	if (back[0] as Monster).state == Monster.ST_COLLAPSED:
		(back[0] as Monster).hp = 1
		sim._hit_monster(d, back[0], 100)
	_eq(d.xp, xp, "and pays no experience")


## Skill ids (C7, Essence Rules: No Duplicates): every passive and active carries one, and an orb
## is blocked when any id it would grant is held, whichever essence granted it.
func _test_skill_ids() -> void:
	var ok := true
	for id: String in Content.table("essences"):
		var e := Content.essence(id)
		ok = ok and not String((e.get("passive", {}) as Dictionary).get("skill", "")).is_empty() and e.has("mechanic")
		for colour: String in e.get("actives", {}):
			for a: Dictionary in e["actives"][colour]:
				ok = ok and not String(a.get("skill", "")).is_empty()
	_check(ok, "every essence's passive and actives carry a skill id, and the essence a mechanic tag")
	var table := Content.table("essences")
	table["test_twin"] = {"number": 999, "name": "Twin", "grade": 9, "kind": "normal", "colours": ["grey"], "line": {},
			"passive": {"id": "twin_passive", "skill": "tainted_shot", "kind": "on_hit", "hits": "ranged", "status": "poison", "ticks": 150},
			"actives": {}, "mechanic": "test"}
	var sim := _arena_sheets([_holding("ranger_b1", [["goblin_slinger", "grey"]])], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var d := sim.delvers[0]
	_check(not sim._can_absorb(d, Orb.drop(900, "test_twin", "grey", 0, d.x >> 16, d.y >> 16)), "an orb sharing a skill id with a held essence is blocked")
	table.erase("test_twin")


## Stonecloak (Burrow Gnome Essence) on the stealth code Soft Step uses: only within 32 px of a
## wall and outside any fight; unseen for 600 ticks; moving or damage ends it; the attack that
## ends it is critical (x150).
func _test_stonecloak() -> void:
	var sheet := _holding("striker_b1", [["burrow_gnome", "brown"]])
	var open := _arena_sheets([sheet], [{"x": 240, "y": 144}], [_dummy(400, 250)])
	_press_bar(open, 0)
	_eq(open.delvers[0].unseen_ticks, 0, "in the open it does not cast")
	var sim := _arena_sheets([sheet.duplicate(true)], [{"x": 12, "y": 144}], [_dummy(26, 144)])
	var d := sim.delvers[0]
	var soul := d.soul100
	_press_bar(sim, 0)
	_check(d.unseen_ticks > 590 and d.cloaked, "beside a wall it cloaks the delver for 600 ticks")
	_eq(soul - d.soul100, 1000, "for 10 soul power")
	_eq(sim.monsters[0].threat[0], 0, "and clears nothing: there was nothing to clear")
	d.stats["LCK"] = 0
	d.aim = 0
	sim.step(SimInput.pack(0, 0, SimInput.ATTACK, 0))
	_check(d.unseen_ticks == 0 and d.opener, "attacking ends it, and the attack is the opener")
	var crits := []
	for _k in 20:
		sim.step(SimInput.neutral())
		crits.append_array(sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "hit" and e.has("crit")))
	_check(not crits.is_empty() and not d.opener, "its hit is a critical, and only that attack's")
	var walk := _arena_sheets([sheet.duplicate(true)], [{"x": 12, "y": 144}], [_dummy(400, 250)])
	_press_bar(walk, 0)
	walk.step(SimInput.pack(1, 0, 0, 0))
	_eq(walk.delvers[0].unseen_ticks, 0, "moving ends it")
	var hurt := _arena_sheets([sheet.duplicate(true)], [{"x": 12, "y": 144}], [_dummy(400, 250)])
	_press_bar(hurt, 0)
	hurt.hurt_delver(hurt.delvers[0], 5, hurt.monsters[0])
	_eq(hurt.delvers[0].unseen_ticks, 0, "taking damage ends it")
	var fight := _arena_sheets([sheet.duplicate(true)], [{"x": 12, "y": 144}], [_dummy(400, 250)])
	fight.monsters[0].table = 1
	_press_bar(fight, 0)
	_eq(fight.delvers[0].unseen_ticks, 0, "it cannot be cast in a fight the delver is part of")


## The Slime Essence: Corrode (each hit, a Corroded stack on the target: -2 PR, 5 at most) and
## Mire (a 32 px pool for 150 ticks; enemies inside move 30% slower). Tremor Sense: after 30
## still ticks, moving monsters within 96 px are shown.
func _test_slime_essence() -> void:
	var sheet := _holding("vanguard_b1", [["slime", "green"]])
	var sim := _arena_sheets([sheet], [{"x": 100, "y": 144}], [_dummy(118, 144), _dummy(300, 144)])
	var d := sim.delvers[0]
	var m := sim.monsters[0]
	m.def = m.def.duplicate(true)
	m.def["pr"] = 10
	for _k in 6:
		sim._hit_monster(d, m, 10)
	_eq([m.st.count("corroded"), m.armour_pr()], [5, 0], "each hit adds a Corroded stack: five strip PR 10 to 0")
	_press_bar(sim, 0)
	_eq(sim.zones.size(), 1, "Mire lays a pool at the delver's feet")
	sim.step(SimInput.neutral())
	var near := sim.monsters[0]
	var far := sim.monsters[1]
	_check(near.st.has("mired") and not far.st.has("mired"), "an enemy inside is mired, one outside is not")
	_eq(near.move_speed(), int(near.def.get("speed", 48)) * 70 / 100, "it moves 30% slower")
	_run_events(sim, 150)
	_check(sim.zones.is_empty() and not near.st.has("mired"), "the pool lasts 150 ticks")
	var gnome := _holding("striker_b1", [["burrow_gnome", "brown"]])
	var tremor := _arena_sheets([gnome], [{"x": 100, "y": 144}], [_dummy(150, 144)])
	var td := tremor.delvers[0]
	var tm := tremor.monsters[0]
	tm.state = Monster.ST_ENGAGE
	_run_events(tremor, 29)
	_check(not tremor.tremor_sees(td, tm), "Tremor Sense waits for 30 still ticks")
	tremor.step(SimInput.neutral())
	tm.state = Monster.ST_ENGAGE
	_check(tremor.tremor_sees(td, tm), "then shows a moving monster within 96 px")
	tremor.step(SimInput.pack(1, 0, 0, 0))
	_check(not tremor.tremor_sees(td, tm), "and ends on the tick the delver moves")


## The Caster (Classes, C7): the focus fires a 96 px bolt at 6 px a tick in the attuned element,
## through element sensitivity and MR; Attuned adds 10%; Spark is a 120 px bolt of 100% for 10 soul
## power every 90 ticks. The five Baselines keep the band I mean HP at 170.
func _test_caster() -> void:
	var sim := _arena(["caster_b1"] as Array[String], [{"x": 100, "y": 144}], [_dummy(160, 144)])
	var d := sim.delvers[0]
	sim.step(SimInput.pack(0, 0, SimInput.ATTACK, 0))
	var bolt: Projectile = null
	for _k in 10:
		sim.step(SimInput.neutral())
		if not sim.projectiles.is_empty():
			bolt = sim.projectiles[0]
			break
	_check(bolt != null, "the focus looses a bolt")
	if bolt == null:
		return
	_eq([bolt.element, bolt.range_px, bolt.speed], ["fire", 96, 6], "of fire, the attuned element, 96 px at 6 px a tick")
	var hits: Array = []
	for _k in 20:
		sim.step(SimInput.neutral())
		hits.append_array(_of(sim.events, "hit"))
	_eq(int(hits[0]["amount"]) if not hits.is_empty() else -1, 10 * 116 / 100 * 110 / 100, "10 x (100 + SEN-fire 16) / 100, then Attuned x110: 12")
	var spark := _arena(["caster_b1"] as Array[String], [{"x": 100, "y": 144}], [_dummy(210, 144)])
	var sd := spark.delvers[0]
	var soul := sd.soul100
	spark.step(SimInput.pack(0, 0, Delver.ACTIVE_KEY, 0))
	_eq(soul - sd.soul100, 1000, "Spark costs 10 soul power")
	_eq([spark.projectiles.size(), spark.projectiles[0].range_px if not spark.projectiles.is_empty() else 0, String(spark.projectiles[0].element) if not spark.projectiles.is_empty() else ""],
			[1, 120, "fire"], "a 120 px bolt of the attuned element")
	var landed := _of(_run_events(spark, 30), "hit")
	_check(not landed.is_empty() and int(landed[0]["amount"]) == 12, "it reaches 110 px, past the focus's 96, for 12")
	spark.step(SimInput.pack(0, 0, Delver.ACTIVE_KEY, 0))
	_eq(spark.projectiles.size(), 0, "and waits 90 ticks")
	var fey := _arena(["caster_b1"] as Array[String], [{"x": 100, "y": 144}], [{"kind": "burrow_gnome", "x": 160, "y": 144, "role": "normal"}])
	fey.monsters[0].hidden = false
	fey.step(SimInput.pack(0, 0, Delver.ACTIVE_KEY, 0))
	var burnt := _of(_run_events(fey, 20), "hit")
	_check(not burnt.is_empty() and int(burnt[0]["amount"]) == 12 * 150 / 100, "fire on a fey: 18")
	var total := 0
	for id: String in ["vanguard_b1", "striker_b1", "ranger_b1", "mender_b1", "caster_b1"]:
		total += Delver.BASE_HP + Delver.HP_PER_BON * int(Content.baseline(id)["stats"].get("BON", 0))
	_eq([total, total / 5], [852, 170], "before essences the five band I Baselines average 170 HP (852 / 5)")


## A party of the five classes plays the training yard and the Lantern Caves.
func _test_five_classes_play() -> void:
	var ids: Array[String] = ["vanguard_b1", "striker_b1", "ranger_b1", "mender_b1", "caster_b1"]
	for rift: int in [0, CAVES]:
		var party: Array = []
		for slot in ids.size():
			party.append({"slot": slot, "sheet": Content.baseline(ids[slot])})
		var sim := Sim.create({"seed": _seed(77 + rift), "rift": rift, "party": party})
		_check(sim != null, "rift %d: a five-class party is a valid config" % rift)
		if sim == null:
			continue
		var acted := {}
		for _k in 900:
			if sim.is_over():
				break
			sim.step(Pilot.row(sim))
			for e: Dictionary in sim.events:
				if e["type"] == "attack_start" or e["type"] == "heal" or e["type"] == "active":
					acted[int(e.get("slot", -1))] = true
		_check(acted.size() >= 3, "rift %d: the party fights (%d of 5 acted)" % [rift, acted.size()])


## A test arena of band `band` with one trap of `kind` at tile (tx, ty).
static func _trap_arena(ids: Array[String], starts: Array, kind: String, tx: int, ty: int, band: int = 1) -> Sim:
	var sheets: Array = []
	for id in ids:
		sheets.append(_bare(id))
	var sim := _arena_sheets(sheets, starts, [])
	sim.rift["band"] = band
	var t := Trap.place(900, kind, tx, ty)
	t.lane_x0 = 0
	t.lane_x1 = 29
	sim.traps.append(t)
	return sim


## Traps (Hazards, traps.json): each clicks when stepped on, warns for its telegraph, then fires on
## whoever stands in its area; detection at 24 + 2 x SIX px; disarm by holding Interact 45 ticks.
func _test_traps() -> void:
	_eq(Content.table("traps").size(), 6, "six traps: snare, spike plate, dart wall, pitfall, alarm, curse rune")
	var ok := true
	for id: String in Content.table("traps"):
		var t: Dictionary = Content.table("traps")[id]
		var worst := int((t["damage"] as Array).max())
		ok = ok and int(t["telegraph"]) >= 15 and (worst * 2 < 170 or int(t["telegraph"]) >= 24)
	_check(ok, "every trap warns for at least 15 ticks (24 for half the Baseline HP)")
	# Spike plate: band I 20 piercing on its tile and the four beside it; band V 46.
	var spike := _trap_arena(["vanguard_b1", "striker_b1"] as Array[String], [{"x": 104, "y": 104}, {"x": 120, "y": 104}], "spike_plate", 6, 6)
	var hp0 := spike.delvers[0].hp
	var hp1 := spike.delvers[1].hp
	var fired := _run_events(spike, 16)
	_check(not _of(fired, "telegraph_start").is_empty(), "stepped on, the plate clicks first")
	_check(not _of(fired, "trap_fired").is_empty(), "and fires 15 ticks later")
	_eq(hp0 - spike.delvers[0].hp, Combat.armoured(20, spike.delvers[0].stat("PR")), "20 piercing on its tile in band I, through armour")
	_eq(hp1 - spike.delvers[1].hp, Combat.armoured(20, spike.delvers[1].stat("PR")), "and on the tile beside it")
	_eq(Trap.place(1, "spike_plate", 0, 0).damage(5), 46, "46 in band V")
	# A delver who steps off before the end takes nothing.
	var dodge := _trap_arena(["striker_b1"] as Array[String], [{"x": 104, "y": 104}], "spike_plate", 6, 6)
	var dd := dodge.delvers[0]
	var dhp := dd.hp
	dodge.step(SimInput.neutral())
	for _k in 15:
		dodge.step(SimInput.pack(1, 0, 0, 0))
	_eq(dd.hp, dhp, "stepping off in time takes nothing")
	# Dart wall: a dart and light poison for each delver in the lane.
	var darts := _trap_arena(["striker_b1"] as Array[String], [{"x": 104, "y": 104}], "dart_wall", 6, 6)
	_run_events(darts, 16)
	_check(darts.delvers[0].st.has("poison"), "the dart carries light poison")
	# Pitfall: 20 ticks of crumbling, 15 fixed damage, 90 ticks to climb out.
	var pit := _trap_arena(["striker_b1"] as Array[String], [{"x": 104, "y": 104}], "pitfall", 6, 6)
	var php := pit.delvers[0].hp
	_run_events(pit, 20)
	_eq(pit.delvers[0].hp, php, "the floor crumbles for 20 ticks")
	_run_events(pit, 1)
	_eq([php - pit.delvers[0].hp, pit.delvers[0].st.left("fallen")], [15, 90], "then 15 fixed damage and 90 ticks to climb out")
	_check(pit.delvers[0].st.stops("move"), "the fallen delver cannot walk out")
	# Curse rune: 24 ticks, a 32 px circle, +3 stacks (MR resists: n x (100 - MR / 2) / 100, at least 1).
	var rune := _trap_arena(["striker_b1"] as Array[String], [{"x": 104, "y": 104}], "curse_rune", 6, 6)
	_run_events(rune, 23)
	_eq(rune.delvers[0].curses, 0, "the rune warns for 24 ticks")
	_run_events(rune, 2)
	_eq(rune.delvers[0].curses, 3, "then adds 3 curse stacks")
	var mr := _trap_arena(["striker_b1"] as Array[String], [{"x": 104, "y": 104}], "curse_rune", 6, 6)
	mr.delvers[0].stats["MR"] = 100
	_run_events(mr, 25)
	_eq(mr.delvers[0].curses, 1, "MR 100 halves it: 3 x 50 / 100 = 1")
	# Detection and disarm.
	var seen := _trap_arena(["striker_b1"] as Array[String], [{"x": 104, "y": 200}], "spike_plate", 6, 6)
	var sd := seen.delvers[0]
	sd.stats["SIX"] = 0
	_run_events(seen, 2)
	_check(not seen.traps[0].seen, "with SIX 0 a trap 96 px away stays hidden")
	sd.stats["SIX"] = 40
	_run_events(seen, 1)
	_check(seen.traps[0].seen, "with SIX 40 it is drawn within 24 + 80 = 104 px")
	sd.y = (104 + 20) << 16
	for _k in 44:
		seen.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_eq(seen.traps[0].state, Trap.ARMED, "44 ticks of Interact are not enough")
	seen.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_eq(seen.traps[0].state, Trap.DISARMED, "45 ticks disarm it")
	var nopit := _trap_arena(["striker_b1"] as Array[String], [{"x": 104, "y": 124}], "pitfall", 6, 6)
	nopit.traps[0].seen = true
	for _k in 60:
		nopit.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_eq(nopit.traps[0].state, Trap.ARMED, "a pitfall cannot be disarmed")


## Curses (Hazards, Status Effects): Withered at 15 (Body sub-stats at 90%, rounded down), at most
## 30; a sheet's persistent stacks start the run; the result keeps 15 or more, and fades the rest.
func _test_curses() -> void:
	var sim := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [])
	var d := sim.delvers[0]
	var str0 := d.stat("STR")
	var hp0 := d.max_hp
	sim.add_curse(d, 14)
	_eq([d.curses, d.stat("STR")], [14, str0], "below 15 stacks a curse does nothing")
	_eq(int(sim.result()["delvers"][0]["curses"]), 0, "and fades at Noonfall")
	sim.add_curse(d, 1)
	_eq([d.stat("STR"), d.max_hp], [str0 * 90 / 100, 120 + 3 * (Content.baseline("striker_b1")["stats"]["BON"] * 90 / 100)], "at 15 the delver is Withered: STR and BON at 90%")
	_check(d.max_hp < hp0, "and max HP falls with it")
	_eq(int(sim.result()["delvers"][0]["curses"]), 15, "15 or more stay, in the result")
	sim.add_curse(d, 50)
	_eq(d.curses, 30, "30 at most")
	var sheet := _bare("striker_b1")
	sheet["curses"] = 20
	var cursed := _arena_sheets([sheet], [{"x": 100, "y": 100}], [])
	_eq([cursed.delvers[0].curses, cursed.delvers[0].stat("STR")], [20, int(sheet["stats"]["STR"]) * 90 / 100], "a sheet's stacks start the run, Withered")


## The field frame (Hazards, fields.json): hypothermia reads its row; heat, blight and gloom are data.
func _test_field_frame() -> void:
	var f := Content.table("fields")
	_eq([f.has("hypothermia"), f.has("heat"), f.has("blight"), f.has("gloom")], [true, true, true, true], "four fields as data")
	_eq([int(f["hypothermia"]["gain"]), int(f["hypothermia"]["loss"]), int(f["hypothermia"]["max"])], [2, 6, 1200], "hypothermia: +2, -6, 1,200")
	_check(not Content.rift_by_number(1).has("cold") and (Content.rift_by_number(1)["fields"] as Array).has("hypothermia"),
			"the Rimehollow names its field instead of holding it")
	var sim := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [])
	sim.tick = 120
	_eq(sim.field_step(f["heat"], 3, true, 1), 4, "heat: +1 on its 120-tick step in the open")
	sim.tick = 121
	_eq(sim.field_step(f["heat"], 3, true, 1), 3, "and not between steps")
	sim.tick = 150
	_eq(sim.field_step(f["heat"], 3, false, 1), 2, "-1 every 30 ticks in shade")


## A Bell floor holds its traps: rooms / 3 + floor / 2 in each zone, pitfalls in the outer edge.
func _test_floor_traps() -> void:
	var sim := Sim.create(_bell_config([_bare("vanguard_b1")], 0))
	var by_zone := {}
	for t in sim.traps:
		var room := -1
		for r: Dictionary in sim.layout["rooms"]:
			if t.tx * 16 >= int(r["x"]) and t.tx * 16 < int(r["x"]) + int(r["w"]) and t.ty * 16 >= int(r["y"]) and t.ty * 16 < int(r["y"]) + int(r["h"]):
				room = int(r["id"])
				by_zone[String(r["zone"])] = int(by_zone.get(String(r["zone"]), 0)) + 1
		_check(room >= 0, "trap %d stands in a room" % t.id)
	for z: String in Floorgen.ZONES:
		var n := (sim.layout["zones"][z]["rooms"] as Array).size() / 3
		_eq(int(by_zone.get(z, 0)), n, "%s: rooms / 3 + 1 / 2 = %d traps" % [z, n])
	_eq(int(by_zone.get("edge", 0)), 2, "the outer edge: 8 / 3 = 2 pitfalls")
	var f := Content.floor_by_number(1)
	var kinds_ok := true
	for t in sim.traps:
		for r: Dictionary in sim.layout["rooms"]:
			if t.tx * 16 >= int(r["x"]) and t.tx * 16 < int(r["x"]) + int(r["w"]) and t.ty * 16 >= int(r["y"]) and t.ty * 16 < int(r["y"]) + int(r["h"]):
				var z := String(r["zone"])
				var allowed: Array = f["edge_traps"] if z == "edge" else f["zones"][z]["traps"]
				kinds_ok = kinds_ok and allowed.has(t.kind)
	_check(kinds_ok, "each trap is of a kind its region lists (north snares, edge pitfalls)")


## Holds Interact at the mouth until the party is taken in (90 ticks), or `limit` ticks pass.
static func _channel(sim: Sim, limit: int = 100) -> void:
	var d := sim.delvers[0]
	for _k in limit:
		d.x = int(sim.opening["x"]) << 16
		d.y = int(sim.opening["y"]) << 16
		var row := PackedByteArray()
		for slot in sim.delvers.size():
			row.append_array(SimInput.pack(0, 0, SimInput.INTERACT if slot == 0 else 0, 0))
		sim.step(row)
		if sim.rift_now > 0:
			return


## Open rifts on the Bell (Rift Rules, C1, C12, C13): the example Bell's Floor 1 opens the
## Rimehollow at Bell tick 6,366; 90 ticks of quake, then a mouth at a rift anchor; the leader
## channels 90 ticks and the party goes in whole; the floor waits as it stood; the warden's death is
## a claim; the stamped rolls apply only after it; 1,800 ticks later the party returns to the mouth.
func _test_open_rift() -> void:
	var early := Sim.create(_bell_config([_bare("vanguard_b1")], 6366 - 2))
	_eq([String(early.opening.get("rift", "")), int(early.opening.get("quake", 0))], ["rimehollow", 6366], "the example Bell opens the Rimehollow at 6,366")
	_check((early.layout["anchors"] as Array).any(func(a: Dictionary) -> bool: return int(a["x"]) == int(early.opening["x"]) and int(a["y"]) == int(early.opening["y"])),
			"its mouth stands at one of the floor's rift anchors")
	var shake := _run_events(early, 3)
	_eq(_of(shake, "quake").size(), 1, "at the quake tick the floor shakes")
	_eq(_of(_run_events(early, 90), "mouth").size(), 1, "and 90 ticks later the mouth opens")
	var sim := Sim.create(_bell_config([_bare("vanguard_b1"), _bare("striker_b1")], 7000))
	var floor_monsters := sim.monsters.size()
	sim.step(SimInput.neutral_row(2))
	_check(sim.mouth_open, "a party through the gate after the quake finds the mouth standing")
	_channel(sim)
	_eq([sim.rift_now, String(sim.rift.get("kind", "")), sim.delvers[0].rifts_entered], [1, "open", ["rimehollow"] as Array[String]],
			"90 ticks of channel take the party into its own copy of the Rimehollow")
	_check(sim.monsters.any(func(m: Monster) -> bool: return m.kind == "hoarfang"), "Hoarfang waits in the arena")
	sim.step(SimInput.neutral_row(2), PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 1, 0, 0, 0, 0, 0]))
	_eq([sim.ignored_stamps, sim.rift_runs[0]["rolls"]], [1, null], "a warden roll before his death changes nothing")
	var w: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "hoarfang")[0]
	sim.kill_monster(w, 0)
	var claimed := _of(_run_events(sim, 1), "claim")
	_check(claimed.size() == 1 and int(claimed[0]["rift"]) == 1 and int(claimed[0]["opening"]) == 0, "his death is a claim for rift 1, opening 0")
	sim.step(SimInput.neutral_row(2), PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 1, 0, 0, 10, 50, 50]))
	_eq(sim.rift_runs[0]["rolls"], {"essence": true, "relic": false, "riftkey": true}, "the stamped rolls: essence below 33, relic below 33, riftkey below 66")
	_check(sim.orbs.any(func(o: Orb) -> bool: return o.essence == "hoarfang"), "the essence drops its orb")
	sim.step(SimInput.neutral_row(2), PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 1, 0, 0, 10, 50, 50]))
	_eq(sim.ignored_stamps, 2, "a second roll is ignored")
	# Kept alive by hand while the rift stays open: the Yetis and the cold are not this test's subject.
	var back: Array = []
	for _k in 1800:
		for kd in sim.delvers:
			kd.hp = kd.max_hp
			kd.cold = 0
		sim.step(SimInput.neutral_row(2))
		back.append_array(_of(sim.events, "rift_leave"))
	_eq([back.size(), sim.rift_now, sim.monsters.size()], [1, 0, floor_monsters], "1,800 ticks after the clear the party is back on the floor as it was")
	_check(Geo.dist2_px(sim.delvers[0].x, sim.delvers[0].y, int(sim.opening["x"]) << 16, int(sim.opening["y"]) << 16) <= 48 * 48, "at the mouth")
	var res := sim.result()
	_eq([res["opening"], (res["rifts"] as Array).size(), String(res["rifts"][0]["rift"])], [{"rift": "rimehollow", "quakeTick": 6366}, 1, "rimehollow"],
			"the result reports the opening and the rift entered")
	_eq(res["delvers"][0]["rifts"], ["rimehollow"], "and each delver's rifts")
	_check(not _run_events(sim, 100).any(func(e: Dictionary) -> bool: return e["type"] == "rift_enter"), "the party cannot go in again this Bell")


## Noonfall reaches into a rift (no rolls); the collapse after the enrage tick; riftBells bar a member.
func _test_open_rift_endings() -> void:
	var late := Sim.create(_bell_config([_bare("vanguard_b1")], 21600 - 150))
	late.step(SimInput.neutral())
	_channel(late)
	_eq(late.rift_now, 1, "late in the Bell the party still goes in")
	var events := _run_events(late, 100)
	_check(late.is_over() and String(late.result()["outcome"]) == "timeout" and not _of(events, "noonfall").is_empty(), "Noonfall ends the run inside the rift")
	_eq(late.result()["rifts"][0]["rolls"], null, "with no warden rolls")
	var c := Sim.create(_bell_config([_bare("vanguard_b1")], 7000))
	c.step(SimInput.neutral())
	_channel(c)
	c.rift_runs[0]["enterTick"] = c.tick - 3600 - 10800 + 1
	c.seal_tick = -1
	var pulses := _of(_run_events(c, 62), "collapse")
	_eq(pulses.map(func(e: Dictionary) -> int: return int(e["amount"])), [10, 20, 30], "the collapse: 10, 20, 30 every 30 ticks from the enrage tick")
	var sheet := _bare("striker_b1")
	sheet["riftBells"] = {"rimehollow": EXAMPLE_BELL - 2}
	var barred := Sim.create(_bell_config([_bare("vanguard_b1"), sheet], 7000))
	barred.step(SimInput.neutral_row(2))
	var refused: Array = []
	for _k in 3:
		var bd := barred.delvers[0]
		bd.x = int(barred.opening["x"]) << 16
		bd.y = int(barred.opening["y"]) << 16
		barred.step(SimInput.pack(0, 0, SimInput.INTERACT, 0) + SimInput.neutral())
		refused.append_array(_of(barred.events, "channel_refused"))
	_check(not refused.is_empty() and (refused[0]["slots"] as Array) == [1], "a member who entered 2 Bells ago bars the channel and is named")
	_eq(barred.rift_now, 0, "and nobody goes in")


## Noonshards (Monster Drops, Noonshards, Party Scaling): a kill drops value x shards% / pack%, the
## pack's remainder on its last kill of that kind; picked up within 24 px and split at once,
## (V + R) / m each, the rest carried forward; the living carry their haul out, the dead lose it.
func _test_noonshards() -> void:
	var trio := _arena(["vanguard_b1", "striker_b1", "ranger_b1"] as Array[String], [{"x": 40, "y": 40}, {"x": 40, "y": 60}, {"x": 40, "y": 80}],
			[{"kind": "goblin", "x": 400, "y": 200, "count": 4, "pack": 1}])
	var values: Array = []
	for m in trio.monsters.duplicate():
		trio.kill_monster(m, 0)
		values.append_array(_of(trio.events, "shard").map(func(e: Dictionary) -> int: return int(e["value"])))
		trio.events.clear()
	_eq(values, [22, 22, 22, 22, 22, 22, 22, 22], "4 goblins for three: 8 kills of 20 x 220 / 200 = 22, 176 in all")
	var duo := _arena(["vanguard_b1", "striker_b1"] as Array[String], [{"x": 40, "y": 40}, {"x": 40, "y": 60}],
			[{"kind": "goblin", "x": 400, "y": 200, "count": 4, "pack": 1}])
	var dv: Array = []
	for m in duo.monsters.duplicate():
		duo.kill_monster(m, 0)
		dv.append_array(_of(duo.events, "shard").map(func(e: Dictionary) -> int: return int(e["value"])))
		duo.events.clear()
	_eq(dv, [21, 21, 21, 21, 21, 23], "for two: 6 kills of 21, the remainder 2 on the last (128 in all)")
	var w := Monster.spawn(99, "hoarfang", 0, 0, 5, "warden")
	var five := _arena(["vanguard_b1", "vanguard_b1", "vanguard_b1", "vanguard_b1", "vanguard_b1"] as Array[String], [{"x": 40, "y": 40}], [])
	five.monsters.append(w)
	five._drop_shard(w)
	_eq(int(_of(five.events, "shard")[0]["value"]), 100 * 30 * 340 / 100, "a warden's shard is 30 times its grade's, by the shard row: 10,200 for five")
	# The split: worked example 4 of Loot Rules.
	var split := _arena(["vanguard_b1", "striker_b1", "ranger_b1"] as Array[String], [{"x": 100, "y": 100}, {"x": 100, "y": 120}, {"x": 100, "y": 140}], [])
	split.shards.append(Shard.drop(900, 9, 56, 100 << 16, 100 << 16, 0))
	split.step(SimInput.neutral_row(3))
	_eq([split.delvers[0].shards, split.delvers[1].shards, split.delvers[2].shards, split.shard_rest], [18, 18, 18, 2], "56 among three: 18 each, 2 carried forward")
	split.shards.append(Shard.drop(901, 9, 40, 100 << 16, 100 << 16, 0))
	split.step(SimInput.neutral_row(3))
	_eq([split.delvers[0].shards, split.shard_rest], [32, 0], "then 40: (40 + 2) / 3 = 14 each, nothing left")
	split.delvers[2].absent = true
	split.shards.append(Shard.drop(902, 9, 20, 100 << 16, 100 << 16, 0))
	split.step(SimInput.neutral_row(3))
	_eq([split.delvers[0].shards, split.delvers[2].shards], [42, 32], "an absent member takes no share")
	split.delvers[1].hp = 0
	split.delvers[1].state = Delver.ST_DEAD
	var res: Array = split.result()["delvers"]
	_eq([int(res[0]["shards"]), int(res[1]["shards"])], [42, 0], "the living carry their haul out; the dead lose theirs")
	_eq([Shard.grams_of(9, 4000), Shard.grams_of(8, 1000)], [4000, 500], "200 grade-9 shards weigh 4,000 g, 10 grade-8 500 g")


## Carrying (Equipment Tiers): 30 kg + 1 kg per STR; Laden above 60% (speed x 90 / 100, roll
## recovery 6 ticks); Overloaded beyond 100% is exhausted.
func _test_carry_weight() -> void:
	var sim := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 144}], [])
	var d := sim.delvers[0]
	_eq(d.load_state(), Delver.LIGHT, "a Baseline's kit is light")
	var cap := 30 + d.stat("STR")
	var roll := d.roll_length()
	d.shard_grams = (cap * 70 / 100) * 1000
	_eq(d.load_state(), Delver.LADEN, "70% of capacity is laden")
	_eq(d.roll_length(), roll + 2, "the roll's recovery is 6 ticks instead of 4")
	var y0 := d.y
	sim.step(SimInput.pack(13, 192, 0, 0))
	_eq(y0 - d.y, ((d.speed * 90 / 100) << 16) / Fx.TICKS, "and walks at 90%")
	d.shard_grams = (cap + 1) * 1000
	sim.step(SimInput.neutral())
	_check(d.load_state() == Delver.OVERLOADED and d.winded, "over capacity it is overloaded and exhausted")


## C11 contribution and the idle rule: damage dealt, healing given and damage blocked under Guard
## are counted; 900 neutral records in a row on a living slot set idle.
func _test_contribution_and_idle() -> void:
	var sim := _arena(["vanguard_b1", "mender_b1"] as Array[String], [{"x": 100, "y": 144}, {"x": 120, "y": 144}], [_dummy(118, 144)])
	var v := sim.delvers[0]
	var mend := sim.delvers[1]
	var m := sim.monsters[0]
	var hp := m.hp
	sim._hit_monster(v, m, 100)
	_eq(v.dealt, hp - m.hp, "damage dealt is the HP removed")
	v.hp = v.max_hp - 50
	sim.heal(v, 30, mend)
	_check(mend.healed_given > 0, "healing given is counted on the healer")
	var res: Dictionary = sim.result()["delvers"][1]
	_eq(res["contribution"], {"damage": 0, "healing": mend.healed_given, "blocked": 0}, "and reported in C11")
	var idle := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 144}], [])
	_run_events(idle, 899)
	_check(not idle.delvers[0].idle, "899 neutral ticks are not idle")
	idle.step(SimInput.neutral())
	_check(idle.delvers[0].idle and bool(idle.result()["idle"]), "the 900th makes the slot idle, and the run's result says so")
	var busy := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 144}], [])
	for k in 1200:
		busy.step(SimInput.pack(1 if k % 600 == 0 else 0, 0, 0, 0))
	_check(not busy.delvers[0].idle, "one input every 600 ticks keeps a slot from idling")
	# C11 as amended 2026-11-29: the spoils window never counts toward idle.
	var still := Sim.create({"seed": _seed(91), "rift": 1, "party": _party(["vanguard_b1", "striker_b1"] as Array[String])})
	var boss: Monster = still.monsters.filter(func(x: Monster) -> bool: return x.role == "warden")[0]
	for x in still.monsters.duplicate():
		if x != boss:
			still.monsters.erase(x)
	still.step(SimInput.pack(1, 0, 0, 0) + SimInput.pack(1, 0, 0, 0))
	still.kill_monster(boss, 0)
	var spoils_ticks := 0
	while not still.is_over() and spoils_ticks < 2000:
		still.step(SimInput.neutral_row(2))
		spoils_ticks += 1
	_eq([still.is_over(), spoils_ticks >= Sim.SPOILS_TICKS, still.delvers[0].idle, bool(still.result()["idle"])], [true, true, false, false],
			"standing still through the whole spoils window is not idle")
	var lazy := Sim.create({"seed": _seed(91), "rift": 1, "party": _party(["vanguard_b1", "striker_b1"] as Array[String])})
	var lboss: Monster = lazy.monsters.filter(func(x: Monster) -> bool: return x.role == "warden")[0]
	for x in lazy.monsters.duplicate():
		if x != lboss:
			lazy.monsters.erase(x)
	for _k in Delver.IDLE_AFTER:
		lazy.step(SimInput.neutral_row(2))
	lazy.kill_monster(lboss, 0)
	while not lazy.is_over():
		lazy.step(SimInput.neutral_row(2))
	_check(lazy.delvers[0].alive() and lazy.delvers[0].idle and bool(lazy.result()["idle"]), "900 neutral ticks before the kill are idle")


## A Lantern Caves run reports each delver's shards in result.json (the re-run's output).
func _test_caves_haul() -> void:
	var ids: Array[String] = ["vanguard_b1", "striker_b1"]
	var party: Array = []
	for slot in ids.size():
		party.append({"slot": slot, "sheet": Content.baseline(ids[slot])})
	var sim := Sim.create({"seed": _seed(5), "rift": CAVES, "party": party})
	var log := Nfl.new()
	log.sim_version = Sim.SIM_VERSION
	log.players = 2
	log.seed = _seed(5)
	log.rift = CAVES
	log.sheet_hashes = sim.sheet_hashes()
	for _k in 3000:
		if sim.is_over():
			break
		var row := Pilot.row(sim)
		log.add_row(row)
		sim.step(row)
	var out := Resim.replay(Nfl.from_bytes(log.to_bytes()), _sheets(ids))
	var carried := 0
	for d: Dictionary in out.get("delvers", []):
		carried += int(d.get("shards", -1))
	_check(not out.has("error") and (out["delvers"] as Array).all(func(d: Dictionary) -> bool: return d.has("shards")), "each delver's shards are in result.json")
	_eq(carried, sim.delvers.reduce(func(a: int, d: Delver) -> int: return a + (d.shards if d.alive() else 0), 0), "and match the live run's haul")


## A Baseline whose pack is `items` ([{id, count, button?}] after its weapon and clothes).
static func _packed(id: String, items: Array) -> Dictionary:
	var s := _bare(id)
	var kit: Array = [s["items"][0], {"id": "plain_clothes", "count": 1}]
	kit.append_array(items)
	s["items"] = kit
	return s


## Hunger (Light and Hunger): 1,000 at every start, 1 a 30 ticks; Hungry at 250 (stamina 15 a
## second, natural regeneration every 600), Starving at 0 (10 a second, 1 fixed a 90 ticks, never
## below 1 HP).
func _test_hunger() -> void:
	var sim := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [])
	var d := sim.delvers[0]
	_eq(d.satiety, 1000, "every run starts at 1,000 satiety")
	_run_events(sim, 31)
	_eq(d.satiety, 999, "and loses 1 every 30 ticks")
	d.satiety = 251
	sim.tick = 30 * 1000
	var ev := _of(_run_events(sim, 1), "hunger")
	_check(ev.size() == 1 and String(ev[0]["state"]) == "hungry" and d.hunger == 1, "at 250 the delver is Hungry")
	_eq(sim.hunger_pct(d), 75, "stamina comes back at 15 a second instead of 20")
	d.satiety = 0
	d.hp = 2
	sim.tick = 90 * 400
	_run_events(sim, 1)
	_eq([d.hunger, d.hp, sim.hunger_pct(d)], [2, 1, 50], "Starving: 1 fixed damage a 90 ticks, 10 a second")
	sim.tick = 90 * 401
	_run_events(sim, 1)
	_eq(d.hp, 1, "but never below 1 HP")
	var regen := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 100}], [])
	var rd := regen.delvers[0]
	rd.stats["REG"] = 4
	rd.hp = rd.max_hp - 10
	regen.tick = 300
	_run_events(regen, 1)
	_eq(rd.hp, rd.max_hp - 6, "fed, REG HP comes back every 300 ticks out of a fight")


## Light (Light and Hunger): 32 px unlit, 96 with a lit torch, VIS to +48; Interact held still for
## 30 ticks lights the torch from the belt, spending one; a lit torch is noticed 32 px sooner.
func _test_light() -> void:
	var sim := _arena_sheets([_packed("striker_b1", [{"id": "torch", "count": 2}])], [{"x": 100, "y": 100}], [])
	var d := sim.delvers[0]
	d.stats["VIS"] = 20
	_eq(d.light_px(), 52, "unlit with Vision 20: 32 + 20")
	for _k in 29:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_check(not d.torch_lit, "29 ticks are not enough")
	sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_check(d.torch_lit and d.held_count("torch") == 1, "30 ticks of Interact light a torch, spending one")
	_eq(d.light_px(), 116, "lit with Vision 20: 96 + 20")
	d.stats["VIS"] = 90
	_eq(d.light_px(), 96 + 48, "Vision adds 48 at most")
	var g := Monster.spawn(90, "goblin", 100 + 130, 100, 1, "normal")
	sim.monsters.append(g)
	_check(Ai._detect(sim, g) == 0, "a goblin notices the lit torch at 112 + 32 px")
	d.torch_lit = false
	_check(Ai._detect(sim, g) == -1, "and not the unlit delver at 130 px")


## Flares: thrown 160 px along the aim, land after 15 ticks, light 240 px for 600 ticks and lure
## every idle monster within 320 px.
func _test_flare() -> void:
	var sim := _arena_sheets([_packed("striker_b1", [{"id": "flare", "count": 3, "button": 1}])], [{"x": 60, "y": 144}],
			[_dummy(380, 144)])
	var gob := Monster.spawn(sim._next_id, "goblin", 300, 200, 1, "normal")
	sim._next_id += 1
	sim.monsters.append(gob)
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1))
	_eq([sim.flares.size(), int(sim.flares[0]["x"]), sim.delvers[0].held_count("flare")], [1, 220, 2], "the flare flies 160 px along the aim")
	_run_events(sim, 14)
	_check(not sim.lights().any(func(l: Dictionary) -> bool: return int(l["radius"]) == 240), "and has not landed after 14 ticks")
	var landed := _of(_run_events(sim, 1), "light")
	_check(landed.size() == 1 and String(landed[0]["what"]) == "flare", "it lands on the 15th")
	_check(sim.lights().any(func(l: Dictionary) -> bool: return int(l["radius"]) == 240), "lighting 240 px")
	_eq([gob.state, gob.last_x >> 16], [Monster.ST_SEARCH, 220], "an idle goblin 103 px away walks to it")
	_run_events(sim, 600)
	_eq(sim.flares.size(), 0, "600 ticks later it is out")


## Consumables (Consumables and Tools): the ration's 60-tick still meal, the draughts' stagger and
## 900-tick refusal, the antidote, the bandage and the soul draught; the two buttons and a rummage.
func _test_consumables() -> void:
	var items: Array = [{"id": "small_draught", "count": 2, "button": 1}, {"id": "ration", "count": 2, "button": 2},
			{"id": "antidote", "count": 1}, {"id": "bandage", "count": 1}, {"id": "soul_draught", "count": 1}]
	var sim := _arena_sheets([_packed("vanguard_b1", items)], [{"x": 100, "y": 100}], [])
	var d := sim.delvers[0]
	d.stats["RST"] = 0
	d.hp = d.max_hp - 100
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1))
	_eq(d.use_ticks, 30 - 10 / 10, "a small draught staggers 30 - PAIN / 10 = 29 ticks")
	var x0 := d.x
	for _k in 28:
		sim.step(SimInput.pack(1, 0, 0, 0))
	_eq([d.x, d.hp], [x0, d.max_hp - 100], "rooted, and nothing until the last tick")
	sim.step(SimInput.neutral())
	_eq(d.hp, d.max_hp - 55, "then, on the 29th, +45 HP")
	sim.step(SimInput.neutral())
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1))
	var refused := _of(sim.events, "use_refused")
	_check(not refused.is_empty() and String(refused[0]["why"]) == "draught_wait", "a second draught within 900 ticks is refused")
	d.satiety = 700
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_2))
	sim.hurt_delver(d, 3, Monster.spawn(91, "goblin", 0, 0, 1, "normal"))
	_check(d.using == "" and d.satiety == 700, "damage breaks a meal")
	d.hitstun_ticks = 0
	d.steady_ticks = 0
	sim.step(SimInput.neutral())
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_2))
	_run_events(sim, 60)
	_eq([d.satiety, d.held_count("ration")], [1000, 1], "a ration: 60 still ticks, +400 to at most 1,000")
	# The rummage puts the next stack in pack order on the button: antidote after the ration.
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_2 | SimInput.SKILL_PAGE))
	_run_events(sim, 60)
	_eq(d.buttons[1], "antidote", "a 60-tick rummage moves the antidote onto button 2")
	d.afflict("heavy_poison", 300, "x")
	d.afflict("numb", 45, "x")
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_2))
	_run_events(sim, 30)
	_check(not d.st.has("numb") and not d.st.has("heavy_poison") and d.st.has("poison"), "the antidote ends Numb and turns heavy poison light")
	d.st.clear("poison")             # its pulses would break the next rummage, as damage does
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_2 | SimInput.SKILL_PAGE))
	_run_events(sim, 60)
	_eq(d.buttons[1], "bandage", "the next rummage brings the bandage")
	d.afflict("bleeding", 180, "x")
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_2))
	_run_events(sim, 45)
	_check(not d.st.has("bleeding"), "the bandage ends all bleeding")
	var unbound := _bare("striker_b1")
	for it: Dictionary in unbound["items"]:
		it.erase("button")
	var empty := _arena_sheets([unbound], [{"x": 100, "y": 100}], [])
	empty.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1))
	_eq(String(_of(empty.events, "use_refused")[0]["why"]), "none_left", "an empty button refuses")
	var bad := _packed("striker_b1", [{"id": "torch", "count": 1, "button": 1}])
	_check(not Sheet.check(bad).is_empty(), "a torch cannot sit on a button")


## The dark rule (Light and Hunger): an attack from outside every light warns for at least 24 ticks
## and glints; inside a lit room it warns as usual.
func _test_dark_rule() -> void:
	var sim := Sim.create(_bell_config([_bare("vanguard_b1")], 0))
	var edge: Dictionary = (sim.layout["rooms"] as Array).filter(func(r: Dictionary) -> bool: return String(r["zone"]) == "edge")[0]
	var lit: Dictionary = (sim.layout["rooms"] as Array).filter(func(r: Dictionary) -> bool: return bool(r["lit"]))[0]
	var d := sim.delvers[0]
	d.x = (int(edge["x"]) + int(edge["w"]) / 2) << 16
	d.y = (int(edge["y"]) + int(edge["h"]) / 2) << 16
	var g := Monster.spawn(sim._next_id, "goblin", (d.x >> 16) + 60, d.y >> 16, 1, "normal")
	sim._next_id += 1
	sim.monsters.append(g)
	sim.events.clear()
	g.attack_index = 0
	Ai._begin_windup(sim, g)
	var glint := _of(sim.events, "glint")
	_check(glint.size() == 1 and int(glint[0]["ticks"]) == 24, "in the dark outer edge a 12-tick jab glints and warns for 24")
	_eq(int(_of(sim.events, "telegraph_start")[0]["ticks"]), 24, "its telegraph says 24")
	var h := Monster.spawn(sim._next_id, "goblin", int(lit["x"]) + int(lit["w"]) / 2, int(lit["y"]) + int(lit["h"]) / 2, 1, "normal")
	sim._next_id += 1
	sim.monsters.append(h)
	sim.events.clear()
	h.attack_index = 0
	Ai._begin_windup(sim, h)
	_check(_of(sim.events, "glint").is_empty() and h.dark_extra == 0, "in a crystal-lit room it warns as usual")
	d.torch_lit = true
	sim.events.clear()
	Ai._begin_windup(sim, g)
	_check(_of(sim.events, "glint").is_empty(), "inside the delver's own torchlight there is no glint")


## A move record that walks `d` one path step towards (gx, gy) (16.16), for scripted walks.
static func _walk_dir(sim: Sim, d: Delver, gx: int, gy: int) -> int:
	var path := sim.grid.find_path(Grid.tile_of(d.x), Grid.tile_of(d.y), Grid.tile_of(gx), Grid.tile_of(gy))
	var tx := gx
	var ty := gy
	if not path.is_empty():
		var c := sim.grid.centre(path[mini(1, path.size() - 1)])
		tx = c[0]
		ty = c[1]
	return ((Geo.heading(d.x, d.y, tx, ty) + 8) / 16) % 16 + 1


## Portals (Noonfall and Extraction, C12 M3): Floor 1's portal opens when every living member stands
## in its 48 px ring for 90 ticks without a break; the party descends whole to Floor 2, the next close
## tick holds, and the first opening pays +2 XP once per character.
func _test_descent() -> void:
	var opened := _bare("striker_b1")
	opened["asset"] = "has_opened_it"
	opened["portals"] = [1]
	var sim := Sim.create(_bell_config([_bare("vanguard_b1"), opened], 0))
	var px := int(sim.layout["portal"]["x"]) << 16
	var py := int(sim.layout["portal"]["y"]) << 16
	for d in sim.delvers:
		d.x = px
		d.y = py
	_run_events(sim, 45)
	sim.delvers[1].x = px + (80 << 16)
	_run_events(sim, 1)
	_eq(sim.ring_ticks, 0, "one member stepping out breaks the ring")
	sim.delvers[1].x = px
	var xp0 := sim.delvers[0].xp
	var xp1 := sim.delvers[1].xp
	var events := _run_events(sim, 90)
	var ring := _of(events, "portal_ring")
	var down := _of(events, "descend")
	_check(ring.size() == 1 and int(ring[0]["ticks"]) == 90, "the ring holds for 90 ticks")
	_check(down.size() == 1 and int(down[0]["floor"]) == 2 and int(down[0]["close_tick"]) == 28800, "then the party descends to Floor 2, which closes at 28,800")
	_eq([sim.floor, sim.close_tick, sim.next_close_tick], [2, 28800, 0], "the views follow the new floor")
	_eq([sim.delvers[0].xp - xp0, sim.delvers[1].xp - xp1], [2, 0], "+2 XP for a first opening; none for a character who opened it before")
	_eq(sim.result()["delvers"][0]["portals"], [1], "and C11 portals reports it")
	_eq((sim.layout["rooms"] as Array).size(), 21, "Floor 2: four regions of 5 glades and the crossroads")
	_check((sim.layout["rooms"] as Array).all(func(r: Dictionary) -> bool: return not bool(r["lit"])), "and no light")
	var spread := 0
	for a in sim.delvers:
		for b in sim.delvers:
			spread = maxi(spread, Geo.dist2_px(a.x, a.y, b.x, b.y))
	_check(spread <= 48 * 48, "the party arrives together")
	var arrival := -1
	for r: Dictionary in sim.layout["rooms"]:
		if (sim.delvers[0].x >> 16) >= int(r["x"]) and (sim.delvers[0].x >> 16) < int(r["x"]) + int(r["w"]) and (sim.delvers[0].y >> 16) >= int(r["y"]) and (sim.delvers[0].y >> 16) < int(r["y"]) + int(r["h"]):
			arrival = int(r["id"])
	_check(arrival >= 0 and String(sim.layout["rooms"][arrival]["zone"]) != String(sim.layout["portal"]["zone"]), "in the outer glade of a region that does not hold the next portal")
	_check((sim.layout["rooms"] as Array).all(func(r: Dictionary) -> bool: return int(r["star"]) >= 0 and int(r["star"]) < 8), "every glade's star pool faces the portal")
	_eq(_of(_run_events(sim, 10), "descend").size(), 0, "Floor 2's own portal is shut")


## Floor 2's rose (Floor 2 - The False Sky): the flood-fill guard on 1,000 seeds, 5-tile passes, and
## the Sump's bog (-30% speed, a dodge roll covers half its distance).
func _test_floor_two() -> void:
	var f := Content.floor_by_number(2)
	var bad := 0
	var cross := 0
	for k in 1000:
		var built := Floorgen.build(f, _sha(["false sky", str(k)]))
		var rects: Array = []
		for r: Dictionary in built["rooms"]:
			rects.append([int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])])
		var n := rects.size()
		for c: Array in built["corridors"]:
			rects.append(c)
			for q in n:
				if _overlap(c, rects[q]):
					cross += 1
		var reach := _rect_reach(rects, 0)
		var sizes_ok: bool = n == 21 and (built["rooms"] as Array).all(func(r: Dictionary) -> bool:
			return int(r["w"]) >= 28 and int(r["w"]) <= 40 and int(r["h"]) >= 16 and int(r["h"]) <= 24)
		if reach.size() != rects.size() or not sizes_ok:
			bad += 1
	_eq([bad, cross], [0, 0], "1,000 Floor 2s: 21 glades of 28 to 40 by 16 to 24, all reachable, no pass through a glade")
	var sim := Sim.create(_bell_config([_bare("vanguard_b1")], 0))
	var px := int(sim.layout["portal"]["x"]) << 16
	var py := int(sim.layout["portal"]["y"]) << 16
	sim.delvers[0].x = px
	sim.delvers[0].y = py
	_run_events(sim, 91)
	_eq(sim.floor, 2, "on Floor 2")
	var bogs: Array = sim.layout["bogs"]
	_eq(bogs.size(), 5, "each of the Sump's five glades has a bog")
	var d := sim.delvers[0]
	var b: Array = bogs[0]
	d.x = ((int(b[0]) + 1) * 16 + 8) << 16
	d.y = ((int(b[1]) + 1) * 16 + 8) << 16
	var y0 := d.y
	sim.step(SimInput.pack(5, 64, 0, 0))
	_eq(d.y - y0, ((d.speed * 70 / 100) << 16) / Fx.TICKS, "on a bog a delver walks at 70%")


## The re-run of a two-floor log matches: a walker crosses Floor 1 to its portal and descends.
func _test_two_floor_resim() -> void:
	var sheets: Array = [_bare("vanguard_b1")]
	var cfg := _bell_config(sheets, 0)
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	var live := Sim.create(cfg)
	var log := Nfl.new()
	log.version = 2
	log.sim_version = Sim.SIM_VERSION
	log.players = 1
	log.seed = cfg["seed"]
	log.rift = 1
	log.flags = Nfl.FLAG_BELL | Nfl.FLAG_TETHERED
	log.bell = EXAMPLE_BELL
	log.party_seed = cfg["party_seed"]
	log.sheet_hashes = live.sheet_hashes()
	var gx := int(live.layout["portal"]["x"]) << 16
	var gy := int(live.layout["portal"]["y"]) << 16
	var d := live.delvers[0]
	var down := -1
	for t in 1200:
		var mv := 0
		if live.floor == 1 and Geo.dist2_px(d.x, d.y, gx, gy) > 20 * 20:
			mv = _walk_dir(live, d, gx, gy)
		var row := SimInput.pack(mv, 0, 0, 0)
		log.add_row(row)
		live.step(row)
		if down < 0 and live.floor == 2:
			down = t
	_check(down > 0 and d.alive(), "the walker reaches the portal and descends (tick %d)" % down)
	var res := Resim.replay(Nfl.from_bytes(log.to_bytes()), sheets, bs)
	_check(not res.has("error"), "the two-floor log replays: %s" % str(res.get("error", "")))
	_eq(String(res.get("stateHash", "")), live.state_hash().hex_encode(), "to the live run's state hash, Floor 2 and all")
	_eq(int(res.get("floor", 0)), 2, "and reports the deepest floor reached")


## A Bell sim taken down to Floor 2 (the party stood in Floor 1's portal ring for 90 ticks).
static func _on_floor_two(sheets: Array) -> Sim:
	var sim := Sim.create(_bell_config(sheets, 0))
	var px := int(sim.layout["portal"]["x"]) << 16
	var py := int(sim.layout["portal"]["y"]) << 16
	for _k in 91:
		for d in sim.delvers:
			d.x = px
			d.y = py
		sim.step(SimInput.neutral_row(sheets.size()))
	return sim


## Floor 2's roster, part one (Families - Beasts, Constructs, Orcs, Scaled): the Sabre Cat hides in
## the dark and opens with Pounce; the Werewolf's Howl wakes beasts within 320 px; the Cairn Golem
## stands as a cairn, opens with Cairn Fall and Pins before its Crush; Saurian Scouts see the unseen
## (Heat Sight); orcs take 10% less at half health and 20% less at a fifth (Blood-up).
func _test_floor_two_roster() -> void:
	var two := _on_floor_two([_bare("vanguard_b1")])
	var cats := two.monsters.filter(func(m: Monster) -> bool: return m.kind == "sabre_cat" and m.roam < 0)
	_check(not cats.is_empty() and cats.all(func(m: Monster) -> bool: return m.hidden), "on dark Floor 2 every Sabre Cat in a glade lies hidden (a roaming one walks in sight)")
	var lit := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [{"kind": "sabre_cat", "x": 300, "y": 100, "role": "normal"}])
	_check(not Ai.can_hide(lit, lit.monsters[0]), "in a lit place a cat cannot hide")
	var cat := _arena(["vanguard_b1"] as Array[String], [{"x": 300, "y": 100}], [{"kind": "sabre_cat", "x": 330, "y": 100, "role": "normal"}])
	var pounce := _of(_run_events(cat, 16), "telegraph_start")
	_check(not pounce.is_empty() and String(pounce[0]["attack"]) == "pounce" and int(pounce[0]["ticks"]) == 15, "a revealed cat opens with Pounce, 15 ticks")
	var wolf := _arena(["vanguard_b1"] as Array[String], [{"x": 40, "y": 40}],
			[{"kind": "werewolf", "x": 100, "y": 144, "role": "normal", "pack": 1}, {"kind": "werewolf", "x": 390, "y": 144, "role": "normal", "pack": 2},
			{"kind": "goblin", "x": 390, "y": 160, "role": "normal", "pack": 3}])
	Ai.alert(wolf, wolf.monsters[0], 0)
	_eq([wolf.monsters[1].alert_from, wolf.monsters[2].alert_from], [0, -1], "the Howl wakes a beast of another pack 290 px away, not a goblin")
	var golem := Monster.spawn(90, "cairn_golem", 0, 0, 1, "normal")
	_check(golem.hidden and String(golem.def["opening"]["id"]) == "cairn_fall", "the Cairn Golem stands as a cairn and opens with Cairn Fall")
	var g := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [{"kind": "cairn_golem", "x": 300, "y": 100, "role": "normal"}])
	var gm := g.monsters[0]
	var d := g.delvers[0]
	d.stats["MR"] = 0
	g.monster_hits(d, gm, gm.attacks()[2])
	_eq([String(gm.attacks()[2]["id"]), int(gm.attacks()[2]["windup"]), d.st.left("pin")], ["pin", 36, 150], "its Pin warns for 36 ticks and holds 150")
	d.hitstun_ticks = 0
	d.steady_ticks = 0
	g.monster_hits(d, gm, gm.attacks()[3])
	_check(not d.st.has("pin"), "the Crush's damage ends the Pin")
	var scout := Monster.spawn(91, "saurian_scout", 140, 100, 1, "normal")
	var gob := Monster.spawn(92, "goblin", 140, 100, 1, "normal")
	g.monsters.append(scout)
	g.monsters.append(gob)
	d.unseen_ticks = 100
	_eq([Ai._detect(g, scout), Ai._detect(g, gob)], [0, -1], "a Saurian Scout notices an unseen delver; a goblin does not")
	var raider := Monster.spawn(93, "orc_raider", 0, 0, 1, "normal")
	_eq(g._affine(raider, 100, "slashing"), 100, "an orc above half health takes it all")
	raider.hp = raider.max_hp / 2
	_eq(g._affine(raider, 100, "slashing"), 90, "at half, 10% less (Blood-up)")
	raider.hp = raider.max_hp / 5
	_eq(g._affine(raider, 100, "slashing"), 80, "at a fifth, 20% less")
	_eq([int(Content.monster("orc_bonebreaker")["hp"]), int(Content.monster("orc_javelineer")["attacks"][2]["range"])], [165, 208],
			"the Bonebreaker is a 165 HP brute; the Javelineer throws to 208 px")


## Floor 2's packs: 6 to 10 points a glade (3 to 5 solo), of its region's families, up to 15 for five.
func _test_floor_two_packs() -> void:
	var f := Content.floor_by_number(2)
	var built := Floorgen.build(f, _sha(["packs two"]))
	var solo := Floorgen.packs(built, f, _sha(["packs two"]), 1)
	var five := Floorgen.packs(built, f, _sha(["packs two"]), 5)
	var by := {}
	for p: Dictionary in solo:
		by[int(p["pack"])] = int(by.get(int(p["pack"]), 0)) + int(Content.monster(String(p["kind"])).get("points", 2))
	_check(not by.is_empty() and by.values().all(func(n: int) -> bool: return n >= 6 and n <= 10),
			"a glade's pack spends 6 to 10 points solo (3 to 5 standard monsters; a Gravefiend is 4)")
	var by5 := {}
	for p: Dictionary in five:
		by5[int(p["pack"])] = int(by5.get(int(p["pack"]), 0)) + 1
	_check(by5.values().all(func(n: int) -> bool: return n <= 15), "and at most 15 for five")
	var kinds_ok := true
	for p: Dictionary in solo:
		var z := String(built["rooms"][int(p["pack"])]["zone"])
		kinds_ok = kinds_ok and (f["zones"][z]["monsters"] as Array).has(String(p["kind"]))
	_check(kinds_ok, "each region's packs are its own (cats and wolves east, scouts and slimes north, golems and orcs south, ghouls west)")


## Floor 2's roster, part two: the Gravefiend calls 2 thralls by the pack row (4 for three, kept to
## 8), mends 2 HP a 30 ticks until a holy hit, and its thralls die with it; the Shale Wyrm is
## undamageable while burrowed and surfaces into a 24-tick Burrow Line; the Orc Shaman's Warding Chant
## gives other orcs within 96 px 30% less damage until a stagger ends it.
func _test_floor_two_roster_two() -> void:
	var sim := _arena(["vanguard_b1", "striker_b1", "ranger_b1"] as Array[String], [{"x": 40, "y": 40}, {"x": 40, "y": 60}, {"x": 40, "y": 80}],
			[{"kind": "gravefiend", "x": 300, "y": 144, "role": "normal"}])
	var g := sim.monsters[0]
	g.table = 7
	g.target = 0
	sim.summon(g, g.attacks()[0]["minions"])
	var thralls := sim.monsters.filter(func(m: Monster) -> bool: return m.owner == g.id)
	_eq([thralls.size(), thralls[0].max_hp, thralls[0].minion], [4, 35, true], "for three delvers a call is 2 x 200 / 100 = 4 thralls of 35 HP")
	sim.summon(g, g.attacks()[0]["minions"])
	sim.summon(g, g.attacks()[0]["minions"])
	_eq(sim.monsters.filter(func(m: Monster) -> bool: return m.owner == g.id and m.alive()).size(), 8, "and keeps at most 8")
	g.hp = 50
	sim.tick = 30 * 10
	Ai.step(sim, g)
	_eq(g.hp, 52, "Grave Mending: 2 HP every 30 ticks")
	sim._hit_monster(sim.delvers[0], g, 10, true, false, "holy")
	var hp := g.hp
	sim.tick = 30 * 11
	Ai.step(sim, g)
	_eq(g.hp, hp, "stopped for 150 ticks by a holy hit")
	sim.kill_monster(g, 0)
	_eq(sim.monsters.filter(func(m: Monster) -> bool: return m.owner == g.id and m.alive()).size(), 0, "its thralls die with it")
	_eq(sim.delvers[0].first_kills_run.count("ghoul_thrall"), 0, "and give no first kill")
	var wy := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 144}], [{"kind": "shale_wyrm", "x": 200, "y": 144, "role": "normal"}])
	var w := wy.monsters[0]
	_check(w.burrowed and w.hidden, "the Shale Wyrm waits burrowed")
	_eq(wy._hit_monster(wy.delvers[0], w, 100), 0, "and cannot be struck")
	var seen := _run_events(wy, 90)
	var line := _of(seen, "telegraph_start").filter(func(e: Dictionary) -> bool: return int(e.get("monster", -1)) == w.id)
	_check(not _of(seen, "emerge").is_empty() and not line.is_empty() and String(line[0]["attack"]) == "burrow_line" and int(line[0]["ticks"]) == 24,
			"60 ticks after noticing it surfaces into a 24-tick Burrow Line")
	var camp := _arena(["vanguard_b1"] as Array[String], [{"x": 40, "y": 40}],
			[{"kind": "orc_shaman", "x": 300, "y": 144, "role": "normal"}, {"kind": "orc_raider", "x": 340, "y": 144, "role": "normal"}])
	var sh := camp.monsters[0]
	var rd := camp.monsters[1]
	sh.attack_index = 0
	sh.state = Monster.ST_ACTIVE
	sh.state_ticks = 1
	_eq(camp._affine(rd, 100, "slashing"), 70, "a warded orc takes 30% less")
	rd.hp = rd.max_hp / 5
	_eq(camp._affine(rd, 100, "slashing"), 56, "and ward and Blood-up multiply: 100 x 70% x 80%")
	_check(Ai.stagger(camp, sh, true), "a skill's stagger breaks the chant")
	_eq(camp._affine(rd, 100, "slashing"), 80, "and the ward is gone")
	var hex: Dictionary = Content.monster("orc_shaman")["attacks"][1]
	_eq([String(hex["id"]), int(hex["windup"]), int(hex["on_target"]), int(hex["radius"])], ["hex_bolt", 30, 144, 24], "Hex Bolt: a 24 px circle on the target within 144 px, 30 ticks")


## The False Sky's essences (Cairn Golem, Gravefiend, Orc Shaman, Saurian Scout Essences), each skill
## with its note's numbers.
func _test_floor_two_essences() -> void:
	# Cairn Hide: slashing and piercing taken -15%, blunt +15%.
	var hide := _arena_sheets([_holding("vanguard_b1", [["cairn_golem", "brown"]])], [{"x": 100, "y": 144}], [{"kind": "goblin", "x": 300, "y": 144, "role": "normal"}])
	var hd := hide.delvers[0]
	var gob := hide.monsters[0]
	var hp := hd.hp
	hide.hurt_delver(hd, 100, gob, "slashing")
	var slash := hp - hd.hp
	hd.hp = hd.max_hp
	hd.hitstun_ticks = 0
	hd.steady_ticks = 0
	hide.hurt_delver(hd, 100, gob, "blunt")
	_eq([slash, hd.max_hp - hd.hp], [Combat.armoured(100, hd.armour_pr()) * 85 / 100, Combat.armoured(100, hd.armour_pr()) * 115 / 100],
			"Cairn Hide: a slashing hit at 85%, a blunt one at 115%")
	# Pin: the nearest enemy along the aim within 96 px does nothing until damage lands.
	var pin := _arena_sheets([_holding("vanguard_b1", [["cairn_golem", "brown"]])], [{"x": 100, "y": 144}], [{"kind": "goblin", "x": 170, "y": 144, "role": "normal"}])
	var pm := pin.monsters[0]
	_press_bar(pin, 0)
	_eq(pm.st.left("pin"), 149, "Pin holds the goblin 70 px down the aim for 150 ticks (one counted on the tick it lands)")
	var x0 := pm.x
	_run_events(pin, 30)
	_eq([pm.x, pm.state], [x0, Monster.ST_IDLE], "and it does nothing while pinned")
	pin._hit_monster(pin.delvers[0], pm, 10)
	_check(not pm.st.has("pin"), "until damage lands")
	var boss := Monster.spawn(99, "hoarfang", 0, 0, 1, "warden")
	_eq(boss.afflict("pin", 150, 0), ["", 0], "wardens are immune")
	# Grave Mending: +1 HP every 240 ticks.
	var mend := _arena_sheets([_holding("vanguard_b1", [["gravefiend", "black"]])], [{"x": 100, "y": 144}], [])
	var md := mend.delvers[0]
	md.stats["REG"] = 0
	md.hp = md.max_hp - 5
	mend.tick = 240
	mend.step(SimInput.neutral())
	_eq(md.hp, md.max_hp - 4, "Grave Mending: 1 HP on the 240th tick")
	# Raise Ghouls: two ghouls for 300 ticks, 40 HP, 4 damage a 30 ticks on the caster's target, as hers.
	var raise := _arena_sheets([_holding("vanguard_b1", [["gravefiend", "black"]])], [{"x": 100, "y": 144}], [_dummy(140, 144)])
	var rd := raise.delvers[0]
	var dummy := raise.monsters[0]
	raise._hit_monster(rd, dummy, 10)
	_press_bar(raise, 0)
	_eq([raise.summons.size(), int(raise.summons[0]["hp"])], [2, 40], "two ghouls rise, 40 HP each")
	var dealt := rd.dealt
	var bites := _of(_run_events(raise, 90), "hit").filter(func(e: Dictionary) -> bool: return e.has("summon"))
	_check(not bites.is_empty() and bites.all(func(e: Dictionary) -> bool: return int(e["amount"]) == 4 and int(e["by"]) == 0), "they hit her target for 4, as her damage")
	_check(rd.dealt > dealt, "counted in her contribution")
	_run_events(raise, 211)
	_eq(raise.summons.size(), 0, "and are gone after 300 ticks")
	# Spirit Drum and the Warding Chant.
	var shaman := _arena_sheets([_holding("striker_b1", [["orc_shaman", "yellow"]]), _bare("vanguard_b1")], [{"x": 100, "y": 144}, {"x": 220, "y": 144}], [])
	_eq([shaman.drum_pct(shaman.delvers[0]), shaman.drum_pct(shaman.delvers[1])], [110, 100], "Spirit Drum: +10% stamina for the holder; not for an ally 120 px away")
	shaman.delvers[1].x = 150 << 16
	_eq(shaman.drum_pct(shaman.delvers[1]), 110, "and for an ally within 96 px")
	var ally := shaman.delvers[1]
	ally.stats["PR"] = 4
	_press_bar(shaman, 0)
	_eq([ally.st.left("warded"), ally.armour_pr()], [149, 19], "Warding Chant on the ally ahead: PR 4 becomes 4 + 15 for 150 ticks (x3 is less)")
	ally.stats["PR"] = 40
	_eq(ally.armour_pr(), 100, "and never above 100")
	# Marshfoot and Heat Sight.
	var marsh := _holding("striker_b1", [["saurian_scout", "orange"]])
	var mw := _arena_sheets([marsh], [{"x": 100, "y": 144}], [])
	mw.trails[mw.grid.key(Grid.tile_of(mw.delvers[0].x), Grid.tile_of(mw.delvers[0].y))] = mw.tick + 300
	var y0 := mw.delvers[0].y
	mw.step(SimInput.pack(13, 192, 0, 0))
	_eq(y0 - mw.delvers[0].y, ((mw.delvers[0].speed * 90 / 100) << 16) / Fx.TICKS, "Marshfoot: a slime tile slows 10%, not 20%")
	var sight := _arena_sheets([marsh.duplicate(true)], [{"x": 100, "y": 144}], [{"kind": "razorhound", "x": 260, "y": 144, "role": "normal"},
			{"kind": "ghoul", "x": 250, "y": 144, "role": "normal"}])
	_check(not sight.heat_seen(sight.monsters[0]), "Heat Sight shows nothing before it is cast")
	_press_bar(sight, 0)
	_check(sight.heat_seen(sight.monsters[0]) and not sight.heat_seen(sight.monsters[1]), "then a warm hound 160 px away shows; a cold ghoul never does")
	_run_events(sight, 181)
	_check(not sight.heat_seen(sight.monsters[0]), "for 180 ticks")


## Views and event names the client draws from (T-074, T-075, T-076): split {monster, into}, rise,
## reveal, hide, burrow and emerge; the channel event and Sim.mouth; the Mend target and the heal's
## skill. No result depends on them.
func _test_client_views() -> void:
	var sim := Sim.create(_bell_config([_bare("vanguard_b1")], 7000))
	sim.step(SimInput.neutral())
	_eq(sim.mouth, {"rift": "rimehollow", "x": int(sim.opening["x"]), "y": int(sim.opening["y"])}, "Sim.mouth while the mouth stands")
	var d := sim.delvers[0]
	d.x = int(sim.opening["x"]) << 16
	d.y = int(sim.opening["y"]) << 16
	sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	var ch := _of(sim.events, "channel")
	_check(ch.size() == 1 and int(ch[0]["ticks"]) == 90 and (ch[0]["slots"] as Array) == [0], "a channel event on its first tick")
	var slime := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 100}], [{"kind": "slime", "x": 300, "y": 100, "role": "normal"}])
	slime.monsters[0].hp = 1
	slime._hit_monster(slime.delvers[0], slime.monsters[0], 100)
	var sp := _of(slime.events, "split")
	_check(sp.size() == 1 and (sp[0]["into"] as Array).size() == 2, "one split event names both copies")
	var party := _arena(["mender_b1", "vanguard_b1"] as Array[String], [{"x": 100, "y": 100}, {"x": 140, "y": 100}], [])
	party.step(SimInput.pack(0, 0, 0, 0) + SimInput.neutral())
	_eq(party.delvers[0].mend_target, 1, "the Mend target the sim would take this tick")
	party.delvers[1].hp -= 40
	party.step(SimInput.pack(0, 0, Delver.ACTIVE_KEY, 0) + SimInput.neutral())
	var heal := _of(party.events, "heal")
	_check(not heal.is_empty() and String(heal[0]["skill"]) == "mend" and int(heal[0]["by"]) == 0, "the heal names its healer and skill")


## A Baseline wearing `pieces` ([{id, slot, pattern, tier}]) beside its kit.
static func _geared(id: String, pieces: Array) -> Dictionary:
	var s := _bare(id)
	var items: Array = s["items"]
	for p: Dictionary in pieces:
		var e := p.duplicate()
		e["count"] = 1
		items.append(e)
	return s


## The audit (Stat Budget, Budget.audit): every Baseline passes; each error has its case; Sim.create and
## resim.gd refuse a sheet that fails.
func _test_audit() -> void:
	for id: String in Content.table("baselines"):
		_eq(Budget.audit(Content.baseline(id), 1), "", "%s passes the audit" % id)
	var low := _bare("striker_b1")
	low["stats"]["COG"] = 1
	low["stats"]["STR"] = int(low["stats"]["STR"]) - 2
	_eq(Budget.audit(low, 1), "ERR_BASE", "under 900 bp: ERR_BASE")
	var frail := _bare("striker_b1")
	frail["stats"]["BON"] = 9
	frail["stats"]["COG"] = int(frail["stats"].get("COG", 0)) + 7
	_eq(Budget.audit(frail, 1), "ERR_BASE", "BON under the creation minimum of 10: ERR_BASE")
	var rich := _bare("striker_b1")
	rich["stats"]["COG"] = int(rich["stats"].get("COG", 0)) + 4
	_eq(Budget.audit(rich, 1), "ERR_TRAINING", "940 bp at level 2: more than 900 + 30: ERR_TRAINING")
	var table := Content.table("essences")
	table["test_heavy"] = {"number": 998, "name": "Heavy", "grade": 9, "kind": "normal", "colours": ["grey"], "line": {"BON": 7}, "passive": {}, "actives": {}}
	var odd := _bare("striker_b1")
	odd["essences"] = [{"slot": 0, "id": "test_heavy", "colour": "grey", "grade": 9}]
	_eq(Budget.audit(odd, 1), "ERR_ESSENCE", "a grade-9 line netting 70, not 60: ERR_ESSENCE")
	table.erase("test_heavy")
	var steel := _geared("vanguard_b1", [{"id": "body", "slot": "body", "pattern": "mail", "tier": 2}])
	_eq([Budget.audit(steel, 1), Budget.audit(steel, 2)], ["ERR_GEAR", ""], "tier-2 mail: over band I's tier, inside band II's")
	var ring := _geared("vanguard_b1", [{"id": "rimeseal_ring", "slot": "trinket1"}])
	_eq(Budget.audit(ring, 1), "", "one relic in band I")
	var rt := Content.table("items")
	rt["test_relic"] = {"number": 9998, "name": "Test relic", "kind": "relic", "tier": 4, "slot": "trinket", "weight": 0}
	var two := _geared("vanguard_b1", [{"id": "rimeseal_ring", "slot": "trinket1"}, {"id": "test_relic", "slot": "trinket2"}])
	_eq(Budget.audit(two, 1), "ERR_RELICS", "two relics where band I admits one: ERR_RELICS")
	rt.erase("test_relic")
	var cfg := {"seed": _seed(1), "rift": 0, "party": [{"slot": 0, "sheet": steel}]}
	_check(Sim.create(cfg) == null and Sim.config_error(cfg).contains("ERR_GEAR"), "Sim.create refuses a sheet over budget")


## Gear (Equipment Tiers, C9 M3): pattern lines at their tier, the weapon's base by tier and family
## share, the sheet's refusals, the weight of what is worn and carried.
func _test_gear() -> void:
	var sim := _arena_sheets([_geared("vanguard_b1", [{"id": "body", "slot": "body", "pattern": "mail", "tier": 1},
			{"id": "head", "slot": "head", "pattern": "helm", "tier": 1}])], [{"x": 100, "y": 100}], [])
	var d := sim.delvers[0]
	var base: Dictionary = Content.baseline("vanguard_b1")["stats"]
	_eq([d.stat("BON"), d.stat("END"), d.stat("PAIN")], [int(base["BON"]) + 1, int(base["END"]) + 1, int(base.get("PAIN", 0)) + 2], "mail BON +1 END +1, a helm PAIN +2 at tier 1")
	var brute := Delver.from_sheet(0, _geared("vanguard_b1", [{"id": "axe_shield", "slot": "weapon", "pattern": "brute", "tier": 1}]))
	_eq([int(brute.weapon["base"]), brute.stat("STR") - int(base["STR"])], [10, 2], "a Brute axe at tier 1: base 10, STR +2")
	var t2 := _geared("striker_b1", [{"id": "twin_blades", "slot": "weapon", "pattern": "edge", "tier": 2}])
	_eq(int(Delver.from_sheet(0, t2).weapon["base"]), 12 * 70 / 100, "twin blades at tier 2: 12 x 70% = 8")
	var hammer := Delver.from_sheet(0, _geared("mender_b1", [{"id": "hammer", "slot": "weapon", "pattern": "edge", "tier": 1}]))
	_eq([int(hammer.weapon["base"]), hammer.stat("END") - int(Content.baseline("mender_b1")["stats"]["END"])], [14, 2],
			"a hammer at tier 1: 10 x 140% = 14, and its grip END +2 (two-handed)")
	for bad: Array in [[{"id": "body", "slot": "body", "pattern": "scale", "tier": 1}, "an unknown pattern"],
			[{"id": "body", "slot": "head", "pattern": "mail", "tier": 1}, "a slot it cannot fill"],
			[{"id": "body", "slot": "body", "pattern": "mail", "tier": 1, "asset": "x"}, "an asset on tier 1"]]:
		_check(not Sheet.check(_geared("vanguard_b1", [bad[0]])).is_empty(), "refused: %s" % String(bad[1]))
	_check(not Sheet.check(_geared("vanguard_b1", [{"id": "head", "slot": "head", "pattern": "helm", "tier": 1},
			{"id": "head", "slot": "head", "pattern": "hood", "tier": 1}])).is_empty(), "refused: two pieces in one slot")
	var bow := _geared("ranger_b1", [{"id": "bow", "slot": "weapon", "pattern": "edge", "tier": 1}, {"id": "offhand", "slot": "offhand", "pattern": "round", "tier": 1}])
	_check(not Sheet.check(bow).is_empty(), "refused: a two-handed bow with an off-hand")
	var plate := Delver.from_sheet(0, _geared("vanguard_b1", [{"id": "body", "slot": "body", "pattern": "plate", "tier": 1}]))
	var bare_kg := Delver.from_sheet(0, _bare("vanguard_b1"))
	plate.shard_grams = (30 + plate.stat("STR")) * 1000 * 60 / 100 - 16000
	bare_kg.shard_grams = plate.shard_grams
	_check(plate.load_state() == Delver.LADEN and bare_kg.load_state() == Delver.LIGHT, "plate's 10 kg tips a near-full pack into Laden")


## Changing gear in the Hollow (Equipment Tiers): 150 ticks standing still, broken by moving, refused if
## the audit would fail.
func _test_gear_change() -> void:
	var carried := _bare("vanguard_b1")
	(carried["items"] as Array).append({"id": "body", "count": 1, "pattern": "mail", "tier": 1})
	var sim := _arena_sheets([carried], [{"x": 100, "y": 100}], [])
	var d := sim.delvers[0]
	var bon := d.stat("BON")
	sim.step(SimInput.pack(0, 0, SimInput.INTERACT, SimInput.SKILL_PAGE))
	_eq(d.gear_ticks, 150, "Skill page + Interact starts a 150-tick change")
	_run_events(sim, 149)
	_eq(d.stat("BON"), bon, "still changing")
	var done := _of(_run_events(sim, 1), "gear_change")
	_check(done.size() == 1 and bool(done[0]["done"]) and d.stat("BON") == bon + 1, "then the mail is on: BON +1")
	var moved := _bare("vanguard_b1")
	(moved["items"] as Array).append({"id": "body", "count": 1, "pattern": "mail", "tier": 1})
	var mv := _arena_sheets([moved], [{"x": 100, "y": 100}], [])
	mv.step(SimInput.pack(0, 0, SimInput.INTERACT, SimInput.SKILL_PAGE))
	mv.step(SimInput.pack(1, 0, 0, 0))
	_eq(mv.delvers[0].gear_ticks, 0, "moving breaks it")
	var over := _bare("vanguard_b1")
	(over["items"] as Array).append({"id": "body", "count": 1, "pattern": "mail", "tier": 2})
	var ov := Sim.create({"seed": _seed(3), "rift": 0, "party": [{"slot": 0, "sheet": over}]})
	ov.step(SimInput.pack(0, 0, SimInput.INTERACT, SimInput.SKILL_PAGE))
	var refused := _of(ov.events, "gear_change")
	_check(refused.size() == 1 and not bool(refused[0]["done"]) and String(refused[0]["error"]) == "ERR_GEAR", "a tier-2 piece in band I is refused: ERR_GEAR")


## The Margin Rule with band I gear: every class's health corner in the best tier-1 survival set still
## survives 2 to 4 heavy hits of 52.
func _test_margin_gear() -> void:
	var b := Margin.band(1)
	for cls in Margin.classes():
		var s: Dictionary = Margin.corners(b, cls)["health"]
		var items: Array = s["items"]
		for p: Dictionary in [{"id": "body", "slot": "body", "pattern": "mail", "tier": 1}, {"id": "head", "slot": "head", "pattern": "helm", "tier": 1},
				{"id": "hands", "slot": "hands", "pattern": "gauntlets", "tier": 1}, {"id": "feet", "slot": "feet", "pattern": "sabatons", "tier": 1}]:
			var e := p.duplicate()
			e["count"] = 1
			items.append(e)
		var weapon := Content.item(String(Content.class_def(cls)["weapon"]))
		if int(weapon.get("hands", 1)) == 1 and int(weapon.get("guard", 0)) == 0:
			items.append({"id": "offhand", "count": 1, "slot": "offhand", "pattern": "tower", "tier": 1})
		_eq(Budget.audit(s, 1), "", "%s's armoured corner passes the audit" % cls)
		var h := Margin.hits_survived(s, b)
		_check(h >= 2 and h <= 4, "%s's armoured health corner survives 2 to 4 heavy hits (%d)" % [cls, h])


## Reckoned relics (Reckoned Relics rules 9 and 10, C13 M3): the pick by weight, a capped entry
## passing it on, a warden_roll's relic and riftkey as finds, the stamp's order, the ground's 1,800
## ticks, and resim's check of the pick.
func _test_relic_picks() -> void:
	var ten: Array = []
	for k in 10:
		ten.append({"relic": ["rimeseal_ring", "bulwark_greaves"][k % 2] if k < 2 else "gravecheat", "weight": 10})
	_eq(Relics.pick(ten, 3456789012, 0), "bulwark_greaves", "worked: ten entries of 10, 3,456,789,012 mod 100 is 12, the second entry")
	var three: Array = [{"relic": "rimeseal_ring", "weight": 10}, {"relic": "bulwark_greaves", "weight": 10}, {"relic": "gravecheat", "weight": 10}]
	_eq([Relics.pick(three, 12, 0), Relics.pick(three, 12, 0b010), Relics.pick(three, 12, 0b110), Relics.pick(three, 12, 0b111), Relics.pick(three, -1, 0b001)],
			["bulwark_greaves", "gravecheat", "rimeseal_ring", "rimeseal_ring", "rimeseal_ring"],
			"a capped pick moves to the next uncapped entry, wrapping; all capped gives the first four-digit; no pick the first")
	_eq(Relics.pick([], 5, 0), "", "an empty list gives nothing")
	# A Bell's open rift with a three-entry list for the test.
	var rifts := Content.table("rifts")
	var kept: Array = rifts["rimehollow"]["relics"]
	rifts["rimehollow"]["relics"] = three
	var cases := [[PackedByteArray([Sim.STAMP_RELIC_PICK, 6, 12, 0, 0, 0, 0, 0]), "bulwark_greaves", 0],
			[PackedByteArray([Sim.STAMP_RELIC_PICK, 6, 12, 0, 0, 0, 2, 0]), "gravecheat", 0],
			[PackedByteArray(), "rimeseal_ring", 0]]
	for c: Array in cases:
		var sim := Sim.create(_bell_config([_bare("vanguard_b1"), _bare("striker_b1")], 7000))
		sim.step(SimInput.neutral_row(2))
		_channel(sim)
		var w: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "hoarfang")[0]
		sim.kill_monster(w, 0)
		sim.step(SimInput.neutral_row(2))
		sim.step(SimInput.neutral_row(2), PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 1, 0, 0, 50, 10, 10]) + (c[0] as PackedByteArray))
		var drops := _of(sim.events, "drop")
		_eq([drops.size(), sim.ignored_stamps], [2, int(c[2])], "a relic and a riftkey drop (%s)" % c[1])
		var relic: ItemDrop = sim.items.filter(func(it: ItemDrop) -> bool: return it.item != "riftkey")[0]
		_eq([relic.item, relic.owner, relic.x, relic.y], [String(c[1]), -1, w.x, w.y], "the pick's relic lies where the warden fell, anyone's")
		if String(c[1]) == "rimeseal_ring":
			var key: ItemDrop = sim.items.filter(func(it: ItemDrop) -> bool: return it.item == "riftkey")[0]
			_eq([key.rift, key.id], ["rimehollow", relic.id + 1], "the riftkey is cut to its rift and drops after the relic")
			key.x += 200 << 16
			sim.delvers[1].x = relic.x
			sim.delvers[1].y = relic.y
			sim.step(SimInput.neutral_row(2))
			_eq(_of(sim.events, "pickup").size(), 1, "touched, it is picked up")
			var gone := 0
			for _k in ItemDrop.LIFETIME:
				for kd in sim.delvers:
					kd.hp = kd.max_hp
					kd.cold = 0
				sim.step(SimInput.neutral_row(2))
				gone += _of(sim.events, "vanish").size()
			_eq(gone, 1, "the riftkey left on the ground is gone when the rift closes behind the party")
			_eq(sim.result()["items"], [{"id": "rimeseal_ring", "asset": null, "from": -1, "index": -1, "holder": 1, "taken": -1, "wear": 80, "wearSpent": 0},
					{"id": "riftkey", "rift": "rimehollow", "asset": null, "from": -1, "index": -1, "holder": -1, "taken": -1}],
					"C11 lists both finds in entity id order with their holders")
	var late := Sim.create(_bell_config([_bare("vanguard_b1")], 7000))
	late.step(SimInput.neutral_row(1), PackedByteArray([Sim.STAMP_RELIC_PICK, 6, 1, 0, 0, 0, 0, 0]))
	_eq(late.ignored_stamps, 1, "a relic_pick with no warden_roll on its tick is ignored")
	rifts["rimehollow"]["relics"] = kept
	# resim checks the pick against the same warden draws; the mask stands as written.
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	var draws := Seeds.warden_draws(bs, 1, 0, "p")
	var pick := Seeds.relic_pick(bs, 1, 0, "p")
	_eq(pick, Seeds.child(bs, "warden:1:0:p").decode_u32(12), "the pick is bytes 12 to 15 of the warden draws")
	var roll := PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 1, 0, 0, draws[0], draws[1], draws[2]])
	var good := PackedByteArray([Sim.STAMP_RELIC_PICK, 6, 0, 0, 0, 0, 7, 0])
	good.encode_u32(2, pick)
	var bad := good.duplicate()
	bad.encode_u32(2, pick ^ 1)
	_eq(Resim._forged_roll(roll + good, bs, "p"), "", "a derived pick passes, whatever its mask")
	_check(Resim._forged_roll(roll + bad, bs, "p").contains("relic_pick"), "a forged pick is refused")


## The band's relic rules in the audit (Reckoned Relics rule 5): one relic at band I within 40, none of
## a better tier than the band's best, relic offence inside the offence share with the weapon's; and a
## staked event bars a reprieve relic and carries only its rift's issue.
func _test_relic_audit() -> void:
	var with := func(extra: Array) -> Dictionary:
		var s := _bare("vanguard_b1")
		(s["items"] as Array).append_array(extra)
		return s
	_eq(Budget.audit(with.call([{"id": "gravecheat", "count": 1, "slot": "head"}]), 1), "", "band I wears one relic of 40")
	_eq(Budget.audit(with.call([{"id": "gravecheat", "count": 1, "slot": "head"}, {"id": "lodestone_charm", "count": 1, "slot": "trinket1"}]), 1),
			"ERR_RELICS", "but not two")
	_eq(Budget.audit(with.call([{"id": "gravecheat", "count": 1, "slot": "head"}, {"id": "lodestone_charm", "count": 1, "slot": "trinket1"}]), 2),
			"", "band II wears two")
	_eq(Budget.audit(with.call([{"id": "quickening_glass", "count": 1, "slot": "trinket1"}]), 1), "ERR_RELICS",
			"offence 40 passes band I's share of 20")
	_eq(Budget.audit(with.call([{"id": "quickening_glass", "count": 1, "slot": "trinket1"}]), 2), "", "and fits band II's 40")
	var brute: Dictionary = with.call([{"id": "axe_shield", "count": 1, "slot": "weapon", "pattern": "brute", "tier": 1}])
	_eq(Budget.audit(brute, 1), "", "a brute axe's STR +2 fills band I's share")
	(brute["items"] as Array).append({"id": "rimeseal_ring", "count": 1, "slot": "trinket1"})
	_eq(Budget.audit(brute, 1), "ERR_RELICS", "so the Rimeseal Ring's offence 10 does not fit beside it")
	var relics := Content.table("relics")
	relics["test_heavy"] = {"number": 9999, "name": "t", "tier": 4, "slot": "trinket", "audit": {"offence": 0, "survival": 50}}
	relics["test_three"] = {"number": 999, "name": "t", "tier": 3, "slot": "trinket", "audit": {"offence": 0, "survival": 30}}
	_eq(Budget.audit(with.call([{"id": "test_heavy", "count": 1, "slot": "trinket1"}]), 1), "ERR_RELICS", "an audit of 50 passes band I's allowance of 40")
	_eq([Budget.audit(with.call([{"id": "test_three", "count": 1, "slot": "trinket1"}]), 2), Budget.audit(with.call([{"id": "test_three", "count": 1, "slot": "trinket1"}]), 3)],
			["ERR_RELICS", ""], "a three-digit relic is worn from band III")
	relics.erase("test_heavy")
	relics.erase("test_three")
	_check(not Sheet.check(with.call([{"id": "gravecheat", "count": 1, "slot": "trinket1"}])).is_empty(), "a relic is worn in its own slot")
	var staked := func(sheet: Dictionary) -> String:
		return Sim.config_error({"seed": _seed(1), "rift": RIME, "party": [{"slot": 0, "sheet": sheet}]})
	_eq(staked.call(_bare("vanguard_b1")), "", "a pool attempt with the rift's issue starts")
	_check(staked.call(with.call([{"id": "gravecheat", "count": 1, "slot": "head"}])).contains("reprieve"), "Gravecheat is barred from a staked event")
	var rime: Dictionary = Content.table("rifts")["rimehollow"]
	rime["issue"] = [{"id": "torch", "count": 1}, {"id": "ration", "count": 2}]
	_eq(staked.call(_bare("vanguard_b1")), "", "a pool attempt carrying exactly its rift's issue starts")
	_check(staked.call(with.call([{"id": "small_draught", "count": 1}])).contains("issue"), "and nothing from the delver's own pack goes in")
	rime.erase("issue")
	_eq(Sim.config_error(_bell_config([with.call([{"id": "gravecheat", "count": 1, "slot": "head"}, {"id": "small_draught", "count": 1}])], 0)), "",
			"a Bell descent takes both")


## A Baseline Vanguard wearing one relic (on ITEM_1 when it is active) in a training arena with a
## goblin at 200, 144 and a warden dummy at 400, 144.
static func _relic_arena(relic: String, extra: Array = []) -> Sim:
	var def := Content.relic(relic)
	var slot := String(def["slot"])
	var entry := {"id": relic, "count": 1, "slot": "trinket1" if slot == "trinket" else slot}
	if int(def.get("active", 0)) == 1:
		entry["button"] = 1
	var items: Array = [entry]
	items.append_array(extra)
	return _arena_sheets([_packed("vanguard_b1", items), _packed("vanguard_b1", [])], [{"x": 100, "y": 144}, {"x": 100, "y": 200}],
			[{"kind": "goblin", "x": 200, "y": 144, "role": "normal"}, _dummy(400, 144, "warden")])


## №9311 Rimeseal Ring: the press arms the next landed hit within 150 ticks; it seals a normal
## monster or a variant to light and heavy attacks for 300 ticks; a warden is immune; fire resistance
## -10 while worn; the cooldown is 1,800.
func _test_relic_rimeseal() -> void:
	var sim := _relic_arena("rimeseal_ring")
	var d := sim.delvers[0]
	_eq(d.stat("RES_FIRE"), sim.delvers[1].stat("RES_FIRE") - 10, "fire resistance -10 while worn")
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1) + SimInput.neutral())
	_eq([d.seal_window, d.relic_cd[0], _of(sim.events, "use").size()], [149, 1799, 1], "the press arms 150 ticks and starts the 1,800 cooldown (the press tick counted)")
	var gob: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "goblin")[0]
	var dummy: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	sim._hit_monster(d, dummy, 100)
	_eq([dummy.sealed_ticks, d.seal_window], [0, 0], "a warden is immune, and the window is spent")
	d.seal_window = 150
	sim._hit_monster(d, gob, 10)
	_eq([gob.sealed_ticks, d.seal_window], [300, 0], "a landed hit seals a normal monster for 300 ticks")
	gob.def = gob.def.duplicate(true)
	(gob.def["attacks"] as Array).insert(0, {"id": "skill", "hit": "none", "shape": "ward", "radius": 64})
	gob.pattern = 0
	_eq(gob.next_index(), 1, "sealed, it passes over an attack that is neither light nor heavy")
	gob.sealed_ticks = 0
	_eq(gob.next_index(), 0, "unsealed, it uses its pattern as written")
	sim.step(SimInput.neutral_row(2))
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1) + SimInput.neutral())
	var refused := _of(sim.events, "use_refused")
	_check(refused.size() == 1 and String(refused[0]["why"]) == "cooldown", "a press inside the cooldown is refused")


## №8142 Bulwark Greaves: PR +40 and MR +40 for 90 ticks, each capped at 100; half speed and no
## roll while it lasts.
func _test_relic_bulwark() -> void:
	var sim := _relic_arena("bulwark_greaves")
	var d := sim.delvers[0]
	var pr := d.stat("PR")
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1) + SimInput.neutral())
	_eq([d.stat("PR"), d.stat("MR"), d.brace_ticks], [mini(100, pr + 40), mini(100, sim.delvers[1].stat("MR") + 40), 89], "PR and MR +40 for 90 ticks (the press tick counted)")
	d.stats["PR"] = 80
	_eq(d.stat("PR"), 100, "capped at 100")
	d.stats["PR"] = pr
	var x0 := d.x
	var o0 := sim.delvers[1].x
	for _k in 10:
		sim.step(SimInput.pack(1, 0, 0, 0) + SimInput.pack(1, 0, 0, 0))
	_eq((d.x - x0) * 2 / (sim.delvers[1].x - o0), 1, "it walks at half speed")
	sim.step(SimInput.pack(1, 0, SimInput.DODGE, 0) + SimInput.neutral())
	_check(d.state != Delver.ST_DODGE, "and cannot roll")
	for _k in 79:
		sim.step(SimInput.neutral_row(2))
	_eq([d.stat("PR"), d.brace_ticks], [pr, 0], "after 90 ticks PR is its own again")


## №7350 Gravecheat: max HP x 90 / 100 while worn; a hit that would kill leaves 10% (at least 1)
## and spends a charge, once per descent; while it is unspent a heavy hit removes at least a quarter
## of max HP; the third charge spent, it crumbles.
func _test_relic_gravecheat() -> void:
	var sim := _relic_arena("gravecheat")
	var d := sim.delvers[0]
	var mate := sim.delvers[1]
	_eq(d.max_hp, mate.max_hp * 90 / 100, "max HP x 90 / 100 while worn")
	_eq(d.charges(), 3, "three charges")
	var gob: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "goblin")[0]
	sim.events.clear()
	var hp := d.hp
	sim.hurt_delver(d, 1, gob, "slashing", "heavy")
	_eq(hp - d.hp, (d.max_hp + 3) / 4, "an unspent reprieve: a heavy hit removes at least a quarter of max HP")
	hp = d.hp
	sim.hurt_delver(d, 1, gob, "slashing", "light")
	_check(hp - d.hp < (d.max_hp + 3) / 4, "a light hit does not")
	sim.hurt_delver(d, 5000, gob, "slashing", "heavy")
	var rep := _of(sim.events, "reprieve")
	_eq([d.alive(), d.hp, d.charges(), rep.size()], [true, maxi(1, d.max_hp / 10), 2, 1], "a killing hit leaves 10% of max HP and spends a charge")
	sim.hurt_delver(d, 5000, gob, "slashing", "heavy")
	_check(not d.alive(), "one reprieve per descent: the next killing hit kills")
	var last := _relic_arena("gravecheat")
	last.delvers[0].wears[int(last.delvers[0].worn.filter(func(p: Dictionary) -> bool: return p["id"] == "gravecheat")[0]["index"])] = 1
	var lg: Monster = last.monsters.filter(func(m: Monster) -> bool: return m.kind == "goblin")[0]
	last.events.clear()
	last.hurt_delver(last.delvers[0], 5000, lg, "slashing", "heavy")
	var worn := _of(last.events, "wear")
	_check(last.delvers[0].alive() and worn.size() == 1 and String(worn[0]["state"]) == "broken", "the third charge spent, it crumbles")
	_eq([last.delvers[0].relic_def("cheat_death"), last.delvers[0].max_hp], [{}, last.delvers[1].max_hp], "and its drawback lifts")
	var worn_sheet := _packed("vanguard_b1", [{"id": "gravecheat", "count": 1, "slot": "head", "wear": 2}])
	_eq(Delver.from_sheet(0, worn_sheet).charges(), 2, "its charges are the sheet's wear")


## №7007 Gambler's Torc: the wearer's share of every noonshard is raised by 20%; each heavy- or
## crushing-class hit taken destroys 10% of the shards carried, at least 1.
func _test_relic_gambler() -> void:
	var sim := _relic_arena("gamblers_torc")
	var d := sim.delvers[0]
	sim.shards.append(Shard.drop(900, 8, 440, d.x, d.y, 0))
	sim.step(SimInput.neutral_row(2))
	_eq([d.shards, sim.delvers[1].shards], [264, 220], "worked: 440 shared by two, the wearer's 220 x 120 / 100 = 264")
	d.shards = 2000
	d.shard_grams = 1000
	var gob: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "goblin")[0]
	sim.hurt_delver(d, 5, gob, "slashing", "heavy")
	_eq([d.shards, d.shard_grams], [1800, 900], "carrying 2,000, a heavy hit destroys 200 and their weight")
	sim.hurt_delver(d, 5, gob, "slashing", "light")
	_eq(d.shards, 1800, "a light hit destroys none")
	d.shards = 3
	d.shard_grams = 3
	sim.hurt_delver(d, 5, gob, "slashing", "heavy")
	_eq(d.shards, 2, "at least 1")


## №6120 Lodestone Charm: noonshards within 64 px fly to the wearer at 4 px a tick and are picked
## up; shards carried weigh 25% more.
func _test_relic_lodestone() -> void:
	var sim := _relic_arena("lodestone_charm")
	var d := sim.delvers[0]
	sim.shards.append(Shard.drop(900, 9, 20, d.x + (60 << 16), d.y - (100 << 16), 0))
	sim.shards.append(Shard.drop(901, 9, 20, d.x + (60 << 16), d.y, 0))
	var ticks := 0
	while sim.shards.size() == 2 and ticks < 30:
		sim.step(SimInput.neutral_row(2))
		ticks += 1
	_eq([ticks, sim.shards.size(), int(sim.shards[0].id)], [9, 1, 900], "the shard at 60 px flies 4 px a tick and is taken at 24 px; the far one stays")
	d.shard_grams = 8000
	var bare := Delver.from_sheet(0, _packed("vanguard_b1", []))
	bare.shard_grams = 8000 * 125 / 100
	_eq(d.load_state(), bare.load_state(), "shards carried weigh 25% more")
	_eq(Shard.grams_of(9, 20), 20, "(a grade-9 shard of 20 weighs 20 g)")


## №4471 Moth-Glass Lantern: the torch lights 24 px farther, counted with Vision inside the +48
## cap; monsters notice the wearer 16 px farther.
func _test_relic_moth_glass() -> void:
	var sim := _relic_arena("moth_glass_lantern")
	var d := sim.delvers[0]
	d.torch_lit = true
	d.stats["VIS"] = 0
	_eq(d.light_px(), 96 + 24, "the torch lights 24 px farther")
	d.stats["VIS"] = 30
	_eq(d.light_px(), 96 + 48, "inside Vision's +48 cap")
	d.torch_lit = false
	_eq(d.light_px(), 32 + 30, "unlit, the relic adds nothing")
	sim.monsters.clear()
	sim.delvers[1].x = 400 << 16
	var g := Monster.spawn(90, "goblin", 100 + 120, 144, 1, "normal")
	sim.monsters.append(g)
	_check(Ai._detect(sim, g) == 0, "a goblin notices the wearer at 112 + 16 px")
	d.set_worn([] as Array[Dictionary])
	d.recompute()
	_check(Ai._detect(sim, g) == -1, "and not a delver without it at 120 px")


## №2907 Warder's Vambrace: damage taken -5%; the press gives 60 ticks with no knockback and no new
## status effects; max stamina -10.
func _test_relic_vambrace() -> void:
	var sim := _relic_arena("warders_vambrace")
	var d := sim.delvers[0]
	var mate := sim.delvers[1]
	_eq(d.max_stamina, mate.max_stamina - 10, "max stamina -10")
	var gob: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "goblin")[0]
	var hp := [d.hp, mate.hp]
	sim.hurt_delver(d, 100, gob, "slashing", "light")
	sim.hurt_delver(mate, 100, gob, "slashing", "light")
	_eq(hp[0] - d.hp, (hp[1] - mate.hp) * 95 / 100, "damage taken -5%")
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1) + SimInput.neutral())
	_eq(d.steady_relic_ticks, 59, "the press: 60 ticks (the press tick counted)")
	var x := d.x
	d.hitstun_ticks = 0
	sim.hurt_delver(d, 5, gob, "slashing", "heavy")
	_eq(d.x, x, "no knockback")
	_eq(d.afflict("numb", 45, "goblin"), ["", 0], "no new status effects")
	for _k in 59:
		sim.step(SimInput.neutral_row(2))
	_check(int(d.afflict("numb", 45, "goblin")[1]) > 0, "after 60 ticks statuses land again")


## №1648 Quickening Glass: for 600 ticks every essence active's cooldown is cut by 30% (the cap of
## every source together); when it ends, Lethargy for 300 ticks: no soul regeneration.
func _test_relic_quickening() -> void:
	var s := _packed("vanguard_b1", [{"id": "quickening_glass", "count": 1, "slot": "trinket1", "button": 1}])
	s["essences"] = [{"slot": 0, "id": "yeti", "colour": "white", "grade": 7}]
	s["level"] = 2
	s["xp"] = Delver.XP_TABLE[0]
	# Its offence of 40 needs band II's share (band I's is 20): a band II arena.
	var rifts := Content.table("rifts")
	rifts["test_arena"] = {"number": 990, "name": "Test", "kind": "training", "floor": 1, "band": 2, "time_limit": 100000,
			"arena": {"w": 480, "h": 288}, "starts": [{"x": 100, "y": 144}], "monsters": [_dummy(400, 144)]}
	var sim := Sim.create({"seed": _seed(32), "rift": 990, "party": [{"slot": 0, "sheet": s}]})
	rifts.erase("test_arena")
	if sim == null:
		_check(false, "the Quickening sheet starts")
		return
	var d := sim.delvers[0]
	sim.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1))
	_eq([d.quicken_ticks, sim.cooldown_cut(d)], [599, 30], "600 ticks of cooldown reduction 30% (the press tick counted)")
	var a: Dictionary = d.bar[0]["active"]
	_press_bar(sim, 0)
	_eq([d.bar_cd[0], int(a["cooldown"])], [252, 360], "worked: Frost Slam's 360-tick cooldown becomes 360 x 70 / 100 = 252")
	d.quicken_ticks = 1
	sim.step(SimInput.neutral())
	_check(d.st.has("lethargy") and d.st.stops("soul_regen"), "when it ends, Lethargy")
	d.soul100 = 0
	sim.tick = Delver.SOUL_REGEN_EVERY * 10 - 1
	sim.step(SimInput.neutral())
	_eq(d.soul100, 0, "no soul regeneration under Lethargy")


## A Bell descent of Floor 2 from the example Bell, `offset` ticks in.
static func _bell_config_two(sheets: Array, offset: int) -> Dictionary:
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	var party: Array = []
	for slot in sheets.size():
		party.append({"slot": slot, "sheet": sheets[slot]})
	return {"seed": Seeds.floor_seed(bs, 2), "party_seed": Seeds.party_seed(bs, String(sheets[0]["asset"])), "floor": 2,
			"bell": EXAMPLE_BELL, "bell_offset": offset, "tether": true, "rift_cooldown": 0, "next_seeds": [], "party": party}


## Holds Interact still on chest `c` with slot 0 for `ticks` ticks (the others neutral).
static func _open(sim: Sim, c: Chest, ticks: int) -> Array:
	var d := sim.delvers[0]
	d.x = c.x
	d.y = c.y + (6 << 16)
	var seen: Array = []
	for _k in ticks:
		var row := SimInput.pack(0, 0, SimInput.INTERACT, 0)
		for _o in sim.delvers.size() - 1:
			row += SimInput.neutral()
		sim.step(row)
		seen.append_array(sim.events)
	return seen


## Chests (floors.json chest, Floor 1's Cache): one in each zone's Cache room, the same for every
## party of the Bell; Interact held still 30 ticks opens it, spilling 60 shards and a ration;
## moving or damage breaks the opening; a piece at its chance, listed in C11 items with its holder.
func _test_chests() -> void:
	var f := Content.floor_by_number(1)
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	var built := Floorgen.build(f, Seeds.floor_seed(bs, 1))
	var placed := Floorgen.chests(built, f, Seeds.floor_seed(bs, 1))
	_eq(placed.size(), 4, "a chest in each of the four zones")
	var in_cache := true
	for p: Dictionary in placed:
		var zone: Dictionary = built["zones"][String(p["zone"])]
		in_cache = in_cache and int(zone["cache"]) == int(p["room"]) and int(p["room"]) != int(zone["far"]) and not bool(p["cursed"])
	_check(in_cache, "in its Cache room, never the far room")
	var sim := Sim.create(_bell_config([_bare("vanguard_b1"), _bare("striker_b1")], 0))
	var other := Sim.create(_bell_config([_bare("ranger_b1")], 0))
	_eq([sim.chests.size(), sim.chests.map(func(c: Chest) -> Array: return [c.x, c.y])], [4, other.chests.map(func(c: Chest) -> Array: return [c.x, c.y])],
			"every party of the Bell finds the same chests")
	var c: Chest = sim.chests.filter(func(k: Chest) -> bool: return k.mimic < 0)[0]
	sim.monsters.clear()
	var d := sim.delvers[0]
	_open(sim, c, 20)
	sim.step(SimInput.pack(1, 0, SimInput.INTERACT, 0) + SimInput.neutral())
	_eq([d.open_ticks, c.opened], [0, false], "moving breaks the opening")
	_open(sim, c, 10)
	sim._lose_hp(d, 1, -1, "test", false)
	_eq(d.open_ticks, 0, "and so does damage")
	d.torch_burning = true
	var seen := _open(sim, c, 30)
	_check(c.opened and _of(seen, "chest").size() == 1 and not bool(_of(seen, "chest")[0]["mimic"]), "30 ticks of Interact held still open it")
	_check(not d.torch_lit, "and Interact beside a chest never lights the torch")
	_check(_of(seen, "shard").any(func(e: Dictionary) -> bool: return int(e["value"]) == 60), "it spills 60 shards")
	_check(sim.ground().any(func(g: Dictionary) -> bool: return String(g["item"]) == "ration") or d.held_count("ration") > 2, "and a ration")
	var rations := d.held_count("ration")
	for _k in 3:
		sim.step(SimInput.neutral_row(2))
	_eq(d.held_count("ration"), rations + (1 if rations == 2 else 0), "touched, the ration goes into the pack")
	_eq(sim.chest_view().size(), 3, "the view lists the three chests still shut")
	# A piece at its chance (forced here), listed in C11 with its holder and its weight carried.
	var spec: Dictionary = f["chest"]["piece"]
	var chance := int(spec["chance"])
	spec["chance"] = 100
	var c2: Chest = sim.chests.filter(func(k: Chest) -> bool: return not k.opened and k.mimic < 0)[0]
	_open(sim, c2, 30)
	spec["chance"] = chance
	var piece: Array = sim.items.filter(func(it: ItemDrop) -> bool: return not it.pattern.is_empty())
	_check(piece.size() == 1 and (piece[0] as ItemDrop).tier == 1 and (spec["from"] as Array).has((piece[0] as ItemDrop).item),
			"a tier-1 piece of a listed entry and pattern")
	for _k in 3:
		sim.step(SimInput.neutral_row(2))
	var found := sim.result()["items"] as Array
	_check(found.size() == 1 and int(found[0]["holder"]) == 0 and int(found[0]["tier"]) == 1 and found[0].has("pattern"),
			"C11 lists the find with its pattern, tier and holder")
	_eq(d.found_grams, Budget.piece_grams({"id": (piece[0] as ItemDrop).item, "pattern": (piece[0] as ItemDrop).pattern}), "and its weight is carried")


## Floor 2's barrow chests (the Barrowfields): double shards (300 to 600) and +5 curse stacks on the
## opener, by MR as every curse; a draught taken only under its carry limit.
func _test_barrow_chests() -> void:
	var sim := Sim.create(_bell_config_two([_bare("vanguard_b1")], 0))
	var west := Floorgen.ZONES.find("west")
	var barrow: Array = sim.chests.filter(func(k: Chest) -> bool: return k.zone == west)
	_check(barrow.size() == 1 and (barrow[0] as Chest).cursed, "the Barrowfields' chest is cursed")
	_check(sim.chests.filter(func(k: Chest) -> bool: return k.cursed).size() == 1, "and no other")
	var c: Chest = barrow[0]
	c.mimic = -1
	sim.monsters.clear()
	var d := sim.delvers[0]
	var seen := _open(sim, c, 30)
	_check(_of(seen, "shard").any(func(e: Dictionary) -> bool: return int(e["value"]) == 600), "double shards: 600")
	_eq(d.curses, maxi(1, 5 * (100 - d.stat("MR") / 2) / 100), "+5 curse stacks on the opener, by MR")
	d.pack = [{"id": "small_draught", "count": 6}]
	_check(not sim._can_take(d, "medium_draught"), "six draughts of any kind fill the shared limit")
	d.pack = [{"id": "small_draught", "count": 5}]
	_check(sim._can_take(d, "medium_draught") and sim._can_take(d, "ration"), "five leave room")


## The Mimic (Family - Constructs): a chest is one when below(100) < 2; it wakes as a delver begins to
## open it, straight into its Snapping Lid (15 ticks, 60 piercing); Bite, Bite, Tongue (60, pulls 32
## px); weak to blunt; it drops the chest's contents and its own shard.
func _test_mimic() -> void:
	var spec: Dictionary = Content.floor_by_number(1)["chest"]
	var rate := int(spec["mimic"])
	spec["mimic"] = 100
	var sim := Sim.create(_bell_config([_bare("vanguard_b1")], 0))
	spec["mimic"] = rate
	var c: Chest = sim.chests[0]
	var m: Monster = sim.monsters.filter(func(k: Monster) -> bool: return k.id == c.mimic)[0]
	_check(m.hidden and m.chest == c.id and m.x == c.x and m.y == c.y, "a hidden Mimic sits on the chest")
	_eq([int(m.def["grade"]), m.max_hp, m.affinity("blunt")], [7, 160, 150], "grade 7, 160 HP, weak to blunt")
	for o in sim.monsters.duplicate():
		if o != m:
			sim.monsters.erase(o)
	var seen := _open(sim, c, 1)
	_check(not m.hidden and _of(seen, "reveal").size() == 1 and m.state == Monster.ST_WINDUP and m.attack_index == Monster.ATTACK_OPENING,
			"the first tick of opening wakes it into its Snapping Lid")
	_check(_of(seen, "chest").size() == 1 and bool(_of(seen, "chest")[0]["mimic"]), "the chest event says it is a Mimic")
	_eq([int(m.attack()["windup"]), int(m.attack()["damage"]), String(m.attack()["type"])], [15, 60, "piercing"], "15 ticks, 60 piercing")
	_eq((m.attacks() as Array).map(func(a: Dictionary) -> String: return String(a["id"])), ["bite", "bite", "tongue"], "then Bite, Bite, Tongue")
	var d := sim.delvers[0]
	d.x = m.x + (60 << 16)
	d.y = m.y
	var before := d.x
	sim.monster_hits(d, m, m.attacks()[2])
	_eq((before - d.x) >> 16, 32, "the Tongue pulls 32 px, with no knockback")
	d.hp = d.max_hp
	sim.events.clear()
	m.hp = 1
	sim._hit_monster(d, m, 100)
	var shards := _of(sim.events, "shard")
	_check(shards.size() == 2, "it drops its own shard and the chest's")
	_check(sim.items.any(func(it: ItemDrop) -> bool: return it.item == "ration"), "and the chest's ration")


## Wear (Wear and Repair): a worn piece loses 1 a 1,800 ticks in the Hollow, never in the training
## yard; armour 1 more per heavy hit taken, a shield 1 per blocked hit; an active relic 1 use per
## activation (a relic with a life 10 minutes); below 30% a line fades, at 0 it is broken (no line,
## a broken weapon at half base); the sheet's wear is the start.
func _test_wear() -> void:
	var kit := [{"id": "body", "count": 1, "slot": "body", "pattern": "mail", "tier": 1},
			{"id": "head", "count": 1, "slot": "head", "pattern": "helm", "tier": 1},
			{"id": "offhand", "count": 1, "slot": "offhand", "pattern": "tower", "tier": 1, "wear": 200}]
	var sheet := _packed("vanguard_b1", kit)
	sheet["items"][0] = {"id": "axe_shield", "count": 1, "slot": "weapon", "pattern": "edge", "tier": 1, "wear": 2}
	var sim := Sim.create(_bell_config([sheet], 0))
	if sim == null:
		_check(false, "the worn kit starts: %s" % Sim.config_error(_bell_config([sheet], 0)))
		return
	sim.monsters.clear()
	var d := sim.delvers[0]
	var at := func(slot: String) -> int:
		return d.piece_wear(d.worn.filter(func(p: Dictionary) -> bool: return p["slot"] == slot)[0])
	_eq([at.call("body"), at.call("head"), at.call("offhand"), at.call("weapon")], [300, 300, 200, 2], "a new piece at its tier's 300; the sheet's wear otherwise")
	var base := int(d.weapon["base"])
	for _k in 1800:
		sim.step(SimInput.neutral())
	_eq([at.call("body"), at.call("weapon")], [299, 1], "1,800 ticks worn cost every piece 1")
	var g := Monster.spawn(900, "goblin", (d.x >> 16) + 20, d.y >> 16, 1, "normal")
	sim.hurt_delver(d, 5, g, "slashing", "heavy")
	_eq([at.call("body"), at.call("head"), at.call("offhand"), at.call("weapon")], [298, 298, 199, 1], "a heavy hit costs the armour 1 more")
	sim.hurt_delver(d, 5, g, "slashing", "light")
	_eq(at.call("body"), 298, "a light hit costs nothing")
	d.guarding = true
	d.aim = Geo.heading(d.x, d.y, g.x, g.y)
	sim.hurt_delver(d, 5, g, "slashing", "light")
	d.guarding = false
	_eq([at.call("offhand"), _of(sim.events, "blocked").size()], [198, 1], "a blocked hit costs the shield 1")
	sim.events.clear()
	for _k in 1800:
		sim.step(SimInput.neutral())
	var broke := _of(sim.events, "wear")
	_check(broke.size() == 1 and String(broke[0]["state"]) == "broken" and int(broke[0]["piece"]) == 0, "the axe breaks at 0")
	_eq(int(d.weapon["base"]), base / 2, "and strikes for half its base")
	var yard := _arena_sheets([sheet], [{"x": 100, "y": 144}], [])
	for _k in 1800:
		yard.step(SimInput.neutral())
	_eq(yard.delvers[0].piece_wear(yard.delvers[0].worn.filter(func(p: Dictionary) -> bool: return p["slot"] == "body")[0]), 300,
			"nothing wears in the training yard")
	_eq([Budget.fade_pct(220, 540), Budget.fade_pct(124, 540), Budget.fade_pct(0, 540)], [100, 90, 0],
			"worked: a tier-3 body at 220 of 540 has no fade, at 124 it fades to 90%, at 0 it is broken")
	var t3 := _packed("vanguard_b1", [{"id": "body", "count": 1, "slot": "body", "pattern": "mail", "tier": 3, "wear": 124}])
	var plain := Delver.from_sheet(0, _packed("vanguard_b1", []))
	var faded := Delver.from_sheet(0, t3)
	_eq(faded.stat("BON") - plain.stat("BON"), 2, "BON +3 counts 3 x 90 / 100 = 2")
	var lode := _packed("vanguard_b1", [{"id": "lodestone_charm", "count": 1, "slot": "trinket1", "wear": 90}])
	_eq(int(Delver.from_sheet(0, lode).relic_def("draw_in")["reach"]), 64 * 80 / 100, "a relic's primary number fades the same way")
	var ring := _relic_arena("rimeseal_ring")
	ring.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1) + SimInput.neutral())
	_eq(ring.delvers[0].charges(), 0, "(no reprieve relic: no charges)")
	var bell := Sim.create(_bell_config([_packed("vanguard_b1", [{"id": "rimeseal_ring", "count": 1, "slot": "trinket1", "button": 1},
			{"id": "warders_vambrace", "count": 1, "slot": "hands", "button": 2}])], 0))
	_check(bell == null, "(two relics are refused in band I: each is tested alone)")
	var one := Sim.create(_bell_config([_packed("vanguard_b1", [{"id": "rimeseal_ring", "count": 1, "slot": "trinket1", "button": 1}])], 0))
	one.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1))
	_eq(int(one.delvers[0].wears[2]), 79, "an activation costs the Rimeseal Ring 1 of its 80 uses")
	var two := Sim.create(_bell_config([_packed("vanguard_b1", [{"id": "warders_vambrace", "count": 1, "slot": "hands", "button": 1}])], 0))
	two.step(SimInput.pack(0, 0, 0, SimInput.ITEM_1))
	_eq(int(two.delvers[0].wears[2]), 710, "and the Vambrace, a relic with a life, 10 of its 720 minutes")


## Remains (Ghosts and Remains, the in-party part): a death leaves the purse, the carried items and
## the goods where the delver fell; a mate takes one thing per 60 ticks of Interact held still within
## 24 px (the purse at 80%, then the items, then the goods), broken by damage; C11 lists the dead's
## relic with its carrier, the slot it was taken from and its wear.
func _test_remains() -> void:
	var dead := _packed("striker_b1", [{"id": "rimeseal_ring", "count": 1, "slot": "trinket1", "asset": "RingAsset", "wear": 50},
			{"id": "bandage", "count": 2}])
	var sim := Sim.create(_bell_config([_bare("vanguard_b1"), dead], 0))
	var ring: ItemDrop = sim.items[0]
	_check(sim.items.size() == 1 and ring.item == "rimeseal_ring" and ring.from == 1 and ring.index == 2 and ring.holder == 1 \
			and sim.monsters.all(func(m: Monster) -> bool: return m.id > ring.id), "a carried-in relic takes the first entity id")
	sim.monsters.clear()
	var d := sim.delvers[1]
	d.shards = 1000
	d.shard_grams = 500
	sim.events.clear()
	sim._lose_hp(d, d.hp + 50, -1, "test", false)
	var left := _of(sim.events, "remains")
	_check(not d.alive() and left.size() == 1 and int(left[0]["slot"]) == 1, "a death leaves remains where the delver fell")
	_eq([sim.remains[0].shards, sim.remains[0].goods, ring.holder, ring.remains], [1000, [{"id": "bandage", "count": 2}], -1, sim.remains[0].id],
			"holding the purse, the goods and the ring")
	var res := sim.result()
	_eq([int(res["items"][0]["holder"]), int(res["delvers"][1]["shards"]), res["delvers"][1]["goods"]], [-1, 0, []], "C11: -1 in remains; the dead carry nothing out")
	var mate := sim.delvers[0]
	mate.x = d.x + (10 << 16)
	mate.y = d.y
	var hold := func(ticks: int) -> Array:
		var seen: Array = []
		for _k in ticks:
			sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0) + SimInput.neutral())
			seen.append_array(sim.events)
		return seen
	hold.call(30)
	sim._lose_hp(mate, 1, -1, "test", false)
	_eq(mate.take_ticks, 0, "damage breaks a take")
	var took := _of(hold.call(60), "take")
	_check(took.size() == 1 and int(took[0]["shards"]) == 800 and mate.shards == 800 and mate.shard_grams == 400, "the purse first: 80% to the taker")
	took = _of(hold.call(60), "take")
	_check(took.size() == 1 and String(took[0]["item"]) == "rimeseal_ring" and ring.holder == 0 and ring.taken == 1, "then the ring")
	took = _of(hold.call(60), "take")
	_check(took.size() == 1 and String(took[0]["item"]) == "bandage" and mate.held_count("bandage") == 2, "then the goods, a stack a take")
	for _k in 3:
		hold.call(60)
	_eq(sim.remains_view().size(), 1, "the remains stay, empty")
	_check(sim._remains_beside(mate) == null, "with nothing left to take")
	res = sim.result()
	_eq(res["items"], [{"id": "rimeseal_ring", "asset": "RingAsset", "from": 1, "index": 2, "holder": 0, "taken": 1, "wear": 50, "wearSpent": 0}],
			"C11: the dead's relic, carried out by its mate, from slot 1, index 2, taken from 1, its wear as it fell")
	_eq(res["delvers"][0]["goods"], [{"id": "bandage", "count": 2}, {"id": "ration", "count": 2}],
			"the living carry out their goods by ascending id, the dead's among them (the torch was lit by the last holds)")


## Essence phials (Essence Deletion and Exchange): the button's press bottles an orb within 24 px
## over a 30-tick still channel, spending an empty phial and stopping the orb's timer; the filled
## phial is a find in C11 with its essence and colour; opened anywhere, the orb returns at the opener
## with a fresh 1,800 ticks and the phial is not carried out; a first-lesson orb is bottled only by its
## owner; a filled phial in remains is taken like any item.
func _test_phials() -> void:
	var sim := Sim.create(_bell_config([_packed("vanguard_b1", [{"id": "phial", "count": 2}]), _packed("striker_b1", [])], 0))
	sim.monsters.clear()
	var d := sim.delvers[0]
	d.buttons[0] = "phial"
	sim.delvers[1].x = d.x - (200 << 16)       # the mate stands well away from the orbs
	var o := Orb.drop(sim._next_id, "goblin", "green", -1, d.x + (22 << 16), d.y)
	sim._next_id += 1
	o.ticks_left = 500
	sim.orbs.append(o)
	var press := SimInput.pack(0, 0, 0, SimInput.ITEM_1) + SimInput.neutral()
	# A first-lesson orb (an owner's) first: the other slot cannot bottle it.
	o.owner = 1
	sim.step(press)
	_eq([d.using, d.use_orb, _of(sim.events, "use_refused").size()], ["", -1, 1], "a first-lesson orb is bottled only by its owner")
	o.owner = -1
	sim.step(SimInput.neutral_row(2))
	sim.step(press)
	_eq([d.using, d.use_orb], ["phial", o.id], "a press with an orb in reach starts the 30-tick bottling")
	sim.step(SimInput.pack(9, 0, 0, 0) + SimInput.neutral())
	_eq(d.using, "", "moving breaks it")
	d.x = o.x - (22 << 16)
	d.y = o.y
	var seen: Array = []
	sim.step(press)
	for _k in 30:
		sim.step(SimInput.neutral_row(2))
		seen.append_array(sim.events)
	var fill := _of(seen, "phial")
	_check(fill.size() == 1 and String(fill[0]["what"]) == "fill" and String(fill[0]["essence"]) == "goblin", "30 ticks bottle the orb")
	_check(not sim.orbs.has(o) and d.held_count("phial") == 1, "the orb is gone from the ground and an empty phial spent")
	var phial: ItemDrop = sim.items.filter(func(it: ItemDrop) -> bool: return not it.essence.is_empty())[0]
	_eq(sim.result()["items"], [{"id": "phial", "essence": "goblin", "colour": "green", "asset": null, "from": -1, "index": -1, "holder": 0, "taken": -1}],
			"C11: the filled phial is a find with its essence and colour (it never wears)")
	_eq(d.found_grams, 200, "and weighs its 200 g as an item")
	# Opened anywhere: a fresh orb, the opener's; the phial is not carried out. (With no free slot
	# here, so the orb stays to be seen; a delver who can absorb it holds Interact on it.)
	var level := d.level
	d.level = 0
	sim.step(SimInput.neutral_row(2))
	sim.step(press)
	var opened := _of(sim.events, "phial")
	_check(opened.size() == 1 and String(opened[0]["what"]) == "open" and phial.spent, "with no orb in reach the press opens the filled phial")
	var back: Array = sim.orbs.filter(func(k: Orb) -> bool: return k.essence == "goblin")
	_check(back.size() == 1 and (back[0] as Orb).owner == 0 and (back[0] as Orb).ticks_left >= Orb.LIFETIME - 1, "its orb returns with a fresh 1,800 ticks, the opener's")
	_eq([sim.result()["items"], d.found_grams], [[], 0], "an opened phial is not carried out")
	d.level = level
	_hold(sim, 0, Orb.HOLD_TICKS)
	_check(d.absorbed.any(func(e: Dictionary) -> bool: return String(e["id"]) == "goblin"), "and the opener absorbs it with the hold")
	# A carried-in filled phial, and one in remains.
	var carrier := _packed("striker_b1", [{"id": "phial", "count": 1, "essence": "razorhound", "colour": "red", "asset": "PhialAsset"}])
	_eq(Sheet.check(carrier), "", "a sheet carries a filled phial with its essence and colour")
	var run := Sim.create(_bell_config([_bare("vanguard_b1"), carrier], 0))
	run.monsters.clear()
	var c: ItemDrop = run.items[0]
	_check(c.item == "phial" and c.essence == "razorhound" and c.from == 1 and c.asset == "PhialAsset", "a carried-in filled phial is an item")
	_eq(run.delvers[1].held_count("phial"), 0, "and not an empty stack")
	run._lose_hp(run.delvers[1], 9999, -1, "test", false)
	_eq([c.holder, c.remains >= 0, int(run.result()["items"][0]["holder"])], [-1, true, -1], "a filled phial in remains: -1, never minted")
	var mate := run.delvers[0]
	mate.x = run.delvers[1].x + (10 << 16)
	mate.y = run.delvers[1].y
	for _k in 120:
		run.step(SimInput.pack(0, 0, SimInput.INTERACT, 0) + SimInput.neutral())
	_eq([c.holder, c.taken], [0, 1], "a mate takes it from the remains")
	mate.buttons[1] = "phial"
	mate.pack.append({"id": "phial", "count": 0})
	run.step(SimInput.neutral() + SimInput.neutral())
	run.step(SimInput.pack(0, 0, 0, SimInput.ITEM_2) + SimInput.neutral())
	_check(c.spent and (run.orbs.any(func(k: Orb) -> bool: return k.essence == "razorhound" and k.owner == 0)
			or mate.absorbed.any(func(e: Dictionary) -> bool: return String(e["id"]) == "razorhound")), "and may open it (the orb the opener's, absorbed at once if it can be)")


## Reaction history (net's T-064): one signed number per heavy telegraph that had the delver in its
## shape and that it rolled for, the roll's start tick minus the land tick; a rolling pilot against
## a goblin's Lunging Stab shows negative ones (rolled before it landed). resim writes them.
func _test_reactions() -> void:
	var sim := _arena_sheets([_bare("striker_b1")], [{"x": 100, "y": 144}], [{"kind": "goblin", "x": 150, "y": 144, "role": "normal"}])
	var r := Reactions.new(1)
	for _k in 900:
		if sim.is_over():
			break
		sim.delvers[0].hp = sim.delvers[0].max_hp
		sim.step(Pilot.record(sim, 0))
		r.observe(sim)
	var got: Array = r.out[0]
	_check(not got.is_empty() and got.all(func(v: int) -> bool: return v <= 0 and v >= -Pilot.DODGE_LEAD - 2),
			"a pilot that rolls just before a heavy lands shows small negative reactions (%s)" % str(got))
	var cone := {"shape": "cone", "x": 100 << 16, "y": 100 << 16, "aim": 0, "range": 20, "arc": 21}
	_eq([Reactions.inside(cone, 110 << 16, 100 << 16), Reactions.inside(cone, 90 << 16, 100 << 16)], [true, false], "a cone holds what is ahead of it")


## Summons in the threat table (C1 M3): a summon's damage is threat on its own entry, not its
## owner's; a monster chooses it by the threat rule (ties to the delvers); its attacks then strike it;
## its death removes its entry; wardens skip summons.
func _test_summon_targets() -> void:
	var sim := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 144}], [{"kind": "goblin", "x": 260, "y": 144, "role": "normal"}, _dummy(400, 60, "warden")])
	var d := sim.delvers[0]
	var gob: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "goblin")[0]
	var boss: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	sim._raise(d, {"count": 1, "hp": 400, "ticks": 3000, "every": 30, "damage": 4, "speed": 0, "reach": 400, "kind_id": "raised_ghoul"})
	var z: Dictionary = sim.summons[0]
	z["x"] = gob.x - (20 << 16)
	z["y"] = gob.y
	d.last_target = gob.id
	for _k in 31:
		sim.step(SimInput.neutral())
	var id := int(z["id"])
	_check(int(gob.summon_threat.get(id, 0)) > 0 and gob.threat[0] == 0, "a summon's damage is threat on its own entry, not its owner's")
	gob.summon_threat[id] = 50
	gob.threat[0] = 50
	_eq([Ai.rechoose(sim, gob), gob.target_summon], [0, -1], "on a tie the delver is chosen")
	gob.summon_threat[id] = 500
	gob.target = Ai.rechoose(sim, gob)
	_eq(gob.target_summon, id, "with more threat than every delver, the summon is chosen")
	var hp := int(z["hp"])
	for _k in 120:
		sim.step(SimInput.neutral())
		d.hp = d.max_hp
	_check(int(z["hp"]) < hp and gob.target_summon == id, "the goblin fights the summon and its attacks strike it")
	boss.summon_threat[id] = 9999
	boss.table |= 1
	boss.threat[0] = 1
	_eq([Ai.rechoose(sim, boss), boss.target_summon], [0, -1], "a warden skips summons")
	z["hp"] = 0
	sim.step(SimInput.neutral())
	_check(not gob.summon_threat.has(id) and gob.target_summon == -1, "its death removes its entry and the goblin turns back")


## The Mimic Essence (grade 7, gold): SIX +14, LCK +5, FSP -4 (net 100 bp); Glint pays its holder 30%
## of its own share of every noonshard of a monster that died within 240 px, never in a sealed rift.
## The Mimic drops it at 0.5% per kill. (Its active, Hidden Hold, waits for the store's design.)
func _test_mimic_essence() -> void:
	var e := Content.essence("mimic")
	_eq([int(e["grade"]), e["colours"], e["line"]], [7, ["gold"], {"SIX": 14, "LCK": 5, "FSP": -4}], "grade 7, gold, its line")
	_eq(String(Content.monster("mimic").get("essence", "")), "mimic", "the Mimic drops it")
	var holder := _bare("striker_b1")
	holder["essences"] = [{"slot": 0, "id": "mimic", "colour": "gold", "grade": 7}]
	holder["level"] = 2
	var sim := Sim.create(_bell_config([holder, _bare("vanguard_b1"), _bare("ranger_b1")], 0))
	sim.monsters.clear()
	var gob := Monster.spawn(sim._next_id, "yeti", (sim.delvers[0].x >> 16) + 40, sim.delvers[0].y >> 16, 3, "variant")
	sim._next_id += 1
	sim.monsters.append(gob)
	for d in sim.delvers:
		d.shards = 0
	sim.kill_monster(gob, 1)
	var sh: Shard = sim.shards[0]
	sh.x = sim.delvers[1].x
	sh.y = sim.delvers[1].y
	sim.step(SimInput.neutral_row(3))
	var share := int(_of(sim.events, "shard_pickup")[0]["share"])
	_eq([sim.delvers[0].shards, sim.delvers[1].shards], [share + share * 30 / 100, share], "worked: the holder's own share and 30% of it, the others their share")
	var far := Sim.create(_bell_config([holder, _bare("vanguard_b1")], 0))
	far.monsters.clear()
	var g2 := Monster.spawn(far._next_id, "goblin", (far.delvers[0].x >> 16) + 300, far.delvers[0].y >> 16, 2, "normal")
	far._next_id += 1
	far.monsters.append(g2)
	far.kill_monster(g2, 1)
	_eq((far.shards[0] as Shard).glint, 0, "a death beyond 240 px pays no Glint")


## Hidden Hold (Mimic Essence, gold): a 30-tick channel any hit breaks; an empty Hold takes the
## pack's stacks in pack order up to 8 slots and 10 kg, a full one returns them as carry allows; it
## weighs nothing, goes out with the delver and spills into its remains.
func _test_hidden_hold() -> void:
	var s := _packed("striker_b1", [{"id": "ration", "count": 3}, {"id": "bandage", "count": 2}, {"id": "small_draught", "count": 6}])
	s["essences"] = [{"slot": 0, "id": "mimic", "colour": "gold", "grade": 7}]
	s["level"] = 2
	var sim := Sim.create(_bell_config([s, _bare("vanguard_b1")], 0))
	sim.monsters.clear()
	var d := sim.delvers[0]
	_eq(String(d.bar[0]["active"]["id"]), "hidden_hold", "the gold Mimic Essence binds Hidden Hold")
	var load := d.load_state()
	d.soul100 = d.max_soul * 100
	_press_bar(sim, 0)
	_eq(d.stash_ticks, 30, "the press starts a 30-tick channel")
	sim._lose_hp(d, 1, -1, "test", false)
	_check(d.stash_ticks == 0 and _of(sim.events, "stash").size() == 1, "a hit breaks it")
	d.bar_cd[0] = 0
	d.soul100 = d.max_soul * 100
	sim.step(SimInput.neutral_row(2))
	_press_bar(sim, 0)
	for _k in 30:
		sim.step(SimInput.neutral_row(2))
	_eq(d.stash, [{"id": "ration", "count": 3}, {"id": "bandage", "count": 2}, {"id": "small_draught", "count": 6}],
			"the Hold takes the pack's stacks in order (3 kg + 0.2 kg + 1.8 kg, under 10 kg)")
	_eq([d.held_count("ration"), d.load_state() <= load], [0, true], "they leave the pack and weigh nothing")
	_eq(sim.result()["delvers"][0]["goods"], [{"id": "bandage", "count": 2}, {"id": "ration", "count": 3}, {"id": "small_draught", "count": 6}],
			"what the Hold carries goes out with the delver")
	d.bar_cd[0] = 0
	d.soul100 = d.max_soul * 100
	sim.step(SimInput.neutral_row(2))
	_press_bar(sim, 0)
	for _k in 30:
		sim.step(SimInput.neutral_row(2))
	_eq([d.stash, d.held_count("ration"), d.held_count("small_draught")], [[], 3, 6], "a second channel returns them to the pack")
	d.bar_cd[0] = 0
	d.soul100 = d.max_soul * 100
	sim.step(SimInput.neutral_row(2))
	_press_bar(sim, 0)
	for _k in 30:
		sim.step(SimInput.neutral_row(2))
	sim._lose_hp(d, 9999, -1, "test", false)
	_check(sim.remains[0].goods.any(func(g: Dictionary) -> bool: return String(g["id"]) == "small_draught" and int(g["count"]) == 6) and d.stash.is_empty(),
			"on death the Hold spills into the remains")


## A Bell descent of Floor 1 with a data-only test lord (number 200) woken on the first tick, writ
## or not, standing 60 px east of slot 0.
static func _lord_run(writ: int) -> Sim:
	var monsters := Content.table("monsters")
	monsters["test_lord"] = {"number": 250, "name": "Test Lord", "grade": 6, "family": "giants", "behaviour": "lord", "hp": 2300,
		"light": 22, "heavy": 68, "speed": 0, "radius": 16, "arena": 240, "hold": 40, "pr": 0, "mr": 0, "traits": [],
		"moves": {
			"swipe": {"shape": "cone", "range": 48, "arc": 40, "hit": "light", "telegraph": 15, "target": "nearest", "type": "slashing"},
			"slam": {"shape": "circle", "radius": 48, "ahead": 0, "hit": "heavy", "telegraph": 24, "target": "farthest", "type": "blunt",
				"answer": {"kind": "struck_in_windup", "reeling": 90}},
			"ruin": {"shape": "circle", "radius": 400, "ahead": 0, "hit": "ruin", "telegraph": 36, "target": "nearest", "type": "blunt"}},
		"phases": [{"below_pct": 100, "rotation": [{"do": "swipe", "rest": 40}, {"do": "slam", "rest": 40}]},
			{"below_pct": 50, "rotation": [{"do": "slam", "rest": 30}]}],
		"enrage_book": [{"do": "ruin", "rest": 30}]}
	Content.table("lords")["test_lord"] = {"number": 200, "monster": "test_lord", "name": "Test Lord", "floor": 1, "grade": 6, "interval": 1,
		"phase": 0, "writ": 3000, "enrage": 600, "leash": 300, "tolls": {"slam": 15, "cap": 40},
		"regalia": {"id": "test_regalia", "name": "Test Regalia", "slot": "trinket", "effects": [], "audit": {"offence": 0, "survival": 0}, "life": 600},
		"lordstone": {"id": "lordstone", "floor": 1}}
	var sim := Sim.create(_bell_config([_bare("vanguard_b1"), _bare("striker_b1")], 0))
	monsters["test_lord"]["place"] = {"x": (sim.delvers[0].x >> 16) + 60, "y": sim.delvers[0].y >> 16}
	sim.monsters.clear()
	sim.step(SimInput.neutral_row(2), PackedByteArray([Sim.STAMP_LORD_WAKE, 2, 200, writ]))
	return sim


static func _lord_cleanup() -> void:
	Content.table("monsters").erase("test_lord")
	Content.table("lords").erase("test_lord")


## The floor-lord frame (Floor Lords, C13 M4): waking by stamp on the first tick (resim refuses one off
## the schedule), health on the warden row, fixed rotations with rests, the 40% toll cap, Reeling
## (no action, 150% taken), the 300-tick leash, the enrage book from the first hit, +15 on a first kill,
## and trophies seized without a writ.
func _test_lord_frame() -> void:
	var sim := _lord_run(1)
	var lords := sim.lords()
	_check(lords.size() == 1 and _of(sim.events, "lord_rise").size() == 1 and _of(sim.events, "lord_wake").size() == 1, "the stamp wakes the lord in its place")
	var m: Monster = sim.monsters.filter(func(k: Monster) -> bool: return k.role == "lord")[0]
	_eq(m.max_hp, 2300 * 180 / 100, "health on the warden and lord row, fixed at the rise (two delvers: 180%)")
	var late := Sim.create(_bell_config([_bare("vanguard_b1")], 0))
	late.step(SimInput.neutral())
	late.step(SimInput.neutral(), PackedByteArray([Sim.STAMP_LORD_WAKE, 2, 200, 1]))
	_eq([late.lords().size(), late.ignored_stamps], [0, 1], "a lord_wake after the first tick is ignored")
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	_check(Resim._forged_roll(PackedByteArray([Sim.STAMP_LORD_WAKE, 2, 1, 1]), bs, "p", 5).contains("schedule"), "resim refuses Morrowgrim (every 12 Bells) in Bell 5")
	_eq(Resim._forged_roll(PackedByteArray([Sim.STAMP_LORD_WAKE, 2, 1, 1]), bs, "p", 24), "", "and admits it in Bell 24")
	# The rotation and its rests.
	var started: Array = []
	for _k in 200:
		sim.step(SimInput.neutral_row(2))
		for d in sim.delvers:
			d.hp = d.max_hp
		for e in _of(sim.events, "telegraph_start"):
			started.append([sim.tick, m.l_move])
	_check(started.size() >= 3 and String(started[0][1]) != String(started[1][1]) and String(started[0][1]) == String(started[2][1])
			and ["swipe", "slam"].has(String(started[0][1])) and ["swipe", "slam"].has(String(started[1][1])), "swipe and slam in rotation order")
	_check(int(started[1][0]) - int(started[0][0]) >= 15 + 40, "a rest of at least 30 between patterns")
	# A hit during the slam's telegraph answers it: a 15% toll and Reeling.
	while m.l_move != "slam":
		sim.step(SimInput.neutral_row(2))
		for d in sim.delvers:
			d.hp = d.max_hp
	sim.events.clear()
	var hp := m.hp
	sim._hit_monster(sim.delvers[0], m, 100)
	var tolls := _of(sim.events, "toll")
	_check(tolls.size() == 1 and int(tolls[0]["amount"]) == m.max_hp * 15 / 100 and m.l_reeling == 90 and m.l_move == "", "answered: a toll of 15% and Reeling 90")
	var before := m.hp
	var plain := sim._hit_monster(sim.delvers[0], m, 100)
	_check(before - m.hp == plain and plain > 0, "Reeling takes 150% (the hit's own number)")
	Lord.toll(sim, m, "slam", 0)
	Lord.toll(sim, m, "slam", 0)
	Lord.toll(sim, m, "slam", 0)
	_eq(m.l_tolls, 40, "tolls never pass 40% of maximum health a fight")
	# The leash: nobody inside for 300 ticks restores full health.
	m.l_reeling = 0
	for d in sim.delvers:
		d.x = m.home_x + (400 << 16)
	var left := 0
	for _k in 301:
		sim.step(SimInput.neutral_row(2))
		left += _of(sim.events, "lord_leave").size()
	_eq([m.hp, left], [m.max_hp, 1], "300 ticks with nobody inside: full health")
	# The enrage book from the first hit.
	for d in sim.delvers:
		d.x = m.x - (30 << 16)
		d.y = m.y
	Content.table("lords")["test_lord"]["enrage"] = 100
	m.l_first_hit = sim.tick - 100
	m.l_move = ""
	m.l_rest = 0
	sim.step(SimInput.neutral_row(2))
	_eq(m.l_move, "ruin", "past its enrage the pattern book changes")
	# Rewards: +15 on a first kill within 240 px, trophies minted with a writ.
	sim.events.clear()
	m.l_move = ""
	m.hp = 1
	sim._hit_monster(sim.delvers[0], m, 100)
	var xp := _of(sim.events, "xp").filter(func(e: Dictionary) -> bool: return String(e.get("why", "")) == "lord")
	_eq(xp.size(), 2, "+15 to each delver within 240 px on a first kill")
	var trophies: Array = sim.items.filter(func(it: ItemDrop) -> bool: return it.item == "test_regalia" or it.item == "lordstone")
	_check(trophies.size() == 2 and trophies.all(func(it: ItemDrop) -> bool: return not it.seized), "a writ kill: regalia and lordstone, not seized")
	_eq(sim.result()["lords"], [{"lord": "test_lord", "riseTick": 0, "killTick": sim.tick, "writ": true, "tolls": 40}], "the result's lords")
	var poach := _lord_run(0)
	var pm: Monster = poach.monsters.filter(func(k: Monster) -> bool: return k.role == "lord")[0]
	pm.hp = 1
	poach._hit_monster(poach.delvers[0], pm, 100)
	var seized: Array = (poach.result()["items"] as Array).filter(func(e: Dictionary) -> bool: return e.has("seized"))
	_check(seized.size() == 2 and seized.all(func(e: Dictionary) -> bool: return bool(e["seized"])), "a writless kill: both trophies seized")
	_lord_cleanup()


## A keyed opening (C12 M4): a carried lordstone cut to a rift of this floor, Interact held still 30
## ticks at any rift anchor, opens that rift there at once, past a member's riftBells; it is spent
## (C11: holder -1); the run's keyed openings count from 1 and key the claim; the result's opening
## stays the copy's own draw.
func _test_keyed_opening() -> void:
	var holder := _bare("vanguard_b1")
	holder["items"].append({"id": "lordstone", "count": 1, "rift": "rimehollow", "asset": "StoneAsset"})
	var barred := _bare("striker_b1")
	barred["riftBells"] = {"rimehollow": EXAMPLE_BELL}
	var sim := Sim.create(_bell_config([holder, barred], 0))
	if sim == null:
		_check(false, "a sheet carries a lordstone: %s" % Sim.config_error(_bell_config([holder, barred], 0)))
		return
	var drawn: Variant = sim.result()["opening"]
	var d := sim.delvers[0]
	var a: Dictionary = sim.layout["anchors"][0]
	d.x = int(a["x"]) << 16
	d.y = int(a["y"]) << 16
	sim.monsters.clear()
	var seen: Array = []
	for _k in 30:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0) + SimInput.neutral())
		seen.append_array(sim.events)
	var keyed := _of(seen, "keyed")
	_check(keyed.size() == 1 and int(keyed[0]["opening"]) == 1 and sim.mouth_open and String(sim.opening["rift"]) == "rimehollow",
			"30 ticks at an anchor open the lordstone's rift there, keyed opening 1")
	_eq(sim.result()["opening"], drawn, "the result's opening stays the copy's own draw")
	var stone: Array = (sim.result()["items"] as Array).filter(func(e: Dictionary) -> bool: return String(e["id"]) == "lordstone")
	_check(stone.size() == 1 and int(stone[0]["holder"]) == -1 and String(stone[0]["asset"]) == "StoneAsset", "the lordstone is spent: C11 holder -1")
	_channel(sim)
	_eq([sim.rift_now, int(sim.rift_runs[0]["opening"]), sim.rift_runs[0]["keyed"]], [1, 1, "lordstone"], "the barred member goes in too: a keyed opening ignores riftBells")
	var w: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	sim.kill_monster(w, 0)
	var claim := _of(_run_events(sim, 1), "claim")
	_check(claim.size() == 1 and int(claim[0]["opening"]) == 1, "its claim names opening 1")
	_eq(sim.result()["rifts"][0]["keyed"], "lordstone", "and rifts[] says keyed")
	var other := _bare("vanguard_b1")
	other["items"].append({"id": "lordstone", "count": 1, "rift": "training"})
	var s2 := Sim.create(_bell_config([other], 0))
	s2.delvers[0].x = int(a["x"]) << 16
	s2.delvers[0].y = int(a["y"]) << 16
	s2.monsters.clear()
	for _k in 31:
		s2.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_eq(s2.keyed, 0, "a lordstone cut to another floor's rift opens nothing")


## The rift sheet (Rift Rules, C7 M4): the Rimehollow is one sheet (its braziers a devices.json kind,
## its rule arena_seal), the Floor-1 rifts 3 to 6 are drafts that never open and refuse a run, and a
## sheet that breaks each limit is named for it.
func _test_rift_sheet() -> void:
	var rifts := Content.table("rifts")
	var rime: Dictionary = rifts["rimehollow"]
	_eq(RiftSheet.check(rime), ["2 or 3 room monster types"] as Array[String],
			"the Rimehollow keeps every limit but one: its Rimefoxes were cut from the slice (the lead's call)")
	_eq([int(rifts["sanguine_bastion"]["number"]), int(rifts["verdigris_shaft"]["number"]), int(rifts["iron_barrow"]["number"]),
			int(rifts["sanguine_bastion_veyran"]["number"])], [3, 4, 5, 6], "the Floor-1 rifts keep their C7 M4 numbers")
	rifts["test_draft"] = {"number": 989, "name": "Draft", "kind": "sealed", "floor": 1, "band": 1, "weight": 0, "offering": 0, "lesson": ""}
	_check(String(Sim.config_error({"seed": _seed(1), "rift": 989, "party": _party(["vanguard_b1"] as Array[String])})).contains("draft"),
			"a run on a draft sheet is refused")
	rifts.erase("test_draft")
	_eq([RiftSheet.check(rifts["sanguine_bastion_veyran"]), Sim.config_error({"seed": _seed(1), "rift": 6, "party": _party(["vanguard_b1"] as Array[String])})],
			[[] as Array[String], ""], "rift 6, the Duke's sealed Bastion, is a full sheet and runs")
	_eq(Sim.create({"seed": _seed(1), "rift": RIME, "party": _party(["vanguard_b1"] as Array[String])}).device("brazier")["burn"], 1800,
			"the brazier's integers come from devices.json")
	var base: Dictionary = rime.duplicate(true)
	base["monsters"] = ["yeti", "razorhound"]
	_eq(RiftSheet.check(base), [] as Array[String], "with two types it is a legal sheet")
	var breaks := {
		"weight is 0 to 10": func(s: Dictionary) -> void: s["weight"] = 11,
		"3 to 5 rooms before the arena": func(s: Dictionary) -> void: (s["map"]["rooms"] as Array).pop_front(),
		"a room's sides are 4 to 40 tiles": func(s: Dictionary) -> void: s["map"]["rooms"][0]["w"] = 3,
		"the arena is 24 to 32 tiles wide and 18 to 24 deep": func(s: Dictionary) -> void: s["map"]["rooms"][3]["w"] = 40,
		"exactly one field effect of fields.json": func(s: Dictionary) -> void: s["fields"] = ["hypothermia", "hypothermia"],
		"at most 3 device kinds": func(s: Dictionary) -> void: s["devices"] = {"brazier": {}, "a": {}, "b": {}, "c": {}},
		"exactly one special rule of the sim's library": func(s: Dictionary) -> void: s["rule"] = "none",
		"room monsters from at most 2 families": func(s: Dictionary) -> void: s["monsters"] = ["yeti", "goblin", "ghoul"],
		"room monsters' solo health over 25% of the warden's": func(s: Dictionary) -> void: s["map"]["packs"]["den"][0]["count"] = 6,
		"one warden of the band's grade": func(s: Dictionary) -> void: s["band"] = 2,
		"a variant's chance is 10": func(s: Dictionary) -> void: s["variant"] = {"kind": "yeti", "chance": 50, "tell": "x", "band": 2},
	}
	for why: String in breaks:
		var s: Dictionary = base.duplicate(true)
		(breaks[why] as Callable).call(s)
		_check(RiftSheet.check(s).has(why), "refused: " + why)


## Holds Interact still at the Stele with slot 0 for `ticks` ticks.
static func _at_stele(sim: Sim, ticks: int) -> Array:
	var d := sim.delvers[0]
	d.x = int(sim.layout["stele"]["x"]) << 16
	d.y = (int(sim.layout["stele"]["y"]) + 10) << 16
	var seen: Array = []
	for _k in ticks:
		var row := SimInput.pack(0, 0, SimInput.INTERACT, 0)
		for _o in sim.delvers.size() - 1:
			row += SimInput.neutral()
		sim.step(row)
		seen.append_array(sim.events)
	return seen


## The Cartographer's Stele (Hidden Pieces, C12 M4): a Stele monster's grade-8 shard is picked up whole
## as an offering good; an offering carried in and laid at the Stele (30 ticks of Interact) redraws the
## copy's opening 70 to 10 and is spent; refused, and kept, when late, when the run already offered, or
## when the favoured rift's bit is set.
func _test_stele() -> void:
	var eligible := [[3, "sanguine_bastion"], [4, "verdigris_shaft"], [5, "iron_barrow"]]
	_eq(Seeds.stele_pick(1234567, eligible, "iron_barrow"), 2, "worked: W = 90, r = 37, running 10, 20, 90: the Iron Barrow")
	_eq([Seeds.stele_pick(19, eligible, "iron_barrow"), Seeds.stele_pick(20, eligible, "iron_barrow"), Seeds.stele_pick(89, eligible, "iron_barrow")],
			[1, 2, 2], "it opens for any r from 20 to 89: 70 in 90")
	_eq(String(Content.monster("shale_wyrm").get("stele", "")), "iron_barrow", "monsters.json stele names the favoured rift")
	var two := Sim.create(_bell_config_two([_bare("vanguard_b1"), _bare("striker_b1")], 0))
	two.monsters.clear()
	var cat := Monster.spawn(two._next_id, "sabre_cat", (two.delvers[0].x >> 16) + 30, two.delvers[0].y >> 16, 2, "normal")
	two._next_id += 1
	two.monsters.append(cat)
	two.kill_monster(cat, 0)
	var sh: Shard = two.shards[0]
	_eq(sh.offering, "rimehollow", "a Sabre Cat's grade-8 shard favours the Rimehollow")
	sh.x = two.delvers[0].x
	sh.y = two.delvers[0].y
	two.step(SimInput.neutral_row(2))
	_eq([two.delvers[0].held_count("offering_rimehollow"), two.delvers[0].shards, two.delvers[1].shards], [1, 0, 0], "picked up whole as an offering, outside the split")
	_check(two.result()["delvers"][0]["goods"].has({"id": "offering_rimehollow", "count": 1}), "and carried out in goods")
	# Banked and carried in on a later Bell: laid at the Stele before the quake.
	var carrier := _bare("vanguard_b1")
	carrier["items"].append({"id": "offering_rimehollow", "count": 2})
	var sim := Sim.create(_bell_config([carrier], 0))
	sim.monsters.clear()
	var quake := int(sim.opening["quake"])
	var seen := _at_stele(sim, 30)
	var laid := _of(seen, "stele")
	var want := Seeds.offering_opening(sim.seed, Content.floor_by_number(1), 0, "rimehollow")
	_check(laid.size() == 1 and String(laid[0]["rift"]) == String(want["rift"]) and String(sim.opening["rift"]) == String(want["rift"]),
			"30 ticks at the Stele lay the offering: the copy's opening is redrawn by C12 M4 (%s)" % String(want["rift"]))
	_eq([sim.delvers[0].held_count("offering_rimehollow"), int(sim.opening["quake"]), sim.result()["stele"]], [1, quake, {"slot": 0, "tick": 29, "favours": "rimehollow"}],
			"one offering spent, the scheduled quake kept, the result's stele")
	var again := _of(_at_stele(sim, 31), "stele_refused")
	_check(again.size() == 1 and String(again[0]["why"]) == "offered" and sim.delvers[0].held_count("offering_rimehollow") == 1, "a second offering is refused and kept")
	var late := Sim.create(_bell_config([carrier], 7000))
	late.monsters.clear()
	var lr := _of(_at_stele(late, 30), "stele_refused")
	_check(lr.size() == 1 and String(lr[0]["why"]) == "late" and late.delvers[0].held_count("offering_rimehollow") == 2, "after the quake it is refused and kept")
	var cool := Sim.create(_bell_config([carrier], 0, 1 << 1))
	cool.monsters.clear()
	var cr := _of(_at_stele(cool, 30), "stele_refused")
	_check(cr.size() == 1 and String(cr[0]["why"]) == "cooldown", "with the favoured rift's bit set it is refused")


## The Forsworn Curse (Rift - Sanguine Bastion): a stack per monster hit taken, blocked too, to 15;
## 90, 80, 70% damage dealt at 5, 10, 15; a font removes 5, once per delver; leaving with 15 keeps
## the Forsworn Mark (STR -3, BON -3), reported in C11 marks; a sheet's marks apply their packet.
func _test_forsworn() -> void:
	var rifts := Content.table("rifts")
	rifts["test_forsworn"] = {"number": 903, "name": "Test", "kind": "sealed", "floor": 1, "band": 1, "time_limit": 100000,
		"arena": {"w": 480, "h": 288}, "starts": [{"x": 100, "y": 144}], "fields": ["forsworn"],
		"monsters": [{"kind": "training_dummy", "x": 400, "y": 144, "role": "warden"}, {"kind": "goblin", "x": 200, "y": 144, "role": "normal"}]}
	var sim := Sim.create({"seed": _seed(40), "rift": 903, "party": _party(["vanguard_b1"] as Array[String])})
	rifts.erase("test_forsworn")
	sim.rift = sim.rift.duplicate(true)
	sim.rift["map"] = {"devices": [{"id": "well", "kind": "font", "x": 6, "y": 9}]}
	var d := sim.delvers[0]
	var gob: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "goblin")[0]
	var dummy: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	var clean := sim._hit_monster(d, dummy, 100)
	for _k in 4:
		sim.hurt_delver(d, 1, gob, "slashing", "light")
		d.hp = d.max_hp
	_eq([d.forsworn, sim.curse_stage(d)], [4, 0], "four hits: 4 stacks, still clean")
	d.guarding = true
	d.aim = Geo.heading(d.x, d.y, gob.x, gob.y)
	sim.hurt_delver(d, 1, gob, "slashing", "light")
	d.guarding = false
	_eq([d.forsworn, sim.curse_stage(d)], [5, 1], "a blocked hit counts too: Marked at 5")
	_eq(sim._hit_monster(d, dummy, 100), clean * 90 / 100, "Marked: 90% of the damage dealt")
	sim._lose_hp(d, 3, -1, "poison", true)
	_eq(d.forsworn, 5, "damage over time adds none")
	d.x = (6 * Grid.TILE + 8) << 16
	d.y = (9 * Grid.TILE + 8) << 16
	sim.monsters.clear()
	for _k in 30:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_eq(d.forsworn, 0, "30 ticks at the font: 5 stacks off")
	d.forsworn = 3
	for _k in 31:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_eq(d.forsworn, 3, "each font serves each delver once")
	var str_before := d.stat("STR")
	var bon_before := d.stat("BON")
	d.forsworn = 15
	sim._forsworn_leave(d)
	_eq([d.marks_run, d.stat("STR"), d.stat("BON"), d.forsworn], [["forsworn"], str_before - 3, bon_before - 3, 0],
			"leaving with 15 keeps the Forsworn Mark: STR -3, BON -3")
	_eq(sim.result()["delvers"][0]["marks"], ["forsworn"], "C11 marks names it")
	var marked := _bare("vanguard_b1")
	marked["marks"] = ["forsworn"]
	_eq(Sheet.check(marked), "", "a sheet may hold marks")
	_eq(Delver.from_sheet(0, marked).stat("STR"), Delver.from_sheet(0, _bare("vanguard_b1")).stat("STR") - 3, "and plays with the packet")
	marked["marks"] = ["nonsense"]
	_check(not Sheet.check(marked).is_empty(), "an unknown mark is refused")


## Sanguine Bastion's monsters (Family - Constructs, Family - Undead): the Hollow Mail's Rewind (once,
## back to its health 300 ticks before, a quarter of its maximum at most), the Charnel Golem's acid on
## melee attackers, the Ossuary Knight's three orders; and their essences' skills.
func _test_keep_monsters() -> void:
	var sim := _arena_sheets([_bare("vanguard_b1")], [{"x": 100, "y": 144}], [{"kind": "hollow_mail", "x": 130, "y": 144, "role": "normal"},
			{"kind": "charnel_golem", "x": 160, "y": 100, "role": "normal"}])
	var d := sim.delvers[0]
	var mail: Monster = sim.monsters.filter(func(k: Monster) -> bool: return k.kind == "hollow_mail")[0]
	var golem: Monster = sim.monsters.filter(func(k: Monster) -> bool: return k.kind == "charnel_golem")[0]
	_eq([mail.max_hp, int(mail.def["pr"]), mail.affinity("blunt"), mail.affinity("slashing")], [110, 50, 150, 50], "Hollow Mail: 110 HP, PR 50, blunt 150, slashing 50")
	mail.hp_log = [80]
	mail.hp = 31
	sim._hit_monster(d, mail, 10)
	_check(mail.rewound and _of(sim.events, "health_rewind").size() == 1, "worked: under 33, it rewinds once")
	mail.rewound = false
	mail.hp_log = [80]
	mail.hp = 30
	sim._after_monster_hit(d, mail, 1, true)
	_eq(mail.hp, 30 + 110 / 4, "worked: from 30 toward 80, gaining at most 110 / 4 = 27: 57")
	d.hp = d.max_hp
	var hp := d.hp
	sim._hit_monster(d, golem, 10)
	_eq(hp - d.hp, 3, "a melee hit on the Charnel Golem costs the striker 3 fixed")
	hp = d.hp
	sim._hit_monster(d, golem, 10)
	_eq(hp - d.hp, 0, "once per 60 ticks")
	var knights: Array = []
	for k in 12:
		var r: Dictionary = (Content.table("rifts")["rimehollow"] as Dictionary).duplicate(true)
		r["map"]["packs"] = {"hall": [{"kind": "ossuary_knight", "count": 1}], "den": []}
		Content.table("rifts")["test_keep"] = r
		r["number"] = 904
		var ks := Sim.create({"seed": _seed(50 + k), "rift": 904, "party": _party(["vanguard_b1"] as Array[String])})
		Content.table("rifts").erase("test_keep")
		for m in ks.monsters:
			if m.kind == "ossuary_knight":
				knights.append(m.order)
	_check(knights.has("red") and knights.has("white") and knights.has("grey"), "Ossuary Knights come in three orders, seeded (%s)" % str(knights))
	# The essences' skills.
	var s := _bare("vanguard_b1")
	s["essences"] = [{"slot": 0, "id": "ossuary_knight", "colour": "grey", "grade": 7}]
	s["level"] = 2
	var arena := _arena_sheets([s], [{"x": 100, "y": 144}], [{"kind": "goblin", "x": 115, "y": 144, "role": "normal"}])
	var w := arena.delvers[0]
	_eq(String(w.bar[0]["active"]["id"]), "bone_ward", "the grey Ossuary Knight Essence binds Bone Ward")
	var g: Monster = arena.monsters[0]
	w.hp = w.max_hp
	hp = w.hp
	arena.hurt_delver(w, 100, g, "slashing", "light")
	var full := hp - w.hp
	w.hp = w.max_hp
	_press_bar(arena, 0)
	hp = w.hp
	arena.hurt_delver(w, 100, g, "slashing", "light")
	_eq(hp - w.hp, full * 70 / 100, "Bone Ward: the next hit loses 30%")
	w.hp = w.max_hp
	hp = w.hp
	arena.hurt_delver(w, 100, g, "slashing", "light")
	_eq(hp - w.hp, full, "and then it ends")
	_eq(Budget.audit(s, 1), "", "every new essence nets its grade's budget")
	for id: String in ["hollow_mail", "charnel_golem", "ossuary_knight"]:
		var t := _bare("vanguard_b1")
		t["essences"] = [{"slot": 0, "id": id, "colour": String(Content.essence(id)["colours"][0]), "grade": int(Content.essence(id)["grade"])}]
		t["level"] = 2
		_eq(Budget.audit(t, 1), "", id + " essence passes the audit")


## A solo Sanguine Bastion with the delver in the great hall and the keep's rooms empty; Halrec's
## clock starts at its first tick there.
static func _halrec_hall(seed_tag: int) -> Sim:
	var sim := Sim.create({"seed": _seed(seed_tag), "rift": 3, "party": _party(["vanguard_b1"] as Array[String])})
	for m in sim.monsters.duplicate():
		if m.role != "warden":
			sim.monsters.erase(m)
	var d := sim.delvers[0]
	d.x = (32 + 224) << 16
	d.y = (16 + 260) << 16
	return sim


## Steps until Halrec's clock reads `clock` (keeping the delver alive and unseen by his blades).
static func _halrec_until(sim: Sim, w: Monster, clock: int, phase: int = 0) -> Array:
	var seen: Array = []
	while not (w.w_phase == phase and w.w_clock == clock) and sim.tick < 20000:
		sim.delvers[0].hp = sim.delvers[0].max_hp
		sim.step(SimInput.neutral())
		seen.append_array(sim.events)
	return seen


## Ser Halrec (Boss - Ser Halrec the Forsworn): his phase-1 rotation by tick, the Oath of Ruin's
## break window (a rear heavy 2 points, a front heavy 1, a warden interrupt 2), the three dark hits
## and three stacks of a failure, the Lunge's line that follows its mark, and the Shackle Ring.
func _test_halrec() -> void:
	var sheet: Dictionary = Content.table("rifts")["sanguine_bastion"]
	_eq(RiftSheet.check(sheet), [] as Array[String], "Sanguine Bastion keeps every limit of the rift sheet")
	var sim := _halrec_hall(70)
	var w: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	_eq([w.kind, w.max_hp, w.traits.has("undead_core"), w.affinity("blunt"), w.affinity("holy")], ["ser_halrec", 3300, false, 150, 150],
			"grade 8, 3,300 solo, the undead row with no core")
	var seen := _halrec_until(sim, w, 449)
	var starts: Array = []
	for e: Dictionary in _of(seen, "telegraph_start"):
		starts.append(String(e["attack"]))
	_eq(starts.slice(0, 3), ["oathblade_cut", "perjury_lunge", "oath_1"], "phase 1: Cut at 30, Lunge at 90, the Oath at 180")
	_check(_of(seen, "hit").filter(func(e: Dictionary) -> bool: return String(e.get("class", "")) == "oath").size() == 3 and sim.delvers[0].forsworn >= 3,
			"an unbroken Oath: three hits of 16 dark and a stack each")
	var failed := _of(seen, "break")
	_eq(failed.size(), 1, "a failed Oath sends its break event")
	if failed.size() == 1:
		_eq([int(failed[0]["points"]), int(failed[0]["needed"]), bool(failed[0]["broken"]), int(failed[0]["monster"])], [0, 2, false, w.id],
				"break: 0 points of the 2 needed, not broken")
	# A rear heavy in the window breaks it: 2 points, phase 1 needs 2.
	sim = _halrec_hall(71)
	w = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	_halrec_until(sim, w, 180 + 30 + 60)
	var d := sim.delvers[0]
	d.x = w.x
	d.y = w.y + (24 << 16)
	_eq(Geo.angle_diff((w.aim + 128) & 0xFF, Geo.heading(w.x, w.y, d.x, d.y)) <= 32, true, "(the breaker stands south, at his back)")
	sim.events.clear()
	sim._hit_monster(d, w, 150, true)
	_check(w.w_broken and _of(sim.events, "break").size() == 1, "a heavy from his rear 90 degrees on channel tick 60: 2 points, Broken")
	var won: Dictionary = _of(sim.events, "break")[0] if not _of(sim.events, "break").is_empty() else {}
	_eq([int(won.get("points", -1)), int(won.get("needed", -1)), bool(won.get("broken", false))], [2, 2, true], "break: 2 of 2 needed, broken")
	var after := _halrec_until(sim, w, 389)
	_eq(_of(after, "break").size(), 0, "a broken Oath sends no failure")
	_eq(_of(after, "hit").filter(func(e: Dictionary) -> bool: return String(e.get("class", "")) == "oath").size(), 0, "a broken Oath strikes no one")
	# A front heavy scores 1: not enough.
	sim = _halrec_hall(72)
	w = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	_halrec_until(sim, w, 180 + 30 + 60)
	d = sim.delvers[0]
	d.x = w.x
	d.y = w.y - (24 << 16)
	sim._hit_monster(d, w, 150, true)
	_eq([w.w_points, w.w_broken], [1, false], "a heavy from his front scores 1")
	sim._hit_monster(d, w, 100, false)
	_eq(w.w_points, 1, "a light hit scores none")
	_check(Warden.interrupt(sim, w) and w.w_broken, "a warden interrupt (Winter Howl) is 2: Broken")
	# Before the window a heavy scores nothing.
	sim = _halrec_hall(73)
	w = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	_halrec_until(sim, w, 180 + 30 + 59)
	d = sim.delvers[0]
	d.x = w.x
	d.y = w.y + (24 << 16)
	sim._hit_monster(d, w, 150, true)
	_eq(w.w_points, 0, "channel tick 59 is before phase 1's window (60 to 89)")
	# The Lunge's line follows its mark until 12 ticks before the dash.
	sim = _halrec_hall(74)
	w = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	_halrec_until(sim, w, 91)
	d = sim.delvers[0]
	var aim0 := w.aim
	d.x += 60 << 16
	_halrec_until(sim, w, 92)
	_check(w.aim != aim0, "the Lunge's line follows its mark")
	_halrec_until(sim, w, 90 + 30 - 12 + 1)
	var locked := w.aim
	d.x -= 120 << 16
	_halrec_until(sim, w, 90 + 30 - 12 + 2)
	_eq(w.aim, locked, "12 ticks before the dash it locks")
	# The Shackle Ring strikes 40 to 104 px round him (phase 2).
	var ring: Dictionary = w.def["moves"]["shackle_ring"]
	_eq([int(ring["inner"]), int(ring["outer"]), int(ring["telegraph"]), int(w.def["roar"]["ticks"])], [43, 107, 24, 45],
			"the Ring: 40 to 104 px from his old body, 43 to 107 from his new radius 19; 24 ticks; a 45-tick kneel between phases")


## Grusk the Unthawed (Boss - Grusk the Unthawed): the Rimehollow's variant on a draw below 10 when it
## opens on a Bell (never sealed); Rimeblood heals 1% every 60 ticks unless he is Thawing (within 64 px
## of a burning brazier, or fire in the last 150 ticks), never above his phase's top; Smother leaves its
## brazier spent; and the Rimefox and Troll essences in the audit.
func _test_grusk() -> void:
	var v: Dictionary = Content.table("rifts")["rimehollow"]["variant"]
	_eq([String(v["kind"]), int(v["chance"])], ["grusk", 10], "the Rimehollow's variant is Grusk at 10 in 100")
	v["chance"] = 100
	var sim := Sim.create(_bell_config([_bare("vanguard_b1"), _bare("striker_b1")], 7000))
	sim.step(SimInput.neutral_row(2))
	_channel(sim)
	v["chance"] = 10
	var w: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	_eq([w.kind, w.max_hp, w.affinity("fire"), w.affinity("cold"), w.affinity("slashing")], ["grusk", 3300 * 180 / 100, 150, 50, 100], "drawn, Grusk holds the hall")
	_check(not w.w_started, "frozen in the ice until the seal")
	var pool := Sim.create({"seed": _seed(5), "rift": RIME, "party": _party(["vanguard_b1"] as Array[String])})
	_check(pool.monsters.any(func(m: Monster) -> bool: return m.kind == "hoarfang"), "a sealed rift never draws the variant")
	w.w_started = true
	w.hp = w.max_hp - 500
	for z in sim.braziers:
		z.state = Brazier.UNLIT
	sim.tick = 6000
	var hp := w.hp
	Warden._rimeblood(sim, w)
	_eq(w.hp - hp, w.max_hp / 100, "cold, Rimeblood regains 1% of his maximum")
	sim.tick += 60
	w.fire_at = sim.tick - 10
	hp = w.hp
	sim.events.clear()
	Warden._rimeblood(sim, w)
	_eq(w.hp, hp, "fire in the last 150 ticks: Thawing")
	_eq(_of(sim.events, "boss_state").map(func(e: Dictionary) -> Array: return [String(e["state"]), int(e["ticks"]), int(e["monster"])]),
			[["thawing", 140, w.id]], "boss_state thawing, with the fire's 140 ticks left")
	sim.events.clear()
	Warden._rimeblood(sim, w)
	_eq(_of(sim.events, "boss_state").size(), 0, "told once, not every tick")
	w.fire_at = -100000
	sim.events.clear()
	Warden._rimeblood(sim, w)
	_eq(_of(sim.events, "boss_state").map(func(e: Dictionary) -> String: return String(e["state"])), ["cold"], "the fire spent: boss_state cold")
	hp = w.hp
	var z: Brazier = sim.braziers[0]
	z.light(1800)
	w.x = z.x()
	w.y = z.y()
	sim.tick += 60
	sim.events.clear()
	Warden._rimeblood(sim, w)
	_eq(w.hp, hp, "beside a burning brazier: Thawing")
	_eq(_of(sim.events, "boss_state").map(func(e: Dictionary) -> Array: return [String(e["state"]), int(e["ticks"])]), [["thawing", 0]],
			"thawing by a brazier: 0 ticks, while it burns")
	z.state = Brazier.UNLIT
	w.hp = w.max_hp - 5
	sim.tick += 60
	Warden._rimeblood(sim, w)
	_eq(w.hp, w.max_hp, "never above his phase's top")
	# Smother: the burning brazier nearest him within 96 px goes out and is spent 900 ticks.
	z.light(1800)
	w.x = z.x() + (40 << 16)
	var smother := Warden._move(w, "smother")
	Warden._begin(sim, w, smother)
	_eq(w.l_target, 0, "Smother takes the burning brazier within 96 px")
	Warden._tick_move(sim, w, smother, int(smother["telegraph"]))
	_eq([z.state, z.ticks_left], [Brazier.SPENT, 900], "and leaves it spent for 900 ticks")
	# The essences.
	_eq(String(Content.monster("rimefox")["essence"]), "rimefox", "the Rimefox drops Rimefox Essence")
	var fox := _bare("striker_b1")
	fox["essences"] = [{"slot": 0, "id": "rimefox", "colour": "white", "grade": 7}]
	fox["level"] = 2
	_eq(Budget.audit(fox, 1), "", "Rimefox Essence nets 100 bp")
	_eq(String(Content.monster("grusk")["essence"]), "troll", "Grusk's roll gives a normal Troll Essence")
	_check(not Margin.legal_essences(Margin.band(1)).has("troll"), "a grade-5 Troll Essence rates band II")


## A chief's roll (C13 M4): a warden_roll with rift 32,768 + floor is checked against
## child(bell seed, "chief:<floor>:<party>"), and its relic_pick against the same draws.
func _test_chief_resim() -> void:
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	var d := Seeds.chief_draws(bs, 2, "p")
	var roll := PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 0, 0, 0, d[0], d[1], d[2]])
	roll.encode_u16(2, Seeds.CHIEF_RIFT + 2)
	var pick := PackedByteArray([Sim.STAMP_RELIC_PICK, 6, 0, 0, 0, 0, 0, 0])
	pick.encode_u32(2, Seeds.chief_pick(bs, 2, "p"))
	_eq(Resim._forged_roll(roll + pick, bs, "p"), "", "a chief's roll and pick from chief:<floor>:<party> pass")
	var bad := roll.duplicate()
	bad[5] = (d[0] + 1) % 100
	_check(Resim._forged_roll(bad, bs, "p").contains("warden_roll"), "a forged chief roll is refused")
	_eq(Seeds.chief_draws(bs, 2, "p"), [Seeds.child(bs, "chief:2:p").decode_u32(0) % 100, Seeds.child(bs, "chief:2:p").decode_u32(4) % 100,
			Seeds.child(bs, "chief:2:p").decode_u32(8) % 100], "the chief draws are bytes 0-4, 4-8, 8-12 mod 100")
	_eq([int(Content.item("lordstone")["floor"]), String(Content.item("lordstone")["kind"])], [1, "lordstone"], "the lordstone names its floor")


## The Iron Barrow's beasts (Family - Beasts): the Ridge Stalker (an ambusher, Skewer Shot 160 x 8) and
## the Ramhorn (never knocked back, pulled or Pinned); their essences' rules: Ambusher's Edge, Skewer
## Shot through three, Weak Point, Braced, Rooted Stance (a roll ends it).
func _test_barrow_beasts() -> void:
	_eq([int(Content.monster("ridge_stalker")["hp"]), String(Content.monster("ridge_stalker")["opening"]["shape"]), int(Content.monster("ridge_stalker")["opening"]["length"])],
			[110, "line", 160], "the Ridge Stalker: 110 HP, Skewer Shot a 160 px line")
	var sim := _arena_sheets([_bare("ranger_b1")], [{"x": 100, "y": 144}], [{"kind": "ramhorn", "x": 200, "y": 144, "role": "normal"},
			{"kind": "goblin", "x": 260, "y": 144, "role": "normal"}, {"kind": "goblin", "x": 300, "y": 144, "role": "normal"}])
	var ram: Monster = sim.monsters[0]
	_eq(ram.afflict("pin", 150, 0), ["", 0], "the Ramhorn is never Pinned")
	var d := sim.delvers[0]
	# Skewer Shot: the next arrow passes through up to three.
	d.pierce_until = sim.tick + 90
	d.aim = 0
	sim._delver_strike(d)
	var p: Projectile = sim.projectiles[sim.projectiles.size() - 1]
	_eq([p.pierce, p.range_px], [2, 160], "Skewer Shot: through 3, 160 px")
	for _k in 40:
		sim._step_projectiles()
	_check(p.pierced.size() >= 2, "it strikes more than one enemy in line (%d)" % p.pierced.size())
	# Ambusher's Edge and Weak Point.
	var s := _bare("striker_b1")
	s["essences"] = [{"slot": 0, "id": "ridge_stalker", "colour": "yellow", "grade": 8}]
	s["level"] = 2
	var a2 := _arena_sheets([s], [{"x": 100, "y": 144}], [{"kind": "training_dummy", "x": 120, "y": 144, "role": "normal"}])
	var hunter := a2.delvers[0]
	hunter.stats["LCK"] = 0                # no criticals: the comparisons are exact
	hunter.passive = {}                    # and no rear-arc bonus from where it stands
	var dummy: Monster = a2.monsters[0]
	dummy.target = 0
	var plain := a2._hit_monster(hunter, dummy, 100)
	dummy.target = -1
	_eq(a2._hit_monster(hunter, dummy, 100), plain * 125 / 100, "Ambusher's Edge: +25% on an enemy targeting nobody")
	dummy.target = 0
	dummy.weak_until = a2.tick + 150
	_eq(a2._hit_monster(hunter, dummy, 100), plain * 110 / 100, "Weak Point: +10% physical taken")
	# Ramhorn Essence: Rooted Stance and Braced.
	var r := _bare("vanguard_b1")
	r["essences"] = [{"slot": 0, "id": "ramhorn", "colour": "grey", "grade": 7}]
	r["level"] = 2
	var a3 := _arena_sheets([r], [{"x": 100, "y": 144}], [])
	var tank := a3.delvers[0]
	tank.soul100 = tank.max_soul * 100
	_press_bar(a3, 0)
	_check(tank.rooted_ticks > 0, "Rooted Stance holds")
	var x := tank.x
	a3.knock_back(tank, 0, 48)
	_eq(tank.x, x, "no knockback while rooted")
	tank.rooted_ticks = 0
	a3.knock_back(tank, 0, 48)
	_check(tank.x != x, "and knockback again once it ends")
	for id: String in ["ridge_stalker", "ramhorn"]:
		var t := _bare("vanguard_b1")
		t["essences"] = [{"slot": 0, "id": id, "colour": String(Content.essence(id)["colours"][0]), "grade": int(Content.essence(id)["grade"])}]
		t["level"] = 2
		_eq(Budget.audit(t, 1), "", id + " essence nets its grade's budget")


## The Iron Barrow (Rift - The Iron Barrow, Boss - Ferrun the Rivet Saint): its sheet; the pull (48 px
## towards the room's stone after a 30-tick hum, 1% less per WGT to 50%); Ferrun's clock on the hum; the
## Verdict's Exposed and Hallowed; the rites in a Bell copy (C11 rites, a second dose nothing, never in a
## pool attempt) and ERR_RITES at 180 bp.
func _test_iron_barrow() -> void:
	_eq(RiftSheet.check(Content.table("rifts")["iron_barrow"]), [] as Array[String], "the Iron Barrow keeps every limit of the rift sheet")
	var sim := Sim.create({"seed": _seed(80), "rift": 5, "party": _party(["vanguard_b1", "striker_b1"] as Array[String])})
	for m in sim.monsters.duplicate():
		if m.role != "warden":
			sim.monsters.erase(m)
	var d := sim.delvers[0]
	var mate := sim.delvers[1]
	# In the gallery, 60 px west of its stone, at Weight 20 and 50.
	var stone := Sim._device_xy({"x": 16, "y": 48})
	d.x = stone[0] - (60 << 16)
	d.y = stone[1]
	d.stats["WGT"] = 20
	mate.x = stone[0] + (60 << 16)
	mate.y = stone[1] + (32 << 16)
	mate.stats["WGT"] = 50
	sim.tick = 449
	var x0 := d.x
	var m0 := [mate.x, mate.y]
	for _k in 40:
		d.hp = d.max_hp
		mate.hp = mate.max_hp
		sim.step(SimInput.neutral_row(2))
	var slid := Fx.isqrt(Geo.dist2_px(int(m0[0]), int(m0[1]), mate.x, mate.y))
	_eq([(d.x - x0) >> 16, absi(slid - 24) <= 1], [38, true], "worked: WGT 20 slides 48 x 80 / 100 = 38 px; WGT 50 or more, 24 (%d)" % slid)
	# Ferrun's clock is the lodestones'.
	var w: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	sim.seal_tick = sim.tick
	sim.first_in = sim.tick
	Warden.step(sim, w)
	_eq(w.w_clock, sim.rift_clock() % 450, "he joins his 450-tick cycle where the lodestones stand")
	# The Verdict.
	var verdict := Warden._move(w, "anvil_verdict")
	Warden._begin(sim, w, verdict)
	d.x = w.lock_x - (30 << 16)
	d.y = w.lock_y
	d.hp = d.max_hp
	Warden._tick_move(sim, w, verdict, int(verdict["telegraph"]))
	_eq([w.verdict_pct, d.hp < d.max_hp], [150, true], "someone inside takes 52 and he is Exposed: 150% from every type")
	_eq(sim._affine(w, 100, "slashing"), 150, "Exposed: an 100 slashing hit lands as 150")
	d.x = w.lock_x - (200 << 16)
	Warden._begin(sim, w, verdict)
	Warden._tick_move(sim, w, verdict, int(verdict["telegraph"]))
	_eq([w.verdict_pct, sim._affine(w, 100, "blunt")], [50, 50], "nobody inside: Hallowed, 50% from every type (blunt 150 included)")
	# Rites: never in a pool attempt.
	_eq(sim._rite_refused(d, "quicksilver_draught"), "sealed", "the basin is dry in a sealed rift")
	# In a Bell copy reached by a lordstone cut to the Iron Barrow.
	var holder := _bare("vanguard_b1")
	holder["items"].append({"id": "lordstone", "count": 1, "rift": "iron_barrow"})
	var bell := Sim.create(_bell_config([holder], 0))
	bell.monsters.clear()
	var a: Dictionary = bell.layout["anchors"][0]
	bell.delvers[0].x = int(a["x"]) << 16
	bell.delvers[0].y = int(a["y"]) << 16
	for _k in 30:
		bell.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_channel(bell)
	_eq(bell.rift_now, 5, "a lordstone opens the Iron Barrow on the Bell")
	var b := bell.delvers[0]
	var basin := Sim._device_xy({"x": 16, "y": 42})
	b.x = basin[0]
	b.y = basin[1] + (16 << 16)
	bell.monsters.clear()
	var hp := b.hp
	var mr := b.stat("MR")
	var seen: Array = []
	for _k in 45:
		bell.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
		seen.append_array(bell.events)
	_check(_of(seen, "rite").size() == 1 and b.stat("MR") == mr + 3 and hp - b.hp >= 40, "45 ticks at the basin: 40 fixed damage, MR +3")
	_eq(bell.result()["delvers"][0]["rites"], ["quicksilver_draught"], "C11 rites reports it")
	_eq(bell._rite_refused(b, "quicksilver_draught"), "held", "a second dose does nothing")
	_eq(bell._rite_refused(b, "anvil_rite"), "visit", "and the other rite waits for another visit")
	# ERR_RITES at the cap.
	var both := _bare("vanguard_b1")
	both["rites"] = ["quicksilver_draught", "anvil_rite"]
	_eq([Sheet.check(both), Budget.audit(both, 1)], ["", ""], "both rites: 180 bp, at the cap")
	Content.table("rites")["test_rite"] = {"number": 3, "name": "t", "stats": {"MR": 1}, "bp": 30, "where": "x"}
	both["rites"] = ["quicksilver_draught", "anvil_rite", "test_rite"]
	_eq(Budget.audit(both, 1), "ERR_RITES", "over 180 bp: ERR_RITES")
	Content.table("rites").erase("test_rite")


## The Verdigris Shaft (Rift - The Verdigris Shaft, Boss - The Foreman): the dark (96 px round a lit
## lamp, 32 without), a lamp from the rack for each delver with 5,400 ticks of oil, the keg's refill,
## the arena's 10-tick shutter (no light, no oil burnt), Blackdamp's cloud (the lamp out, 600 ticks of
## oil, relit 30 ticks outside), and Firedamp consuming its cycle's clouds.
func _test_verdigris_shaft() -> void:
	_eq(RiftSheet.check(Content.table("rifts")["verdigris_shaft"]), [] as Array[String], "the Verdigris Shaft keeps every limit of the rift sheet")
	var sim := Sim.create({"seed": _seed(90), "rift": 4, "party": _party(["vanguard_b1"] as Array[String])})
	var d := sim.delvers[0]
	_eq([d.lamp_oil, d.lamp_lit(), d.light_px()], [5400, true, 96 + clampi(d.stat("VIS"), 0, Delver.VIS_CAP)], "a lamp from the rack: 5,400 ticks, 96 px")
	_check(not sim.is_lit(d.x + (200 << 16), d.y), "the Shaft is dark beyond the lamps")
	var w: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	_eq([w.kind, w.radius, w.affinity("fire"), w.affinity("earth"), w.traits.has("glimmer")], ["the_foreman", 22, 150, 50, false], "the Foreman: the fey row, no Glimmer")
	for m in sim.monsters.duplicate():
		sim.monsters.erase(m)
	sim.step(SimInput.neutral())
	_eq(d.lamp_oil, 5399, "an open lamp burns a tick of oil a tick")
	# The keg.
	var keg := Sim._device_xy({"x": 17, "y": 45})
	d.x = keg[0]
	d.y = keg[1] + (12 << 16)
	d.lamp_oil = 100
	for _k in 30:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_eq(d.lamp_oil, 5400, "30 ticks at a keg refill it")
	# The shutter, in the lift hall.
	d.x = (12 * Grid.TILE + 60) << 16
	d.y = (1 * Grid.TILE + 200) << 16
	for _k in 10:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_eq([d.lamp_open, d.lamp_lit(), d.light_px()], [false, false, 32 + clampi(d.stat("VIS"), 0, Delver.VIS_CAP)], "10 ticks shutter it: no light")
	var oil := d.lamp_oil
	sim.step(SimInput.neutral())
	_eq(d.lamp_oil, oil, "and no oil burnt")
	for _k in 10:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	_check(d.lamp_open, "10 more open it")
	# Blackdamp: inside a cloud the lamp goes out and loses 600; outside 30 ticks it relights.
	oil = d.lamp_oil
	sim.blackdamp_cloud(d.x, d.y, {"radius": 32, "cloud": 300})
	sim.step(SimInput.neutral())
	_check(not d.lamp_lit() and d.lamp_oil <= oil - 600, "Blackdamp puts the lamp out and costs 600 ticks of oil")
	d.x += 100 << 16
	for _k in 31:
		sim.step(SimInput.neutral())
	_check(d.lamp_lit(), "30 ticks outside every cloud it relights")
	# Firedamp consumes the clouds and lights the hall.
	sim.blackdamp_cloud(d.x - (300 << 16), d.y, {"radius": 32, "cloud": 300})
	var fire := Warden._move(w, "firedamp")
	sim.monsters.append(w)
	Warden._begin(sim, w, fire)
	Warden._tick_move(sim, w, fire, int(fire["telegraph"]))
	_check(sim.clouds.is_empty() and sim.is_lit(d.x + (300 << 16), d.y), "Firedamp consumes its clouds and lights the hall for 60 ticks")


## The open tiles reachable from a tile, as grid keys.
static func _flood(g: Grid, start: Array) -> Dictionary:
	var seen := {g.key(int(start[0]), int(start[1])): true}
	var todo: Array = [start]
	while not todo.is_empty():
		var at: Array = todo.pop_back()
		for step: Array in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx := int(at[0]) + int(step[0])
			var ny := int(at[1]) + int(step[1])
			if not g.blocked(nx, ny) and not seen.has(g.key(nx, ny)):
				seen[g.key(nx, ny)] = true
				todo.append([nx, ny])
	return seen


func _test_shaft_seam() -> void:
	# The side, a layout draw mod 3, and the cache, a second draw mod 4: every side and both caches occur.
	var sides := {}
	var mimics := {}
	var plain_seed := -1
	var mimic_seed := -1
	for t in 40:
		var probe := Sim.create({"seed": _seed(700 + t), "rift": 4, "party": _party(["vanguard_b1"] as Array[String])})
		sides[int(probe.crack["side"])] = true
		mimics[bool(probe.crack["mimic"])] = true
		if bool(probe.crack["mimic"]) and mimic_seed < 0:
			mimic_seed = 700 + t
		if not bool(probe.crack["mimic"]) and plain_seed < 0:
			plain_seed = 700 + t
	_eq([sides.size(), mimics.size()], [3, 2], "the wall is west, north or east by the seed, and the cache is a Mimic on some seeds")
	# Each side: the seam chamber is sealed off from the main path until its wall breaks, and its
	# drift reaches the lift hall.
	for t in 40:
		var each := Sim.create({"seed": _seed(700 + t), "rift": 4, "party": _party(["vanguard_b1"] as Array[String])})
		var k := int(each.crack["side"])
		if not sides.has(k):
			continue
		sides.erase(k)
		var chest := [int(each.crack["cx"]), int(each.crack["cy"])]
		for door in each.doors.size():
			each._set_door(door, String(each.doors[door]["id"]) != "cracked_wall" and String(each.doors[door]["id"]) != "back_door")
		var shut_reach := _flood(each.grid, [25, 45])
		_check(not shut_reach.has(each.grid.key(int(chest[0]), int(chest[1]))), "side %d: the cache is out of reach behind the wall" % k)
		each.crack["damage"] = 60
		for door in each.doors.size():
			if String(each.doors[door]["id"]) == "cracked_wall":
				each._set_door(door, true)
		_check(_flood(each.grid, [25, 45]).has(each.grid.key(int(chest[0]), int(chest[1]))), "side %d: broken, the tunnel reaches the cache" % k)
		for door in each.doors.size():
			each._set_door(door, String(each.doors[door]["id"]) == "back_door")
		_check(not _flood(each.grid, [25, 45]).has(each.grid.key(int(chest[0]), int(chest[1]))), "side %d: the wall whole, the sorting floor cannot reach it" % k)
		_check(_flood(each.grid, [24, 6]).has(each.grid.key(int(chest[0]), int(chest[1]))), "side %d: the drift leads to the hall's back door" % k)
	sides = {0: true, 1: true, 2: true}
	var sim := Sim.create({"seed": _seed(plain_seed), "rift": 4, "party": _party(["vanguard_b1"] as Array[String])})
	var d := sim.delvers[0]
	var cr := sim.crack
	var cache: Array[Chest] = sim.chests.filter(func(c: Chest) -> bool: return c.cache >= 0)
	_eq([cache.size(), cache[0].cache, cache[0].mimic], [1, 600, -1], "solo, the seam chest holds 600 shards (the shard row at 100)")
	for m in sim.monsters.duplicate():
		sim.monsters.erase(m)
	var tx := int(cr["x"]) * Grid.TILE
	var ty := int(cr["y"]) * Grid.TILE
	var wall_tile := [int(cr["x"]), int(cr["y"])]
	_check(sim.grid.blocked(int(wall_tile[0]), int(wall_tile[1])), "the cracked wall is wall")
	# Noticing: 24 px + 2 px per point of Sixth sense, from the room side.
	var dir: Array = [[1, 0], [0, 1], [-1, 0]][int(cr["side"])]
	var r := 24 + 2 * d.stat("SIX")
	var face := sim._crack_nearest((tx + int(cr["w"]) * Grid.TILE / 2) << 16, (ty + int(cr["h"]) * Grid.TILE / 2) << 16)
	var ex := (tx + int(cr["w"]) * Grid.TILE - 1) if int(dir[0]) > 0 else (tx if int(dir[0]) < 0 else face[0] >> 16)
	var ey := (ty + int(cr["h"]) * Grid.TILE - 1) if int(dir[1]) > 0 else face[1] >> 16
	d.x = (ex + int(dir[0]) * (r + 2)) << 16
	d.y = (ey + int(dir[1]) * (r + 2)) << 16
	sim.step(SimInput.neutral())
	_check(not bool(sim.crack["seen"]), "beyond 24 + 2 x SIX px it is not seen")
	d.x = (ex + int(dir[0]) * r) << 16
	d.y = (ey + int(dir[1]) * r) << 16
	sim.events.clear()
	sim.step(SimInput.neutral())
	var seen := sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "device" and e["kind"] == "cracked_wall")
	_eq([bool(sim.crack["seen"]), seen.size(), String(seen[0]["state"]) if not seen.is_empty() else ""], [true, 1, "shut"], "within it the party sees the crack")
	_check(sim.devices_view().any(func(v: Dictionary) -> bool: return v["id"] == "cracked_wall" and v["state"] == "shut"), "the crack shows in the devices view")
	# Breaking: the weapon's hit with the stat step, blunt counting double; 60 breaks it.
	d.x = (ex + int(dir[0]) * 8) << 16
	d.y = (ey + int(dir[1]) * 8) << 16
	d.aim = Geo.heading(d.x, d.y, face[0], face[1])
	var wt := int(d.weapon.get("type", Combat.TYPE_SLASHING))
	var hit := int(d.weapon.get("base", 10)) * (100 + d.stat("STR") + Combat.type_bonus(wt, d.stats)) / 100
	if wt == Combat.TYPE_BLUNT:
		hit *= 2
	sim._strike_crack(d, 100, d.attack_range(), int(d.weapon.get("arc", 32)), false)
	_eq(int(sim.crack["damage"]), mini(60, hit), "one light hit")
	d.weapon = d.weapon.duplicate()
	d.weapon["type"] = Combat.TYPE_BLUNT
	sim._strike_crack(d, 100, d.attack_range(), int(d.weapon.get("arc", 32)), false)
	var blunt := int(d.weapon.get("base", 10)) * (100 + d.stat("STR") + Combat.type_bonus(Combat.TYPE_BLUNT, d.stats)) / 100 * 2
	_eq(int(sim.crack["damage"]), mini(60, mini(60, hit) + blunt), "a blunt hit counts double")
	d.aim = (d.aim + 128) % 256
	var before := int(sim.crack["damage"])
	sim._strike_crack(d, 100, d.attack_range(), int(d.weapon.get("arc", 32)), false)
	_eq(int(sim.crack["damage"]), before, "a swing facing away does not reach it")
	d.aim = Geo.heading(d.x, d.y, face[0], face[1])
	sim.events.clear()
	while int(sim.crack["damage"]) < 60:
		sim._strike_crack(d, 100, d.attack_range(), int(d.weapon.get("arc", 32)), false)
	_check(sim.events.any(func(e: Dictionary) -> bool: return e["type"] == "device" and e["state"] == "broken"), "60 breaks it")
	sim.step(SimInput.neutral())
	_check(not sim.grid.blocked(int(wall_tile[0]), int(wall_tile[1])), "and the wall is open floor")
	_check(sim.devices_view().any(func(v: Dictionary) -> bool: return v["id"] == "cracked_wall" and v["state"] == "broken"), "shown broken")
	# The tunnel runs to the seam chamber and the drift to the hall's back door, always open.
	var back: Array = sim.doors.filter(func(x: Dictionary) -> bool: return x["id"] == "back_door")
	_check(back.size() == 1 and bool(back[0]["open"]), "the drift's back door is open")
	# The cache spills its shards when opened.
	var c := cache[0]
	d.x = c.x
	d.y = c.y + (6 << 16)
	for _k in 30:
		sim.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
	var paid := sim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "shard")
	_eq([c.opened, paid.size(), int(paid[0]["value"]) if not paid.is_empty() else 0], [true, 1, 600], "the seam chest: 600 shards")
	# The seal shuts either door into the arena.
	var hall := Sim._device_xy({"x": 24, "y": 12})
	d.x = hall[0]
	d.y = hall[1]
	for _k in 95:
		sim.step(SimInput.neutral())
	back = sim.doors.filter(func(x: Dictionary) -> bool: return x["id"] == "back_door")
	var pump: Array = sim.doors.filter(func(x: Dictionary) -> bool: return x["id"] == "pump_hall")
	_eq([sim.seal_tick >= 0, bool(back[0]["open"]), bool(pump[0]["open"])], [true, false, false], "the seal shuts the pump door and the back door")
	# Three delvers: 600 x 220 / 100; a Mimic's cache is the Mimic and holds nothing more.
	var trio := Sim.create({"seed": _seed(plain_seed), "rift": 4, "party": _party(["vanguard_b1", "striker_b1", "ranger_b1"] as Array[String])})
	_eq(trio.chests.filter(func(x: Chest) -> bool: return x.cache >= 0)[0].cache, 1320, "three delvers: 1,320 shards")
	var mim := Sim.create({"seed": _seed(mimic_seed), "rift": 4, "party": _party(["vanguard_b1"] as Array[String])})
	var mc: Chest = mim.chests.filter(func(x: Chest) -> bool: return x.cache >= 0)[0]
	var mm: Array = mim.monsters.filter(func(m: Monster) -> bool: return m.id == mc.mimic)
	_eq([mc.cache, mm.size(), String(mm[0].kind) if not mm.is_empty() else ""], [0, 1, "mimic"], "the 1 in 4: the cache is a Mimic")
	var shards_before := mim.shards.size()
	mim.kill_monster(mm[0], 0)
	_eq(mim.events.filter(func(e: Dictionary) -> bool: return e["type"] == "shard" and int(e["value"]) == 600).size(), 0, "its death spills no cache shards")
	_check(mim.shards.size() >= shards_before, "only its own kill's shard")
	# The warden Burrow Gnome: x3/2 with Endurance making up 90 bp; the Foreman drops it rainbow.
	var bp := {}
	for row: Dictionary in Content.table("stats")["stats"]:
		bp[String(row["code"])] = int(row["bp"])
	var line := Content.essence_line("burrow_gnome", "rainbow")
	var net := 0
	var pos := 0
	for code: String in line:
		net += int(bp[code]) * int(line[code])
		pos += maxi(0, int(bp[code]) * int(line[code]))
	_eq([net, pos <= 180, int(Content.essence("burrow_gnome")["warden"]["rated"])], [90, true, 7], "the warden Burrow Gnome: 90 bp net, rated 7")
	_eq(Content.essence_line("burrow_gnome", "brown"), Content.essence("burrow_gnome")["line"], "the brown orb keeps the normal line")
	_eq(Sheet.check(_holding("vanguard_b1", [["burrow_gnome", "rainbow"]])), "", "a sheet may hold the warden form in rainbow")
	_check(not Sheet.check(_holding("vanguard_b1", [["goblin", "rainbow"]])).is_empty(), "but not a rainbow with no warden form")
	var fm := Sim.create({"seed": _seed(plain_seed), "rift": 4, "party": _party(["vanguard_b1"] as Array[String])})
	var foreman: Monster = fm.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	fm.orbs.clear()
	fm._drop_orb(foreman, -1)
	_eq([fm.orbs.size(), fm.orbs[0].essence, fm.orbs[0].colour], [1, "burrow_gnome", "rainbow"], "the Foreman's roll gives the warden Burrow Gnome")
	# Upgrading in place: a full delver holding the brown essence absorbs the rainbow orb into its slot.
	var sheet := _holding("vanguard_b1", [["goblin", "green"], ["burrow_gnome", "brown"]])
	sheet["level"] = 2
	var up := _arena_sheets([sheet], [{"x": 100, "y": 100}], [_dummy(400, 250)])
	var ud := up.delvers[0]
	_eq(up.free_slot(ud), -1, "every slot is full")
	var six := ud.stat("SIX")
	var end := ud.stat("END")
	var brown := Orb.drop(800, "burrow_gnome", "brown", -1, ud.x, ud.y)
	up.orbs.append(brown)
	up.step(SimInput.neutral())
	_check(brown.alive, "a second brown orb passes through (No Duplicates)")
	brown.alive = false
	var rainbow := Orb.drop(801, "burrow_gnome", "rainbow", -1, ud.x, ud.y)
	up.orbs.append(rainbow)
	_hold(up, 0, Orb.HOLD_TICKS - 1)
	up.events.clear()
	_hold(up, 0, 1)
	var ev := up.events.filter(func(e: Dictionary) -> bool: return e["type"] == "upgrade")
	_eq([rainbow.alive, ev.size(), int(ev[0]["index"]) if not ev.is_empty() else -1, String(ev[0]["essence"]) if not ev.is_empty() else ""],
			[false, 1, 1, "burrow_gnome"], "the rainbow orb upgrades slot 1 in place")
	up.step(SimInput.neutral())
	_eq([ud.stat("SIX") - six, ud.stat("END") - end, ud.held_essences().size(), String(ud.held_essences()[1]["colour"])], [4, 2, 2, "rainbow"],
			"its line replaces the normal one (SIX +12 for +8, END +2), one slot still")
	_eq(ud.descent_result()["essences"], [{"slot": 1, "id": "burrow_gnome", "colour": "rainbow", "grade": 9}], "C11: the upgrade names the filled slot in rainbow")
	var again := Orb.drop(802, "burrow_gnome", "rainbow", -1, ud.x, ud.y)
	up.orbs.append(again)
	_hold(up, 0, Orb.HOLD_TICKS)
	_check(again.alive, "a held warden form is not upgraded again")


func _test_roll_buffer() -> void:
	# Controls and Feel: a roll cancels a wind-up; pressed during the active or recovery ticks it is
	# kept 6 ticks and fires on the first free tick.
	var sim := _arena(["striker_b1"] as Array[String], [{"x": 100, "y": 144}], [])
	var d := sim.delvers[0]
	sim.step(SimInput.pack(0, 0, SimInput.ATTACK, 0))
	_eq(d.state, Delver.ST_WINDUP, "the attack winds up")
	sim.step(SimInput.pack(0, 0, SimInput.DODGE, 0))
	_eq(d.state, Delver.ST_DODGE, "a roll cancels the wind-up")
	while d.state != Delver.ST_IDLE:
		sim.step(SimInput.neutral())
	for _k in Delver.ROLL_GAP + Delver.DODGE_IMMUNE_UNTIL + 2:
		sim.step(SimInput.neutral())
	sim.step(SimInput.pack(0, 0, SimInput.ATTACK, 0))
	while d.state != Delver.ST_RECOVER or d.attack_recovery() - d.state_ticks > 3:
		sim.step(SimInput.neutral())
	var left := d.attack_recovery() - d.state_ticks
	_check(left >= 1 and left <= Delver.BUFFER_TICKS, "the press lands inside the recovery, within 6 ticks of its end")
	sim.step(SimInput.pack(0, 0, SimInput.DODGE, 0))
	_check(d.state == Delver.ST_RECOVER or d.state == Delver.ST_IDLE, "a roll pressed in recovery does not cancel it")
	var rolled_at := -1
	for _k in Delver.BUFFER_TICKS + 1:
		sim.step(SimInput.neutral())
		if d.state == Delver.ST_DODGE and rolled_at < 0:
			rolled_at = sim.tick
	_check(rolled_at >= 0, "and fires on the first free tick")
	# A press too early in a long recovery lapses.
	var late := _arena(["vanguard_b1"] as Array[String], [{"x": 100, "y": 144}], [])
	var v := late.delvers[0]
	late.step(SimInput.pack(0, 0, SimInput.ATTACK, 0))
	v.recovery = 20                  # a long recovery, so the press comes 10 ticks before its end
	while v.state != Delver.ST_RECOVER:
		late.step(SimInput.neutral())
	for _k in 9:
		late.step(SimInput.neutral())
	var rest := v.attack_recovery() - v.state_ticks
	late.step(SimInput.pack(0, 0, SimInput.DODGE, 0))
	var rolled := false
	for _k in rest + 4:
		late.step(SimInput.neutral())
		rolled = rolled or v.state == Delver.ST_DODGE
	_eq([rest > Delver.BUFFER_TICKS, rolled], [true, false], "a press more than 6 ticks before the recovery ends lapses")


func _test_handovers() -> void:
	# P6: field numbers are unique and permanent.
	var fields := Content.table("fields")
	var seen := {}
	for id: String in fields:
		var n := int(fields[id].get("number", 0))
		_check(n > 0 and not seen.has(n), "field %s has its own number (%d)" % [id, n])
		seen[n] = true
	var want := {"hypothermia": 1, "heat": 2, "blight": 3, "gloom": 4, "forsworn": 5, "lodestone_pull": 6, "dark": 7}
	for id: String in want:
		_eq(int(fields.get(id, {}).get("number", 0)), int(want[id]), "P6: %s is %d" % [id, int(want[id])])
	# P10: the drop-hammer's warning and strike as device events with C1's fields.
	var sim := Sim.create({"seed": _seed(92), "rift": 5, "party": _party(["vanguard_b1"] as Array[String])})
	for m in sim.monsters.duplicate():
		sim.monsters.erase(m)
	var anvil: Array = []
	for _k in 340:
		sim.step(SimInput.neutral())
		for e in sim.events:
			if e["type"] == "device" and e["kind"] == "anvil":
				anvil.append([String(e["state"]), String(e["id"]), int(e["slot"]), sim.rift_clock()])
	_eq(anvil.size(), 2, "one warning and one strike in the first 300 ticks of the clock")
	if anvil.size() == 2:
		_eq([anvil[0][0], anvil[0][1], anvil[0][2], int(anvil[1][3]) - int(anvil[0][3]), anvil[1][0]], ["open", "drop_anvil", -1, 36, "used"],
				"the warning comes 36 ticks before the strike, by the anvil's id")
	# A font's drink: C1's id and state.
	var bast := Sim.create({"seed": _seed(93), "rift": 3, "party": _party(["vanguard_b1"] as Array[String])})
	for m in bast.monsters.duplicate():
		bast.monsters.erase(m)
	var d := bast.delvers[0]
	var font := Sim._device_xy({"x": 16, "y": 47})
	d.x = font[0]
	d.y = font[1] + (12 << 16)
	d.forsworn = 10
	var drink: Array = []
	for _k in 30:
		bast.step(SimInput.pack(0, 0, SimInput.INTERACT, 0))
		drink.append_array(bast.events.filter(func(e: Dictionary) -> bool: return e["type"] == "device"))
	_eq([drink.size(), String(drink[0]["id"]) if not drink.is_empty() else "", String(drink[0]["state"]) if not drink.is_empty() else "", int(drink[0]["slot"]) if not drink.is_empty() else -2],
			[1, "well", "used", 0], "a font's drink: device well, used, by slot 0")


## Duke Veyran (Boss - Duke Veyran) in rift 6: his phase-1 timings, Mist Step's untargetable mist,
## the Thralls in alcove order and the Feast's worked figure, the Heart's 5% and its beat, and the
## never-dodges figure against band II's 240.
func _test_veyran() -> void:
	var sim := Sim.create({"seed": _seed(80), "rift": 6, "party": _party(["vanguard_b1"] as Array[String])})
	for m in sim.monsters.duplicate():
		if m.role != "warden":
			sim.monsters.erase(m)
	var w: Monster = sim.monsters[0]
	var d := sim.delvers[0]
	d.x = (32 + 224) << 16
	d.y = (16 + 300) << 16
	_eq([w.kind, w.max_hp, w.radius, w.affinity("fire"), w.affinity("blunt"), w.affinity("holy"), w.affinity("piercing"), w.traits.has("undead_core")],
			["duke_veyran", 9600, 17, 150, 150, 150, 50, false], "grade 5, 9,600 solo, the undead row with no core, fire 150")
	var starts: Array = []
	var mist_seen := false
	var struck := 0
	while not (w.w_phase == 0 and w.w_clock == 359) and sim.tick < 3000:
		d.hp = d.max_hp
		sim.step(SimInput.neutral())
		for e in sim.events:
			if e["type"] == "telegraph_start" and int(e["monster"]) == w.id:
				starts.append([String(e["attack"]), w.w_clock - 1])
		if w.w_mist and not mist_seen:
			mist_seen = true
			struck = sim._hit_monster(d, w, 100)
	_eq(starts, [["rapier_thrusts", 30], ["rapier_thrusts", 50], ["rapier_thrusts", 70], ["crimson_arc", 130], ["mist_step", 180], ["crimson_arc", 270]],
			"phase 1: Thrusts at 30, 50 and 70 (landing 42, 62, 82), Arc at 130, Mist Step at 180, Arc at 270")
	_eq([mist_seen, struck], [true, 0], "as mist he cannot be struck")
	# Phase 2: two Thralls for one delver, in the first alcoves; the Feast returns 3 x what they kept.
	w.hp = w.max_hp * 59 / 100
	var risen: Array = []
	while (w.w_phase != 1 or w.w_clock < 2) and sim.tick < 6000:
		d.hp = d.max_hp
		sim.step(SimInput.neutral())
		risen.append_array(_of(sim.events, "add"))
	var thralls: Array = sim.monsters.filter(func(m: Monster) -> bool: return m.kind == "blood_thrall" and m.alive())
	var places: Array = risen.map(func(e: Dictionary) -> Array: return [int(e["x"]) >> 16, int(e["y"]) >> 16])
	_eq([thralls.size(), places, thralls[0].max_hp], [2, [[32 + 32, 16 + 96], [32 + 416, 16 + 96]], 160], "phase 2: two Thralls of 160 rise in the first two alcoves")
	thralls[0].hp = 40
	sim.kill_monster(thralls[1], 0)
	while w.w_clock < 389 and sim.tick < 8000:
		d.hp = d.max_hp
		thralls[0].hp = 40
		sim.step(SimInput.neutral())
	var before := w.hp
	var fed := []
	for _k in 3:
		d.hp = d.max_hp
		sim.step(SimInput.neutral())
		fed.append_array(_of(sim.events, "feast"))
	_eq([fed.size(), int(fed[0]["healed"]) if not fed.is_empty() else -1, w.hp - before, thralls[0].alive()], [1, 120, 120, false],
			"the Feast: one Thrall cut to 40 and the other dead returns 40 x 3 = 120")
	# Phase 3 at 20%: the Heart rises with 5% of his maximum; while it beats he cannot fall below 1.
	w.hp = w.max_hp * 19 / 100
	var seen: Array = []
	while w.w_heart < 0 and sim.tick < 12000:
		d.hp = d.max_hp
		sim.step(SimInput.neutral())
		seen.append_array(sim.events)
	var heart: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.id == w.w_heart)[0]
	_eq([heart.kind, heart.max_hp, heart.x >> 16, heart.y >> 16, heart.affinity("holy")], ["veyran_heart", 480, 32 + 224, 16 + 40, 150],
			"the Heart hangs over the altar with 9,600 x 5 / 100 = 480")
	_check(_of(seen, "boss_state").any(func(e: Dictionary) -> bool: return e["state"] == "heart"), "boss_state heart")
	w.w_mist = false
	w.hp = 5
	sim._hit_monster(d, w, 400)
	_eq([w.alive(), w.hp], [true, 1], "while it beats a killing blow leaves him at 1")
	var low := w.hp
	for _k in 60:
		d.hp = d.max_hp
		sim.step(SimInput.neutral())
	_eq(w.hp - low, 96, "it heals him 96 every 60 ticks")
	w.hp = w.max_hp * 20 / 100 - 10
	for _k in 60:
		d.hp = d.max_hp
		sim.step(SimInput.neutral())
	_eq(w.hp, w.max_hp * 20 / 100, "never above 20%")
	sim.kill_monster(heart, 0)
	w.w_mist = false
	w.hp = 5
	sim._hit_monster(d, w, 400)
	_check(not w.alive(), "the Heart dead, he falls")
	# Never-dodges: Arc, Mist Step and Arc are 3 x 76 = 228 against band II's 240.
	var nd := Sim.create({"seed": _seed(81), "rift": 6, "party": _party(["vanguard_b1"] as Array[String])})
	var duke: Monster = nd.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	var v := nd.delvers[0]
	v.max_hp = 240
	v.hp = 240
	for id: String in ["crimson_arc", "mist_step", "crimson_arc"]:
		nd.warden_hits(v, duke, Warden._move(duke, id))
	_check(v.alive() and v.hp <= 240 - 3 * 76 + 3 * 10, "Arc, Mist Step and Arc leave a band II delver alive (228 of 240 at no armour: 12 left)")
	nd.warden_hits(v, duke, Warden._move(duke, "crimson_arc"))
	_check(not v.alive(), "and the next Arc kills: dead early in the second cycle")


## The Vampire Essence: 225 bp at grade 5 (rated 5, band II), Undying Heart as the descent's one
## reprieve (1 HP held 30 ticks, never with a relic's), Blood Mark's 10% to 6, Red Thirst's worked
## figure, and Borrowed Blood refused without a borrowed skill.
func _test_vampire() -> void:
	var e := Content.essence("vampire")
	var bp := {}
	for row: Dictionary in Content.table("stats")["stats"]:
		bp[String(row["code"])] = int(row["bp"])
	var net := 0
	var pos := 0
	for code: String in e["line"]:
		net += int(bp[code]) * int(e["line"][code])
		pos += maxi(0, int(bp[code]) * int(e["line"][code]))
	_eq([net, pos <= 450, int(e["rated"]), String(e["kind"]), int(Content.monster("duke_veyran")["number"]) > 0], [225, true, 5, "warden", true],
			"grade 5, 225 bp warden, positives within 450, rated its printed 5")
	_check(Margin.legal_essences(Margin.band(2)).has("vampire") and not Margin.legal_essences(Margin.band(1)).has("vampire"),
			"band II admits it, band I does not")
	var sheet := _holding("vanguard_b1", [["vampire", "rainbow"]])
	_eq(Sheet.check(sheet), "", "a sheet may hold it")
	var sim := _arena_sheets([sheet], [{"x": 100, "y": 144}], [{"kind": "goblin", "x": 140, "y": 144, "role": "normal"}])
	var d := sim.delvers[0]
	var gob: Monster = sim.monsters[0]
	_check(d.reprieve_ready(), "Undying Heart is a reprieve")
	sim.events.clear()
	sim.hurt_delver(d, 5000, gob, "slashing", "heavy")
	_eq([d.alive(), d.hp, d.reprieve_spent, _of(sim.events, "reprieve").size()], [true, 1, true, 1], "a lethal hit leaves 1 HP")
	for _k in 29:
		sim.step(SimInput.neutral())
	sim.hurt_delver(d, 5000, gob, "slashing", "heavy")
	_eq([d.alive(), d.hp], [true, 1], "and for 30 ticks he cannot fall below 1")
	sim.step(SimInput.neutral())
	sim.step(SimInput.neutral())
	sim.hurt_delver(d, 5000, gob, "slashing", "heavy")
	_check(not d.alive(), "after them the next lethal hit kills: once a descent")
	# Never stacks with a relic's reprieve.
	var worn := _packed("vanguard_b1", [{"id": "gravecheat", "count": 1, "slot": "trinket1" if String(Content.relic("gravecheat")["slot"]) == "trinket" else String(Content.relic("gravecheat")["slot"])}])
	worn["essences"] = [{"slot": 0, "id": "vampire", "colour": "rainbow", "grade": 5}]
	var both := _arena_sheets([worn], [{"x": 100, "y": 144}], [{"kind": "goblin", "x": 140, "y": 144, "role": "normal"}])
	var b := both.delvers[0]
	var items: Array = (b.sheet["items"] as Array).duplicate(true)
	_eq(b.charges(), 3, "(Gravecheat worn beside the essence)")
	both.hurt_delver(b, 5000, both.monsters[0], "slashing", "heavy")
	_eq([b.alive(), b.hp, b.undying_until], [true, maxi(1, b.max_hp / 10), 0], "with Gravecheat worn the relic's reprieve is the one")
	both.step(SimInput.neutral())
	both.hurt_delver(b, 5000, both.monsters[0], "slashing", "heavy")
	_check(not b.alive() and items.size() >= 0, "and Undying Heart does not follow it")
	# Blood Mark: 10% of the damage dealt to the marked enemy comes back, 6 a hit at most.
	var bm := _arena_sheets([_holding("vanguard_b1", [["vampire", "rainbow"]])], [{"x": 100, "y": 144}], [_dummy(130, 144)])
	var h := bm.delvers[0]
	var dummy: Monster = bm.monsters[0]
	var mark := bm._active_of(h, "life_mark")
	_check(bm._cast(h, mark, 0, Geo.heading(h.x, h.y, dummy.x, dummy.y)) and h.blood_mark == dummy.id, "Blood Mark takes the enemy at the aim")
	h.hp = h.max_hp - 50
	var before := h.hp
	var dealt := bm._hit_monster(h, dummy, 100)
	_eq(h.hp - before, mini(6, dealt * 10 / 100), "a hit heals 10% of its damage, 6 at most")
	h.hp = h.max_hp - 50
	before = h.hp
	bm._hit_monster(h, dummy, 1000)
	_eq(h.hp - before, 6, "never more than 6 a hit")
	# Red Thirst at 35%: 65% missing is 3 full steps, 4 HP a pulse, 40 in all over 300 ticks.
	var thirst := bm._active_of(h, "thirst_regen")
	h.hp = h.max_hp * 35 / 100
	bm._cast(h, thirst, 0, 0)
	var got := 0
	for _k in 330:
		bm.step(SimInput.neutral())
		for ev in bm.events:
			if ev["type"] == "heal" and String(ev.get("skill", "")) == String(thirst.get("id", "")):
				got += int(ev["amount"])
		h.hp = h.max_hp * 35 / 100
	_eq(got, 40, "Red Thirst at 35% health: 4 a pulse, 40 in all")
	# Borrowed Blood: only on a Blood-Marked variant or Named with a borrowed skill.
	var bb := bm._active_of(h, "skill_theft")
	_check(not bm._cast(h, bb, 0, 0), "refused on a monster with no borrowed skill")


## A rift entered after a death: its monsters are sized for the living, and their threat tables
## still hold every slot, so the last slot's hits land (the client's report of 2026-11-28).
func _test_rift_threat_slots() -> void:
	var sim := Sim.create(_bell_config([_bare("vanguard_b1"), _bare("striker_b1"), _bare("ranger_b1")], 7000))
	sim.step(SimInput.neutral_row(3))
	sim.delvers[1].hp = 0
	sim.delvers[1].state = Delver.ST_DEAD
	_channel(sim)
	_check(sim.rift_now > 0, "two of three go into the rift")
	var w: Monster = sim.monsters.filter(func(m: Monster) -> bool: return m.role == "warden")[0]
	_eq([w.threat.size(), w.max_hp], [3, Combat.scaled_hp(int(w.def["hp"]), "warden", 2)], "the warden is sized for two and keeps a threat entry for every slot")
	var last := sim.delvers[2]
	var dealt := sim._hit_monster(last, w, 100)
	_check(dealt > 0 and w.threat[2] > 0, "the last slot's hit counts in the threat table")


func _test_taunt() -> void:
	var sim := _arena_sheets([_bare("vanguard_b1"), _bare("striker_b1")], [{"x": 100, "y": 100}, {"x": 104, "y": 100}],
			[{"kind": "goblin", "x": 120, "y": 100, "role": "normal"}])
	var g := sim.monsters[0]
	Ai.alert(sim, g, 1)
	g.table = 3
	g.threat[0] = 5
	g.threat[1] = 80
	Ai.taunt(sim, g, 0, 90)
	_eq([g.threat[0], g.target, g.pinned_ticks], [80, 0, 90], "the taunter's threat rises to the top; the monster is pinned to it")
	g.threat[1] = 500
	for _k in 60:
		sim.step(SimInput.neutral_row(2))
	_eq(g.target, 0, "no switch while pinned, whatever the threat")
	var waited := 60
	while g.target == 0 and waited < 200:   # the next think tick outside a telegraph (Threat rules 5 and 6)
		sim.step(SimInput.neutral_row(2))
		waited += 1
	_eq(g.target, 1, "after the 90-tick pin the threat rule decides again")
	_check(waited > 90 and waited <= 90 + 3 * 15 + 54, "within a few think ticks of the pin's end (%d)" % waited)


## CR-002: a sheet may carry its hotbar arrangement, essence slots in place order; without it
## the actives bind in slot order. The arrangement is part of the sheet hash.
func _test_sheet_bar() -> void:
	var base := Content.baseline("vanguard_b1").duplicate(true)
	var plain := Delver.from_sheet(0, base)
	_eq([String(plain.bar[0]["active"]["id"]), String(plain.bar[1]["active"]["id"])], ["frost_slam", "snare_trap"], "no bar: slot order")
	var arranged := base.duplicate(true)
	arranged["bar"] = [1, 0]
	_eq(Sheet.check(arranged), "", "a bar of filled slots is a C9 sheet")
	var d := Delver.from_sheet(0, arranged)
	_eq([String(d.bar[0]["active"]["id"]), String(d.bar[1]["active"]["id"])], ["snare_trap", "frost_slam"], "Q is slot 1's Snare Trap, E slot 0's Frost Slam")
	var partial := base.duplicate(true)
	partial["bar"] = [1]
	_eq(String(Delver.from_sheet(0, partial).bar[1]["active"]["id"]), "frost_slam", "slots not listed follow, in slot order")
	_check(Content.sheet_hash(arranged, Sim.SIM_VERSION) != Content.sheet_hash(base, Sim.SIM_VERSION), "the arrangement is part of the sheet hash")
	for bad: Array in [[5], [0, 0], [0, 1, 2, 3, 4, 5, 6], ["0"]]:
		var s := base.duplicate(true)
		s["bar"] = bad
		_check(not Sheet.check(s).is_empty(), "refused: bar %s" % str(bad))
	var rainbow := _holding("vanguard_b1", [["goblin", "green"], ["hoarfang", "rainbow"]])
	rainbow["bar"] = [1]
	var r := Delver.from_sheet(0, rainbow)
	var ids: Array = []
	for b: Dictionary in r.bar:
		ids.append(String(b["active"]["id"]))
	_eq(ids, ["winter_howl", "glacier_charge", "snare_trap"], "a rainbow slot binds both its actives to the next places")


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
	for _t in d.roll_length():
		sim.step(SimInput.pack(0, 0, SimInput.DODGE, 0))
	_eq(d.state, Delver.ST_IDLE, "the roll ends; a held button does not roll again")
	for _t in 200:
		sim.step(SimInput.neutral())
	_eq(d.stamina(), full, "stamina regenerates when idle")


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
