class_name FxBook
extends RefCounted
## The effect maps of the art (assets/sprites/fx/map_combat.json, map_skills.json,
## map_bosses.json), read once and merged: event keys such as "weapon:bow:light",
## "impact:cold", "status:stun", "skill:frost_slam", "monster:yeti:attack2",
## "boss:hoarfang:icefall" or "world:item_drop_sparkle", each naming the strips of its parts
## (cast, travel, travel_body, impact, impact_large, zone, overlay, marker) and how to draw
## them (anchors, rotate, directional, loop, tint, tier recolour, sizes). FxLayer plays them;
## nothing here knows a single id.

const MAPS: Array[String] = [
	"res://assets/sprites/fx/map_combat.json",
	"res://assets/sprites/fx/map_skills.json",
	"res://assets/sprites/fx/map_bosses.json",
	"res://assets/sprites/fx/map_m4.json",     # M4: event:<type>[:<sub>] keys, statuses, race skills (fam_fx_m4.py)
]
## The parts of an effect in the order they play.
const PARTS: Array[String] = ["cast", "travel", "travel_body", "impact", "impact_large", "zone", "overlay", "marker"]
## The sim's damage types and the map's impact names.
const DAMAGE: Dictionary = {
	"slashing": "cut", "cutting": "cut", "cut": "cut", "blunt": "blunt", "piercing": "pierce", "pierce": "pierce",
}
## Weapon type numbers of items.json (Combat.TYPE_*) and their impact names.
const WEAPON_TYPES: Array[String] = ["cut", "blunt", "pierce"]

static var _entries: Dictionary = {}
static var _doc: Dictionary = {}
static var _loaded: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	for path in MAPS:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary:
			push_error("FxBook: cannot read %s" % path)
			continue
		var map: Dictionary = parsed
		for key: String in map:
			if key == "_doc":
				_doc = map[key]
				continue
			_entries[key] = map[key]


static func release() -> void:
	_entries.clear()
	_doc.clear()
	_loaded = false


static func keys() -> Array:
	_load()
	return _entries.keys()


static func has(key: String) -> bool:
	_load()
	return _entries.has(key)


static func raw(key: String) -> Dictionary:
	_load()
	return _entries.get(key, {})


static func doc() -> Dictionary:
	_load()
	return _doc


## An entry with its "reuse" resolved: a reused entry key ("status:light_poison") is followed,
## and a reused strip ("fx/frost_burst") fills the part it stands for. With `element`, a
## by_element table (Spark) picks that element's parts. Empty when the key is unknown.
static func entry(key: String, element: String = "") -> Dictionary:
	_load()
	var e: Dictionary = _entries.get(key, {})
	var hops := 0
	while e.has("reuse") and not String(e["reuse"]).begins_with("fx/") and hops < 4:
		var reused: Dictionary = _entries.get(String(e["reuse"]), {})
		var merged := reused.duplicate()
		for k: String in e:
			if k != "reuse":
				merged[k] = e[k]
		e = merged
		hops += 1
	if e.is_empty():
		return e
	var out := e.duplicate()
	if out.has("reuse"):
		var strip := String(out["reuse"])
		out.erase("reuse")
		if out.get("travel", "") == strip or out.get("cast", "") == strip or out.get("impact", "") == strip:
			pass
		elif out.has("travel") and not out.has("impact"):
			out["impact"] = strip        # a falling shard, then the reused burst where it lands
		elif not out.has("cast"):
			out["cast"] = strip
		elif not out.has("impact"):
			out["impact"] = strip
	if out.has("by_element"):
		var table: Dictionary = out["by_element"]
		var pick: Dictionary = table.get(element, {})
		if pick.is_empty() and not table.is_empty():
			pick = table[table.keys()[0]]
		for k: String in pick:
			out[k] = pick[k]
		out.erase("by_element")
	return out


## The anchor of one part: caster, target, ground or line.
static func anchor(e: Dictionary, part: String) -> String:
	var anchors: Dictionary = e.get("anchors", {})
	if anchors.has(part):
		return String(anchors[part])
	match part:
		"overlay":
			return "caster"
		"marker":
			return "target"
	return String(e.get("anchor", "caster"))


