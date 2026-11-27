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
		{"name": "training_solo", "kits": ["striker"], "seed_tag": 101},
		{"name": "training_trio", "kits": ["vanguard", "striker", "ranger"], "seed_tag": 102},
		{"name": "training_five", "kits": ["vanguard", "striker", "ranger", "striker", "vanguard"], "seed_tag": 103},
	]
	for c: Dictionary in cases:
		var kits: Array[String] = []
		kits.assign(c["kits"])
		var seed := _seed(int(c["seed_tag"]))
		var party: Array = []
		for slot in kits.size():
			party.append({"slot": slot, "kit": kits[slot]})
		var sim := Sim.create({"seed": seed, "rift": 0, "class": 0, "party": party})
		var log := Nfl.new()
		log.sim_version = Sim.SIM_VERSION
		log.players = kits.size()
		log.seed = seed
		log.loadout_hashes = sim.loadout_hashes()
		while not sim.is_over() and sim.tick < 6000:
			var row := Pilot.row(sim)
			log.add_row(row)
			sim.step(row)
		var bytes := log.to_bytes()
		var f := FileAccess.open(out_dir.path_join(String(c["name"]) + ".nfl"), FileAccess.WRITE)
		f.store_buffer(bytes)
		f.close()
		var result := Resim.replay(Nfl.from_bytes(bytes), PackedStringArray(kits))
		var loadouts: Array[String] = []
		for h in log.loadout_hashes:
			loadouts.append(h.hex_encode())
		vectors.append({
			"file": String(c["name"]) + ".nfl", "kits": kits, "seed": seed.hex_encode(), "players": kits.size(),
			"fileBytes": bytes.size(), "headerHash": Nfl._sha(log.header_bytes()).hex_encode(),
			"loadoutHashes": loadouts, "result": result,
		})
	var kits_canonical := {}
	var kit_ids := Content.table("kits").keys()
	kit_ids.sort()
	for id: String in kit_ids:
		kits_canonical[id] = {
			"canonicalJson": Content.canonical_json(Content.kit(id)),
			"loadoutHash": Content.loadout_hash(id, Sim.SIM_VERSION).hex_encode(),
		}
	var doc := {"simVersion": Sim.SIM_VERSION, "runs": vectors, "kits": kits_canonical}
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
