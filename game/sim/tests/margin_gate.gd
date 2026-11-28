extends SceneTree
## Judges margin_clear.gd's files (The Margin Rule, as tools/test-margin.sh runs it) and writes the
## clear times into docs/vectors/margins.json:
##   M1: per class, T(slower extreme roll) x 100 <= T(faster) x 108
##   M2: every character's T x 100 >= T(fastest Baseline) x 80
##   M3: the flawless pilot clears with every character; the never-dodges pilot fails with the health corner
##   Calibration: the standard pilot clears with every Baseline
## Prints MARGIN GATE PASSED, or each failure, and exits 1 on any.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := ""
	var out_path := ""
	var i := 0
	while i + 1 < args.size():
		match args[i]:
			"--in":
				dir = args[i + 1]
			"--out":
				out_path = args[i + 1]
		i += 2
	var docs := {}
	for cls in Margin.classes():
		var text := FileAccess.get_file_as_string(dir.path_join(cls + ".json"))
		var parsed: Variant = JSON.parse_string(text)
		if not parsed is Dictionary:
			print("FAIL  ", cls, ": no clear times")
			quit(1)
			return
		docs[cls] = Content.ints(parsed)
	var fails: Array[String] = []
	var fastest_base := 0x7FFFFFFF
	for cls: String in docs:
		var t: int = int(docs[cls]["flawless"]["baseline"])
		if t > 0:
			fastest_base = mini(fastest_base, t)
	for cls: String in docs:
		var doc: Dictionary = docs[cls]
		var times: Dictionary = doc["flawless"]
		for name: String in times:
			var t := int(times[name])
			if t < 0:
				fails.append("M3: the flawless pilot does not clear with %s %s" % [cls, name])
			elif t * 100 < fastest_base * 80:
				fails.append("M2: %s %s clears in %d, more than 20%% faster than the fastest Baseline's %d" % [cls, name, t, fastest_base])
		var hi := int(times.get("roll_high", -1))
		var lo := int(times.get("roll_low", -1))
		if hi > 0 and lo > 0 and maxi(hi, lo) * 100 > mini(hi, lo) * 108:
			fails.append("M1: %s's extreme rolls clear in %d and %d, more than 8%% apart" % [cls, hi, lo])
		if int(doc["neverDodges"]) >= 0:
			fails.append("M3: the never-dodges pilot clears with %s's health corner" % cls)
		if int(doc["standard"]) < 0:
			fails.append("Calibration: the standard pilot does not clear with %s's Baseline" % cls)
	var margins: Variant = JSON.parse_string(FileAccess.get_file_as_string(out_path))
	if margins is Dictionary:
		var clear := {"benchmark": "the reference trio on the Rimehollow, the character in slot 0, T from Hoarfang's first target to his death",
				"simVersion": Sim.SIM_VERSION, "fastestBaseline": fastest_base, "classes": docs}
		margins["clearTimes"] = clear
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(margins, "  ") + "\n")
		f.close()
	for line in fails:
		print("FAIL  ", line)
	if fails.is_empty():
		print("MARGIN GATE PASSED (fastest Baseline %d ticks)" % fastest_base)
	quit(1 if not fails.is_empty() else 0)
