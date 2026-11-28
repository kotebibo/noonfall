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
	var t0 := Time.get_ticks_msec()
	var margins := Margin.measure(1, 200)
	margins["measuredMs"] = Time.get_ticks_msec() - t0
	var mf := FileAccess.open(out_dir.path_join("margins.json"), FileAccess.WRITE)
	mf.store_string(JSON.stringify(margins, "  ") + "\n")
	mf.close()
	var bell_runs: Array = [_bell_run(out_dir)]
	_bell_json(out_dir)
	var doc := {"simVersion": Sim.SIM_VERSION, "runs": vectors, "bellRuns": bell_runs, "sheets": sheets_canonical}
	var jf := FileAccess.open(out_dir.path_join("vectors.json"), FileAccess.WRITE)
	jf.store_string(JSON.stringify(doc, "  ") + "\n")
	jf.close()
	print("wrote %d vectors to %s" % [vectors.size(), out_dir])
	quit(0)


const EXAMPLE_SECRET := "noonfall example secret"
const EXAMPLE_BELL := 987654
const EXAMPLE_PARTY := "9eX1gFbjZhY6qtf9qQemTfTrRYyNrnq5QZS95nujZX8V"


## One Bell descent in log v2 (C3, C13): two Baselines on Floor 1 of the example Bell, through the
## gate 900 ticks before the close so the log ends at Noonfall, salted, with an absent mark for
## slot 1 (ticks 100 to 300) and a warden roll at tick 500 (ignored: no open rift yet, T-052).
## Kept apart from "runs" (NFL1) until nfl.ts reads v2 (T-057).
static func _bell_run(out_dir: String) -> Dictionary:
	var ids: Array[String] = ["vanguard_b1", "ranger_b1"]
	var sheets: Array = []
	var party: Array = []
	for slot in ids.size():
		sheets.append(Content.baseline(ids[slot]))
		party.append({"slot": slot, "sheet": sheets[slot]})
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	var party_id := String(sheets[0]["asset"])
	var offset := 21600 - 900
	var cfg := {"seed": Seeds.floor_seed(bs, 1), "party_seed": Seeds.party_seed(bs, party_id), "floor": 1, "bell": EXAMPLE_BELL,
			"bell_offset": offset, "tether": true, "rift_cooldown": 0, "next_seeds": [Seeds.floor_seed(bs, 2)], "party": party}
	var sim := Sim.create(cfg)
	var log := Nfl.new()
	log.version = 2
	log.sim_version = Sim.SIM_VERSION
	log.players = ids.size()
	log.seed = cfg["seed"]
	log.rift = 1
	log.flags = Nfl.FLAG_BELL | Nfl.FLAG_TETHERED | Nfl.FLAG_SALTED
	log.bell = EXAMPLE_BELL
	log.bell_offset = offset
	log.party_seed = cfg["party_seed"]
	log.sheet_hashes = sim.sheet_hashes()
	var key := Seeds.salt_key(bs, party_id)
	var draws := Seeds.warden_draws(bs, 1, 0, party_id)
	var t := 0
	while not sim.is_over():
		var written := PackedByteArray()
		match t:
			100:
				written = PackedByteArray([Sim.STAMP_ABSENT, 2, 1, 1])
			300:
				written = PackedByteArray([Sim.STAMP_ABSENT, 2, 1, 0])
			500:
				written = PackedByteArray([Sim.STAMP_WARDEN_ROLL, 6, 1, 0, 0, draws[0], draws[1], draws[2]])
		if not written.is_empty():
			log.add_stamp(written)
		var row := Pilot.row(sim)
		log.add_row(row)
		sim.step(row, PackedByteArray([Sim.STAMP_SALT, 4]) + Seeds.salt(key, t + 1) + written)
		t += 1
	var bytes := log.to_bytes()
	var f := FileAccess.open(out_dir.path_join("bell_floor1_duo.nfl"), FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	var result := Resim.replay(Nfl.from_bytes(bytes), sheets, bs)
	var hashes: Array[String] = []
	for h in log.sheet_hashes:
		hashes.append(h.hex_encode())
	return {
		"file": "bell_floor1_duo.nfl", "sheets": ids, "bellSeed": bs.hex_encode(), "partyId": party_id,
		"seed": log.seed.hex_encode(), "partySeed": log.party_seed.hex_encode(), "players": ids.size(), "floor": 1,
		"bell": EXAMPLE_BELL, "bellOffset": offset, "flags": log.flags, "riftCooldown": 0,
		"fileBytes": bytes.size(), "headerBytes": log.header_bytes().size(), "headerHash": Nfl._sha(log.header_bytes()).hex_encode(),
		"stampedTicks": [100, 300, 500], "sheetHashes": hashes, "result": result,
	}


## docs/vectors/bell.json (C12): the example Bell's seed tree, salts, opening and warden draws.
static func _bell_json(out_dir: String) -> void:
	var bs := Seeds.bell_seed(EXAMPLE_SECRET, EXAMPLE_BELL)
	var floor_seed := Seeds.floor_seed(bs, 1)
	var party := Seeds.party_seed(bs, EXAMPLE_PARTY)
	var key := Seeds.salt_key(bs, EXAMPLE_PARTY)
	var f := Content.floor_by_number(1)
	var open := Seeds.opening(floor_seed, f, 0)
	var openings: Array = [_opening_json(open, 0)]
	if String(open["rift"]) != "":
		var mask := 1 << int(open["number"])
		openings.append(_opening_json(Seeds.opening(floor_seed, f, mask), mask))
	var draws := Seeds.warden_draws(bs, 1, 0, EXAMPLE_PARTY)
	var doc := {
		"about": "Bell vectors (contract C12), written by game/sim/tests/make_vectors.gd from game/sim/seeds.gd. child(p, label) = SHA-256(p + ASCII label). bellSeed = HMAC-SHA256(secret, 'bell:' + bell); commitment = SHA-256(bellSeed); floor1 = child(bellSeed, 'floor:1'); partySeed = child(bellSeed, 'party:' + partyId); partyFloor1 = child(partySeed, 'floor:1'); saltKey = child(bellSeed, 'salt:' + partyId); salt(n) = HMAC-SHA256(saltKey, u32le(n))[0..4]; the opening from child(floor1, 'rifts') (C12 steps 1 to 3; anchorDraw is u(3), taken mod the floor's anchor count once floors.json lists them, T-049); warden draws from child(bellSeed, 'warden:<rift>:<opening>:<partyId>'), bytes 0-4, 4-8, 8-12 as u32 LE mod 100 (C13).",
		"secret": EXAMPLE_SECRET, "bell": EXAMPLE_BELL, "bellSeed": bs.hex_encode(), "commitment": Seeds.commitment(bs).hex_encode(),
		"floor1": floor_seed.hex_encode(), "partyId": EXAMPLE_PARTY, "partySeed": party.hex_encode(),
		"partyFloor1": Seeds.party_floor_seed(party, 1).hex_encode(), "saltKey": key.hex_encode(),
		"salts": [{"tick": 1, "salt": Seeds.salt(key, 1).hex_encode()}, {"tick": 2, "salt": Seeds.salt(key, 2).hex_encode()},
				{"tick": 3, "salt": Seeds.salt(key, 3).hex_encode()}],
		"floor1Opening": openings,
		"warden": {"rift": 1, "opening": 0, "essence": draws[0], "relic": draws[1], "riftkey": draws[2],
				"drops": {"essence": draws[0] < Seeds.ESSENCE_BELOW, "relic": draws[1] < Seeds.RELIC_BELOW, "riftkey": draws[2] < Seeds.RIFTKEY_BELOW}},
	}
	var jf := FileAccess.open(out_dir.path_join("bell.json"), FileAccess.WRITE)
	jf.store_string(JSON.stringify(doc, "  ") + "\n")
	jf.close()


static func _opening_json(o: Dictionary, cooldown: int) -> Dictionary:
	var rift: Variant = null if String(o["rift"]).is_empty() else String(o["rift"])
	return {"riftCooldown": cooldown, "rift": rift, "number": int(o["number"]),
			"quakeTick": null if rift == null else int(o["quake_tick"]), "anchorDraw": int(o["anchor_draw"])}


static func _seed(tag: int) -> PackedByteArray:
	var s := PackedByteArray()
	s.resize(32)
	for k in 32:
		s[k] = (tag * 31 + k * 7) & 0xFF
	return s
