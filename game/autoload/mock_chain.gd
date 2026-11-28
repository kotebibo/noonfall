class_name MockChain
extends RefCounted
## OFFLINE MOCK of the chain's character side (C5 character view, C10 account rules). It stands
## in for the routes T-035 has not landed yet (/api/wallets/*, /api/characters/*) so the
## character screen and the after-run screens can be built and checked with no server. It keeps
## one wallet's characters in user://mock_chain.json. Used only while Characters.is_mock() (the
## server does not answer the character routes); nothing here is on chain, and every screen
## that shows its data says "OFFLINE MOCK".
##
## The deal follows the Character Creation note (floor chips, marks, talents, lots, void draws,
## zone) closely enough to give legal-looking 900 bp characters, but it is not the program's
## deal: the test vector of docs/vectors/deal.json is the reference, not this.

const SAVE_PATH := "user://mock_chain.json"
const CHIPS := 90
const ELEMENTS: Array[String] = ["fire", "cold", "lightning", "earth", "poison", "holy", "dark"]
const ZONES: Array[String] = ["north", "east", "south", "west"]
const RACE_ORDER: Array[String] = ["human", "barbarian", "dwarf", "beastfolk", "elf", "dragonkin"]
const FLOOR := {"STR": 10, "AGI": 4, "BON": 10, "END": 10, "VIS": 2}
const GROUP_TABLES := {
	"body": [["STR", 16], ["AGI", 14], ["BON", 14], ["PR", 6], ["END", 10], ["REG", 4], ["WGT", 8], ["FLX", 6], ["VIS", 6], ["CUT", 10], ["PAIN", 6]],
	"mind": [["COG", 18], ["MEN", 14], ["FSP", 12], ["SIX", 14], ["LCK", 14], ["CTL", 12], ["ADP", 16]],
	"spirit": [["SOUL", 14], ["SRG", 6], ["MR", 10], ["SEN", 24], ["RES", 24], ["MSN", 10], ["RST", 12]],
}
const BASE58 := "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"

var wallet: String = ""
var characters: Array[Dictionary] = []     # C5 character views, oldest first
var deaths: int = 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()
	load_state()


# ---------------------------------------------------------------- persistence

func load_state() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not parsed is Dictionary:
		return
	var d: Dictionary = Content.ints(parsed)
	wallet = String(d.get("wallet", ""))
	deaths = int(d.get("deaths", 0))
	characters.clear()
	for c: Variant in d.get("characters", []):
		if c is Dictionary:
			var cd: Dictionary = c
			# An offline run cannot outlive the process that played it: abandon its lock.
			if String(cd.get("state", "")) == "descent" and cd.get("descent") is Dictionary \
					and String((cd["descent"] as Dictionary).get("id", "")).begins_with("offline-"):
				cd["state"] = "alive"
				cd["descent"] = null
			characters.append(cd)


func save_state() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"wallet": wallet, "deaths": deaths, "characters": characters}, " "))


func reset() -> void:
	characters.clear()
	deaths = 0
	save_state()


# ---------------------------------------------------------------- reads

func connect_wallet() -> String:
	if wallet.is_empty():
		wallet = random_key()
		save_state()
	return wallet


func living() -> Dictionary:
	for i in range(characters.size() - 1, -1, -1):
		if String(characters[i].get("state", "")) != "dead":
			return characters[i]
	return {}


func latest() -> Dictionary:
	return characters[-1] if not characters.is_empty() else {}


func find(asset: String) -> Dictionary:
	for c in characters:
		if String(c.get("asset", "")) == asset:
			return c
	return {}


## The C5 view of a stored account: a deep copy with `sheet` and `sheetHash` filled in.
func view(c: Dictionary) -> Dictionary:
	if c.is_empty():
		return {}
	var v: Dictionary = c.duplicate(true)
	var cls: Variant = v.get("class")
	if cls == null or String(cls).is_empty():
		v["sheet"] = null
		v["sheetHash"] = null
	else:
		var sheet := sheet_of(v)
		v["sheet"] = sheet
		v["sheetHash"] = Content.sheet_hash(sheet, Sim.SIM_VERSION).hex_encode()
	return v


