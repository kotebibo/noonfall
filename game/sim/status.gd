class_name Status
## Status Effects as one table for delvers and monsters (Status Effects: "Monsters use the same
## table"). The rows are in statuses.json, in `number` order; this holds one body's statuses.
##
## The rules every row follows:
## - No rolls. A status lands whenever its carrier hit lands, unless the target is immune.
## - Length = base x (100 - R) / 100 for the row's resisting stat, never below 25% of base, and
##   at most the row's `max`. The body decides R and its own halvings (length_of on Delver and
##   Monster); this class applies the result.
## - Stacking: "refresh" keeps the longer length; "none" does not land while it runs; "stacks"
##   adds a stack (to `max_stacks`) and refreshes.
## - Hard control (`hard`): when it ends, the body is immune to that same status for 90 ticks.
## - Pulses (`pulse`): damage every `every` ticks held, from the band's column of `damage`
##   (times the stacks when `per_stack`).
## - Adaptability: a debuff's strength (its slow, its damage per pulse) falls by ADP / 10
##   percent for each full second it has been held.
## - `stops`: what the body cannot do while it runs (move, roll, attack, raise_guard, skill; input
##   stops everything). `broken_by_damage`: any damage landing ends it.
## - Light poison: a third application while poisoned makes it heavy (`heavy`); a light dose
##   on a heavily poisoned body refreshes the heavy one (`stronger`); heavy poison on a delver
##   with RES-poison 50 or more arrives light (`light_at`).

const IMMUNE_TICKS := 90          # hard control: no more of the same status for 90 ticks
const FLOOR_PCT := 25             # no length falls below 25% of its base except by immunity
const SLOW_CAP_PCT := 50          # move-speed losses add, to -50% in all
const SECOND := 30

const ALL := 0                    # which rows tick() counts down
const DOTS := 1
const OTHERS := 2

static var _rows: Array[Dictionary] = []
static var _index: Dictionary = {}

var ticks := PackedInt32Array()   # per row: ticks left
var stacks := PackedInt32Array()  # applications while it runs (stacks for a stacking row)
var held := PackedInt32Array()    # ticks held since it took hold
var immune := PackedInt32Array()  # ticks of immunity left (hard control)
var by_slot := PackedInt32Array() # the delver who applied it, or -1
var by_kind: Array[String] = []   # the content id of the source, or ""


func _init() -> void:
	var n := rows().size()
	ticks.resize(n)              # packed arrays are values: each is sized in place
	ticks.fill(0)
	stacks.resize(n)
	stacks.fill(0)
	held.resize(n)
	held.fill(0)
	immune.resize(n)
	immune.fill(0)
	by_slot.resize(n)
	by_slot.fill(-1)
	by_kind.resize(n)
	by_kind.fill("")


## The rows in number order, each with its "id".
static func rows() -> Array[Dictionary]:
	if _rows.is_empty():
		var table := Content.table("statuses")
		for id: String in table:
			var r: Dictionary = (table[id] as Dictionary).duplicate(true)
			r["id"] = id
			_rows.append(r)
		_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["number"]) < int(b["number"]))
		for k in _rows.size():
			_index[String(_rows[k]["id"])] = k
	return _rows


static func index(id: String) -> int:
	rows()
	return int(_index.get(id, -1))


static func row(id: String) -> Dictionary:
	var k := index(id)
	return _rows[k] if k >= 0 else {}


## A length after resistance: base x (100 - R) / 100, never below 25% of base.
static func length(base: int, resist_pct: int) -> int:
	return maxi(base * FLOOR_PCT / 100, base * (100 - clampi(resist_pct, 0, 100)) / 100)


## The length of row `r` from `base` for a body whose resisting stat is `value`, before the
## body's own halvings: R is value / div, to the row's cap; then the row's `max`.
static func resisted(r: Dictionary, base: int, value: int) -> int:
	var spec: Dictionary = r.get("resist", {})
	var pct := 0
	if not spec.is_empty():
		pct = mini(value / maxi(1, int(spec.get("div", 1))), int(spec.get("cap", 75)))
	var n := length(base, pct)
	if int(r.get("max", 0)) > 0:
		n = mini(n, int(r["max"]))
	return n


func has(id: String) -> bool:
	var k := index(id)
	return k >= 0 and ticks[k] > 0


func left(id: String) -> int:
	var k := index(id)
	return ticks[k] if k >= 0 else 0


func count(id: String) -> int:
	var k := index(id)
	return stacks[k] if k >= 0 and ticks[k] > 0 else 0


func immune_to(id: String) -> bool:
	var k := index(id)
	return k >= 0 and immune[k] > 0


func source(id: String) -> String:
	var k := index(id)
	return by_kind[k] if k >= 0 else ""


## True while a status in hold stops `action` (move, roll, attack, raise_guard, skill, input).
func stops(action: String) -> bool:
	for k in ticks.size():
		if ticks[k] > 0:
			var s: Array = _rows[k].get("stops", [])
			if s.has(action) or s.has("input"):
				return true
	return false


