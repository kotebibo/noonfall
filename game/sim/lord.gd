class_name Lord
## A floor lord's fight (Floor Lords, C1 M4, C7 M4 lords.json): one rotation in fixed order per
## phase with a fixed rest between patterns (never under 30 ticks), thresholds checked between
## patterns (phases add, never multiply), the enrage that swaps the pattern book from the first hit,
## scripted targets (nearest, farthest, marked; ties to the lowest slot; locked at the telegraph's
## start) that ignore threat and taunts and skip summons, the grade's plain hits (a ruin kills from
## full), answers that pay a toll (fixed damage, a stated share of maximum health, at most 40% a
## fight) and leave it Reeling (no action, 150% damage taken), and the leash (no living delver in its
## arena for 300 ticks: full health, its clock running). It draws nothing from the generator.
##
## The lord's monsters.json entry holds the fight: `moves` {id: {shape and size keys as an attack's,
## `hit` light | heavy | ruin, `telegraph`, `target`, `answer` {kind, reeling}}}, `phases`
## [{below_pct, rotation: [{do, rest}]}] from the first, `enrage_book` [{do, rest}], `arena` (px
## from its place), `hold` and `speed`. lords.json holds its schedule, enrage, leash and tolls.

const MIN_REST := 30
const MIN_TELEGRAPH := {"light": 15, "heavy": 24, "ruin": 36}
const REELING_TAKEN_PCT := 150


static func step(sim: Sim, m: Monster) -> void:
	var meta := Content.lord(Content.lord_of_monster(m.kind))
	if m.l_reeling > 0:
		m.l_reeling -= 1
		m.state = Monster.ST_STAGGER if m.l_reeling > 0 else Monster.ST_ENGAGE
		return
	var arena := int(m.def.get("arena", 240))
	var inside := false
	for d in sim.delvers:
		if d.alive() and not d.absent and Geo.dist2_px(d.x, d.y, m.home_x, m.home_y) <= arena * arena:
			inside = true
	if not inside:
		if m.hp < m.max_hp or not m.l_move.is_empty():
			m.l_outside += 1
			if m.l_outside >= int(meta.get("leash", 300)):
				_reset(sim, m)
		return
	m.l_outside = 0
	if m.l_move.is_empty():
		if m.l_rest > 0:
			m.l_rest -= 1
			_close(sim, m)
			return
		_start(sim, m, meta)
		return
	m.l_tele += 1
	var mv := move(m)
	if m.l_tele >= int(mv.get("telegraph", 24)):
		_land(sim, m, mv)


## The leash: back to full health at its place; the clock keeps running.
static func _reset(sim: Sim, m: Monster) -> void:
	m.hp = m.max_hp
	m.l_outside = 0
	m.l_move = ""
	m.l_tele = 0
	m.x = m.home_x
	m.y = m.home_y
	m.state = Monster.ST_IDLE
	sim.emit({"type": "lord_leave", "lord": Content.lord_of_monster(m.kind), "why": "leash"})


## The pattern under way, or {}.
static func move(m: Monster) -> Dictionary:
	return (m.def.get("moves", {}) as Dictionary).get(m.l_move, {})


## The book in force: the enrage book from `enrage` ticks after the first hit, else the phase whose
## threshold the health has passed (the deepest), restarting its rotation when the phase changes.
static func _book(sim: Sim, m: Monster, meta: Dictionary) -> Array:
	if m.l_first_hit >= 0 and sim.tick - m.l_first_hit >= int(meta.get("enrage", 12600)) and m.def.has("enrage_book"):
		if m.w_phase != -1:
			m.w_phase = -1
			m.l_index = 0
		return m.def["enrage_book"]
	var phases: Array = m.def.get("phases", [])
	var at := 0
	for k in phases.size():
		if m.hp * 100 <= int(phases[k].get("below_pct", 100)) * m.max_hp:
			at = k
	if at != m.w_phase:
		m.w_phase = at
		m.l_index = 0
	return (phases[at] as Dictionary).get("rotation", []) if not phases.is_empty() else []


## The next pattern: its target chosen and locked, its telegraph begun.
static func _start(sim: Sim, m: Monster, meta: Dictionary) -> void:
	var book := _book(sim, m, meta)
	if book.is_empty():
		return
	var entry: Dictionary = book[m.l_index % book.size()]
	m.l_index = (m.l_index + 1) % book.size()
	var mv: Dictionary = (m.def.get("moves", {}) as Dictionary).get(String(entry["do"]), {})
	m.l_target = pick(sim, m, String(mv.get("target", "nearest")))
	m.l_move = String(entry["do"])
	m.l_tele = 0
	m.l_answered = false
	m.l_rest = maxi(MIN_REST, int(entry.get("rest", MIN_REST)))
	m.state = Monster.ST_WINDUP
	m.lock_x = m.x
	m.lock_y = m.y
	if m.l_target >= 0:
		var t := sim.delvers[m.l_target]
		m.aim = Geo.heading(m.x, m.y, t.x, t.y)
		if mv.has("on_target"):
			m.lock_x = t.x
			m.lock_y = t.y
	sim.emit({"type": "telegraph_start", "monster": m.id, "shape": String(mv.get("shape", "cone")), "ticks": int(mv.get("telegraph", 24))})


