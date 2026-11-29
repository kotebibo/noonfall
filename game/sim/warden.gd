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
		if String(m.def.get("wakes", "")) == "seal" and sim.seal_tick < 0:
			return                   # Grusk stands frozen in the ice until the seal
		m.w_started = true
		m.w_act = -1
		if String(m.def.get("clock", "")) == "pull":
			# He joins his cycle where the lodestones stand: a pattern begun before the seal is skipped.
			var cyc := int(_phase(m).get("cycle", 450))
			m.w_clock = sim.rift_clock() % cyc
			var rot: Array = _phase(m).get("rotation", [])
			for k in rot.size():
				if int(rot[k]["at"]) <= m.w_clock:
					m.w_act = k
	_rimeblood(sim, m)
	_heart_beat(sim, m)
	if m.w_roar > 0:
		_roar_tick(sim, m)
		return
	if m.w_daze > 0:
		m.w_daze -= 1
		m.state = Monster.ST_STAGGER if m.w_daze > 0 else Monster.ST_RECOVER
		return
	var phase := _phase(m)
	var rotation: Array = phase.get("rotation", [])
	if String(m.def.get("clock", "")) == "pull":
		m.w_clock = sim.rift_clock() % int(phase.get("cycle", 450))   # Ferrun: his clock is the lodestones'
	var a := 0
	for k in rotation.size():
		if int(rotation[k]["at"]) <= m.w_clock:
			a = k
	var once: Dictionary = phase.get("once", {})
	if not once.is_empty() and not m.once_done and m.w_act == -1:
		# A phase's once-only move takes its first slot (the Foreman's Shift Change).
		m.once_done = true
		m.w_act = a
		var omv := _move(m, String(once["do"]))
		_begin(sim, m, omv)
		_tick_move(sim, m, omv, 0)
		m.w_clock += 1
		return
	if a != m.w_act:
		if m.w_act >= 0 and _next_phase_due(m):
			_begin_roar(sim, m)
			return
		m.w_act = a
		_begin(sim, m, _move(m, String(rotation[a]["do"])))
	var offset := m.w_clock - int(rotation[a]["at"])
	_tick_move(sim, m, _move(m, String(rotation[a]["do"])), offset)
	if String(m.def.get("clock", "")) != "pull":
		m.w_clock += 1
		if m.w_clock >= int(phase.get("cycle", 300)):
			m.w_clock = 0


