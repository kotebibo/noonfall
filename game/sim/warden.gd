class_name Warden
## A warden's fixed pattern (warden notes; first: Boss - Hoarfang the Tyrant). Data-driven: each
## phase in monsters.json has a cycle and a rotation of moves by tick offset; each move has a
## kind (stalk, cone, charge, volley, howl, leap) and its numbers. A hit resolves on the last tick
## of its telegraph and tests the delver's centre; a shape locks when its telegraph starts.
## Health thresholds are checked when an action ends, never during a telegraph, and phases are
## never skipped: each change is a roar, during which the warden takes damage and adds may burst
## in. A Charge that meets a pillar shatters it and Dazes the warden with its clock frozen. The
## warden ignores Threat: moves aim at the nearest or the farthest delver, ties the lowest slot.

const STALK_REACH := 6           # stops this far beyond touching bodies


static func step(sim: Sim, m: Monster) -> void:
	if not m.alive():
		return
	if not m.w_started:
		if sim.first_in < 0 and sim.rift.has("map"):
			return                   # the fight clock starts when the first delver enters
		m.w_started = true
		m.w_act = -1
	if m.w_roar > 0:
		_roar_tick(sim, m)
		return
	if m.w_daze > 0:
		m.w_daze -= 1
		m.state = Monster.ST_STAGGER if m.w_daze > 0 else Monster.ST_RECOVER
		return
	var phase := _phase(m)
	var rotation: Array = phase.get("rotation", [])
	var a := 0
	for k in rotation.size():
		if int(rotation[k]["at"]) <= m.w_clock:
			a = k
	if a != m.w_act:
		if m.w_act >= 0 and _next_phase_due(m):
			_begin_roar(sim, m)
			return
		m.w_act = a
		_begin(sim, m, _move(m, String(rotation[a]["do"])))
	var offset := m.w_clock - int(rotation[a]["at"])
	_tick_move(sim, m, _move(m, String(rotation[a]["do"])), offset)
	m.w_clock += 1
	if m.w_clock >= int(phase.get("cycle", 300)):
		m.w_clock = 0


## Cancels the move a warden is telegraphing; it goes on to the next step of its order. Never
## a phase change (a roar) or an enrage. True when something was cancelled.
static func interrupt(sim: Sim, m: Monster) -> bool:
	if m.w_roar > 0 or m.state != Monster.ST_WINDUP or m.w_act < 0:
		return false
	var phase := _phase(m)
	var rotation: Array = phase["rotation"]
	m.w_clock = int(rotation[m.w_act + 1]["at"]) if m.w_act + 1 < rotation.size() else 0
	m.w_charge_pillar = -1
	m.state = Monster.ST_ENGAGE
	sim.emit({"type": "interrupt", "monster": m.id})
	return true


static func _phase(m: Monster) -> Dictionary:
	var phases: Array = m.def.get("phases", [])
	return phases[m.w_phase] if m.w_phase < phases.size() else {}


static func _move(m: Monster, id: String) -> Dictionary:
	var moves: Dictionary = m.def.get("moves", {})
	var mv: Dictionary = moves.get(id, {"kind": "stalk"})
	if not mv.has("id"):
		mv["id"] = id              # for events: the move's id beside its kind
	return mv


static func _next_phase_due(m: Monster) -> bool:
	var phases: Array = m.def.get("phases", [])
	if m.w_phase + 1 >= phases.size():
		return false
	return m.hp * 100 <= m.max_hp * int(phases[m.w_phase + 1].get("from_pct", 0))


static func _begin_roar(sim: Sim, m: Monster) -> void:
	m.w_roar = int((m.def.get("roar", {}) as Dictionary).get("ticks", 60))
	m.w_roar_len = m.w_roar
	m.state = Monster.ST_ALERT
	sim.emit({"type": "roar", "monster": m.id, "phase": m.w_phase + 2, "ticks": m.w_roar})   # the phase it leads to, from 1


static func _roar_tick(sim: Sim, m: Monster) -> void:
	var elapsed := m.w_roar_len - m.w_roar + 1   # the roar began on the tick before: that is its tick 0
	var next: Dictionary = (m.def.get("phases", []) as Array)[m.w_phase + 1]
	var adds: Dictionary = next.get("adds", {})
	if not adds.is_empty() and elapsed == int(adds.get("at", 30)):
		sim.spawn_adds(m, adds)
	m.w_roar -= 1
	if m.w_roar == 0:
		m.w_phase += 1
		m.w_clock = 0
		m.w_act = -1
		m.state = Monster.ST_ENGAGE
		sim.emit({"type": "phase", "monster": m.id, "phase": m.w_phase + 1})


## The first tick of a move: shapes lock and warnings show.
static func _begin(sim: Sim, m: Monster, mv: Dictionary) -> void:
	m.hit_mask = 0
	match String(mv.get("kind", "stalk")):
		"cone":
			var t := pick(sim, m, String(mv.get("target", "nearest")))
			if t >= 0:
				m.aim = Geo.heading(m.x, m.y, sim.delvers[t].x, sim.delvers[t].y)
			m.lock_x = m.x
			m.lock_y = m.y
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "cone")
		"charge":
			var t := pick(sim, m, String(mv.get("target", "farthest")))
			if t >= 0:
				m.aim = Geo.heading(m.x, m.y, sim.delvers[t].x, sim.delvers[t].y)
				sim.emit({"type": "mark", "monster": m.id, "slot": t})
			m.lock_x = m.x
			m.lock_y = m.y
			var end := sim.charge_end(m)
			m.w_end_x = end[0]
			m.w_end_y = end[1]
			m.w_charge_pillar = end[2]
			m.w_dashing = false
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "line")
		"howl":
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "all")
		"leap":
			m.lock_x = m.x
			m.lock_y = m.y
			m.state = Monster.ST_ACTIVE
		"volley":
			m.state = Monster.ST_RECOVER
		_:
			m.state = Monster.ST_ENGAGE