## The pattern lands on every living delver in its locked shape: light and heavy the grade's plain
## values, a ruin enough to kill from full health; a roll's immune ticks dodge it as any hit.
static func _land(sim: Sim, m: Monster, mv: Dictionary) -> void:
	var hit := String(mv.get("hit", "heavy"))
	for d in sim.delvers:
		if not d.alive() or not Ai.in_shape(m, mv, d.x, d.y):
			continue
		var amount := int(m.def.get(hit, 0)) if hit != "ruin" else d.max_hp * 4
		sim.hurt_delver(d, amount, m, String(mv.get("type", "blunt")), "heavy" if hit == "ruin" else hit)
	m.l_move = ""
	m.l_tele = 0
	m.state = Monster.ST_ENGAGE


## Between patterns it walks to its target until within its hold distance.
static func _close(sim: Sim, m: Monster) -> void:
	var t := pick(sim, m, "nearest")
	if t < 0 or int(m.def.get("speed", 0)) == 0:
		return
	var d := sim.delvers[t]
	var hold := int(m.def.get("hold", 32))
	if Geo.dist2_px(m.x, m.y, d.x, d.y) > hold * hold:
		Ai._walk_to(sim, m, d.x, d.y, m.move_speed(), sim.tick % 15 == 0)


## A scripted target (Floor Lords): nearest, farthest, or marked (the last delver to strike it, else
## the nearest), among the living; ties to the lowest slot. -1 when none.
static func pick(sim: Sim, m: Monster, how: String) -> int:
	if how == "marked" and m.last_slot >= 0 and m.last_slot < sim.delvers.size() and sim.delvers[m.last_slot].alive():
		return m.last_slot
	var best := -1
	var best_d2 := 0
	for d in sim.delvers:
		if not d.alive() or d.absent:
			continue
		var d2 := Geo.dist2_px(m.x, m.y, d.x, d.y)
		if best < 0 or (how == "farthest" and d2 > best_d2) or (how != "farthest" and d2 < best_d2):
			best = d.slot
			best_d2 = d2
	return best


## A delver's hit landed on the lord: the enrage clock starts at the first; a hit during the
## telegraph of a pattern answered by `struck_in_windup` pays its toll, cancels it and leaves the
## lord Reeling.
static func on_hit(sim: Sim, m: Monster, slot: int) -> void:
	if m.l_first_hit < 0:
		m.l_first_hit = sim.tick
	var mv := move(m)
	var answer: Dictionary = mv.get("answer", {})
	if m.l_answered or answer.is_empty() or String(answer.get("kind", "")) != "struck_in_windup":
		return
	m.l_answered = true
	toll(sim, m, m.l_move, slot)
	m.l_move = ""
	m.l_tele = 0
	m.l_reeling = int(answer.get("reeling", 90))
	m.state = Monster.ST_STAGGER
	sim.emit({"type": "reeling", "lord": Content.lord_of_monster(m.kind), "ticks": m.l_reeling})


## A toll (Floor Lords): fixed damage of the pattern's share of maximum health (lords.json tolls), the
## fight's tolls never past their cap (40%).
static func toll(sim: Sim, m: Monster, pattern: String, slot: int) -> void:
	var meta := Content.lord(Content.lord_of_monster(m.kind))
	var tolls: Dictionary = meta.get("tolls", {})
	var pct := mini(int(tolls.get(pattern, 0)), int(tolls.get("cap", 40)) - m.l_tolls)
	if pct <= 0:
		return
	var amount := m.max_hp * pct / 100
	m.l_tolls += pct
	m.hp -= amount
	sim.emit({"type": "toll", "lord": Content.lord_of_monster(m.kind), "amount": amount, "pct": m.l_tolls})
	if m.hp <= 0:
		sim.kill_monster(m, slot)


## The telegraph view of the pattern under way (C1).
static func telegraph(m: Monster) -> Dictionary:
	var mv := move(m)
	var t := {"monster": m.id, "shape": String(mv.get("shape", "cone")), "x": m.lock_x, "y": m.lock_y, "aim": m.aim,
			"elapsed": m.l_tele, "total": int(mv.get("telegraph", 24)), "hit": "heavy" if String(mv.get("hit", "")) == "ruin" else String(mv.get("hit", ""))}
	for key: String in ["range", "arc", "length", "width", "radius", "ahead"]:
		if mv.has(key):
			t[key] = int(mv[key])
	return t
