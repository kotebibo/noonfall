class_name Budget
## The audit (Stat Budget, C9 M3): recomputes a character from its parts and names the first part
## that does not fit. Sim.create and resim.gd refuse a sheet that fails it; the server's port reads
## the same cases from docs/vectors/audit.json. "" passes.
##
##   ERR_BASE      the sub-stats hold less than the 900 bp dealt, or BON under the creation minimum
##   ERR_TRAINING  more than 900 + 30 x (level - 1) bp. Race ceilings bind training only, and a C9
##                 sheet holds dealt plus trained points (a dealt point may stand above a ceiling), so
##                 the ceilings are the program's to enforce at train, not the audit's
##   ERR_ESSENCE   an essence's line does not net its grade's budget, or its positives pass twice it
##   ERR_GEAR      a piece above the band's tier, a gear score over 60 x the highest tier worn, an
##                 offence sub-stat on a line other than the weapon's, or weapon offence over 20 x tier
##   ERR_RELICS    more relics worn than the band admits, audit values over its allowance, a relic of a
##                 better tier than its best, or relic offence that with the weapon's passes the
##                 band's offence share (Reckoned Relics rule 5)
##   ERR_RITES     rites over 180 bp, anywhere (C9 M4)
##   ERR_BLOOD     in a sealed rift only, a race mechanic above the band's cap (C9 M4, bands.json
##                 `blood`): a Barbarian's mark stage, a Beastfolk's beast stage, a Dragonkin's Words
## ERR_TOTAL waits for totals a sheet could carry.

const DEALT := 900
const TRAINING_PER_LEVEL := 30
const BON_MINIMUM := 10
const GEAR_PER_TIER := 60
const OFFENCE_PER_TIER := 20
const RITES_CAP := 180
## An essence's net by grade (Essence Colours and Grades), grades 1 to 9; a warden's is 1.5 times.
const ESSENCE_NET: Array[int] = [0, 300, 260, 220, 180, 150, 120, 100, 80, 60]
const OFFENCE: Array[String] = ["STR", "CUT", "WGT", "AGI", "LCK", "SOUL", "SRG", "SEN_FIRE", "SEN_COLD", "SEN_LIGHTNING",
		"SEN_EARTH", "SEN_POISON", "SEN_HOLY", "SEN_DARK"]


static func audit(sheet: Dictionary, band: int, sealed: bool = false) -> String:
	var bp := _bp_table()
	var stats: Dictionary = sheet.get("stats", {})
	var total := 0
	for code: String in stats:
		total += int(bp.get(code, 0)) * int(stats[code])
	var race := Content.race(String(sheet.get("race", "")))
	var bon_floor := maxi(BON_MINIMUM, int((race.get("floors", {}) as Dictionary).get("BON", 0)))
	if total < DEALT or int(stats.get("BON", 0)) < bon_floor:
		return "ERR_BASE"
	if total > DEALT + TRAINING_PER_LEVEL * (int(sheet.get("level", 1)) - 1):
		return "ERR_TRAINING"
	for e: Dictionary in sheet.get("essences", []):
		var def := Content.essence(String(e.get("id", "")))
		var line := Content.essence_line(String(e.get("id", "")), String(e.get("colour", "")))
		var net := 0
		var pos := 0
		for code: String in line:
			var v := int(bp.get(code, 0)) * int(line[code])
			net += v
			pos += maxi(0, v)
		var want := ESSENCE_NET[clampi(int(def.get("grade", 9)), 1, 9)]
		if String(def.get("kind", "normal")) == "warden" or (String(e.get("colour", "")) == "rainbow" and Content.has_warden_form(String(e.get("id", "")))):
			want = want * 3 / 2         # a warden essence, or the warden form of a normal one
		if net != want or pos > 2 * want:
			return "ERR_ESSENCE"
	var b: Dictionary = Content.table("bands").get(str(clampi(band, 1, 5)), {})
	var band_tier := int((b.get("gear", {}) as Dictionary).get("tier", 1))
	var score := 0
	var top := 0
	var relics := 0
	var relic_points := 0
	var relic_offence := 0
	var weapon_offence := 0
	var rb: Dictionary = b.get("relics", {})
	for piece: Dictionary in worn_pieces(sheet):
		var item := Content.item(String(piece["id"]))
		if ["relic", "regalia"].has(String(item.get("kind", ""))):
			relics += 1                  # a regalia counts as one relic worn (C16 M4)
			var a: Dictionary = item.get("audit", {})
			relic_points += int(a.get("offence", 0)) + int(a.get("survival", 0))
			relic_offence += int(a.get("offence", 0))
			if int(item.get("tier", 4)) < int(rb.get("best", 4)):
				return "ERR_RELICS"
			continue
		var tier := int(piece.get("tier", 0))
		if tier <= 0:
			continue                 # the bound kit: no line
		if tier > band_tier:
			return "ERR_GEAR"
		top = maxi(top, tier)
		var line := piece_line(piece)
		var weapon := String(piece.get("slot", "")) == "weapon"
		var offence := 0
		for code: String in line:
			var v := int(bp.get(code, 0)) * int(line[code])
			score += v
			if OFFENCE.has(code) and int(line[code]) > 0:
				if not weapon:
					return "ERR_GEAR"
				offence += v
		if offence > OFFENCE_PER_TIER * tier:
			return "ERR_GEAR"
		weapon_offence += offence
	if score > GEAR_PER_TIER * top:
		return "ERR_GEAR"
	# C9 M4: rites total at most 180 bp anywhere (Hidden Pieces).
	var rite_bp := 0
	for id: Variant in sheet.get("rites", []):
		rite_bp += int(Content.table("rites").get(String(id), {}).get("bp", 0))
	if rite_bp > RITES_CAP:
		return "ERR_RITES"
	if sealed and blood_over_cap(sheet, b):
		return "ERR_BLOOD"
	if relics > int(rb.get("worn", 1)) or relic_points > int(rb.get("allowance", 40)):
		return "ERR_RELICS"
	if relic_offence > 0 and weapon_offence + relic_offence > int(b.get("offence_share", 20)):
		return "ERR_RELICS"
	return ""


