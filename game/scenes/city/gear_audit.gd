class_name GearAudit
## The audit preview of the equipment screen (C15, T-104): names the error before the player
## commits a loadout. The sim's `Budget.audit(sheet)` (T-084) is the only judge, and this calls it,
## reading only, the moment the sim has it. Until then the STAND-IN below applies Equipment Tiers'
## rules 1, 3, 5 and 7 and the relic rules of bands.json (C7 M3) so the screen can be built; the
## server's port (`audit.ts`) and `Sim.create` refuse anyway, so a slip here costs a refused
## start, never a wrong result.

## Plain words for each error code the preview can name.
const WORDS := {
	"ERR_SLOT": "a piece is in a slot it cannot fill",
	"ERR_TWO_HANDED": "a two-handed weapon leaves no room for a shield",
	"ERR_GEAR": "the gear score is over 60 x the highest tier worn",
	"ERR_OFFENCE": "offence is over the weapon's share (20 x tier)",
	"ERR_RELICS": "more relics worn than the band allows",
	"ERR_RELIC_TWICE": "one relic is worn twice",
	"ERR_RELIC_BUDGET": "the relics' audit is over the band's allowance",
	"ERR_TIER": "a piece is above the band's tier",
	"ERR_TWO_IN_SLOT": "two things are worn in one slot",
	"ERR_BUTTON": "an item button holds what cannot go on one",
	"ERR_PATTERN": "a piece has a pattern its slot does not make",
	"ERR_ASSET": "an asset is named on what cannot be one",
	"ERR_BASE": "the sheet holds less than its dealt points",
	"ERR_TRAINING": "the sheet holds more training than its level gives",
	"ERR_ESSENCE": "an essence's line does not fit its grade",
	"ERR_TOTAL": "the sheet's total is over its budget",
}


## `worn` maps each slot to a thing (CityItems). Returns {code ("" when it passes), why, score,
## cap, tier, offence, offence_cap, relics, relics_cap, allowance, relic_audit, lines {slot: bp},
## source ("sim" or "stand-in")}. With `sheet` (the next C9 sheet), the sim's verdict is used.
static func check(worn: Dictionary, band: int, _level: int, pool: bool = false, sheet: Dictionary = {}) -> Dictionary:
	var out := {"code": "", "why": "", "score": 0, "cap": 0, "tier": 0, "offence": 0, "offence_cap": 0,
		"relics": 0, "relics_cap": CityItems.relic_rule("worn", band), "allowance": CityItems.relic_rule("allowance", band),
		"relic_audit": 0, "lines": {}, "source": "stand-in"}
	var code := ""
	var weapon: Dictionary = worn.get("weapon", {})
	var two_handed := CityItems.TWO_HANDED.has(String(weapon.get("id", "")))
	var seen_relics := {}
	for slot: String in worn:
		var t: Dictionary = worn[slot]
		if t.is_empty():
			continue
		var id := String(t.get("id", ""))
		var kind := String(t.get("kind", CityItems.entry(id).get("kind", "")))
		var tier := int(t.get("tier", 1)) if CityItems.is_piece(t) else 0
		out["tier"] = maxi(int(out["tier"]), tier)
		if kind == "relic":
			out["relics"] = int(out["relics"]) + 1
			if seen_relics.has(id):
				code = _first(code, "ERR_RELIC_TWICE")
			seen_relics[id] = true
			if not slot in ["head", "hands", "feet", "trinket1", "trinket2"]:
				code = _first(code, "ERR_SLOT")
			var audit: Dictionary = CityItems.entry(id).get("audit", {})
			out["relic_audit"] = int(out["relic_audit"]) + int(audit.get("offence", 0)) + int(audit.get("survival", 0))
			out["offence"] = int(out["offence"]) + int(audit.get("offence", 0))
			continue
		var fam := CityItems.slot_family(id)
		var want := "trinket" if slot.begins_with("trinket") else slot
		if fam != want:
			code = _first(code, "ERR_SLOT")
		if slot == "offhand":
			var grip := String(t.get("pattern", "")) == "grip"
			if two_handed and not grip:
				code = _first(code, "ERR_TWO_HANDED")
			elif not two_handed and grip:
				code = _first(code, "ERR_SLOT")
		if pool and tier > band:
			code = _first(code, "ERR_TIER")
		if not CityItems.is_piece(t):
			continue
		var net := 0
		for stat: String in CityItems.line(id, String(t["pattern"])):
			var pts := int(CityItems.line(id, String(t["pattern"]))[stat]) * tier
			var bp := pts * CityItems.stat_bp(stat)
			net += bp
			if CityItems.OFFENCE.has(stat) and bp > 0:
				if slot == "weapon":
					out["offence"] = int(out["offence"]) + bp
				else:
					code = _first(code, "ERR_OFFENCE")
		(out["lines"] as Dictionary)[slot] = net
		out["score"] = int(out["score"]) + net
	out["cap"] = 60 * maxi(1, int(out["tier"]))
	out["offence_cap"] = CityItems.gear("offence_share", maxi(1, int(out["tier"])))
	if int(out["score"]) > int(out["cap"]):
		code = _first(code, "ERR_GEAR")
	if int(out["offence"]) > int(out["offence_cap"]):
		code = _first(code, "ERR_OFFENCE")
	if int(out["relics"]) > int(out["relics_cap"]):
		code = _first(code, "ERR_RELICS")
	if int(out["relic_audit"]) > int(out["allowance"]):
		code = _first(code, "ERR_RELIC_BUDGET")
	out["code"] = code
	var budget := sim_budget()
	if budget != null and not sheet.is_empty():
		out["code"] = _sim_code(budget.call("audit", sheet, band))
		out["source"] = "sim"
	out["why"] = String(WORDS.get(String(out["code"]), String(out["code"]).to_lower().replace("_", " ")))
	return out


static func _first(code: String, next: String) -> String:
	return code if not code.is_empty() else next


## The sim's Budget class (T-084), when it exists; null until then.
static func sim_budget() -> Script:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if String(c.get("class", "")) == "Budget":
			return load(String(c["path"])) as Script
	return null


## Budget.audit's answer as one error code: "" for a pass, whatever shape it returns.
static func _sim_code(v: Variant) -> String:
	if v is String:
		return v
	if v is Dictionary:
		var d: Dictionary = v
		if bool(d.get("ok", false)):
			return ""
		return String(d.get("code", d.get("error", "")))
	if v is int:
		return "" if int(v) == 0 else "ERR_%d" % int(v)
	return ""


## Load (Equipment Tiers rule 8): grams worn and carried, rounded down to kilograms, against a
## capacity of 30 kg + 1 kg per STR point. 0 light (to 60%), 1 laden (to 100%), 2 overloaded.
static func load_state(grams: int, strength: int) -> Dictionary:
	var kg := grams / 1000
	var cap := 30 + strength
	var pct := kg * 100 / maxi(1, cap)
	var state := 0 if pct <= 60 else (1 if pct <= 100 else 2)
	return {"kg": kg, "capacity": cap, "pct": pct, "state": state, "word": ["LIGHT", "LADEN", "OVERLOADED"][state]}