## The five recolour slots (core, bright, mid, tail, edge) of a tier-keyed strip for `tier`:
## [from colours, to colours], or an empty array when the entry is not tinted by tier.
static func tier_swap(e: Dictionary, tier: int) -> Array:
	if not bool(e.get("tint_by_tier", false)):
		return []
	var key: Array = e.get("tier_key", ["white", "rime", "iron", "steel", "slate"])
	var ramps: Dictionary = e.get("tier_ramps", _doc.get("tier_ramps", {}))
	var ramp: Array = ramps.get(str(clampi(tier, 1, 5)), key)
	var from: Array[Color] = []
	var to: Array[Color] = []
	for i in mini(key.size(), ramp.size()):
		from.append(Pal.named(String(key[i])))
		to.append(Pal.named(String(ramp[i])))
	return [from, to]


# ------------------------------------------------------------------ keys for the sim's events

## A delver's weapon swing: "weapon:<family>:light" or ":heavy".
static func weapon_key(weapon: Dictionary, heavy: bool) -> String:
	var family := String(weapon.get("family", ""))
	var key := "weapon:%s:%s" % [family, "heavy" if heavy else "light"]
	if not has(key) and heavy:
		key = "weapon:%s:light" % family
	return key


## The impact name of a hit: an element when it has one, else the physical type.
static func impact_name(damage_type: String) -> String:
	var t := damage_type.to_lower()
	if DAMAGE.has(t):
		return String(DAMAGE[t])
	if has("impact:" + t):
		return t
	return "cut"


static func weapon_impact(weapon: Dictionary) -> String:
	var t := int(weapon.get("type", 0))
	return WEAPON_TYPES[t] if t >= 0 and t < WEAPON_TYPES.size() else "cut"


## A status overlay: "status:<name>", with the sim's names folded onto the map's.
static func status_key(status: String) -> String:
	var key := "status:" + status
	return key if has(key) else ""


## The stage overlay of a cold stack count or stage name (status:hypothermia).
static func cold_key(stage: String) -> String:
	var hypo: Dictionary = raw("status:hypothermia")
	var stages: Dictionary = hypo.get("stages", {})
	return String(stages.get(stage, ""))


## A monster's attack effect. A warden or lord has one entry per move ("boss:<kind>:<move>");
## a monster's attacks are "monster:<kind>:attack", "attack2", ... by the order its distinct
## attack ids first appear in its content (an attack may name its own with "fx").
static func monster_attack_key(kind: String, attack: Dictionary, def: Dictionary) -> String:
	var id := String(attack.get("id", ""))
	if not id.is_empty() and has("boss:%s:%s" % [kind, id]):
		return "boss:%s:%s" % [kind, id]
	if attack.has("fx") and has("monster:%s:%s" % [kind, String(attack["fx"])]):
		return "monster:%s:%s" % [kind, String(attack["fx"])]
	var order: Array[String] = []
	for a: Dictionary in def.get("attacks", []):
		var aid := String(a.get("id", ""))
		if not order.has(aid):
			order.append(aid)
	var n := maxi(0, order.find(id))
	while n > 0:
		var key := "monster:%s:attack%d" % [kind, n + 1]
		if has(key):
			return key
		n -= 1
	return "monster:%s:attack" % kind if has("monster:%s:attack" % kind) else ""


## A boss move ("boss:<kind>:<move>"), or "" when the map has none.
static func boss_key(kind: String, move: String) -> String:
	var key := "boss:%s:%s" % [kind, move]
	return key if has(key) else ""


static func skill_key(id: String) -> String:
	var key := "skill:" + id
	return key if has(key) else ""


## A sim event's effect (map_m4.json): "event:<type>:<sub>" when the map draws that sub-kind (a
## device's kind, a lamp's what, a boss state), else "event:<type>", else "".
static func event_key(type: String, sub: String = "") -> String:
	if not sub.is_empty() and has("event:%s:%s" % [type, sub]):
		return "event:%s:%s" % [type, sub]
	return "event:" + type if has("event:" + type) else ""


static func world_key(id: String) -> String:
	var key := "world:" + id
	return key if has(key) else ""


## Every monster and boss key of one kind, for the gallery.
static func keys_of(prefix: String) -> Array[String]:
	_load()
	var out: Array[String] = []
	for k: String in _entries:
		if k.begins_with(prefix):
			out.append(k)
	out.sort()
	return out
