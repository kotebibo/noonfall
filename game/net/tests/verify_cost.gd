extends SceneTree
## The verifier's cost per tick (T-061, for the Verification Pipeline note): plays one to five
## Baseline delvers with the reference pilot on a Bell descent of Floor 1 and in the Rimehollow,
## writes each run's log, then times the headless re-run of that log exactly as the server runs
## it (resim.gd's replay: the salt derived each tick, a state hash every 30 ticks):
##   godot --headless --path game -s res://net/tests/verify_cost.gd -- [--ticks 3000] [--out cost.json]
## Wall-clock timing is fine here: this is a measuring tool, never part of a result.

const CLASSES: Array[String] = ["vanguard_b1", "striker_b1", "ranger_b1", "mender_b1", "caster_b1"]
const SECRET := "noonfall example secret"
const BELL := 987654


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var ticks := 3000
	var out_path := ""
	for i in args.size() - 1:
		match args[i]:
			"--ticks":
				ticks = int(args[i + 1])
			"--out":
				out_path = args[i + 1]
	var rows: Array = []
	for place: String in ["floor1", "rimehollow"]:
		for players in range(1, 6):
			var row := measure(place, players, ticks)
			rows.append(row)
			print("%s  %d delvers  %d ticks  re-run %d us/tick mean, %d us worst  (%s)" % [place, players, row["ticks"], row["meanUs"], row["worstUs"], row["outcome"]])
	if not out_path.is_empty():
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	quit()


static func _party(players: int) -> Array:
	var party: Array = []
	for slot in players:
		var sheet: Dictionary = Content.baseline(CLASSES[slot]).duplicate(true)
		sheet["asset"] = "cost_%d" % slot
		party.append({"slot": slot, "sheet": sheet})
	return party


## Plays `ticks` ticks (or to the end) with the pilot, then re-runs the log and times each step.
static func measure(place: String, players: int, ticks: int) -> Dictionary:
	var party := _party(players)
	var sheets: Array = []
	for m: Dictionary in party:
		sheets.append(m["sheet"])
	var log := Nfl.new()
	log.version = 2
	log.sim_version = Sim.SIM_VERSION
	log.players = players
	var bell_seed := Seeds.bell_seed(SECRET, BELL)
	var config := {}
	if place == "floor1":
		var party_id := "cost_0"
		config = {"seed": Seeds.floor_seed(bell_seed, 1), "party_seed": Seeds.party_seed(bell_seed, party_id), "floor": 1,
				"bell": BELL, "bell_offset": 0, "tether": true, "rift_cooldown": 0, "party": party}
		log.seed = config["seed"]
		log.rift = 1
		log.flags = Nfl.FLAG_BELL | Nfl.FLAG_TETHERED | Nfl.FLAG_SALTED
		log.bell = BELL
		log.party_seed = config["party_seed"]
	else:
		config = {"seed": Seeds.sha256("cost".to_ascii_buffer()), "rift": 1, "party": party}
		log.seed = config["seed"]
		log.rift = 1
	var sim := Sim.create(config)
	for h in sim.sheet_hashes():
		log.sheet_hashes.append(h)
	var key := Seeds.salt_key(bell_seed, "cost_0")
	var n := 0
	while not sim.is_over() and n < ticks:
		var row := Pilot.row(sim)
		var stamps := PackedByteArray()
		if log.salted():
			stamps = PackedByteArray([Sim.STAMP_SALT, 4])
			stamps.append_array(Seeds.salt(key, n + 1))
		sim.step(row, stamps)
		log.add_row(row)
		n += 1
	# The re-run, timed tick by tick as resim.gd replays it.
	var parsed := Nfl.from_bytes(log.to_bytes())
	var replay := Sim.create(config)
	var worst := 0
	var t0 := Time.get_ticks_usec()
	for t in parsed.ticks():
		var stamps := PackedByteArray()
		if parsed.salted():
			stamps = PackedByteArray([Sim.STAMP_SALT, 4])
			stamps.append_array(Seeds.salt(key, t + 1))
		var a := Time.get_ticks_usec()
		replay.step(parsed.row(t), stamps)
		if replay.tick % 30 == 0 or replay.is_over():
			replay.state_hash()
		worst = maxi(worst, Time.get_ticks_usec() - a)
	var total := Time.get_ticks_usec() - t0
	return {"place": place, "players": players, "ticks": parsed.ticks(), "meanUs": total / maxi(1, parsed.ticks()), "worstUs": worst,
			"outcome": String(replay.result()["outcome"]), "logBytes": log.to_bytes().size()}
