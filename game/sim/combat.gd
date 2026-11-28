class_name Combat
## Damage formulas, whole numbers, rounding down at each step (design note "Damage and Armour").

const RESIST_CAP := 100       # physical and mana resistance cap: damage halved at most
const CRIT_PCT := 150
const MIN_DAMAGE := 1

const TYPE_SLASHING := 0
const TYPE_BLUNT := 1
const TYPE_PIERCING := 2
const TYPE_MAGIC := 3            # the focus: its element is the caster's attuned element
const TYPE_NAMES: Array[String] = ["slashing", "blunt", "piercing"]   # type 3, magic, carries an element


## A physical hit: base x (100 + STR + type bonus) / 100, then x 100 / (100 + target PR).
## `type_bonus` is the attacker's Cutting force for slashing, Weight for blunt, 0 for piercing.
static func physical(base: int, strength: int, type_bonus: int, target_pr: int, pct: int = 100) -> int:
	var raw := base * (100 + strength + type_bonus) / 100
	raw = raw * pct / 100
	var taken := raw * 100 / (100 + clampi(target_pr, 0, RESIST_CAP))
	return maxi(MIN_DAMAGE, taken)


## A monster's hit on a delver after the delver's armour: x 100 / (100 + PR), PR capped at 100.
static func armoured(amount: int, pr: int) -> int:
	return maxi(MIN_DAMAGE, amount * 100 / (100 + clampi(pr, 0, RESIST_CAP)))


## A weapon type's damage type name for the affinity matrix ("" for magic, whose element counts).
static func type_name(weapon_type: int) -> String:
	return TYPE_NAMES[weapon_type] if weapon_type >= 0 and weapon_type < TYPE_NAMES.size() else ""


## The bonus a weapon type draws from the attacker's sub-stats.
static func type_bonus(weapon_type: int, stats: Dictionary) -> int:
	match weapon_type:
		TYPE_SLASHING:
			return int(stats.get("CUT", 0))
		TYPE_BLUNT:
			return int(stats.get("WGT", 0))
	return 0


## Monster and warden health for a party of `players` (design note "Party Scaling").
## Normal monsters do not scale; variants and Named gain 40% per extra player; wardens 80%.
static func scaled_hp(base_hp: int, role: String, players: int) -> int:
	var k := 0
	match role:
		"variant", "named":
			k = 40
		"warden", "lord":
			k = 80
	return base_hp * (100 + k * (players - 1)) / 100
