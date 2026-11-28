extends SceneTree
## Measures the cost of a five-player Bell descent of the whole Floor 1 (T-050, for T-061's budget):
##   godot --headless --path game -s res://sim/tests/floor_cost.gd
## Wall-clock timing is fine here: this is a measuring tool, never part of a result.
func _init() -> void:
	var bs := Seeds.bell_seed("noonfall example secret", 987654)
	var party: Array = []
	var ids := ["vanguard_b1", "striker_b1", "ranger_b1", "vanguard_b1", "striker_b1"]
	for slot in ids.size():
		var sh: Dictionary = Content.baseline(ids[slot]).duplicate(true)
		sh["asset"] = "perf_%d" % slot
		party.append({"slot": slot, "sheet": sh})
	var sim := Sim.create({"seed": Seeds.floor_seed(bs, 1), "party_seed": Seeds.party_seed(bs, "perf_0"), "floor": 1, "bell": 987654,
			"bell_offset": 0, "tether": true, "rift_cooldown": 0, "next_seeds": [Seeds.floor_seed(bs, 2)], "party": party})
	print("monsters at start: ", sim.monsters.size())
	var t0 := Time.get_ticks_usec()
	var worst := 0
	var n := 0
	while not sim.is_over() and n < 21600:
		var row := Pilot.row(sim)
		var a := Time.get_ticks_usec()
		sim.step(row)
		var b := Time.get_ticks_usec()
		worst = maxi(worst, b - a)
		n += 1
	var total := Time.get_ticks_usec() - t0
	var h0 := Time.get_ticks_usec()
	for _k in 100:
		sim.state_hash()
	var hash_us := (Time.get_ticks_usec() - h0) / 100
	print("ticks %d  mean %d us/tick  worst %d us  state_hash %d us  monsters %d  outcome %s" % [n, total / n, worst, hash_us, sim.monsters.size(), sim.result()["outcome"]])
	quit()
