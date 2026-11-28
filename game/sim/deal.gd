class_name Deal
## The deal of a new character (contract C10, Character Creation): race, the 900 bp split in 90
## chips of 10 bp, the attuned and warded marks and the start zone, from a 32-byte creation seed.
## The same steps run in Rust in reveal_character; this port must reproduce docs/vectors/deal.json.
##
## Streams (C10): for each of race, deal and zone, d = SHA-256(creation seed + stream name in
## ASCII); the initial state is bytes 0 to 7 of d and the stream selector bytes 8 to 15, both u64
## little-endian, seeded as Rng.seeded(state, selector). rand(n) is the next output modulo n.
## All numbers are in stats.json ("deal", and each sub-stat's bp, cap and floor) and races.json.

const VOID_LIMIT := 100000       # a deal that voids this many draws in a row is a data error


## Deals a character: {race, stats {code: points}, attuned, warded, zone, talents}.
static func deal(creation_seed: PackedByteArray) -> Dictionary:
	var race_rng := _stream(creation_seed, "race")
	var deal_rng := _stream(creation_seed, "deal")
	var zone_rng := _stream(creation_seed, "zone")
	var conf: Dictionary = Content.table("stats")["deal"]
	var bp := {}
	var caps := {}
	var stats := {}
	for row: Dictionary in Content.table("stats")["stats"]:
		var code := String(row["code"])
		bp[code] = int(row["bp"])
		caps[code] = int(row["cap"])
		stats[code] = 0
	# 1. Race: rand(100) against the weights, in race number order.
	var races := _races_by_number()
	var draw := race_rng.below(100)
	var race: Dictionary = races[races.size() - 1]
	var acc := 0
	for r: Dictionary in races:
		acc += int(r["weight"])
		if draw < acc:
			race = r
			break
	# 2. The floor every race is dealt, then the race's own floors above it, from the same chips.
	var chips := int(conf.get("chips", 90))
	var chip_bp := int(conf.get("chip_bp", 10))
	for row: Dictionary in Content.table("stats")["stats"]:
		var code := String(row["code"])
		var points := maxi(int(row.get("floor", 0)), int((race.get("floors", {}) as Dictionary).get(code, 0)))
		stats[code] = points
		chips -= points * int(bp[code]) / chip_bp
	# 3. Marks: the attuned element, then the warded one, rand(7) each.
	var elements: Array = conf["elements"]
	var attuned := String(elements[deal_rng.below(elements.size())])
	var warded := String(elements[deal_rng.below(elements.size())])
	# 4. Talents: two draws with the favoured sub-stats doubled; a repeat is drawn again.
	var favoured: Array = race.get("favoured", [])
	var talents: Array[String] = []
	while talents.size() < 2:
		var pick := _draw(deal_rng, conf, race, favoured, [], attuned, warded)
		if not talents.has(pick):
			talents.append(pick)
	# 5. The rest of the chips, by the same pair of draws, with the talents tripled. A lot is void
	# (and drawn again) when it costs more chips than remain, passes a creation cap, or lifts the
	# edge (STR + the larger of CUT and WGT) above its maximum.
	var voids := 0
	while chips > 0 and voids < VOID_LIMIT:
		var code := _draw(deal_rng, conf, race, favoured, talents, attuned, warded)
		var cost := maxi(1, int(bp[code]) / chip_bp)
		var gain := maxi(1, chip_bp / int(bp[code]))
		var after := int(stats[code]) + gain
		var edge := _edge(stats, code, after)
		if cost > chips or after > int(caps[code]) or edge > int(conf.get("edge_max", 19)):
			voids += 1
			continue
		voids = 0
		stats[code] = after
		chips -= cost
	# 6. The start zone.
	var zones: Array = conf["zones"]
	var zone := String(zones[zone_rng.below(zones.size())])
	var dealt := {}
	for code: String in stats:
		if int(stats[code]) > 0:
			dealt[code] = int(stats[code])
	return {"race": _race_id(race), "stats": dealt, "attuned": attuned, "warded": warded, "zone": zone,
			"talents": talents}


## A stream of the deal (C10).
static func _stream(creation_seed: PackedByteArray, name: String) -> Rng:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(creation_seed)
	ctx.update(name.to_ascii_buffer())
	var d := ctx.finish()
	return Rng.seeded(d.decode_s64(0), d.decode_s64(8))


## One draw: rand(100) against the race's group weights (Body, Mind, Spirit), then rand(total)
## walking that group's table in printed order. Favoured sub-stats weigh double; talents triple
## (of the base weight). SEN and RES stand for the attuned and warded elements.
static func _draw(rng: Rng, conf: Dictionary, race: Dictionary, favoured: Array, talents: Array,
		attuned: String, warded: String) -> String:
	var groups: Dictionary = race["groups"]
	var g := rng.below(100)
	var group := "spirit"
	var acc := 0
	for name: String in conf["groups"]:
		acc += int(groups.get(name, 0))
		if g < acc:
			group = name
			break
	var table: Array = conf["tables"][group]
	var codes: Array[String] = []
	var weights: Array[int] = []
	var total := 0
	for entry: Array in table:
		var code := String(entry[0])
		if code == "SEN":
			code = "SEN_" + attuned.to_upper()
		elif code == "RES":
			code = "RES_" + warded.to_upper()
		var w := int(entry[1])
		if talents.has(code):
			w *= 3
		elif favoured.has(code) or favoured.has(String(entry[0])):
			w *= 2
		codes.append(code)
		weights.append(w)
		total += w
	var t := rng.below(total)
	acc = 0
	for k in codes.size():
		acc += weights[k]
		if t < acc:
			return codes[k]
	return codes[codes.size() - 1]


## The edge (STR + the larger of CUT and WGT) if `code` were set to `value`.
static func _edge(stats: Dictionary, code: String, value: int) -> int:
	var s := value if code == "STR" else int(stats["STR"])
	var c := value if code == "CUT" else int(stats["CUT"])
	var w := value if code == "WGT" else int(stats["WGT"])
	return s + maxi(c, w)


static func _races_by_number() -> Array:
	var out: Array = []
	var table := Content.table("races")
	for id: String in table:
		var r: Dictionary = table[id].duplicate()
		r["_id"] = id
		out.append(r)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["number"]) < int(b["number"]))
	return out


static func _race_id(r: Dictionary) -> String:
	return String(r["_id"])
