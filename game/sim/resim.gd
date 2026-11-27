extends SceneTree
## Server-side verification: re-runs a recorded run with the same simulation the players ran
## and prints what it produced (contract C5 in docs/CONTRACTS.md). The server runs:
##   godot --headless --path game -s res://sim/resim.gd -- --in run.nfl --kits vanguard,striker --out result.json
## Exit code 0 = replayed; 1 = the file could not be replayed ({"error": "..."}).

const HASH_EVERY := 30


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var in_path := ""
	var out_path := ""
	var kits := PackedStringArray()
	for i in args.size() - 1:
		match args[i]:
			"--in":
				in_path = args[i + 1]
			"--out":
				out_path = args[i + 1]
			"--kits":
				kits = args[i + 1].split(",", false)
	var result := run(in_path, kits)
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


static func run(in_path: String, kits: PackedStringArray) -> Dictionary:
	var data := FileAccess.get_file_as_bytes(in_path)
	if data.is_empty():
		return {"error": "cannot read " + in_path}
	return replay(Nfl.from_bytes(data), kits)


## Replays a parsed log. Shared with the tests so they exercise the same path as the server.
static func replay(log: Nfl, kits: PackedStringArray) -> Dictionary:
	if not log.error.is_empty():
		return {"error": log.error}
	if log.sim_version != Sim.SIM_VERSION:
		return {"error": "sim version %d, this build is %d" % [log.sim_version, Sim.SIM_VERSION]}
	if kits.size() != log.players:
		return {"error": "expected %d kits, got %d" % [log.players, kits.size()]}
	var party: Array = []
	for slot in log.players:
		if Content.kit(kits[slot]).is_empty():
			return {"error": "unknown kit " + kits[slot]}
		party.append({"slot": slot, "kit": kits[slot]})
	var sim := Sim.create({"seed": log.seed, "rift": log.rift, "class": log.run_class, "party": party})
	var expected := sim.loadout_hashes()
	for slot in log.players:
		if expected[slot] != log.loadout_hashes[slot]:
			return {"error": "loadout hash mismatch in slot %d" % slot}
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
		"outcome": String(res["outcome"]),
		"deaths": int(res["deaths"]),
		"bossHp": int(res["bossHp"]),
		"inputHash": log.input_hash().hex_encode(),
		"stateHash": sim.state_hash().hex_encode(),
		"hashes": hashes,
		"ignoredRows": ignored,
	}
