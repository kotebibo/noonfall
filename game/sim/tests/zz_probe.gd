extends SceneTree
func _init() -> void:
	for id in ["vanguard_b1", "striker_b1", "ranger_b1", "mender_b1", "caster_b1"]:
		for pat in [0, Pilot.NEVER_DODGES]:
			var t0 := Time.get_ticks_msec()
			var sim := Sim.create({"seed": Seeds.sha256(("margin:1:" + id).to_utf8_buffer()), "rift": 1, "party": [{"slot": 0, "sheet": Content.baseline(id).duplicate(true)}]})
			# Only the warden and his hall: the rest of the rift is not the benchmark.
			var w: Monster = null
			for m in sim.monsters:
				if m.role == "warden":
					w = m
			sim.monsters = [w]
			var d := sim.delvers[0]
			d.x = (32 + 200) << 16
			d.y = (16 + 300) << 16
			var first := -1
			while not sim.is_over() and sim.tick < 14400:
				sim.step(Pilot.decide(sim, 0, pat))
				if first < 0 and w.target >= 0:
					first = sim.tick
			var r := sim.result()
			print(id, " pat=", pat, " cause=", d.death_cause, " cold=", d.cold, " seal=", sim.seal_tick, " whp=", w.hp, "/", w.max_hp, " outcome=", r["outcome"], " ticks=", sim.tick, " first=", first, " clear=", r["clearTick"], " T=", int(r["clearTick"]) - first if int(r["clearTick"]) > 0 else -1, " hp=", d.hp, " ms=", Time.get_ticks_msec() - t0)
	quit()