## Cancels the move a warden is telegraphing; it goes on to the next step of its order. Never
## a phase change (a roar) or an enrage. True when something was cancelled.
static func interrupt(sim: Sim, m: Monster) -> bool:
	if _in_window(m):
		_score(sim, m, 2)            # a warden interrupt is 2 break points in an Oath's window
		return true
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
	var next: Dictionary = (m.def.get("phases", []) as Array)[m.w_phase + 1]
	if next.has("heart"):
		sim.raise_heart(m, _move(m, String(next["heart"])))   # the Duke's Heart leaves him at 20%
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
			m.l_target = t
			if t >= 0:
				m.aim = Geo.heading(m.x, m.y, sim.delvers[t].x, sim.delvers[t].y)
				sim.emit({"type": "mark", "monster": m.id, "slot": t})
			m.lock_x = m.x
			m.lock_y = m.y
			var end := sim.charge_end(m, int(mv.get("length", 4000)))
			m.w_end_x = end[0]
			m.w_end_y = end[1]
			m.w_charge_pillar = end[2]
			m.w_dashing = false
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "line")
		"howl":
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "all")
		"ring":
			m.lock_x = m.x
			m.lock_y = m.y
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "ring")
		"smother":
			# On the burning brazier nearest him within `within` px; with none, on himself.
			m.l_target = -1
			m.lock_x = m.x
			m.lock_y = m.y
			var best := -1
			for k in sim.braziers.size():
				var z: Brazier = sim.braziers[k]
				var d2 := Geo.dist2_px(m.x, m.y, z.x(), z.y())
				if z.lit() and d2 <= int(mv.get("within", 96)) * int(mv.get("within", 96)) and (best < 0 or d2 < Geo.dist2_px(m.x, m.y, sim.braziers[best].x(), sim.braziers[best].y())):
					best = k
			if best >= 0:
				m.l_target = best
				m.lock_x = sim.braziers[best].x()
				m.lock_y = sim.braziers[best].y()
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "circle")
		"floe":
			var t := pick(sim, m, String(mv.get("target", "farthest")))
			m.lock_x = sim.delvers[t].x if t >= 0 else m.x
			m.lock_y = sim.delvers[t].y if t >= 0 else m.y
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "circle")
		"deep_cold":
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "all")
		"blackdamp":
			var t := pick(sim, m, String(mv.get("target", "threat")))
			m.l_target = t
			m.lock_x = sim.delvers[t].x if t >= 0 else m.x
			m.lock_y = sim.delvers[t].y if t >= 0 else m.y
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "circle")
		"adds":
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "all")
		"firedamp":
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "all")
		"verdict":
			var hall := sim.hall_origin(m)
			var at: Array = mv.get("at", [0, 0])
			m.lock_x = (hall[0] + int(at[0])) << 16
			m.lock_y = (hall[1] + int(at[1])) << 16
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "circle")
		"volley_line":
			var t := pick(sim, m, String(mv.get("target", "farthest")))
			if t >= 0:
				m.aim = Geo.heading(m.x, m.y, sim.delvers[t].x, sim.delvers[t].y)
			m.lock_x = m.x
			m.lock_y = m.y
			var end := sim.charge_end(m)
			m.w_end_x = end[0]
			m.w_end_y = end[1]
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "line")
		"thrusts":
			_aim_nearest(sim, m)
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "line")
		"mist":
			# Mist Step: untargetable mist, its circle on the marked delver until `track` ticks before it lands.
			var t := pick(sim, m, String(mv.get("target", "threat")))
			m.l_target = t
			m.lock_x = sim.delvers[t].x if t >= 0 else m.x
			m.lock_y = sim.delvers[t].y if t >= 0 else m.y
			if t >= 0:
				sim.emit({"type": "mark", "monster": m.id, "slot": t})
			m.w_mist = true
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "circle")
		"thralls":
			sim.spawn_adds(m, {"kind": String(mv.get("monster", "")), "count": int(mv.get("count", 2)), "points": mv.get("points", [])})
			m.state = Monster.ST_ENGAGE
		"feast":
			m.state = Monster.ST_WINDUP
			_warn(sim, m, mv, "all")
		"oath":
			m.lock_x = m.x
			m.lock_y = m.y
			m.w_points = 0
			m.w_broken = false
			m.state = Monster.ST_ACTIVE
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
					if d.alive() and Geo.in_arc(m.lock_x, m.lock_y, m.aim, d.x, d.y, int(mv.get("range", 72)), int(mv.get("arc", 32))) \
							and (int(mv.get("shadow", 0)) == 0 or sim.grid.clear_line(m.lock_x, m.lock_y, d.x, d.y)):
						sim.warden_hits(d, m, mv)     # a pillar shadows Rime Breath
				m.state = Monster.ST_RECOVER
		"charge":
			# A tracking line (Perjury Lunge) follows its mark until `track` ticks before the dash.
			if mv.has("track") and offset > 0 and offset < telegraph - int(mv["track"]) and m.l_target >= 0 and sim.delvers[m.l_target].alive():
				var t := sim.delvers[m.l_target]
				m.aim = Geo.heading(m.x, m.y, t.x, t.y)
				var end := sim.charge_end(m, int(mv.get("length", 4000)))
				m.w_end_x = end[0]
				m.w_end_y = end[1]
				m.w_charge_pillar = end[2]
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
		"smother":
			if offset == telegraph:
				var r := int(mv.get("radius", 40)) if m.l_target >= 0 else int(mv.get("self_radius", 48))
				for d in sim.delvers:
					if d.alive() and Geo.dist2_px(m.lock_x, m.lock_y, d.x, d.y) <= r * r:
						sim.warden_hits(d, m, mv)
				if m.l_target >= 0:
					var z: Brazier = sim.braziers[m.l_target]
					z.smother(int(sim.device("brazier").get("spent", 900)))
					sim.emit({"type": "smother", "monster": m.id, "brazier": z.name})
					var sp: Dictionary = mv.get("splash", {})
					for d in sim.delvers:
						var d2 := Geo.dist2_px(m.lock_x, m.lock_y, d.x, d.y)
						if d.alive() and d2 > int(sp.get("inner", 40)) * int(sp.get("inner", 40)) and d2 <= int(sp.get("outer", 72)) * int(sp.get("outer", 72)):
							sim.warden_hits(d, m, {"damage": int(sp.get("damage", 16)), "type": String(sp.get("type", "cold")), "hit": "light"})
				m.state = Monster.ST_RECOVER
		"floe":
			if offset == telegraph:
				var r := int(mv.get("radius", 40))
				for d in sim.delvers:
					if d.alive() and Geo.dist2_px(m.lock_x, m.lock_y, d.x, d.y) <= r * r:
						sim.warden_hits(d, m, mv)
				m.state = Monster.ST_RECOVER
		"blackdamp":
			# The mark follows its delver until `track` ticks before it lands, then a cloud stays.
			if offset < telegraph - int(mv.get("track", 12)) and m.l_target >= 0 and sim.delvers[m.l_target].alive():
				m.lock_x = sim.delvers[m.l_target].x
				m.lock_y = sim.delvers[m.l_target].y
			if offset == telegraph:
				var r := int(mv.get("radius", 32))
				for d in sim.delvers:
					if d.alive() and Geo.dist2_px(m.lock_x, m.lock_y, d.x, d.y) <= r * r:
						sim.warden_hits(d, m, mv)
				sim.blackdamp_cloud(m.lock_x, m.lock_y, mv)
				m.state = Monster.ST_RECOVER
		"adds":
			if offset == telegraph:
				# Shift Change: gnomes from the hall's points, pack-scaled, blending where they land.
				var hall := sim.hall_origin(m)
				var pts: Array = mv.get("points", [])
				var n := mini(pts.size(), sim.pack_size(2, sim.delvers.size()))
				for k in n:
					var g := Monster.spawn(sim._next_id, String(mv.get("monster", "")), hall[0] + int(pts[k][0]), hall[1] + int(pts[k][1]), sim.delvers.size(), "normal")
					sim._next_id += 1
					g.def = g.def.duplicate()
					g.def["hide_in"] = "dark"
					g.pack = -m.id
					g.never_leash = true
					sim.monsters.append(g)
					sim.emit({"type": "add", "monster": g.id, "kind": g.kind, "by": m.id, "x": g.x, "y": g.y})
				m.state = Monster.ST_RECOVER
		"firedamp":
			if offset == telegraph:
				# Firedamp: every cloud and 16 px round it burns, the clouds are consumed and the hall is lit.
				var margin := int(mv.get("margin", 16))
				for d in sim.delvers:
					if not d.alive():
						continue
					for c in sim.clouds:
						var r := int(c["radius"]) + margin
						if Geo.dist2_px(d.x, d.y, int(c["x"]) << 16, int(c["y"]) << 16) <= r * r:
							sim.warden_hits(d, m, mv)
							break
				sim.clouds.clear()
				sim.lit_until = sim.tick + int(mv.get("lit", 60))
				sim.emit({"type": "firedamp", "monster": m.id})
				m.state = Monster.ST_RECOVER
		"verdict":
			if offset == telegraph:
				# The Anvil Verdict: 52 blunt to every centre inside, which Guard halves; any inside and
				# he is Exposed (150% from every type) for 150 ticks, none and he is Hallowed (50%).
				var r := int(mv.get("radius", 56))
				var any := false
				for d in sim.delvers:
					if d.alive() and Geo.dist2_px(m.lock_x, m.lock_y, d.x, d.y) <= r * r:
						any = true
						sim.warden_hits(d, m, mv)
				m.verdict_until = sim.tick + int(mv.get("ticks", 150))
				m.verdict_pct = int(mv.get("exposed", 150)) if any else int(mv.get("hallowed", 50))
				sim.emit({"type": "boss_state", "monster": m.id, "state": "exposed" if any else "hallowed", "ticks": int(mv.get("ticks", 150))})
				m.state = Monster.ST_RECOVER
		"volley_line":
			var every := int(mv.get("every", 20))
			if offset >= telegraph and (offset - telegraph) % every == 0 and (offset - telegraph) / every < int(mv.get("rivets", 4)):
				var half := int(mv.get("width", 16)) / 2
				var length := Fx.isqrt(Geo.dist2_px(m.lock_x, m.lock_y, m.w_end_x, m.w_end_y))
				for d in sim.delvers:
					if not d.alive():
						continue
					var dx := (d.x - m.lock_x) >> 8
					var dy := (d.y - m.lock_y) >> 8
					var c := Geo.cos_u(m.aim) >> 8
					var s := Geo.sin_u(m.aim) >> 8
					var along := (dx * c + dy * s) >> 16
					var across := absi(dy * c - dx * s) >> 16
					if along >= 0 and along <= length and across <= half:
						sim.warden_hits(d, m, mv)
				if (offset - telegraph) / every == int(mv.get("rivets", 4)) - 1:
					m.state = Monster.ST_RECOVER
		"deep_cold":
			if offset == telegraph:
				# Deep Cold: +450 stacks to each delver farther than 64 px from every burning brazier.
				var heat := int(mv.get("heat_px", 64))
				var cold := sim.hypothermia()
				for d in sim.delvers:
					if not d.alive():
						continue
					var warm := false
					for z in sim.braziers:
						if z.lit() and Geo.dist2_px(d.x, d.y, z.x(), z.y()) <= heat * heat:
							warm = true
					if not warm:
						d.cold = mini(int(cold.get("max", 1200)), d.cold + int(mv.get("stacks", 450)))
				m.state = Monster.ST_RECOVER
		"ring":
			if offset == telegraph:
				var inner := int(mv.get("inner", 40))
				var outer := int(mv.get("outer", 104))
				for d in sim.delvers:
					var d2 := Geo.dist2_px(m.lock_x, m.lock_y, d.x, d.y)
					if d.alive() and d2 > inner * inner and d2 <= outer * outer:
						sim.warden_hits(d, m, mv)
				m.state = Monster.ST_RECOVER
		"thrusts":
			# Rapier Thrusts: `thrusts` lines `every` ticks apart, each aimed at the nearest delver as it
			# begins and striking `telegraph` ticks later.
			var every := int(mv.get("every", 20))
			var k := offset / every
			var n := int(mv.get("thrusts", 3))
			if offset % every == 0 and k > 0 and k < n:
				_aim_nearest(sim, m)
				_warn(sim, m, mv, "line")
			if offset % every == telegraph and k < n:
				var line := {"shape": "line", "length": int(mv.get("length", 48)), "width": int(mv.get("width", 12))}
				for d in sim.delvers:
					if d.alive() and Ai.in_shape(m, line, d.x, d.y):
						sim.warden_hits(d, m, mv)
				m.state = Monster.ST_RECOVER if k == n - 1 else Monster.ST_WINDUP
		"mist":
			if offset < telegraph - int(mv.get("track", 12)) and m.l_target >= 0 and sim.delvers[m.l_target].alive():
				m.lock_x = sim.delvers[m.l_target].x
				m.lock_y = sim.delvers[m.l_target].y
			if offset == telegraph:
				m.x = m.lock_x
				m.y = m.lock_y
				m.w_mist = false
				var r := int(mv.get("radius", 40))
				for d in sim.delvers:
					if d.alive() and Geo.dist2_px(m.lock_x, m.lock_y, d.x, d.y) <= r * r:
						sim.warden_hits(d, m, mv)
				m.state = Monster.ST_RECOVER
		"thralls":
			var t := pick(sim, m, "threat")
			if t >= 0:
				var d := sim.delvers[t]
				m.aim = Geo.heading(m.x, m.y, d.x, d.y)
				var reach := m.radius + Delver.RADIUS + STALK_REACH
				if Geo.dist2_px(m.x, m.y, d.x, d.y) > reach * reach:
					Ai._walk_to(sim, m, d.x, d.y, m.move_speed(), Ai.thinks(sim, m))
		"feast":
			if offset == telegraph:
				sim.feast(m, mv)
				m.state = Monster.ST_RECOVER
		"oath":
			_oath_tick(sim, m, mv, offset)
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


