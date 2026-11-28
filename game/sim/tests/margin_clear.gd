extends SceneTree
## The Margin Rule's clear times for one class (The Margin Rule, T-010 and T-056; the release gate
## tools/test-margin.sh runs one of these per class and margin_gate.gd judges them):
##   godot --headless --path game -s res://sim/tests/margin_clear.gd -- --class vanguard --out x.json
## The benchmark (the lead, 2026-11-28): the reference trio on the Rimehollow, a fixed seed, the
## measured character in slot 0 and Baselines of the reference trio beside it; T runs from
## Hoarfang's first target to his death. Each character runs with the flawless pilot (patience 0);
## the class's health corner with the never-dodges pilot; its Baseline with the standard pilot.
## Written per character: T, or -1 when the run did not clear.

const TRIO: Array[String] = ["vanguard", "striker", "ranger"]
const MAX_TICKS := 16200
const STANDARD_PATIENCE := 6


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var cls := ""
	var out_path := ""
	var samples := 2
	var i := 0
	while i + 1 < args.size():
		match args[i]:
			"--class":
				cls = args[i + 1]
			"--out":
				out_path = args[i + 1]
			"--samples":
				samples = int(args[i + 1])
		i += 2
	if cls.is_empty() or out_path.is_empty():
		printerr("margin_clear: --class and --out are required")
		quit(2)
		return
	var b := Margin.band(1)
	var base := Content.baseline("%s_b1" % cls)
	var corners := Margin.corners(b, cls)
	var chars := {"baseline": base}
	for kind: String in corners:
		chars[kind] = corners[kind]
	# M1's extreme rolls: the damage and floor corners' rolls as fresh level-1 characters.
	var rolls := Margin.extreme_rolls(b, cls)
	for kind: String in rolls:
		chars[kind] = rolls[kind]
	var k := 0
	for s: Dictionary in Margin.random_set(b, 200):
		if String(s["class"]) == cls and k < samples:
			chars["sample_%d" % k] = s
			k += 1
	var times := {}
	var t0 := Time.get_ticks_msec()
	for name: String in chars:
		times[name] = clear_time(chars[name], cls, 0)
	var doc := {"class": cls, "flawless": times,
			"neverDodges": clear_time(corners["health"], cls, Pilot.NEVER_DODGES),
			"standard": clear_time(base, cls, STANDARD_PATIENCE), "ms": Time.get_ticks_msec() - t0}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(doc, "  ") + "\n")
	f.close()
	print("margin_clear: ", cls, " ", JSON.stringify(times))
	quit()


## T for `sheet` in slot 0 with the benchmark trio, or -1 when it does not clear (-2: illegal).
static func clear_time(sheet: Dictionary, cls: String, patience: int) -> int:
	var party: Array = [{"slot": 0, "sheet": sheet}]
	for other in TRIO:
		if other != cls and party.size() < 3:
			party.append({"slot": party.size(), "sheet": Content.baseline(other + "_b1").duplicate(true)})
	var sim := Sim.create({"seed": Seeds.sha256("margin:benchmark:1".to_utf8_buffer()), "rift": 1, "party": party})
	if sim == null:
		printerr("margin_clear: an illegal sheet for ", cls)
		return -2
	var warden: Monster = null
	for m in sim.monsters:
		if m.role == "warden":
			warden = m
	var first := -1
	while not sim.is_over() and sim.tick < MAX_TICKS:
		var row := PackedByteArray()
		for d in sim.delvers:
			row.append_array(Pilot.decide(sim, d.slot, patience))
		sim.step(row)
		if first < 0 and warden != null and warden.w_started:
			first = sim.tick             # Hoarfang's fight clock: his first target
	var res := sim.result()
	if String(res["outcome"]) != "clear" or first < 0:
		return -1
	return int(res["clearTick"]) - first
