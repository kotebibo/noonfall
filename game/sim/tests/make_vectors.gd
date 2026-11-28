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
	# The clear times are tools/test-margin.sh's (the release gate); keep the last measured.
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(out_dir.path_join("margins.json")))
	if old is Dictionary and (old as Dictionary).get("clearTimes") is Dictionary:
		margins["clearTimes"] = old["clearTimes"]
	var mf := FileAccess.open(out_dir.path_join("margins.json"), FileAccess.WRITE)
	mf.store_string(JSON.stringify(margins, "  ") + "\n")
	mf.close()
	_audit_json(out_dir)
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
		"about": "Bell vectors (contract C12), written by game/sim/tests/make_vectors.gd from game/sim/seeds.gd. child(p, label) = SHA-256(p + ASCII label). bellSeed = HMAC-SHA256(secret, 'bell:' + bell); commitment = SHA-256(bellSeed); floor1 = child(bellSeed, 'floor:1'); partySeed = child(bellSeed, 'party:' + partyId); partyFloor1 = child(partySeed, 'floor:1'); saltKey = child(bellSeed, 'salt:' + partyId); salt(n) = HMAC-SHA256(saltKey, u32le(n))[0..4]; the opening from child(floor1, 'rifts') (C12 steps 1 to 3; anchorDraw is u(3), taken mod the floor's anchor count once floors.json lists them, T-049); warden draws from child(bellSeed, 'warden:<rift>:<opening>:<partyId>'), bytes 0-4, 4-8, 8-12 as u32 LE mod 100 (C13); relicPick is bytes 12-16 as u32 LE, the relic_pick stamp's pick (C13 M3).",
		"secret": EXAMPLE_SECRET, "bell": EXAMPLE_BELL, "bellSeed": bs.hex_encode(), "commitment": Seeds.commitment(bs).hex_encode(),
		"floor1": floor_seed.hex_encode(), "partyId": EXAMPLE_PARTY, "partySeed": party.hex_encode(),
		"partyFloor1": Seeds.party_floor_seed(party, 1).hex_encode(), "saltKey": key.hex_encode(),
		"salts": [{"tick": 1, "salt": Seeds.salt(key, 1).hex_encode()}, {"tick": 2, "salt": Seeds.salt(key, 2).hex_encode()},
				{"tick": 3, "salt": Seeds.salt(key, 3).hex_encode()}],
		"floor1Opening": openings,
		"warden": {"rift": 1, "opening": 0, "essence": draws[0], "relic": draws[1], "riftkey": draws[2], "relicPick": Seeds.relic_pick(bs, 1, 0, EXAMPLE_PARTY),
				"drops": {"essence": draws[0] < Seeds.ESSENCE_BELOW, "relic": draws[1] < Seeds.RELIC_BELOW, "riftkey": draws[2] < Seeds.RIFTKEY_BELOW}},
	}
	var jf := FileAccess.open(out_dir.path_join("bell.json"), FileAccess.WRITE)
	jf.store_string(JSON.stringify(doc, "  ") + "\n")
	jf.close()


static func _opening_json(o: Dictionary, cooldown: int) -> Dictionary:
	var rift: Variant = null if String(o["rift"]).is_empty() else String(o["rift"])
	return {"riftCooldown": cooldown, "rift": rift, "number": int(o["number"]),
			"quakeTick": null if rift == null else int(o["quake_tick"]), "anchorDraw": int(o["anchor_draw"])}


