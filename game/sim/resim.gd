extends SceneTree
## Server-side verification: re-runs a recorded run with the same simulation the players ran
## and prints what it produced (contract C5 in docs/CONTRACTS.md). The server runs:
##   godot --headless --path game -s res://sim/resim.gd -- --in run.nfl --sheets run.sheets.json --out result.json
## run.sheets.json is a JSON array of C9 sheets in slot order; each must match its sheet hash in the header.
## It writes the C5 result.json, with a C11 entry per delver.
## Exit code 0 = replayed; 1 = the file could not be replayed ({"error": "..."}).

const HASH_EVERY := 30


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var in_path := ""
	var out_path := ""
	var sheets_path := ""
	for i in args.size() - 1:
		match args[i]:
			"--in":
				in_path = args[i + 1]
			"--out":
				out_path = args[i + 1]
			"--sheets":
				sheets_path = args[i + 1]
	var result := run(in_path, sheets_path)
	var text := JSON.stringify(result)
	if out_path.is_empty():
		print(text)
	else:
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f == null:
			printerr("resim: cannot write " + out_path)
			quit(1)
			return
		f.store_string(text)
		f.close()
	quit(1 if result.has("error") else 0)


static func run(in_path: String, sheets_path: String) -> Dictionary:
	var data := FileAccess.get_file_as_bytes(in_path)
	if data.is_empty():
		return {"error": "cannot read " + in_path}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(sheets_path))
	if not parsed is Array:
		return {"error": "cannot read a JSON array of sheets from " + sheets_path}
	return replay(Nfl.from_bytes(data), parsed)


## Replays a parsed log. Shared with the tests so they exercise the same path as the server.
static func replay(log: Nfl, sheets: Array) -> Dictionary:
	if not log.error.is_empty():
		return {"error": log.error}
	if log.sim_version != Sim.SIM_VERSION:
		return {"error": "sim version %d, this build is %d" % [log.sim_version, Sim.SIM_VERSION]}
	if sheets.size() != log.players:
		return {"error": "expected %d sheets, got %d" % [log.players, sheets.size()]}
	var party: Array = []
	for slot in log.players:
		party.append({"slot": slot, "sheet": sheets[slot]})
	var config := {"seed": log.seed, "rift": log.rift, "party": party}
	var why := Sim.config_error(config)
	if not why.is_empty():
		return {"error": why}
	var sim := Sim.create(config)
	var expected := sim.sheet_hashes()
	for slot in log.players:
		if expected[slot] != log.sheet_hashes[slot]:
			return {"error": "sheet hash mismatch in slot %d" % slot}
	var hashes: Array[String] = []
	var ignored := 0
	for t in log.ticks():
		if sim.is_over():
			ignored += 1
			continue
		sim.step(log.row(t))
		if sim.tick % HASH_EVERY == 0 or sim.is_over():
			hashes.append(sim.state_hash().slice(0, 8).hex_encode())
	var res := sim.result()
	return {
		"simVersion": Sim.SIM_VERSION,
		"ticks": int(res["ticks"]),
		"clearTick": int(res["clearTick"]),
		"outcome": String(res["outcome"]),
		"deaths": int(res["deaths"]),
		"bossHp": int(res["bossHp"]),
		"inputHash": log.input_hash().hex_encode(),
		"stateHash": sim.state_hash().hex_encode(),
		"hashes": hashes,
		"ignoredRows": ignored,
		"delvers": res["delvers"],
		"items": res["items"],
	}