## The C9 sheet of an account whose class is chosen.
func sheet_of(c: Dictionary) -> Dictionary:
	var stats := {}
	var raw: Dictionary = c.get("stats", {})
	for code: String in raw:
		if int(raw[code]) > 0:
			stats[code] = int(raw[code])
	var essences: Array = []
	for e: Dictionary in c.get("essences", []):
		essences.append({"slot": int(e["slot"]), "id": String(e["id"]), "colour": String(e["colour"]), "grade": int(e["grade"])})
	var items: Array = (Content.class_def(String(c["class"])).get("start", []) as Array).duplicate(true)
	return {
		"asset": String(c["asset"]), "name": String(c["name"]), "race": String(c["race"]), "class": String(c["class"]),
		"look": int(c["look"]), "level": int(c["level"]), "xp": int(c["xp"]), "stats": stats,
		"attuned": String(c["attuned"]), "warded": String(c["warded"]), "zone": String(c["zone"]),
		"firstKills": (c.get("firstKills", []) as Array).duplicate(), "essences": essences, "items": items,
	}


# ---------------------------------------------------------------- writes

## roll_character: a new account in state "rolled". "" and a reason when refused.
func roll() -> Array:
	if not living().is_empty():
		return ["", "This wallet already has a living character. One living character per wallet."]
	var commit := 352_000_000 + _rng.randi_range(0, 9_999_999)
	var c := {
		"asset": random_key(), "owner": wallet, "index": characters.size(), "state": "rolled",
		"race": null, "class": null, "name": "", "look": 0, "level": 1, "xp": 0,
		"trainingUnspent": 0, "trainingSpent": 0, "stats": {},
		"attuned": null, "warded": null, "zone": null, "essences": [], "firstKills": [],
		"bellsEntered": 0, "descents": 0, "deepestFloor": 0,
		"roll": {"commitSlot": commit, "hashSlot": 0, "creationSeed": "", "recommits": 0},
		"descent": null, "death": null, "rolledTs": int(Time.get_unix_time_from_system()),
	}
	characters.append(c)
	save_state()
	return [String(c["asset"]), ""]


## reveal_character: deals race, the 900 bp, the marks and the zone.
func reveal(asset: String) -> void:
	var c := find(asset)
	if c.is_empty() or String(c.get("state", "")) != "rolled":
		return
	var seed := Crypto.new().generate_random_bytes(32)
	var deal := deal_from(seed)
	for key: String in deal:
		c[key] = deal[key]
	var roll: Dictionary = c["roll"]
	roll["hashSlot"] = int(roll["commitSlot"]) + 2
	roll["creationSeed"] = seed.hex_encode()
	c["state"] = "dealt"
	save_state()


## choose_class: once, for life. "" or the reason it was refused.
func choose_class(asset: String, class_id: String, name: String, look: int) -> String:
	var c := find(asset)
	if c.is_empty():
		return "No such character."
	if String(c.get("state", "")) != "dealt":
		return "The class can be chosen only once, right after the reveal."
	var def := Content.class_def(class_id)
	if int(def.get("playable", def.get("slice", 0))) != 1:
		return "That class cannot be chosen yet."
	var why := CharacterRules.name_error(name)
	if not why.is_empty():
		return why
	if look < 0 or look > 3:
		return "A look is 0 to 3."
	c["class"] = class_id
	c["name"] = name.strip_edges()
	c["look"] = look
	c["state"] = "alive"
	save_state()
	return ""


## train: whole points at their bp price, inside the race's ceilings. "" or the reason.
func train(asset: String, spend: Dictionary) -> String:
	var c := find(asset)
	if c.is_empty():
		return "No such character."
	if String(c.get("state", "")) != "alive":
		return "Training is spent between descents, on a living character that is not in the Hollow."
	var why := CharacterRules.spend_error(c, spend)
	if not why.is_empty():
		return why
	var stats: Dictionary = c["stats"]
	var cost := 0
	for code: String in spend:
		stats[code] = int(stats.get(code, 0)) + int(spend[code])
		cost += int(spend[code]) * CharacterRules.stat_bp(code)
	c["trainingUnspent"] = int(c["trainingUnspent"]) - cost
	c["trainingSpent"] = int(c["trainingSpent"]) + cost
	save_state()
	return ""


func begin_descent(asset: String, run_id: String) -> void:
	var c := find(asset)
	if c.is_empty() or String(c.get("state", "")) != "alive":
		return
	c["state"] = "descent"
	c["descent"] = {"id": run_id, "since": int(Time.get_unix_time_from_system())}
	save_state()


