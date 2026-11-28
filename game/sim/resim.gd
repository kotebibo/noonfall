extends SceneTree
## Server-side verification: re-runs a recorded run with the same simulation the players ran
## and prints what it produced (contract C5 in docs/CONTRACTS.md). The server runs:
##   godot --headless --path game -s res://sim/resim.gd -- --in run.nfl --sheets run.sheets.json [--bell-seed <64 hex>] --out result.json
## run.sheets.json is a JSON array of C9 sheets in slot order; each must match its sheet hash in the header.
## It writes the C5 result.json, with a C11 entry per delver.
## A Bell descent (C12) needs --bell-seed: the header's floor seed and party seed are checked
## against it, each tick's salt is derived from it, and every warden_roll against its draws.
## Exit code 0 = replayed; 1 = the file could not be replayed ({"error": "..."}).

const HASH_EVERY := 30


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var in_path := ""
	var out_path := ""
	var sheets_path := ""
	var bell_hex := ""
	for i in args.size() - 1:
		match args[i]:
			"--in":
				in_path = args[i + 1]
			"--out":
				out_path = args[i + 1]
			"--sheets":
				sheets_path = args[i + 1]
			"--bell-seed":
				bell_hex = args[i + 1]
	var result := run(in_path, sheets_path, bell_hex)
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


static func run(in_path: String, sheets_path: String, bell_hex: String = "") -> Dictionary:
	var data := FileAccess.get_file_as_bytes(in_path)
	if data.is_empty():
		return {"error": "cannot read " + in_path}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(sheets_path))
	if not parsed is Array:
		return {"error": "cannot read a JSON array of sheets from " + sheets_path}
	var bell_seed := PackedByteArray()
	if not bell_hex.is_empty():
		bell_seed = bell_hex.hex_decode()
		if bell_seed.size() != 32:
			return {"error": "--bell-seed is not 64 hex digits"}
	return replay(Nfl.from_bytes(data), parsed, bell_seed)


## Replays a parsed log. Shared with the tests so they exercise the same path as the server.
static func replay(log: Nfl, sheets: Array, bell_seed: PackedByteArray = PackedByteArray()) -> Dictionary:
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
	var salt_key := PackedByteArray()
	var party_id := ""
	if log.bell_descent():
		if bell_seed.size() != 32:
			return {"error": "a Bell descent needs --bell-seed"}
		party_id = String((sheets[0] as Dictionary).get("asset", "")) if sheets[0] is Dictionary else ""
		if log.seed != Seeds.floor_seed(bell_seed, log.rift):
			return {"error": "the header's seed is not floor %d of this Bell" % log.rift}
		if log.party_seed != Seeds.party_seed(bell_seed, party_id):
			return {"error": "the header's party seed is not that of party " + party_id}
		salt_key = Seeds.salt_key(bell_seed, party_id)
		var below: Array = []
		for n in Sim.floors_below(log.rift):
			below.append(Seeds.floor_seed(bell_seed, n))
		config = {"seed": log.seed, "floor": log.rift, "bell": log.bell, "bell_offset": log.bell_offset,
				"party_seed": log.party_seed, "tether": log.flags & Nfl.FLAG_TETHERED != 0,
				"rift_cooldown": log.rift_cooldown, "next_seeds": below, "party": party}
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
	var reactions := Reactions.new(sim.delvers.size())
	for t in log.ticks():
		if sim.is_over():
			ignored += 1
			continue
		var stamps := PackedByteArray()
		if log.salted():
			stamps.append_array(PackedByteArray([Sim.STAMP_SALT, 4]))
			stamps.append_array(Seeds.salt(salt_key, t + 1))
		var written := log.stamps_at(t)
		var bad := _forged_roll(written, bell_seed, party_id, log.bell)
		if not bad.is_empty():
			return {"error": bad}
		stamps.append_array(written)
		sim.step(log.row(t), stamps)
		reactions.observe(sim)
		if sim.tick % HASH_EVERY == 0 or sim.is_over():
			hashes.append(sim.state_hash().slice(0, 8).hex_encode())
	var res := sim.result()
	# Each delver's reaction history (Reactions): read by net's flags, never part of the result.
	for k in (res["delvers"] as Array).size():
		res["delvers"][k]["reactions"] = reactions.out[k]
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
		"bell": int(res["bell"]),
		"floor": int(res["floor"]),
		"opening": res["opening"],
		"rifts": res["rifts"],
		"idle": bool(res["idle"]),
		"ignoredStamps": int(res["ignoredStamps"]),
	}


## "" unless a warden_roll among `records` differs from its derivation (C13), or a relic_pick's pick
## from that of the warden_roll before it (C13 M3: the mask is the relay's observation and stands),
## else the reason.
static func _forged_roll(records: PackedByteArray, bell_seed: PackedByteArray, party_id: String, bell: int = -1) -> String:
	var at := 0
	var rift := -1
	var opening := 0
	while at + 2 <= records.size():
		var kind := records[at]
		var size := records[at + 1]
		if kind == Sim.STAMP_WARDEN_ROLL and at + 8 <= records.size():
			rift = records.decode_u16(at + 2)
			opening = records[at + 4]
			var want := Seeds.chief_draws(bell_seed, rift - Seeds.CHIEF_RIFT, party_id) if rift >= Seeds.CHIEF_RIFT \
					else Seeds.warden_draws(bell_seed, rift, opening, party_id)
			if bell_seed.size() != 32 or [records[at + 5], records[at + 6], records[at + 7]] != [want[0], want[1], want[2]]:
				return "a warden_roll for rift %d is not its derivation" % rift
		elif kind == Sim.STAMP_LORD_WAKE and at + 4 <= records.size():
			# C13 M4: the schedule bounds the relay; a lord is awake in Bell b when b mod interval = phase.
			var meta := Content.lord_by_number(records[at + 2])
			if meta.is_empty() or bell < 0 or bell % maxi(1, int(meta.get("interval", 1))) != int(meta.get("phase", 0)):
				return "a lord_wake for lord %d off its schedule" % records[at + 2]
		elif kind == Sim.STAMP_RELIC_PICK and rift >= 0 and at + 6 <= records.size():
			var want_pick := Seeds.chief_pick(bell_seed, rift - Seeds.CHIEF_RIFT, party_id) if rift >= Seeds.CHIEF_RIFT \
					else Seeds.relic_pick(bell_seed, rift, opening, party_id)
			if bell_seed.size() != 32 or records.decode_u32(at + 2) != want_pick:
				return "a relic_pick for rift %d is not its derivation" % rift
		at += 2 + size
	return ""
