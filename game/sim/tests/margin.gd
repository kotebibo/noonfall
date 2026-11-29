class_name Margin
## The Margin Rule's test set and measures (The Margin Rule; game/sim/test margin.gd in canon):
## per band and class, the Baseline sheet, four corner characters and random legal characters,
## and the hits each survives. The clear-time bounds (M1's 8%, M2's 20%, M3) need the flawless
## reference pilot of T-029 and are measured once it clears the benchmark.

const PLAYABLE_FIELD := "playable"  # classes.json: 1 for every class with its kit (all five since T-054)


static func band(n: int) -> Dictionary:
	return Content.table("bands").get(str(n), {})


## The classes the test set covers.
static func classes() -> Array[String]:
	var out: Array[String] = []
	var table := Content.table("classes")
	var ids := table.keys()
	ids.sort()
	for id: String in ids:
		if int(table[id].get(PLAYABLE_FIELD, 0)) == 1:
			out.append(id)
	return out


## Essences legal in a band: rated no better than its best grade (a warden essence rates two
## grades better than printed, a floor-lord essence as grade 1).
static func legal_essences(b: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var table := Content.table("essences")
	var ids := table.keys()
	ids.sort()
	for id: String in ids:
		var e: Dictionary = table[id]
		var rated := int(e["grade"])
		match String(e.get("kind", "normal")):
			"warden":
				rated = maxi(1, rated - 2)
			"lord":
				rated = 1
		if e.has("rated"):
			rated = int(e["rated"])      # a rating the content data sets (Vampire Essence keeps grade 5)
		if rated >= int(b["best_grade"]):
			out.append(id)
	return out


## The consumables a band's benchmark rift issues to every member (C7 M3 `issue`): a legal
## character carries them and nothing from its own pack (The Margin Rule, rule 6).
static func issue_of(b: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in Content.rift_by_number(int(b.get("rift", 0))).get("issue", []):
		out.append({"id": String(e["id"]), "count": int(e["count"])})
	return out


## A sheet for a dealt roll: class, level, training spent, essences and the band's issue.
static func sheet_of(roll: Dictionary, cls: String, level: int, trained: Dictionary, essences: Array, name: String, issue: Array = []) -> Dictionary:
	var stats: Dictionary = (roll["stats"] as Dictionary).duplicate()
	for code: String in trained:
		stats[code] = int(stats.get(code, 0)) + int(trained[code])
	var list: Array = []
	for k in essences.size():
		var id := String(essences[k])
		var e := Content.essence(id)
		list.append({"slot": k, "id": id, "colour": String((e["colours"] as Array)[0]), "grade": int(e["grade"])})
	var weapon := String(Content.class_def(cls)["weapon"])
	return {"asset": name, "name": name, "race": roll["race"], "class": cls, "look": 0, "level": level,
			"xp": Delver.XP_TABLE[level - 2] if level >= 2 else 0, "stats": stats, "attuned": roll["attuned"],
			"warded": roll["warded"], "zone": roll["zone"], "firstKills": [], "essences": list,
			"items": [{"id": weapon, "count": 1}] + issue.duplicate(true)}


## Spends `budget` bp of training on sub-stats chosen by `rng`, in whole points, inside the race's
## ceilings (training is bound by race ceilings, not creation caps). Returns {code: points}.
static func train(rng: Rng, roll: Dictionary, budget: int) -> Dictionary:
	var rows: Array = Content.table("stats")["stats"]
	var ceilings: Dictionary = Content.race(String(roll["race"])).get("ceilings", {})
	var spent := {}
	var left := budget
	var tries := 0
	while left > 0 and tries < 1000:
		tries += 1
		var row: Dictionary = rows[rng.below(rows.size())]
		var code := String(row["code"])
		var bp := int(row["bp"])
		var now := int((roll["stats"] as Dictionary).get(code, 0)) + int(spent.get(code, 0))
		if bp > left or (ceilings.has(code) and now + 1 > int(ceilings[code])):
			continue
		spent[code] = int(spent.get(code, 0)) + 1
		left -= bp
	return spent


## `count` random legal characters of band `b`: a dealt roll, a playable class, a level from the
## entry level to the cap with its training spent, and up to `level` distinct legal essences.
static func random_set(b: Dictionary, count: int) -> Array[Dictionary]:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(("margin:%d:%d" % [int(b["band"]), Sim.SIM_VERSION]).to_utf8_buffer())
	var root := ctx.finish()
	var rng := Rng.stream(root, Rng.STREAM_LAYOUT)
	var cls := classes()
	var pool := legal_essences(b)
	var out: Array[Dictionary] = []
	for k in count:
		var c2 := HashingContext.new()
		c2.start(HashingContext.HASH_SHA256)
		c2.update(root)
		c2.update(("roll:%d" % k).to_utf8_buffer())
		var roll := Deal.deal(c2.finish())
		var level := int(b["entry_level"]) + rng.below(int(b["level_cap"]) - int(b["entry_level"]) + 1)
		var trained := train(rng, roll, 30 * (level - 1))
		var picks: Array = []
		var n := rng.below(level + 1)
		var left := pool.duplicate()
		while picks.size() < n and not left.is_empty():
			picks.append(left.pop_at(rng.below(left.size())))
		out.append(sheet_of(roll, cls[rng.below(cls.size())], level, trained, picks, "margin_%d" % k, issue_of(b)))
	return out


## The corners of a class in band b, at the level cap with its training spent to match:
## most health (BON and PR, the BON essences), the floor (the weakest roll: BON at the creation
## minimum, no armour, empty slots, entry level), most damage (STR and CUT), most speed (AGI).
## Rolls are built at exactly 900 bp; the rest of the budget sits in Mind sub-stats.
static func corners(b: Dictionary, cls: String) -> Dictionary:
	var cap := int(b["level_cap"])
	var training := 30 * (cap - 1)
	var pool := legal_essences(b)
	var r := corner_rolls()
	var health: Dictionary = r["health"]
	var floor: Dictionary = r["floor"]
	var damage: Dictionary = r["damage"]
	var speed: Dictionary = r["speed"]
	var bon_lines := pool.filter(func(id: String) -> bool: return int((Content.essence(id).get("line", {}) as Dictionary).get("BON", 0)) > 0)
	var str_lines := pool.filter(func(id: String) -> bool: return int((Content.essence(id).get("line", {}) as Dictionary).get("STR", 0)) > 0)
	var agi_lines := pool.filter(func(id: String) -> bool: return int((Content.essence(id).get("line", {}) as Dictionary).get("AGI", 0)) > 0)
	return {
		"health": sheet_of(health, cls, cap, {"PR": training / 30}, bon_lines.slice(0, cap), cls + "_health", issue_of(b)),
		"floor": sheet_of(floor, cls, int(b["entry_level"]), {"COG": 30 * (int(b["entry_level"]) - 1) / 10}, [], cls + "_floor", issue_of(b)),
		"damage": sheet_of(damage, cls, cap, {"STR": training / 10}, str_lines.slice(0, cap), cls + "_damage", issue_of(b)),
		"speed": sheet_of(speed, cls, cap, {"AGI": training / 10}, agi_lines.slice(0, cap), cls + "_speed", issue_of(b)),
	}


## The corners' rolls (900 bp each, before training): most health, the floor, most damage, most speed.
static func corner_rolls() -> Dictionary:
	return {
		"health": _roll("barbarian", {"BON": 30, "PR": 4, "STR": 10, "AGI": 4, "END": 10, "VIS": 2, "PAIN": 10, "FSP": 10}),
		"floor": _roll("elf", {"BON": 10, "STR": 10, "AGI": 6, "END": 10, "VIS": 6, "SIX": 8, "MSN": 6}),
		"damage": _roll("human", {"STR": 15, "CUT": 4, "BON": 10, "AGI": 4, "END": 10, "VIS": 2, "COG": 5, "SOUL": 3}),
		"speed": _roll("beastfolk", {"AGI": 16, "BON": 10, "STR": 10, "END": 10, "VIS": 2, "FLX": 6, "SIX": 6}),
	}


## M1's two extreme rolls of a class (The Margin Rule): the damage and floor rolls as fresh level-1
## characters, no training, no essences, with the band's issue.
static func extreme_rolls(b: Dictionary, cls: String) -> Dictionary:
	var r := corner_rolls()
	return {"roll_high": sheet_of(r["damage"], cls, 1, {}, [], cls + "_roll_high", issue_of(b)),
			"roll_low": sheet_of(r["floor"], cls, 1, {}, [], cls + "_roll_low", issue_of(b))}


## A roll of `race` with the given sub-stats and the rest of 900 bp in Mind sub-stats (inside
## their creation caps).
static func _roll(race: String, base: Dictionary) -> Dictionary:
	var rows: Array = Content.table("stats")["stats"]
	var bp := {}
	var caps := {}
	for row: Dictionary in rows:
		bp[String(row["code"])] = int(row["bp"])
		caps[String(row["code"])] = int(row["cap"])
	var stats := base.duplicate()
	var ceilings: Dictionary = Content.race(race).get("ceilings", {})
	var used := 0
	for code: String in stats:
		used += int(bp[code]) * int(stats[code])
	for code: String in ["COG", "MEN", "ADP", "LCK", "FSP", "CTL", "SIX"]:
		var top := mini(int(caps[code]), int(ceilings.get(code, caps[code])))
		while used + int(bp[code]) <= 900 and int(stats.get(code, 0)) < top:
			stats[code] = int(stats.get(code, 0)) + 1
			used += int(bp[code])
	return {"race": race, "stats": stats, "attuned": "fire", "warded": "cold", "zone": "north"}


## Total bp of a sheet's own sub-stats.
static func bp_total(sheet: Dictionary) -> int:
	var bp := {}
	for row: Dictionary in Content.table("stats")["stats"]:
		bp[String(row["code"])] = int(row["bp"])
	var total := 0
	for code: String in sheet["stats"]:
		total += int(bp[code]) * int(sheet["stats"][code])
	return total


## The measured margins of band `n` (T-056, docs/vectors/margins.json): heavy hits survived by each
## class's Baseline and corners at party sizes 1, 3 and 5, and the spread over `count` random legal
## characters. Clear-time bounds (M1, M3) wait for the flawless reference pilot (T-029).
static func measure(n: int, count: int) -> Dictionary:
	var b := band(n)
	var out := {"band": n, "heavy": int(b["heavy"]), "window": [2, 4], "classes": {}, "random": {}, "clearTimes": null}
	for cls in classes():
		var row := {"baseline": {}, "corners": {}}
		var base := Content.baseline("%s_b%d" % [cls, n])
		for size: int in [1, 3, 5]:
			row["baseline"][str(size)] = hits_survived(base, b, size) if not base.is_empty() else -1
		var corners := corners(b, cls)
		for kind: String in corners:
			row["corners"][kind] = hits_survived(corners[kind], b)
		out["classes"][cls] = row
	var hist := {}
	var lo := 99
	var hi := -1
	for s: Dictionary in random_set(b, count):
		var h := hits_survived(s, b)
		hist[str(h)] = int(hist.get(str(h), 0)) + 1
		lo = mini(lo, h)
		hi = maxi(hi, h)
	out["random"] = {"count": count, "min": lo, "max": hi, "hits": hist}
	return out


## Heavy hits survived (The Margin Rule): the band's heavy hit applied from full health with no
## healing, through Damage and Armour, in the band's benchmark rift (sealed: the fifth-hit floor
## holds), counting the hits after which the character still stands.
static func hits_survived(sheet: Dictionary, b: Dictionary, party_size: int = 1) -> int:
	# The sheet stands in slot 0; party sizes 3 and 5 fill the other slots with the same sheet
	# (Party Scaling: monster damage never scales, so the count must not move).
	var party: Array = []
	for slot in party_size:
		party.append({"slot": slot, "sheet": sheet})
	var sim := Sim.create({"seed": PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22,
			23, 24, 25, 26, 27, 28, 29, 30, 31, 32]), "rift": int(b["rift"]), "party": party})
	if sim == null:
		return -1
	var d := sim.delvers[0]
	var by := sim.monsters[sim.monsters.size() - 1]
	var hits := 0
	while hits < 10:
		d.steady_ticks = 0
		d.hitstun_ticks = 0
		sim.hurt_delver(d, int(b["heavy"]), by, "slashing", "heavy")
		if not d.alive():
			return hits
		hits += 1
	return hits