## record_descent from a C11 delver result: XP, level, training, first kills, essences, death.
func record_descent(asset: String, result: Dictionary, input_hash: String, floor: int) -> String:
	var c := find(asset)
	if c.is_empty():
		return ""
	var before_level := int(c["level"])
	c["xp"] = int(result.get("xp", c["xp"]))
	c["level"] = maxi(before_level, int(result.get("level", before_level)))
	var gained := int(c["level"]) - before_level
	c["trainingUnspent"] = int(c["trainingUnspent"]) + gained * CharacterRules.BP_PER_LEVEL
	var kills: Array = c["firstKills"]
	for id: Variant in result.get("firstKills", []):
		if not kills.has(id):
			kills.append(id)
	kills.sort_custom(func(a: Variant, b: Variant) -> bool:
		return int(Content.monster(String(a)).get("number", 0)) < int(Content.monster(String(b)).get("number", 0)))
	var held: Array = c["essences"]
	for e: Dictionary in result.get("essences", []):
		var entry := {"slot": int(e["slot"]), "id": String(e["id"]), "colour": String(e["colour"]), "grade": int(e["grade"])}
		entry["rated"] = rated_grade(entry["id"], entry["grade"])
		held.append(entry)
	held.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
	c["descents"] = int(c["descents"]) + 1
	c["deepestFloor"] = maxi(int(c["deepestFloor"]), floor)
	c["descent"] = null
	var signature := random_key(64)
	if not bool(result.get("alive", true)):
		var death: Dictionary = result.get("death", {}) if result.get("death") is Dictionary else {}
		c["state"] = "dead"
		c["death"] = {"slot": 352_000_000 + _rng.randi_range(10_000_000, 19_999_999), "inputHash": input_hash,
			"tick": int(death.get("tick", 0)), "cause": String(death.get("cause", ""))}
		deaths += 1
	else:
		c["state"] = "alive"
	save_state()
	return signature


## Puts a fixture account in place of the wallet's history, for building the screens:
## none, rolled, dealt, alive (level 1), trained (level 2 with 30 bp unspent), descent, dead.
func fixture(spec: String) -> void:
	# "trained@human": a fixture with its race set after the deal, for screenshots of race rules.
	var name := spec.get_slice("@", 0)
	var race_override := spec.get_slice("@", 1) if spec.contains("@") else ""
	connect_wallet()
	characters.clear()
	if name == "none":
		save_state()
		return
	roll()
	var c := characters[-1]
	if name == "rolled":
		save_state()
		return
	var seed := PackedByteArray()
	seed.resize(32)
	for i in 32:
		seed[i] = (i * 37 + 11) & 255
	var deal := deal_from(seed)
	for key: String in deal:
		c[key] = deal[key]
	if not race_override.is_empty() and not Content.race(race_override).is_empty():
		c["race"] = race_override
	c["roll"]["hashSlot"] = int(c["roll"]["commitSlot"]) + 2
	c["roll"]["creationSeed"] = seed.hex_encode()
	c["state"] = "dealt"
	if name == "dealt":
		save_state()
		return
	c["class"] = "vanguard" if String(c["race"]) != "elf" else "ranger"
	c["name"] = "Brannoc"
	c["look"] = 1
	c["state"] = "alive"
	if name != "alive":
		c["xp"] = 3
		c["level"] = 2
		c["trainingUnspent"] = 30
		c["firstKills"] = ["goblin", "goblin_slinger", "razorhound"]
		c["essences"] = [{"slot": 0, "id": "goblin", "colour": "green", "grade": 9, "rated": 9},
			{"slot": 1, "id": "razorhound", "colour": "red", "grade": 9, "rated": 9}]
		c["descents"] = 1
		c["deepestFloor"] = 1
		c["bellsEntered"] = 1
	if name == "descent":
		c["state"] = "descent"
		c["descent"] = {"id": "5be1f00dc0ffee42", "since": int(Time.get_unix_time_from_system()) - 240}
	elif name == "dead":
		c["state"] = "dead"
		c["death"] = {"slot": 361_204_877, "inputHash": "9f3a51c0de4b7e2a18c6d0f4b2a79e13c5d8e0f1a2b3c4d5e6f708192a3b4c5d",
			"tick": 4512, "cause": "razorhound"}
		deaths = 1
	save_state()


## C10: a normal essence rates its printed grade, a warden essence two better (never below 1).
static func rated_grade(id: String, grade: int) -> int:
	if String(Content.essence(id).get("kind", "normal")) == "warden":
		return maxi(1, grade - 2)
	return grade


