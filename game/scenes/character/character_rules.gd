class_name CharacterRules
## The character numbers the screens show and check before a transaction is signed: bp prices,
## race ceilings, the training budget, names, derived values and XP thresholds. They mirror the
## program's and the simulation's rules for display only; the program has the last word.

const BP_PER_LEVEL := 30
## The class cards' words: passive, its line, active, its line (the class step offers every
## class classes.json marks playable, in number order, T-075).
const CLASS_TEXT := {
	"vanguard": ["GUARD", "Hold block: frontal damage halved, threat x3, 10 stamina a blocked hit.",
		"SHIELD BASH", "A 90 degree cone out to 24 px. Interrupts a normal monster's telegraph."],
	"striker": ["REAR ARC", "Hits on a monster's rear half deal 125%. No other class gets it.",
		"SIDESTEP", "A 40 px dash over 12 ticks, immune on ticks 1 to 8."],
	"ranger": ["STEADY AIM", "Hits on a target more than 96 px away deal 115%.",
		"PINNING SHOT", "An arrow for 120%: roots a normal monster for 45 ticks, numbs the rest."],
	"mender": ["LAMPBEARER", "Healing you give is +20%.",
		"MEND", "Heals the ally within 64 px nearest your aim for 30 HP."],
	"caster": ["ATTUNED", "+10% damage of your attuned element; the focus bolt is that element.",
		"SPARK", "A 120 px bolt for 100% of the focus's base, in your attuned element."],
}
const GROUPS: Array[String] = ["body", "mind", "spirit"]


static func stat_row(code: String) -> Dictionary:
	for row: Dictionary in Content.table("stats").get("stats", []):
		if String(row.get("code", "")) == code:
			return row
	return {}


static func stat_bp(code: String) -> int:
	return int(stat_row(code).get("bp", 0))


## The sub-stat codes of a group, in C10 index order.
static func group_codes(group: String) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in Content.table("stats").get("stats", []):
		if String(row.get("group", "")) == group:
			out.append(String(row.get("code", "")))
	return out


## bp held in a group: points x price, summed.
static func group_bp(stats: Dictionary, group: String) -> int:
	var total := 0
	for code in group_codes(group):
		total += int(stats.get(code, 0)) * stat_bp(code)
	return total


## The race's training ceiling on a sub-stat, or -1 when it has none.
static func ceiling(race: String, code: String) -> int:
	var c: Dictionary = Content.race(race).get("ceilings", {})
	return int(c[code]) if c.has(code) else -1


## "" when the name can be written (C9: UTF-8, at most 24 bytes, no control characters).
static func name_error(text: String) -> String:
	var n := text.strip_edges()
	if n.is_empty():
		return "Give your delver a name."
	if n.to_utf8_buffer().size() > 24:
		return "A name is at most 24 bytes."
	for i in n.length():
		if n.unicode_at(i) < 32:
			return "A name has no control characters."
	return ""


## The bp a spend costs.
static func spend_cost(spend: Dictionary) -> int:
	var cost := 0
	for code: String in spend:
		cost += int(spend[code]) * stat_bp(code)
	return cost


## "" when the spend is whole points the account can pay for inside its race's ceilings.
static func spend_error(view: Dictionary, spend: Dictionary) -> String:
	if spend.is_empty():
		return "Nothing to train."
	var race := String(view.get("race", ""))
	var stats: Dictionary = view.get("stats", {})
	for code: String in spend:
		var points := int(spend[code])
		if points < 1 or stat_bp(code) == 0:
			return "Training is spent in whole points on a sub-stat."
		var cap := ceiling(race, code)
		if cap >= 0 and int(stats.get(code, 0)) + points > cap:
			return ceiling_words(race, code)
	var cost := spend_cost(spend)
	if cost > int(view.get("trainingUnspent", 0)):
		return "That costs %d bp and %d bp are unspent." % [cost, int(view.get("trainingUnspent", 0))]
	return ""


static func ceiling_words(race: String, code: String) -> String:
	return "%s ceiling: %s %d. Training cannot pass it." % [String(Content.race(race).get("name", race)), code, ceiling(race, code)]


## Derived values before essence lines, the way Delver.from_sheet computes them.
static func derived(stats: Dictionary, level: int) -> Dictionary:
	var agi := mini(int(stats.get("AGI", 0)), Delver.AGI_CAP)
	return {
		"hp": Delver.BASE_HP + Delver.HP_PER_BON * int(stats.get("BON", 0)),
		"stamina": Delver.BASE_STAMINA + Delver.STAMINA_PER_END * int(stats.get("END", 0)),
		"soul": Delver.BASE_SOUL + int(stats.get("SOUL", 0)) + Delver.level_soul(level),
		"speed": Delver.BASE_SPEED * (200 + agi) / 200,
	}


## [XP at the start of this level, XP for the next], or [lo, -1] at the top level.
static func xp_span(level: int) -> Array[int]:
	var lo := 0 if level <= 1 else Delver.XP_TABLE[level - 2]
	var hi := Delver.XP_TABLE[level - 1] if level < Delver.MAX_LEVEL else -1
	return [lo, hi]


## A short label for a sub-stat code: SEN_LIGHTNING -> SEN LGT.
static func short_code(code: String) -> String:
	const EL := {"FIRE": "FIR", "COLD": "CLD", "LIGHTNING": "LGT", "EARTH": "ERT", "POISON": "PSN", "HOLY": "HLY", "DARK": "DRK"}
	if code.begins_with("SEN_") or code.begins_with("RES_"):
		return code.substr(0, 3) + " " + String(EL.get(code.substr(4), code.substr(4)))
	return code
