class_name Ai
## Monster behaviour. Deterministic state machines stepped once per tick, in id order.
## The foundation ships two behaviours: "none" (a training dummy) and "chaser"
## (walk to the target, telegraph, strike, recover). More go in this file's match.

const RETARGET_EVERY := 15       # ticks between target checks
const SWITCH_NEAR_PCT := 110     # challenger within NEAR_PX needs 110% of the current target's threat
const SWITCH_FAR_PCT := 130      # otherwise 130%
const NEAR_PX := 24


static func step(sim: Sim, m: Monster) -> void:
	if not m.alive():
		return
	match String(m.def.get("behaviour", "none")):
		"chaser":
			_chaser(sim, m)
		_:
			pass
	m.tick_statuses()   # after acting, so a 45-tick Root holds for 45 of the monster's ticks


static func _chaser(sim: Sim, m: Monster) -> void:
	var atk := m.attack()
	var range_px: int = int(atk.get("range", 20))
	_retarget(sim, m)
	match m.state:
		Monster.ST_IDLE, Monster.ST_CHASE:
			if m.target < 0:
				_walk_home(m)
				return
			var d := sim.delvers[m.target]
			m.state = Monster.ST_CHASE
			m.aim = Geo.heading(m.x, m.y, d.x, d.y)
			var leash: int = int(m.def.get("leash", 240))
			if Geo.dist2_px(m.home_x, m.home_y, m.x, m.y) > leash * leash:
				m.target = -1
				m.threat.fill(0)
				return
			var reach := range_px - 2
			if Geo.dist2_px(m.x, m.y, d.x, d.y) <= reach * reach:
				m.state = Monster.ST_WINDUP
				m.state_ticks = 0
				sim.emit({"type": "telegraph_start", "monster": m.id, "shape": "arc", "ticks": int(atk.get("windup", 15))})
			elif m.root_ticks == 0:
				_advance(m, m.move_speed())
		Monster.ST_WINDUP:
			m.state_ticks += 1
			if m.state_ticks >= int(atk.get("windup", 15)):
				_strike(sim, m, atk)
				m.state = Monster.ST_RECOVER
				m.state_ticks = 0
		Monster.ST_RECOVER:
			m.state_ticks += 1
			if m.state_ticks >= int(atk.get("recovery", 20)):
				m.state = Monster.ST_CHASE
				m.state_ticks = 0


## The threat rule from the design: start on the nearest delver, then every 15 ticks switch
## only to a challenger whose threat beats the current target's by 110% (near) or 130% (far).
## Never switches during a telegraph.
static func _retarget(sim: Sim, m: Monster) -> void:
	if m.target >= 0 and not sim.delvers[m.target].alive():
		m.target = -1
	if m.state == Monster.ST_WINDUP:
		return
	if m.target < 0:
		var aggro: int = int(m.def.get("aggro", 120))
		var best := -1
		var best_d2 := aggro * aggro + 1
		for d in sim.delvers:
			if not d.alive():
				continue
			var d2 := Geo.dist2_px(m.x, m.y, d.x, d.y)
			if d2 < best_d2:
				best_d2 = d2
				best = d.slot
		m.target = best
		m.retarget_in = RETARGET_EVERY
		return
	m.retarget_in -= 1
	if m.retarget_in > 0:
		return
	m.retarget_in = RETARGET_EVERY
	var current := counted_threat(sim, m, m.target)
	var pick := m.target
	var pick_threat := current
	for d in sim.delvers:
		if not d.alive() or d.slot == m.target:
			continue
		var near := Geo.dist2_px(m.x, m.y, d.x, d.y) <= NEAR_PX * NEAR_PX
		var needed := current * (SWITCH_NEAR_PCT if near else SWITCH_FAR_PCT)
		var counted := counted_threat(sim, m, d.slot)
		if counted * 100 >= needed and counted > pick_threat:
			pick = d.slot
			pick_threat = counted
	m.target = pick


## A delver's threat as a comparison counts it: x3 while their Guard is raised and for 45 ticks
## after it is lowered. The stored number does not change (Threat rule 4).
static func counted_threat(sim: Sim, m: Monster, slot: int) -> int:
	var d := sim.delvers[slot]
	return m.threat[slot] * (Delver.GUARD_THREAT_MULT if d.guarding or d.guard_linger > 0 else 1)


static func _strike(sim: Sim, m: Monster, atk: Dictionary) -> void:
	var range_px: int = int(atk.get("range", 20))
	var arc: int = int(atk.get("arc", 40))
	var damage: int = int(atk.get("damage", 10))
	sim.emit({"type": "monster_strike", "monster": m.id})
	for d in sim.delvers:
		if d.alive() and Geo.in_arc(m.x, m.y, m.aim, d.x, d.y, range_px + Delver.RADIUS, arc):
			sim.hurt_delver(d, damage, m)


static func _advance(m: Monster, speed_px_s: int) -> void:
	var step := (speed_px_s << 16) / Fx.TICKS
	m.x += Fx.mul(Geo.cos_u(m.aim), step)
	m.y += Fx.mul(Geo.sin_u(m.aim), step)


static func _walk_home(m: Monster) -> void:
	if Geo.dist2_px(m.x, m.y, m.home_x, m.home_y) <= 4:
		m.state = Monster.ST_IDLE
		return
	m.state = Monster.ST_CHASE
	m.aim = Geo.heading(m.x, m.y, m.home_x, m.home_y)
	if m.root_ticks == 0:
		_advance(m, m.move_speed())