## Locks the warden's aim and place on the nearest living delver.
static func _aim_nearest(sim: Sim, m: Monster) -> void:
	var t := pick(sim, m, "nearest")
	if t >= 0:
		m.aim = Geo.heading(m.x, m.y, sim.delvers[t].x, sim.delvers[t].y)
	m.lock_x = m.x
	m.lock_y = m.y


## The Duke's Heart (Boss - Duke Veyran): while it beats he regains 1% of his maximum every 60 ticks,
## never above 20%.
static func _heart_beat(sim: Sim, m: Monster) -> void:
	if m.w_heart < 0 or not sim.heart_beats(m):
		return
	var mv := _move(m, "heart")
	if sim.tick % int(mv.get("every", 60)) != 0:
		return
	var cap := m.max_hp * int(mv.get("cap_pct", 20)) / 100
	if m.hp < cap:
		m.hp = mini(cap, m.hp + m.max_hp * int(mv.get("regen_pct", 1)) / 100)


## The Oath of Ruin (Boss - Ser Halrec the Forsworn): he strides to his place in `stride` ticks and
## kneels facing the altar for a `channel`-tick channel; in the window's channel ticks, hits score break
## points (a heavy from his rear 90 degrees 2, any other heavy 1, a warden interrupt 2); with enough he
## stays kneeling, Broken, to the slot's end. Otherwise on channel tick 90 three hits of 16 dark, 6
## ticks apart, strike every delver, no roll or Guard avoiding them, each a Forsworn stack.
static func _oath_tick(sim: Sim, m: Monster, mv: Dictionary, offset: int) -> void:
	var stride := int(mv.get("stride", 30))
	if offset < stride:
		var to: Array = mv.get("to", [224, 176])
		var hall := sim.hall_origin(m)
		var tx := (hall[0] + int(to[0])) << 16
		var ty := (hall[1] + int(to[1])) << 16
		var k := offset + 1
		m.x = m.lock_x + (tx - m.lock_x) / stride * k
		m.y = m.lock_y + (ty - m.lock_y) / stride * k
		if k == stride:
			m.x = tx
			m.y = ty
			var altar: Array = mv.get("altar", [224, 24])
			m.aim = Geo.heading(m.x, m.y, (hall[0] + int(altar[0])) << 16, (hall[1] + int(altar[1])) << 16)
			m.state = Monster.ST_WINDUP
		return
	var c := offset - stride
	if m.w_broken:
		m.state = Monster.ST_STAGGER
		return
	var channel := int(mv.get("channel", 90))
	var every := int(mv.get("every", 6))
	if c == channel:
		# The window closed unbroken (C1 M4, P10): the failed Oath has its event too.
		sim.emit({"type": "break", "monster": m.id, "points": m.w_points, "needed": int(mv.get("points", 2)), "broken": false})
	if c >= channel and (c - channel) % every == 0 and (c - channel) / every < int(mv.get("hits", 3)):
		m.state = Monster.ST_ACTIVE
		for d in sim.delvers:
			if d.alive():
				sim._lose_hp(d, int(mv.get("damage", 16)), m.id, m.kind, true, {"dtype": String(mv.get("type", "dark")), "class": "oath"})
				sim.forsworn_add(d, 1)