## The strength left, in percent, after Adaptability: ADP / 10 percent per full second held.
func fade(k: int, adp: int) -> int:
	return 100 - clampi(maxi(0, adp) / 10 * (held[k] / SECOND), 0, 100)


## The sum of the slows in hold, each after Adaptability, halved for a warden or lord; the
## caller caps it at SLOW_CAP_PCT.
func slow_pct(adp: int, half: bool) -> int:
	var total := 0
	for k in ticks.size():
		if ticks[k] > 0 and _rows[k].has("slow"):
			var s := int(_rows[k]["slow"]) * fade(k, adp) / 100
			total += s / 2 if half else s
	return total


## Healing received, in percent (heavy poison: 50).
func healing_pct() -> int:
	var pct := 100
	for k in ticks.size():
		if ticks[k] > 0 and _rows[k].has("healing_pct"):
			pct = mini(pct, int(_rows[k]["healing_pct"]))
	return pct


## Puts status `id` on `body` (a Delver or a Monster: it answers length_of(row, base) and
## status_stat(code)) from `base` ticks, by `kind` (content id) or `slot`. Returns
## [the status that took hold, its ticks], or ["", 0] when nothing took hold.
func afflict(body: Object, id: String, base: int, kind: String, slot: int) -> Array:
	var k := index(id)
	if k < 0:
		return ["", 0]
	var r := _rows[k]
	var light: Dictionary = r.get("light_at", {})
	if not light.is_empty() and int(body.call("status_stat", String(light["stat"]))) >= int(light["at"]):
		var into := String(light["into"])
		return afflict(body, into, int(row(into).get("base", base)), kind, slot)
	var stronger := String(r.get("stronger", ""))
	if not stronger.is_empty() and has(stronger):
		id = stronger
		k = index(id)
		r = _rows[k]
	if immune[k] > 0:
		return ["", 0]
	var n := int(body.call("length_of", r, base))
	if n <= 0:
		return ["", 0]
	var mode := String(r.get("stack", "refresh"))
	if ticks[k] > 0 and mode == "none":
		return ["", 0]
	var up: Dictionary = r.get("heavy", {})
	if ticks[k] > 0 and not up.is_empty() and stacks[k] + 1 >= int(up["after"]):
		_end(k)
		var into := String(up["into"])
		return afflict(body, into, int(row(into).get("base", base)), kind, slot)
	if ticks[k] == 0:
		held[k] = 0
		stacks[k] = 0
	ticks[k] = maxi(ticks[k], n)
	stacks[k] = mini(stacks[k] + 1, int(r.get("max_stacks", 1 << 20)))
	by_kind[k] = kind
	by_slot[k] = slot
	return [id, ticks[k]]


## Ends status `id` now (a cure, or damage breaking a pin). Hard control leaves its immunity.
func clear(id: String) -> void:
	var k := index(id)
	if k >= 0 and ticks[k] > 0:
		_end(k)


## Any damage has landed: ends the statuses it breaks. Returns their ids.
func on_damage() -> Array[String]:
	var out: Array[String] = []
	for k in ticks.size():
		if ticks[k] > 0 and int(_rows[k].get("broken_by_damage", 0)) == 1:
			_end(k)
			out.append(String(_rows[k]["id"]))
	return out


## Counts the chosen rows down by one tick. Returns the pulses due this tick, in row order:
## [{status, amount, kind, slot}], the amount after Adaptability and before armour.
func tick(which: int, band: int, adp: int) -> Array[Dictionary]:
	var pulses: Array[Dictionary] = []
	if ticks.count(0) == ticks.size() and immune.count(0) == immune.size():
		return pulses                # nothing held and no immunity: the common case, done natively
	for k in ticks.size():
		var dot := _rows[k].has("pulse")
		if (which == DOTS and not dot) or (which == OTHERS and dot):
			continue
		if ticks[k] > 0:
			ticks[k] -= 1
			held[k] += 1
			if dot:
				var p: Dictionary = _rows[k]["pulse"]
				if held[k] % int(p["every"]) == 0:
					var column: Array = p["damage"]
					var amount := int(column[clampi(band, 1, column.size()) - 1])
					if int(p.get("per_stack", 0)) == 1:
						amount *= stacks[k]
					amount = amount * fade(k, adp) / 100
					if amount > 0:
						pulses.append({"status": String(_rows[k]["id"]), "amount": amount, "kind": by_kind[k], "slot": by_slot[k]})
			if ticks[k] == 0:
				_end(k)
		elif immune[k] > 0:
			immune[k] -= 1
	return pulses


func _end(k: int) -> void:
	ticks[k] = 0
	held[k] = 0
	stacks[k] = 0
	if int(_rows[k].get("hard", 0)) == 1:
		immune[k] = IMMUNE_TICKS


## Every row's numbers, in row order. The source is written as its monster number (0 for none).
func write_state(w: StateWriter) -> void:
	for k in ticks.size():
		w.i(ticks[k])
		w.i(stacks[k])
		w.i(held[k])
		w.i(immune[k])
		w.i(by_slot[k])
		w.i(int(Content.monster(by_kind[k]).get("number", 0)) if not by_kind[k].is_empty() else 0)