## docs/vectors/audit.json (C9 M3, for the server's port of Budget.audit and of the structural
## refusals): each case a whole sheet, the band it is audited for, and the expected code (null passes).
## Structural codes are what Sheet.check refuses; the rest are Budget.audit's.
static func _audit_json(out_dir: String) -> void:
	var cases: Array = []
	var add := func(name: String, sheet: Dictionary, band: int, code: Variant) -> void:
		var structural := ["ERR_SLOT", "ERR_TWO_IN_SLOT", "ERR_TWO_HANDED", "ERR_RELIC_TWICE", "ERR_BUTTON", "ERR_PATTERN", "ERR_ASSET"].has(code)
		var got: Variant = null
		if not Sheet.check(sheet).is_empty():
			got = code if structural else "SHEET:" + Sheet.check(sheet)
		elif not Budget.audit(sheet, band).is_empty():
			got = Budget.audit(sheet, band)
		if got != code:
			push_error("audit.json case %s: got %s, want %s" % [name, str(got), str(code)])
		cases.append({"name": name, "sheet": sheet, "band": band, "code": code})
	var piece := func(base: String, extra: Array) -> Dictionary:
		var s: Dictionary = Content.baseline(base).duplicate(true)
		for e: Dictionary in extra:
			(s["items"] as Array).append(e)
		return s
	for id: String in ["vanguard_b1", "striker_b1", "ranger_b1", "mender_b1", "caster_b1"]:
		add.call(id, Content.baseline(id).duplicate(true), 1, null)
	add.call("tier-1 set", piece.call("vanguard_b1", [{"id": "body", "count": 1, "slot": "body", "pattern": "mail", "tier": 1},
			{"id": "head", "count": 1, "slot": "head", "pattern": "helm", "tier": 1}, {"id": "hands", "count": 1, "slot": "hands", "pattern": "gauntlets", "tier": 1},
			{"id": "feet", "count": 1, "slot": "feet", "pattern": "sabatons", "tier": 1}, {"id": "trinket", "count": 1, "slot": "trinket1", "pattern": "charm_cold", "tier": 1},
			{"id": "trinket", "count": 1, "slot": "trinket2", "pattern": "lens", "tier": 1}]), 1, null)
	add.call("brute axe", piece.call("vanguard_b1", [{"id": "axe_shield", "count": 1, "slot": "weapon", "pattern": "brute", "tier": 1}]), 1, null)
	var t2 := [{"id": "body", "count": 1, "slot": "body", "pattern": "mail", "tier": 2}]
	add.call("tier-2 mail in band I", piece.call("vanguard_b1", t2), 1, "ERR_GEAR")
	add.call("tier-2 mail in band II", piece.call("vanguard_b1", t2), 2, null)
	var low: Dictionary = Content.baseline("striker_b1").duplicate(true)
	low["stats"]["STR"] = int(low["stats"]["STR"]) - 2
	add.call("under 900 bp", low, 1, "ERR_BASE")
	var frail: Dictionary = Content.baseline("striker_b1").duplicate(true)
	frail["stats"]["BON"] = 9
	frail["stats"]["COG"] = 7
	add.call("BON under 10", frail, 1, "ERR_BASE")
	var rich: Dictionary = Content.baseline("striker_b1").duplicate(true)
	rich["stats"]["COG"] = 4
	add.call("over the training budget", rich, 1, "ERR_TRAINING")
	add.call("an unknown pattern", piece.call("vanguard_b1", [{"id": "body", "count": 1, "slot": "body", "pattern": "scale", "tier": 1}]), 1, "ERR_PATTERN")
	add.call("a slot it cannot fill", piece.call("vanguard_b1", [{"id": "body", "count": 1, "slot": "head", "pattern": "mail", "tier": 1}]), 1, "ERR_SLOT")
	add.call("two in one slot", piece.call("vanguard_b1", [{"id": "head", "count": 1, "slot": "head", "pattern": "helm", "tier": 1},
			{"id": "head", "count": 1, "slot": "head", "pattern": "hood", "tier": 1}]), 1, "ERR_TWO_IN_SLOT")
	add.call("a two-handed bow with an off-hand", piece.call("ranger_b1", [{"id": "bow", "count": 1, "slot": "weapon", "pattern": "edge", "tier": 1},
			{"id": "offhand", "count": 1, "slot": "offhand", "pattern": "round", "tier": 1}]), 1, "ERR_TWO_HANDED")
	add.call("one relic twice", piece.call("vanguard_b1", [{"id": "rimeseal_ring", "count": 1, "slot": "trinket1"},
			{"id": "rimeseal_ring", "count": 1, "slot": "trinket2"}]), 1, "ERR_RELIC_TWICE")
	# audit.json's cases name only rimeseal_ring among relics: the server's fixture (C15 tests) holds no other.
	add.call("a relic asset in band I", piece.call("vanguard_b1", [{"id": "rimeseal_ring", "count": 1, "slot": "trinket1", "asset": "g"}]), 1, null)
	add.call("a relic in another slot", piece.call("vanguard_b1", [{"id": "rimeseal_ring", "count": 1, "slot": "head"}]), 1, "ERR_SLOT")
	add.call("a riftkey asset", piece.call("vanguard_b1", [{"id": "riftkey", "count": 1, "rift": "rimehollow", "asset": "k"}]), 1, null)
	add.call("two relics in band I", piece.call("vanguard_b1", [{"id": "gravecheat", "count": 1, "slot": "head"},
			{"id": "lodestone_charm", "count": 1, "slot": "trinket1"}]), 1, "ERR_RELICS")
	add.call("relic offence past band I's share", piece.call("vanguard_b1", [{"id": "quickening_glass", "count": 1, "slot": "trinket1"}]), 1, "ERR_RELICS")
	add.call("a brute axe and the Rimeseal Ring", piece.call("vanguard_b1", [{"id": "axe_shield", "count": 1, "slot": "weapon", "pattern": "brute", "tier": 1},
			{"id": "rimeseal_ring", "count": 1, "slot": "trinket1"}]), 1, "ERR_RELICS")
	var bt: Dictionary = Content.baseline("vanguard_b1").duplicate(true)
	bt["items"][2]["button"] = 1
	add.call("a torch on a button", bt, 1, "ERR_BUTTON")
	add.call("an asset on tier 1", piece.call("vanguard_b1", [{"id": "body", "count": 1, "slot": "body", "pattern": "mail", "tier": 1, "asset": "x"}]), 1, "ERR_ASSET")
	# audit.json holds the cases the server's port runs today (the sheet's structural refusals and
	# sheets that pass); budget.json the Budget.audit codes, for the port's gear and base rules.
	var structural: Array = cases.filter(func(c: Dictionary) -> bool: return c["code"] == null or not ["ERR_BASE", "ERR_TRAINING", "ERR_ESSENCE", "ERR_GEAR", "ERR_RELICS"].has(c["code"]))
	var budget: Array = cases.filter(func(c: Dictionary) -> bool: return c["code"] != null and ["ERR_BASE", "ERR_TRAINING", "ERR_ESSENCE", "ERR_GEAR", "ERR_RELICS"].has(c["code"]))
	var docs := {"audit.json": [structural, "The structural refusals of Sheet.check (C9 M3) and sheets that pass, written by make_vectors.gd: ERR_SLOT, ERR_TWO_IN_SLOT, ERR_TWO_HANDED, ERR_RELIC_TWICE, ERR_BUTTON, ERR_PATTERN and ERR_ASSET; code null passes. The Budget.audit codes are in budget.json."],
			"budget.json": [budget, "Budget.audit's codes (Stat Budget, C9 M3), written by make_vectors.gd: ERR_BASE (under 900 bp, or BON under max(10, the race's BON floor)), ERR_TRAINING (over 900 + 30 x (level - 1)), ERR_ESSENCE, ERR_GEAR (a piece above the band's tier, gear score over 60 x the top tier worn, offence off the weapon line, weapon offence over 20 x tier) and ERR_RELICS (more relics worn than bands.json relics.worn, audit values over relics.allowance, a tier better than relics.best, or relic offence that with the weapon's passes offence_share)."]}
	for file: String in docs:
		var doc := {"about": String(docs[file][1]), "simVersion": Sim.SIM_VERSION, "cases": docs[file][0]}
		var f := FileAccess.open(out_dir.path_join(file), FileAccess.WRITE)
		f.store_string(JSON.stringify(doc, "  ") + "\n")
		f.close()


static func _seed(tag: int) -> PackedByteArray:
	var s := PackedByteArray()
	s.resize(32)
	for k in 32:
		s[k] = (tag * 31 + k * 7) & 0xFF
	return s