## Rimeblood (Boss - Grusk the Unthawed): every 60 ticks he regains 1% of his maximum health unless he
## is Thawing (his centre within 64 px of a burning brazier, or fire taken in the last 150 ticks), never
## above the top of his phase.
static func _rimeblood(sim: Sim, m: Monster) -> void:
	var rb := m.trait_def("rimeblood")
	if rb.is_empty() or not m.w_started:
		return
	var by_fire := sim.tick - m.fire_at < int(rb.get("fire_stop", 150))
	var thaw := by_fire
	var heat := int(rb.get("heat_px", 64))
	for z in sim.braziers:
		if z.lit() and Geo.dist2_px(m.x, m.y, z.x(), z.y()) <= heat * heat:
			thaw = true
	if thaw != m.w_thaw:
		# boss_state (C1 M4, P10): Thawing begins, with the fire's ticks left (0 while a brazier
		# keeps it), or ends: cold.
		m.w_thaw = thaw
		var left := int(rb.get("fire_stop", 150)) - (sim.tick - m.fire_at) if by_fire else 0
		sim.emit({"type": "boss_state", "monster": m.id, "state": "thawing" if thaw else "cold", "ticks": left})
	if thaw or sim.tick % int(rb.get("every", 60)) != 0:
		return
	var top := m.max_hp * int(_phase(m).get("from_pct", 100)) / 100
	if m.hp < top:
		m.hp = mini(top, m.hp + m.max_hp * int(rb.get("pct", 1)) / 100)
		sim.emit({"type": "rimeblood", "monster": m.id, "hp": m.hp})


