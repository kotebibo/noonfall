extends SceneTree
## The haul screen against the verdict (T-077). Plays a real Bell descent of Floor 1 for a party of
## three Baselines a minute before the floor closes, every slot by the reference pilot and slot 2
## never striking, rolling or guarding: on the first seed two of the party fall and one returns. The after-run screen is then
## opened on that result with a canned verdict (AfterRun.fixture) whose `result` is the re-run's:
##  - every row says what the verdict says: the living's shards, XP and level, the dead's cause and
##    HAUL LOST, the first kills and essences, and the line that the screen and the verdict agree;
##  - a verdict whose haul differs replaces the screen's rows and says so.
## Run headless:
##   godot --headless --path game -s res://scenes/hud/tests/haul_checks.gd
## With a window and `-- --shot <file.png>` it also saves the agreeing screen.
## Ends with ALL HAUL CHECKS PASSED, or exits with code 1.

const RUN_TIMEOUT_S := 300.0
const LEFT_TICKS := 1800            # the descent starts this many ticks before the floor closes
const SEEDS: Array[int] = [5, 3, 7, 9, 11, 13, 2, 4]

var _failures: Array[String] = []
var _checks: int = 0
var _started: bool = false
var _finished: bool = false
var _elapsed: float = 0.0
## Scripts reached at run time: a `-s` script is compiled before the autoloads exist, and the
## after-run screen names them.
var _AfterRun: GDScript = null
var _Driver: GDScript = null


func _process(delta: float) -> bool:
	_elapsed += delta
	if not _started:
		_started = true
		_main()
	elif not _finished and _elapsed > RUN_TIMEOUT_S:
		_fail("the check did not finish in %d s" % int(RUN_TIMEOUT_S))
		_finish()
	return false


func _main() -> void:
	# No character routes here: the written box reads back nothing, without the offline mock.
	root.get_node("/root/Characters").set("offline_mock", false)
	_AfterRun = load("res://scenes/hud/after_run.gd")
	_Driver = load("res://net/run_driver.gd")
	var played := _play()
	if played.is_empty():
		_finish()
		return
	var sim: Sim = played["sim"]
	var result: Dictionary = played["result"]
	print("haul: seed %d, %d ticks, outcome %s, deaths %d" % [int(played["seed"]), int(result["ticks"]), result["outcome"], int(result["deaths"])])
	await _screen(sim, result, result.duplicate(true), true)
	var other: Dictionary = result.duplicate(true)
	for r: Dictionary in other["delvers"]:
		if bool(r.get("alive", false)):
			r["shards"] = int(r.get("shards", 0)) + 7
			break
	await _screen(sim, result, other, false)
	_finish()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if _failures.is_empty():
		print("ALL HAUL CHECKS PASSED (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: ", f)
		printerr("%d of %d haul checks failed" % [_failures.size(), _checks])
		quit(1)


func _ok(cond: bool, what: String) -> bool:
	_checks += 1
	if not cond:
		_fail(what)
	return cond


func _fail(what: String) -> void:
	_failures.append(what)


func _arg(name: String) -> String:
	var args := OS.get_cmdline_user_args()
	var at := args.find(name)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else ""


# ---------------------------------------------------------------- a real descent with a death

## The first seed whose descent ends with one death or more and a living delver carrying shards.
func _play() -> Dictionary:
	var sheets: Array = [Content.baseline("vanguard_b1"), Content.baseline("striker_b1"), Content.baseline("ranger_b1")]
	var party: Array = []
	for i in sheets.size():
		party.append({"slot": i, "sheet": sheets[i]})
	var close := int(Content.floor_by_number(1).get("close_tick", 21600))
	var SheetDriverScript: GDScript = load("res://scenes/main/sheet_driver.gd")
	for n in SEEDS:
		var seed := PackedByteArray()
		for k in 32:
			seed.append((k * 37 + 11 + n * 7) & 0xFF)
		var sim := Sim.create(SheetDriverScript.call("bell_config", seed, party, close - LEFT_TICKS, 1))
		if sim == null:
			_fail("the simulation refused the Bell config")
			return {}
		while not sim.is_over():
			var row := PackedByteArray()
			for d in sim.delvers:
				var rec := Pilot.decide(sim, d.slot, 0)
				if d.slot == 2:
					rec[2] = 0      # walks into the fight and never strikes, rolls or guards
					rec[3] = 0
				row.append_array(rec)
			sim.step(row)
		var result := sim.result()
		var living_with_shards := false
		for r: Dictionary in result["delvers"]:
			if bool(r["alive"]) and int(r.get("shards", 0)) > 0:
				living_with_shards = true
		if int(result["deaths"]) >= 1 and living_with_shards:
			return {"sim": sim, "result": result, "seed": n}
		print("haul: seed %d gave %d deaths; next seed" % [n, int(result["deaths"])])
	_fail("no seed of %s gave a death and a living haul" % str(SEEDS))
	return {}


