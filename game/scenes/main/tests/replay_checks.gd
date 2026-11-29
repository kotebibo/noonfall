extends SceneTree
## Recorded runs play on screen again tick for tick (T-135, T-136: main.gd --record and --replay).
## For each of the four Floor-1 rifts (and a Bell descent with a lord's waking stamp), a party of
## Baselines plays a stretch with the reference pilot; the run is kept as SheetDriver keeps it (a C3
## log and its config), read back through ReplayDriver.open, stepped as the driver steps it, and
## the two simulations must agree on the state hash at the end and on every event type seen.
## Run headless:
##   godot --headless --path game -s res://scenes/main/tests/replay_checks.gd
## Ends with ALL REPLAY CHECKS PASSED, or exits with code 1.

const TICKS := 900
const RIFTS: Array[int] = [1, 3, 4, 5]

var _failures: Array[String] = []
var _checks: int = 0
var _started: bool = false
## Scripts that name autoloads, reached at run time (a `-s` script is compiled before them).
var _Replay: GDScript = null


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_main()
	return false


func _main() -> void:
	_Replay = load("res://scenes/main/replay_driver.gd")
	var dir := OS.get_user_data_dir().path_join("replay_checks")
	DirAccess.make_dir_recursive_absolute(dir)
	var sheets: Array = [Content.baseline("vanguard_b1"), Content.baseline("striker_b1"), Content.baseline("ranger_b1")]
	for rift in RIFTS:
		var party: Array = []
		for i in sheets.size():
			party.append({"slot": i, "sheet": sheets[i]})
		var seed := PackedByteArray()
		for k in 32:
			seed.append((k * 29 + rift * 13 + 3) & 0xFF)
		_round("rift %d" % rift, {"seed": seed, "rift": rift, "party": party}, PackedByteArray(), dir.path_join("rift_%d" % rift), {})
	_finish()


## Plays `config` with the pilot, keeps it, replays it, and compares.
func _round(what: String, config: Dictionary, first: PackedByteArray, path: String, extra: Dictionary) -> void:
	var sim := Sim.create(config)
	if not _ok(sim != null, "%s: the simulation takes the config" % what):
		return
	var log := Nfl.new()
	log.version = 2
	log.sim_version = Sim.SIM_VERSION
	log.players = sim.delvers.size()
	log.seed = config["seed"]
	log.rift = int(config.get("rift", 0))
	for h in sim.sheet_hashes():
		log.sheet_hashes.append(h)
	var seen := {}
	while not sim.is_over() and sim.tick < TICKS:
		var row := Pilot.row(sim)
		var stamps := first if sim.tick == 0 else PackedByteArray()
		if not stamps.is_empty():
			log.add_stamp(stamps)
		log.add_row(row)
		sim.step(row, stamps)
		for e: Dictionary in sim.events:
			seen[String(e.get("type", ""))] = true
	var f := FileAccess.open(path + ".nfl", FileAccess.WRITE)
	f.store_buffer(log.to_bytes())
	f.close()
	var j := FileAccess.open(path + ".json", FileAccess.WRITE)
	j.store_string(JSON.stringify({"config": _Replay.call("config_to_json", config), "extra": extra, "ticks": log.ticks(), "simVersion": Sim.SIM_VERSION}))
	j.close()
	var replay: Node = _Replay.new()
	var why := String(replay.call("open", path))
	if not _ok(why.is_empty(), "%s: the recording opens (%s)" % [what, why]):
		replay.free()
		return
	var again: Sim = replay.get("sim")
	var seen_again := {}
	for t in log.ticks():
		if again.is_over():
			break
		again.step(log.row(t), log.stamps_at(t))
		for e: Dictionary in again.events:
			seen_again[String(e.get("type", ""))] = true
	_ok(again.tick == sim.tick, "%s: the replay reaches the same tick (%d, %d)" % [what, again.tick, sim.tick])
	_ok(again.state_hash() == sim.state_hash(), "%s: the replay's state hash is the run's at tick %d" % [what, sim.tick])
	_ok(seen_again.keys().size() == seen.keys().size(), "%s: the replay shows the same %d event types" % [what, seen.keys().size()])
	replay.free()


func _finish() -> void:
	if _failures.is_empty():
		print("ALL REPLAY CHECKS PASSED (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: ", f)
		printerr("%d of %d replay checks failed" % [_failures.size(), _checks])
		quit(1)


func _ok(cond: bool, what: String) -> bool:
	_checks += 1
	if not cond:
		_failures.append(what)
	return cond