static func _warn(sim: Sim, m: Monster, mv: Dictionary, shape: String) -> void:
	sim.emit({"type": "telegraph_start", "monster": m.id, "shape": shape, "ticks": int(mv.get("telegraph", 0)),
			"attack": String(mv.get("id", mv.get("kind", ""))), "kind": String(mv.get("kind", ""))})


## One tick of the move under way, `offset` ticks after it began.
static func _tick_move(sim: Sim, m: Monster, mv: Dictionary, offset: int) -> void:
	var telegraph := int(mv.get("telegraph", 0))
	match String(mv.get("kind", "stalk")):
		"stalk":
			var t := pick(sim, m, String(mv.get("target", "nearest")))
			if t < 0:
				return
			var d := sim.delvers[t]
			m.aim = Geo.heading(m.x, m.y, d.x, d.y)
			var reach := m.radius + Delver.RADIUS + STALK_REACH
			if Geo.dist2_px(m.x, m.y, d.x, d.y) > reach * reach:
				Ai._walk_to(sim, m, d.x, d.y, m.move_speed(), Ai.thinks(sim, m))
		"cone":
			if offset == telegraph:
				for d in sim.delvers:
					if d.alive() and Geo.in_arc(m.lock_x, m.lock_y, m.aim, d.x, d.y, int(mv.get("range", 72)), int(mv.get("arc", 32))):
						sim.warden_hits(d, m, mv)
				m.state = Monster.ST_RECOVER
		"charge":
			if offset == telegraph:
				if m.w_charge_pillar >= 0:
					sim.pillar_shards(m, m.w_charge_pillar, mv.get("shards", {}))
				m.w_dashing = true
				m.state = Monster.ST_ACTIVE
			if m.w_dashing:
				_dash(sim, m, mv)
		"volley":
			var every := int(mv.get("every", 24))
			if offset % every == 0 and offset / every < int(mv.get("volleys", 3)):
				sim.mark_volley(m, mv)
		"howl":
			if offset == telegraph:
				sim.howl(m, mv)
				m.state = Monster.ST_RECOVER
		"leap":
			var n := int(mv.get("ticks", 30))
			var to: Array = mv.get("to", [0, 0])
			var hall := sim.hall_origin(m)
			var tx := (hall[0] + int(to[0])) << 16
			var ty := (hall[1] + int(to[1])) << 16
			var k := mini(offset + 1, n)
			m.x = m.lock_x + (tx - m.lock_x) / n * k
			m.y = m.lock_y + (ty - m.lock_y) / n * k
			if k == n:
				m.x = tx
				m.y = ty
				m.state = Monster.ST_ENGAGE


## The dash: `speed` px a tick along the locked line to its end; delvers within `reach` px of
## its centre are hit once and knocked back. At a pillar: it shatters and the warden is Dazed.
static func _dash(sim: Sim, m: Monster, mv: Dictionary) -> void:
	var speed := int(mv.get("speed", 8)) << 16
	var left := Fx.isqrt(Geo.dist2_px(m.x, m.y, m.w_end_x, m.w_end_y)) << 16
	if left <= speed:
		m.x = m.w_end_x
		m.y = m.w_end_y
		m.w_dashing = false
		m.state = Monster.ST_RECOVER
		if m.w_charge_pillar >= 0:
			sim.shatter_pillar(m.w_charge_pillar)
			m.w_daze = int(mv.get("daze", 90))
			m.state = Monster.ST_STAGGER
			sim.emit({"type": "dazed", "monster": m.id, "ticks": m.w_daze})
			m.w_charge_pillar = -1
	else:
		m.x += Fx.mul(Geo.cos_u(m.aim), speed)
		m.y += Fx.mul(Geo.sin_u(m.aim), speed)
	var reach := int(mv.get("reach", 20))
	for d in sim.delvers:
		if d.alive() and (m.hit_mask >> d.slot) & 1 == 0 and Geo.dist2_px(m.x, m.y, d.x, d.y) <= reach * reach:
			m.hit_mask |= 1 << d.slot
			sim.warden_hits(d, m, mv)


## The delver a move aims at: "nearest" or "farthest" by squared distance, ties the lowest slot;
## an unseen delver only when nobody else can be seen. -1 when nobody stands.
static func pick(sim: Sim, m: Monster, rule: String) -> int:
	var best := -1
	var best_d2 := 0
	for pass_unseen in [false, true]:
		for d in sim.delvers:
			if not d.alive() or (d.unseen_ticks > 0) != pass_unseen:
				continue
			var d2 := Geo.dist2_px(m.x, m.y, d.x, d.y)
			if best < 0 or (rule == "farthest" and d2 > best_d2) or (rule != "farthest" and d2 < best_d2):
				best = d.slot
				best_d2 = d2
		if best >= 0:
			return best
	return best
