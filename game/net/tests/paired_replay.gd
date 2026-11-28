extends SceneTree
## Paired replay of a relayed run (T-059): feeds each client's `hello`, `start` and the TICK
## frames it received, byte for byte, into a LockstepClient with no socket, and reports what its
## simulation reached, so the server test can hold it against the other clients and the
## headless re-run of the relay's log. Run by server/test/net/paired.test.ts:
##   godot --headless --path game -s res://net/tests/paired_replay.gd -- --in a.json[,b.json] --out out.json
## Each input file is {"slot": int, "start": {...C4 start}, "frames": ["<hex>", ...]}. The output
## is [{"slot", "tick", "hashes": ["<16 hex>" every 30 ticks], "ignoredStamps", "phase"}].


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var ins := ""
	var out_path := ""
	for i in args.size() - 1:
		match args[i]:
			"--in":
				ins = args[i + 1]
			"--out":
				out_path = args[i + 1]
	var results: Array = []
	for path in ins.split(","):
		results.append(replay(FileAccess.get_file_as_string(path)))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		printerr("paired_replay: cannot write " + out_path)
		quit(1)
		return
	f.store_string(JSON.stringify(results))
	f.close()
	quit(0)


static func replay(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return {"error": "not a JSON object"}
	var spec: Dictionary = parsed
	var slot := int(spec.get("slot", 0))
	var client := LockstepClient.new()
	var hashes: Array[String] = []
	client.ticked.connect(func(s: Sim) -> void:
		if s.tick % NetProtocol.HASH_EVERY == 0:
			hashes.append(s.state_hash().slice(0, 8).hex_encode()))
	client._receive(JSON.stringify({"t": "hello", "room": "PAIR", "slot": slot}).to_utf8_buffer(), true)
	client._receive(JSON.stringify(spec.get("start", {})).to_utf8_buffer(), true)
	for h: Variant in spec.get("frames", []):
		client._receive(str(h).hex_decode(), false)
		client._apply_rows()
	while client.phase == LockstepClient.Phase.RUNNING and client._rows.size() > 0:
		client._apply_rows()
	var out := {"slot": slot, "tick": client.sim.tick if client.sim != null else -1, "hashes": hashes,
			"ignoredStamps": client.sim.ignored_stamps if client.sim != null else -1,
			"phase": LockstepClient.Phase.keys()[client.phase]}
	client.free()
	return out