# ---------------------------------------------------------------- the screen

func _screen(sim: Sim, local: Dictionary, judged: Dictionary, agree: bool) -> void:
	var driver: Node = _Driver.new()
	driver.set("sim", sim)
	driver.set("local_slot", 0)
	root.add_child(driver)
	var hex := "9f3a51c0de4b7e2a18c6d0f4b2a79e13c5d8e0f1a2b3c4d5e6f708192a3b4c5d"
	_AfterRun.set("fixture", {"status": "verified", "practice": false, "inputHash": hex, "stateHash": hex.reverse(),
			"reason": null, "chainStatus": "written", "records": [], "result": judged})
	var after: Control = _AfterRun.new()
	after.call("setup", driver, local, "", true, false, false, {}, {})
	root.add_child(after)
	var note: Label = null
	var waited := 0.0
	while waited < 15.0:
		note = after.get("_haul_note") as Label
		if note != null and not note.text.is_empty():
			break
		await create_timer(0.25).timeout
		waited += 0.25
	if not _ok(note != null and not note.text.is_empty(), "the verdict's haul line shows (%s)" % ("agreeing" if agree else "differing")):
		after.queue_free()
		driver.queue_free()
		return
	await process_frame
	await process_frame
	_ok(note.text.contains("AGREES") == agree, "the haul line says the screen and the verdict %s: %s" % ["agree" if agree else "differ", note.text])
	var box: VBoxContainer = after.get("_party_box")
	var rows: Array[Node] = []
	for c in box.get_children():
		if not c.is_queued_for_deletion():
			rows.append(c)
	_ok(rows.size() == 3, "three party rows (%d)" % rows.size())
	for i in mini(rows.size(), (judged["delvers"] as Array).size()):
		var r: Dictionary = judged["delvers"][i]
		var words := _texts(rows[i])
		var who := "slot %d" % i
		if bool(r["alive"]):
			_ok(words.contains("%s SHARDS" % UiKit.num(int(r.get("shards", 0)))), "%s shows the verdict's %d shards: %s" % [who, int(r.get("shards", 0)), words])
			_ok(words.contains("RETURNED"), "%s returned" % who)
		else:
			var cause := String(Content.monster(String((r["death"] as Dictionary).get("cause", ""))).get("name", "")).to_upper()
			_ok(words.contains("FELL TO %s" % cause), "%s fell to %s: %s" % [who, cause, words])
			_ok(words.contains("HAUL LOST") and not words.contains(" SHARDS"), "%s's haul is lost: %s" % [who, words])
		_ok(words.contains("+%d XP" % int(r.get("xpGained", 0))), "%s's XP is the verdict's" % who)
		_ok(words.contains("LV"), "%s's level shows" % who)
		var icons := _count_icons(rows[i])
		_ok(icons - 1 >= (r.get("firstKills", []) as Array).size(), "%s shows a mark for each first kill (%d)" % [who, (r.get("firstKills", []) as Array).size()])
	var shot := _arg("--shot")
	if agree and not shot.is_empty() and DisplayServer.get_name() != "headless":
		await create_timer(1.5).timeout
		await process_frame
		var image := root.get_texture().get_image()
		if image != null:
			image.save_png(shot)
			print("haul: saved ", shot)
	after.queue_free()
	driver.queue_free()
	await process_frame


func _texts(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + " | "
	for c in n.get_children():
		out += _texts(c)
	return out


func _count_icons(n: Node) -> int:
	var count := 0
	for c in n.get_children():
		if c is TextureRect and (c as TextureRect).custom_minimum_size.x >= 16:
			count += 1
		count += _count_icons(c)
	return count
