extends SceneTree
## Writes the shared test vectors to docs/vectors/ (contract C3). The TypeScript codec in
## server/src/net/nfl.ts must reproduce every value in vectors.json from the .nfl files.
##   godot --headless --path game -s res://sim/tests/make_vectors.gd
## Regenerate whenever Sim.SIM_VERSION changes.

const Resim := preload("res://sim/resim.gd")


func _init() -> void:
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../docs/vectors").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var vectors: Array = []
	var cases: Array = [
		{"name": "training_solo", "sheets": ["striker_b1"], "seed_tag": 101},
		{"name": "training_trio", "sheets": ["vanguard_b1", "striker_b1", "ranger_b1"], "seed_tag": 102},
		{"name": "training_five", "sheets": ["vanguard_b1", "striker_b1", "ranger_b1", "striker_b1", "vanguard_b1"], "seed_tag": 103},
		{"name": "caves_solo", "sheets": ["striker_b1"], "seed_tag": 104, "rift": 2},
		{"name": "rimehollow_trio", "sheets": ["vanguard_b1", "striker_b1", "ranger_b1"], "seed_tag": 105, "rift": 1},
	]
	for c: Dictionary in cases:
		var ids: Array[String] = []
		ids.assign(c["sheets"])
		var seed := _seed(int(c["seed_tag"]))
		var sheets: Array = []
		var party: Array = []
		for slot in ids.size():
			sheets.append(Content.baseline(ids[slot]))
			party.append({"slot": slot, "sheet": sheets[slot]})
		var rift := int(c.get("rift", 0))
		var sim := Sim.create({"seed": seed, "rift": rift, "party": party})
		var log := Nfl.new()
		log.sim_version = Sim.SIM_VERSION
		log.players = ids.size()
		log.seed = seed
		log.rift = rift
		log.sheet_hashes = sim.sheet_hashes()
		while not sim.is_over() and sim.tick < 20000:
			var row := Pilot.row(sim)
			log.add_row(row)
			sim.step(row)
		var bytes := log.to_bytes()
		var f := FileAccess.open(out_dir.path_join(String(c["name"]) + ".nfl"), FileAccess.WRITE)
		f.store_buffer(bytes)
		f.close()
		var result := Resim.replay(Nfl.from_bytes(bytes), sheets)
		var hashes: Array[String] = []
		for h in log.sheet_hashes:
			hashes.append(h.hex_encode())
		vectors.append({
			"file": String(c["name"]) + ".nfl", "sheets": ids, "seed": seed.hex_encode(), "players": ids.size(), "rift": rift,
			"fileBytes": bytes.size(), "headerHash": Nfl._sha(log.header_bytes()).hex_encode(),
			"sheetHashes": hashes, "result": result,
		})
	var sheets_canonical := {}
	var sheet_ids := Content.table("baselines").keys()
	sheet_ids.sort()
	for id: String in sheet_ids:
		sheets_canonical[id] = {
			"canonicalJson": Content.canonical_json(Content.baseline(id)),
			"sheetHash": Content.sheet_hash(Content.baseline(id), Sim.SIM_VERSION).hex_encode(),
		}
	var doc := {"simVersion": Sim.SIM_VERSION, "runs": vectors, "sheets": sheets_canonical}
	var jf := FileAccess.open(out_dir.path_join("vectors.json"), FileAccess.WRITE)
	jf.store_string(JSON.stringify(doc, "  ") + "\n")
	jf.close()
	print("wrote %d vectors to %s" % [vectors.size(), out_dir])
	quit(0)


static func _seed(tag: int) -> PackedByteArray:
	var s := PackedByteArray()
	s.resize(32)
	for k in 32:
		s[k] = (tag * 31 + k * 7) & 0xFF
	return s
