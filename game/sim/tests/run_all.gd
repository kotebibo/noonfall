extends SceneTree
## The simulation's test suite. Run headless:
##   godot --headless --path game -s res://sim/tests/run_all.gd
## Prints one line per test and ends with ALL SIM TESTS PASSED, or exits with code 1.
## Add a test: write a func _test_name() and list it in _init().

const Resim := preload("res://sim/resim.gd")

## bp per sub-stat point (design canon section 4). Every SPEC kit must spend exactly 900.
const BP := {
	"STR": 10, "AGI": 10, "BON": 10, "PR": 30, "END": 5, "REG": 30, "WGT": 5, "FLX": 5, "VIS": 5,
	"CUT": 10, "PAIN": 5, "COG": 10, "MEN": 10, "FSP": 5, "SIX": 5, "LCK": 10, "CTL": 5, "ADP": 10,
	"SOUL": 20, "SRG": 30, "MR": 30, "RST": 10,
}
const BASE_BUDGET := 900

## Final state hash of the golden run (three pilots, the training rift, the seed below).
## It changes only when the simulation's results change: bump Sim.SIM_VERSION, then update it.
const GOLDEN_HASH := "08368b8aa0b8851832952de62f4f07909396b8bf756e0fb0a39eda98c5f31ecb"

var _failures: Array[String] = []
var _checks := 0
var _current := ""


func _init() -> void:
	for test: String in [
		"fx", "rng_reference", "geo", "input_record", "nfl_round_trip", "nfl_rejects_bad_files",
		"combat_formulas", "kits_spend_the_budget", "determinism", "replay_matches_live_run",
		"replay_detects_tampering", "run_ends", "dodge_and_stamina", "golden_run", "no_forbidden_calls",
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


static func _party(kits: Array[String]) -> Array:
	var party: Array = []
	for slot in kits.size():
		party.append({"slot": slot, "kit": kits[slot]})
	return party


## Plays a run with pilots and records it. Returns [sim, log].
static func _pilot_run(kits: Array[String], seed_tag: int, max_ticks: int = 6000) -> Array:
	var sim := Sim.create({"seed": _seed(seed_tag), "rift": 0, "class": 0, "party": _party(kits)})
	var log := Nfl.new()
	log.sim_version = Sim.SIM_VERSION
	log.players = kits.size()
	log.seed = _seed(seed_tag)
	log.rift = 0
	log.run_class = 0
	log.loadout_hashes = sim.loadout_hashes()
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
	log.run_class = 0
	for k in 3:
		log.loadout_hashes.append(_seed(40 + k))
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
	log.loadout_hashes.append(_seed(3))
	log.add_row(SimInput.neutral())
	var bytes := log.to_bytes()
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


func _test_kits_spend_the_budget() -> void:
	var kits := Content.table("kits")
	_check(kits.size() >= 3, "at least three kits")
	for id: String in kits:
		var total := 0
		var stats: Dictionary = kits[id]["stats"]
		for code: String in stats:
			_check(BP.has(code), "%s: unknown sub-stat %s" % [id, code])
			total += int(BP.get(code, 0)) * int(stats[code])
		_eq(total, BASE_BUDGET, "%s spends the base budget" % id)
	var d := Delver.from_kit(0, "vanguard")
	_eq(d.max_hp, 186, "vanguard max HP = 120 + 3 x 22")
	_eq(d.max_stamina, 132, "vanguard stamina = 100 + 2 x 16")
	_eq(d.max_soul, 34, "vanguard soul = 20 + 4 + 10 for level 2")
	_eq(d.speed, 74, "vanguard speed = 72 x 103 / 100")


func _test_determinism() -> void:
	var kits: Array[String] = ["vanguard", "striker", "ranger"]
	var a := Sim.create({"seed": _seed(7), "rift": 0, "class": 0, "party": _party(kits)})
	var b := Sim.create({"seed": _seed(7), "rift": 0, "class": 0, "party": _party(kits)})
	var other := Sim.create({"seed": _seed(8), "rift": 0, "class": 0, "party": _party(kits)})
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
	var kits: Array[String] = ["vanguard", "striker"]
	var run := _pilot_run(kits, 11)
	var sim: Sim = run[0]
	var log: Nfl = run[1]
	var res := Resim.replay(Nfl.from_bytes(log.to_bytes()), PackedStringArray(kits))
	_check(not res.has("error"), "replays: " + str(res.get("error", "")))
	_eq(res.get("stateHash", ""), sim.state_hash().hex_encode(), "final state hash")
	_eq(res.get("ticks", -1), sim.tick, "ticks")
	_eq(res.get("outcome", ""), String(sim.result()["outcome"]), "outcome")
	_eq(res.get("inputHash", ""), log.input_hash().hex_encode(), "input hash")
	var hashes: Array = res.get("hashes", [])
	_check(hashes.size() >= sim.tick / 30, "a hash every 30 ticks")


func _test_replay_detects_tampering() -> void:
	var kits: Array[String] = ["striker"]
	var run := _pilot_run(kits, 12)
	var sim: Sim = run[0]
	var log: Nfl = run[1]
	var honest := Resim.replay(log, PackedStringArray(kits))
	# Delete the attack from one early row: a different run, so a different state.
	var forged := Nfl.from_bytes(log.to_bytes())
	for t in forged.ticks():
		if (forged.rows[t * 4 + 2] & SimInput.ATTACK) != 0:
			forged.rows[t * 4 + 2] = 0
			break
	var res := Resim.replay(forged, PackedStringArray(kits))
	_check(res.get("stateHash", "") != sim.state_hash().hex_encode(), "a forged log does not reproduce the state")
	_check(res.get("inputHash", "") != honest.get("inputHash", ""), "a forged log has a different input hash")
	var wrong_kit := Resim.replay(log, PackedStringArray(["vanguard"]))
	_check(wrong_kit.has("error"), "a different kit fails the loadout hash")
	var wrong_count := Resim.replay(log, PackedStringArray(["striker", "ranger"]))
	_check(wrong_count.has("error"), "a wrong number of kits is rejected")


func _test_run_ends() -> void:
	var kits: Array[String] = ["vanguard", "striker", "ranger"]
	var run := _pilot_run(kits, 13)
	var sim: Sim = run[0]
	_check(sim.is_over(), "a pilot party finishes the training rift")
	_eq(String(sim.result()["outcome"]), "clear", "three pilots clear it")
	var frozen := sim.state_hash()
	sim.step(SimInput.neutral_row(3))
	_eq(sim.state_hash(), frozen, "stepping after the end changes nothing")


func _test_dodge_and_stamina() -> void:
	var kits: Array[String] = ["striker"]
	var sim := Sim.create({"seed": _seed(5), "rift": 0, "class": 0, "party": _party(kits)})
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


func _test_golden_run() -> void:
	var kits: Array[String] = ["vanguard", "striker", "ranger"]
	var run := _pilot_run(kits, 21)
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
