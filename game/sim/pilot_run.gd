extends SceneTree
## Headless harness that plays a party of C9 sheets with Pilot.decide and writes the run log
## (contract C3) plus the sidecar of sheets the server's resim needs:
##   godot --headless --path game -s res://sim/pilot_run.gd -- \
##       --sheets vanguard_b1,striker_b1,ranger_b1 --rift 0 --seed 21 \
##       --patience 0 --out run
## Writes `run.nfl` and `run.sheets.json` next to each other. Prints one line of summary:
##   "pilot_run: <outcome> ticks=<n> clearTick=<n> deaths=<n> state=<hex12>".
## --fresh plays level-one characters with no prior kills, XP or essences.
## --never-dodges picks the Pilot.NEVER_DODGES variant (ignores telegraphs). The input
## is the same shape every tick (contract C2) so the output replays bit-for-bit under resim.
## --lead N plays as an online client with N ticks of input delay: each record is decided
## with Pilot.decide's look-ahead (lead_ticks = N) and applied N ticks later.

const DEFAULT_MAX_TICKS := 30 * 60 * 30


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var sheets_arg := "vanguard_b1,striker_b1,ranger_b1"
	var rift := 0
	var seed_tag := 21
	var patience := 0
	var out_base := "run"
	var max_ticks := DEFAULT_MAX_TICKS
	var never_dodges := false
	var fresh := false
	var lead := 0
	var i := 0
	while i < args.size():
		if args[i] not in ["--never-dodges", "--fresh"] and (i + 1 >= args.size() or args[i + 1].begins_with("--")):
			printerr("pilot_run: missing value for " + args[i])
			quit(1)
			return
		if args[i] in ["--rift", "--seed", "--patience", "--max-ticks", "--lead"] and not args[i + 1].is_valid_int():
			printerr("pilot_run: expected an integer for " + args[i])
			quit(1)
			return
		match args[i]:
			"--sheets":
				sheets_arg = args[i + 1]
				i += 2
			"--rift":
				rift = int(args[i + 1])
				i += 2
			"--seed":
				seed_tag = int(args[i + 1])
				i += 2
			"--patience":
				patience = int(args[i + 1])
				i += 2
			"--out":
				out_base = args[i + 1]
				i += 2
			"--max-ticks":
				max_ticks = int(args[i + 1])
				i += 2
			"--lead":
				lead = maxi(0, int(args[i + 1]))
				i += 2
			"--fresh":
				fresh = true
				i += 1
			"--never-dodges":
				never_dodges = true
				i += 1
			_:
				printerr("pilot_run: unknown argument " + args[i])
				quit(1)
				return
	var ids: Array[String] = []
	for id in sheets_arg.split(","):
		var trimmed := id.strip_edges()
		if not trimmed.is_empty():
			ids.append(trimmed)
	if ids.is_empty():
		printerr("pilot_run: no sheets given")
		quit(1)
		return
	var pilot_patience := Pilot.NEVER_DODGES if never_dodges else patience
	var summary := play(ids, rift, seed_tag, pilot_patience, out_base, max_ticks, fresh, lead)
	if summary.has("error"):
		printerr("pilot_run: " + String(summary["error"]))
		quit(1)
		return
	print("pilot_run: %s ticks=%d clearTick=%d deaths=%d state=%s" % [
		summary["outcome"], summary["ticks"], summary["clearTick"],
		summary["deaths"], summary["state"]])
	quit(0)


## Plays `ids` on `rift` from `seed_tag` and writes `<out_base>.nfl` + `<out_base>.sheets.json`.
## Returns the end summary, or {"error": "..."} on a write failure or bad config.
static func play(ids: Array[String], rift: int, seed_tag: int, patience: int,
		out_base: String, max_ticks: int, fresh: bool = false, lead: int = 0) -> Dictionary:
	var sheets: Array = []
	for id in ids:
		var sheet := Content.baseline(id)
		if sheet.is_empty():
			return {"error": "unknown baseline: " + id}
		var member := sheet.duplicate(true)
		if fresh:
			member["level"] = 1
			member["xp"] = 0
			member["firstKills"] = []
			member["essences"] = []
		sheets.append(member)
	var party: Array = []
	for slot in sheets.size():
		party.append({"slot": slot, "sheet": sheets[slot]})
	var seed := seed_bytes(seed_tag)
	var config := {"seed": seed, "rift": rift, "party": party}
	var why := Sim.config_error(config)
	if not why.is_empty():
		return {"error": why}
	var sim := Sim.create(config)
	var log := Nfl.new()
	log.sim_version = Sim.SIM_VERSION
	log.players = ids.size()
	log.seed = seed
	log.rift = rift
	log.sheet_hashes = sim.sheet_hashes()
	var queue: Array[PackedByteArray] = []
	for _k in lead:
		queue.append(SimInput.neutral_row(ids.size()))
	while not sim.is_over() and sim.tick < max_ticks:
		queue.append(decide_row(sim, patience, lead))
		var row: PackedByteArray = queue.pop_front()
		log.add_row(row)
		sim.step(row)
	var nfl_path := out_base + ".nfl"
	var sheets_path := out_base + ".sheets.json"
	var f := FileAccess.open(nfl_path, FileAccess.WRITE)
	if f == null:
		return {"error": "cannot write " + nfl_path}
	f.store_buffer(log.to_bytes())
	f.close()
	f = FileAccess.open(sheets_path, FileAccess.WRITE)
	if f == null:
		return {"error": "cannot write " + sheets_path}
	f.store_string(JSON.stringify(sheets))
	f.close()
	var res := sim.result()
	return {
		"outcome": String(res["outcome"]),
		"ticks": int(res["ticks"]),
		"clearTick": int(res["clearTick"]),
		"deaths": int(res["deaths"]),
		"state": sim.state_hash().slice(0, 6).hex_encode(),
	}


## One row from Pilot.decide for every slot, at the given patience and look-ahead.
static func decide_row(sim: Sim, patience: int, lead: int = 0) -> PackedByteArray:
	var out := PackedByteArray()
	for d in sim.delvers:
		out.append_array(Pilot.decide(sim, d.slot, patience, lead))
	return out


## The 32-byte seed used by the sim tests, so a seed_tag reproduces the same run as in the suite.
static func seed_bytes(tag: int) -> PackedByteArray:
	var s := PackedByteArray()
	s.resize(32)
	for k in 32:
		s[k] = (tag * 31 + k * 7) & 0xFF
	return s