## True when a sheet's race mechanic is above a band's `blood` cap (Races Overview, race mechanic
## by band). A pool attempt's sheet is already cut to the band (C9 M4), so only a sheet that was not
## fails this.
static func blood_over_cap(sheet: Dictionary, band_def: Dictionary) -> bool:
	var blood: Dictionary = sheet.get("blood", {})
	var cap: Dictionary = band_def.get("blood", {})
	if int(blood.get("marks", 0)) > int(cap.get("marks", 0)):
		return true
	if int(blood.get("beast", 0)) > int(cap.get("beast", 0)):
		return true
	return (blood.get("words", []) as Array).size() > int(cap.get("words", 0))


## Every worn entry of a sheet as {id, slot, pattern, tier, index (its place in the sheet's items)}:
## entries with a slot, and by rule the class weapon and the plain clothes when nothing else fills
## weapon and body (C9 M3).
static func worn_pieces(sheet: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var filled := {}
	var items: Array = sheet.get("items", [])
	for k in items.size():
		var it: Dictionary = items[k]
		if it.has("slot"):
			out.append({"id": String(it["id"]), "slot": String(it["slot"]), "pattern": String(it.get("pattern", "")), "tier": int(it.get("tier", 0)), "index": k})
			filled[String(it["slot"])] = true
	var weapon := String(Content.class_def(String(sheet.get("class", ""))).get("weapon", ""))
	for k in items.size():
		var it: Dictionary = items[k]
		var id := String(it["id"])
		if it.has("slot"):
			continue
		if id == weapon and not filled.has("weapon"):
			out.append({"id": id, "slot": "weapon", "pattern": "", "tier": 0, "index": k})
			filled["weapon"] = true
		elif id == "plain_clothes" and not filled.has("body"):
			out.append({"id": id, "slot": "body", "pattern": "", "tier": 0, "index": k})
			filled["body"] = true
	return out


## A piece's line at its tier: the pattern's points per tier times the tier; a two-handed weapon
## with a pattern adds the Grip's line for its off-hand half (Equipment Tiers).
static func piece_line(piece: Dictionary) -> Dictionary:
	var out := {}
	var item := Content.item(String(piece["id"]))
	var tier := int(piece.get("tier", 0))
	var pattern: Dictionary = (item.get("patterns", {}) as Dictionary).get(String(piece.get("pattern", "")), {})
	for code: String in pattern.get("line", {}):
		out[code] = int(out.get(code, 0)) + int(pattern["line"][code]) * tier
	if String(piece.get("slot", "")) == "weapon" and int(item.get("hands", 1)) == 2 and tier > 0 and not pattern.is_empty():
		var grip: Dictionary = (Content.item("grip").get("patterns", {}) as Dictionary).get("grip", {})
		for code: String in grip.get("line", {}):
			out[code] = int(out.get(code, 0)) + int(grip["line"][code]) * tier
	return out


## A piece's or relic's maximum durability (Wear and Repair): a tiered piece its tier's (bands.json
## gear durability, points of 1,800 ticks); a relic its life in minutes, or its uses; 0 for what never
## wears (the bound kit, riftkeys, phials).
static func wear_max(piece: Dictionary) -> int:
	var relic := Content.relic(String(piece["id"]))
	if not relic.is_empty():
		return int(relic.get("life", relic.get("uses", 0)))
	var tier := int(piece.get("tier", 0))
	if tier <= 0 or String(piece.get("pattern", "")).is_empty():
		return 0
	return int((Content.table("bands").get(str(tier), {}).get("gear", {}) as Dictionary).get("durability", 0))


## Fade (Wear and Repair): 100 while d >= F = max x 30 / 100, else 60 + 40 x d / F; 0 when broken.
static func fade_pct(wear: int, max_wear: int) -> int:
	if max_wear <= 0:
		return 100
	if wear <= 0:
		return 0
	var f := max_wear * 30 / 100
	return 100 if wear >= f or f <= 0 else 60 + 40 * wear / f


## A piece's weight in grams: its pattern's, else its entry's.
static func piece_grams(piece: Dictionary) -> int:
	var item := Content.item(String(piece["id"]))
	var pattern: Dictionary = (item.get("patterns", {}) as Dictionary).get(String(piece.get("pattern", "")), {})
	return int(pattern.get("weight", item.get("weight", 0)))


static func _bp_table() -> Dictionary:
	var bp := {}
	for row: Dictionary in Content.table("stats")["stats"]:
		bp[String(row["code"])] = int(row["bp"])
	return bp
