extends SceneTree
## Plays a party of C9 sheets (a run's <id>.sheets.json) with the reference pilot, offline, on a
## few seeds, with the pilot's input landing `lag` ticks late as it does through the relay's
## input lead. Tells whether a party that wipes online would survive with no lag.
##   godot --headless --path game -s <repo>/tools/e2e/caves_probe.gd -- --sheets <file> --rift 2 --seeds 1-4 --lag 0 [--patience 0]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var opt := {}
	for i in range(0, args.size() - 1, 2):
		opt[args[i].trim_prefix("--")] = args[i + 1]
	var sheets: Variant = JSON.parse_string(FileAccess.get_file_as_string(String(opt["sheets"])))
	var rift := int(opt.get("rift", "2"))
	var lag := int(opt.get("lag", "0"))
	var patience := int(opt.get("patience", "0"))
	var span := String(opt.get("seeds", "1-4")).split("-")
	for tag in range(int(span[0]), int(span[span.size() - 1]) + 1):
		var party: Array = []
		for slot in (sheets as Array).size():
			party.append({"slot": slot, "sheet": (sheets as Array)[slot]})
		var seed := PackedByteArray()
		seed.resize(32)
		for k in 32:
			seed[k] = (tag * 31 + k * 7) & 0xFF
		var sim: Sim = Sim.create({"seed": seed, "rift": rift, "party": party})
		var queue: Array[PackedByteArray] = []
		var neutral := PackedByteArray()
		for d in sim.delvers:
			neutral.append_array(SimInput.neutral())
		for i in lag:
			queue.append(neutral)
		while not sim.is_over() and sim.tick < 18000:
			var row := PackedByteArray()
			for d in sim.delvers:
				row.append_array(Pilot.decide(sim, d.slot, patience))
			queue.append(row)
			sim.step(queue.pop_front())
		var res := sim.result()
		var deaths: PackedStringArray = []
		for d in sim.delvers:
			if not d.alive():
				deaths.append("slot %d" % d.slot)
		print("probe: seed %d lag %d -> %s at %d, deaths %d %s, xp %s" % [tag, lag, res["outcome"], res["ticks"], res["deaths"], deaths,
			", ".join(sim.delvers.map(func(d: Delver) -> String: return str(d.xp)))])
	quit(0)