## In the Oath's break window: true, and the channel tick, when the move under way is an Oath with
## its brand burning.
static func _in_window(m: Monster) -> bool:
	if m.w_act < 0 or m.w_broken:
		return false
	var phase := _phase(m)
	var entry: Dictionary = (phase.get("rotation", []) as Array)[m.w_act]
	var mv := _move(m, String(entry["do"]))
	if String(mv.get("kind", "")) != "oath":
		return false
	var c := m.w_clock - int(entry["at"]) - int(mv.get("stride", 30))
	var window: Array = mv.get("window", [0, 0])
	return c >= int(window[0]) and c <= int(window[1])


## A delver's hit on a warden: in an Oath's window a heavy scores 2 from his rear 90 degrees, else 1.
static func on_hit(sim: Sim, m: Monster, d: Delver, heavy: bool) -> void:
	if not heavy or not _in_window(m):
		return
	var rear := (m.aim + 128) & 0xFF
	var from := Geo.heading(m.x, m.y, d.x, d.y)
	_score(sim, m, 2 if Geo.angle_diff(rear, from) <= 32 else 1)


static func _score(sim: Sim, m: Monster, points: int) -> void:
	m.w_points += points
	var entry: Dictionary = (_phase(m).get("rotation", []) as Array)[m.w_act]
	var mv := _move(m, String(entry["do"]))
	if m.w_points >= int(mv.get("points", 2)):
		m.w_broken = true
		m.state = Monster.ST_STAGGER
		sim.emit({"type": "break", "monster": m.id, "points": m.w_points, "needed": int(mv.get("points", 2)), "broken": true})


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
	if rule == "threat":
		# Faces by Threat (Ser Halrec between patterns): the most threat, ties the lowest slot; else nearest.
		var top := -1
		for d in sim.delvers:
			if d.alive() and m.threat[d.slot] > 0 and (top < 0 or m.threat[d.slot] > m.threat[top]):
				top = d.slot
		if top >= 0:
			return top
		rule = "nearest"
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