# ---------------------------------------------------------------- the deal

## Race, 900 bp, marks and zone from a 32-byte creation seed (Character Creation, mocked).
func deal_from(seed: PackedByteArray) -> Dictionary:
	var race_rng := _stream(seed, "race", 0)
	var deal_rng := _stream(seed, "deal", 1)
	var zone_rng := _stream(seed, "zone", 2)
	var race_id := RACE_ORDER[0]
	var draw := race_rng.below(100)
	var acc := 0
	for id in RACE_ORDER:
		acc += int(Content.race(id).get("weight", 0))
		if draw < acc:
			race_id = id
			break
	var race := Content.race(race_id)
	var ceilings: Dictionary = race.get("ceilings", {})
	var stats := {}
	var chips := CHIPS
	for code: String in FLOOR:
		stats[code] = int(FLOOR[code])
		chips -= int(FLOOR[code]) * CharacterRules.stat_bp(code) / 10
	var floors: Dictionary = race.get("floors", {})
	for code: String in floors:
		var have := int(stats.get(code, 0))
		if int(floors[code]) > have:
			chips -= (int(floors[code]) - have) * CharacterRules.stat_bp(code) / 10
			stats[code] = int(floors[code])
	var attuned := ELEMENTS[deal_rng.below(7)]
	var warded := ELEMENTS[deal_rng.below(7)]
	var favoured: Array = race.get("favoured", [])
	var groups: Dictionary = race.get("groups", {})
	var talents: Array[String] = []
	while talents.size() < 2:
		var t := _draw(deal_rng, groups, favoured, talents, attuned, warded)
		if not talents.has(t):
			talents.append(t)
	var tries := 0
	while chips > 0 and tries < 4000:
		tries += 1
		var code := _draw(deal_rng, groups, favoured, talents, attuned, warded)
		var bp := CharacterRules.stat_bp(code)
		var cost := 1 if bp <= 10 else bp / 10
		var points := 2 if bp == 5 else 1
		var cap := int(CharacterRules.stat_row(code).get("cap", 0))
		if ceilings.has(code):
			cap = mini(cap, int(ceilings[code]))
		var after := int(stats.get(code, 0)) + points
		if cost > chips or after > cap:
			continue
		var trial := stats.duplicate()
		trial[code] = after
		if _edge(trial) > 19:
			continue
		stats[code] = after
		chips -= cost
	while chips > 0:   # a deal that ran out of legal lots puts its last chips into Endurance
		stats["END"] = int(stats.get("END", 0)) + 2
		chips -= 1
	return {"race": race_id, "stats": stats, "attuned": attuned, "warded": warded, "zone": ZONES[zone_rng.below(4)]}


func _stream(seed: PackedByteArray, name: String, index: int) -> Rng:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(seed)
	ctx.update(name.to_utf8_buffer())
	return Rng.seeded(ctx.finish().decode_s64(0), index)


func _draw(rng: Rng, groups: Dictionary, favoured: Array, talents: Array[String], attuned: String, warded: String) -> String:
	var g := rng.below(100)
	var group := "body"
	if g >= int(groups.get("body", 0)) + int(groups.get("mind", 0)):
		group = "spirit"
	elif g >= int(groups.get("body", 0)):
		group = "mind"
	var table: Array = GROUP_TABLES[group]
	var weights: Array[int] = []
	var total := 0
	for row: Array in table:
		var code := _resolve(String(row[0]), attuned, warded)
		var w := int(row[1])
		if talents.has(code):
			w *= 3
		elif favoured.has(String(row[0])) or favoured.has(code):
			w *= 2
		weights.append(w)
		total += w
	var pick := rng.below(total)
	for i in table.size():
		if pick < weights[i]:
			return _resolve(String(table[i][0]), attuned, warded)
		pick -= weights[i]
	return "END"


static func _resolve(code: String, attuned: String, warded: String) -> String:
	if code == "SEN":
		return "SEN_" + attuned.to_upper()
	if code == "RES":
		return "RES_" + warded.to_upper()
	return code


static func _edge(stats: Dictionary) -> int:
	return int(stats.get("STR", 0)) + maxi(int(stats.get("CUT", 0)), int(stats.get("WGT", 0)))


## A base58 string of `n` random characters (a mock address or signature).
func random_key(n: int = 44) -> String:
	var out := ""
	for i in n:
		out += BASE58[_rng.randi_range(0, BASE58.length() - 1)]
	return out
