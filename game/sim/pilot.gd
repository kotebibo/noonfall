class_name Pilot
## A scripted player: produces the input record a simple bot would send this tick.
## Used by tests, by the shared vectors, by offline play (bots fill empty slots) and,
## by pilot_run.gd for the reference pilots of the Margin Rule test (T-029). Reads sim views only.

## Patience sentinel: a pilot that never dodges a telegraph.
const NEVER_DODGES := -1

const _ORB_TOUCH_PX := Orb.RADIUS + Delver.RADIUS


const REPLAN_EVERY := 15
const DODGE_LEAD := 6            # roll this many ticks before a telegraph lands: immune on ticks 1 to 10

static var _plans: Dictionary = {}   # [run id, slot] -> {"tick", "target", "path"}


## Walk to the nearest living monster (by A* round walls where the line is blocked), face it,
## and attack when in reach; roll sideways out of a telegraph about to land on it.
static func record(sim: Sim, slot: int) -> PackedByteArray:
	if slot < 0 or slot >= sim.delvers.size():
		return SimInput.neutral()
	var d := sim.delvers[slot]
	if not d.alive():
		return SimInput.neutral()
	var target: Monster = null
	var best := 0x7FFFFFFF
	for m in sim.monsters:
		if not m.alive():
			continue
		var d2 := Geo.dist2_px(d.x, d.y, m.x, m.y)
		if d2 < best:
			best = d2
			target = m
	if target == null:
		return SimInput.neutral()
	var aim := Geo.heading(d.x, d.y, target.x, target.y)
	# A heavy telegraph has it in its shape: hold the next swing, then roll sideways just before
	# it lands (immune on roll ticks 1 to 10). Light hits are taken; stamina is kept for heavies.
	var can_roll := not d.winded and d.stamina() >= Delver.DODGE_COST
	for m in sim.monsters:
		if not can_roll or not m.alive() or m.state != Monster.ST_WINDUP:
			continue
		var atk := m.attack()
		if String(atk.get("hit", "")) != "heavy":
			continue
		var shape := String(atk.get("shape", "cone"))
		if not ((shape == "projectile" and m.target == slot) or Ai.in_shape(m, atk, d.x, d.y)):
			continue
		var left := int(atk.get("windup", 12)) - m.state_ticks
		if left <= DODGE_LEAD and d.state == Delver.ST_IDLE:
			var side := (m.aim + 64) & 0xFF
			return SimInput.pack(Geo.move_for(side), aim, SimInput.DODGE, 0)
		if d.state == Delver.ST_IDLE:
			return SimInput.pack(0, aim, 0, 0)
	var reach: int = int(d.weapon.get("range", 24)) - 4
	var sight := sim.grid.clear_line(d.x, d.y, target.x, target.y)
	if best <= reach * reach and sight:
		return SimInput.pack(0, aim, SimInput.ATTACK, 0)
	return _walk(sim, d, target.x, target.y, target.id, aim, sight, false)


static func _walk(sim: Sim, d: Delver, tx: int, ty: int, target_id: int, aim: int, sight: bool, precise: bool = true) -> PackedByteArray:
	var move := Geo.move_for(aim)
	var step := (d.speed << 16) / Fx.TICKS
	var units := SimInput.move_units(move)
	if sight and sim.body_fits(d.x + Fx.mul(Geo.cos_u(units), step), d.y + Fx.mul(Geo.sin_u(units), step), Delver.RADIUS):
		return SimInput.pack(move, aim, 0, 0)
	var key := [sim.get_instance_id(), d.slot]
	var plan: Dictionary = _plans.get(key, {})
	if plan.is_empty() or int(plan["target"]) != target_id or sim.tick - int(plan["tick"]) >= REPLAN_EVERY:
		plan = {"tick": sim.tick, "target": target_id, "path": sim.grid.find_path(Grid.tile_of(d.x), Grid.tile_of(d.y),
				Grid.tile_of(tx), Grid.tile_of(ty))}
		_plans[key] = plan
	var path: Array[int] = plan["path"]
	while not path.is_empty():
		var c := sim.grid.centre(path[0])
		if Geo.dist2_px(d.x, d.y, c[0], c[1]) > (4 if precise else 64):
			var heading := Geo.heading(d.x, d.y, c[0], c[1])
			return SimInput.pack(Geo.move_for(heading), heading, 0, 0)
		path.remove_at(0)
	return SimInput.pack(Geo.move_for(aim), aim, 0, 0)


## One row of records for every slot, from the simple pilot (used by existing tests).
static func row(sim: Sim) -> PackedByteArray:
	var out := PackedByteArray()
	for d in sim.delvers:
		out.append_array(record(sim, d.slot))
	return out


## The reference pilot for T-029. Reads sim views only (delvers, monsters, telegraphs, orbs,
## projectiles) and chooses one C2 record:
##  - if a telegraph will land on this delver and `patience` lets it react, dodge away from
##    the attacker (or take a Sidestep when stamina for a roll is exhausted);
##  - if a monster's shot (Slinger arrow, etc.) is on a line that will hit this delver inside
##    the same reaction window, dodge perpendicular to the shot (90 degrees right of its dir);
##  - otherwise walk to a visible first-lesson orb that is closer than the nearest monster;
##  - otherwise approach the nearest living monster. In reach it attacks; when the class's
##    R active fits the moment (target in Shield Bash cone, Pinning Shot ready on an archer),
##    it uses that instead.
## `patience` = how many ticks the pilot will wait before fleeing a telegraph. 0 is flawless
## (dodges as soon as the arc threatens); higher values hold position longer; NEVER_DODGES
## makes the pilot ignore telegraphs entirely (the never-dodges variant used by T-010).
## On the cave floor the party explores in encounter order and stays close to its archer.
static func decide(sim: Sim, slot: int, patience: int) -> PackedByteArray:
	var choice := _choose_record(sim, slot, patience)
	if sim.rift_number != 2 or slot < 0 or slot >= sim.delvers.size():
		return choice
	var d := sim.delvers[slot]
	if not d.alive() or d.state != Delver.ST_IDLE or d.st.stops("move") or d.class_id != "ranger" or d.hp * 4 >= d.max_hp * 3:
		return choice
	for trap in sim.snares:
		if not trap.alive or trap.owner_slot >= 0:
			continue
		var dist := Geo.dist2_px(d.x, d.y, trap.x, trap.y)
		var radius := trap.radius + 3
		if dist > (radius + 18) * (radius + 18):
			continue
		var desired := SimInput.move_units(choice[0]) if choice[0] != 0 else int(choice[1])
		if dist > radius * radius:
			if choice[0] == 0 or Geo.dist2_px(d.x + Geo.cos_u(desired) * 12,
					d.y + Geo.sin_u(desired) * 12, trap.x, trap.y) > radius * radius:
				continue
		var best := -0x7fffffff
		var move := 0
		for dir in range(0, 256, 32):
			var x := d.x + Geo.cos_u(dir) * 18
			var y := d.y + Geo.sin_u(dir) * 18
			if not sim.body_fits(x, y, Delver.RADIUS) or not sim.grid.clear_line(d.x, d.y, x, y):
				continue
			var clearance := Geo.dist2_px(x, y, trap.x, trap.y)
			if clearance < radius * radius:
				continue
			var score := -Geo.angle_diff(desired, dir) * 24 + mini(clearance, radius * radius * 4)
			if score > best:
				best = score
				move = Geo.move_for(dir)
		if move != 0:
			var roll := patience != NEVER_DODGES and trap.spring_left > 0 and d.stamina() >= sim.dodge_cost(d)
			return SimInput.pack(move, int(choice[1]), SimInput.DODGE if roll else 0, 0)
	return choice


static func _choose_record(sim: Sim, slot: int, patience: int) -> PackedByteArray:
	if slot < 0 or slot >= sim.delvers.size():
		return SimInput.neutral()
	var d := sim.delvers[slot]
	if not d.alive():
		return SimInput.neutral()
	# Actions with a wind-up cannot be interrupted. Release one-shot buttons now so the
	# next idle tick gets a fresh press to dodge or use an active.
	if sim.rift_number == 2 and d.state != Delver.ST_IDLE:
		return SimInput.pack(0, d.aim, 0, 0)
	if sim.rift_number == 1 and d.state != Delver.ST_IDLE:
		return SimInput.pack(0, d.aim, 0, 0)
	if sim.rift_number == 1 and sim.first_in >= 0 and patience != NEVER_DODGES:
		var evade := _warden_evade(sim, d, patience)
		if not evade.is_empty():
			return evade
	if sim.rift_number == 1 and patience != NEVER_DODGES:
		for m in sim.monsters:
			if not m.alive() or m.kind == "hoarfang" or m.state != Monster.ST_WINDUP:
				continue
			var atk := m.attack()
			if String(atk.get("shape", "")) == "projectile" or not Ai.in_shape(m, atk, d.x, d.y):
				continue
			var left := int(atk.get("windup", 12)) - m.state_ticks
			var dir := Geo.heading(m.x, m.y, d.x, d.y)
			var move := _sidestep(sim, d, dir, left, patience)
			if not move.is_empty():
				return move
	if sim.rift_number == 1 and sim.seal_tick < 0:
		var approach := _sealed_route(sim, d)
		if not approach.is_empty():
			return approach
	if patience != NEVER_DODGES:
		var react_window := _react_window(patience)
		var threat := _telegraph_threat(sim, d)
		var p_threat := _projectile_threat(sim, d, react_window)
		# Pick whichever hits sooner (a monster's shot is often tighter than its wind-up).
		var pick: Dictionary = {}
		if not threat.is_empty() and int(threat["remaining"]) <= react_window:
			pick = threat
		if not p_threat.is_empty():
			if pick.is_empty() or int(p_threat["remaining"]) < int(pick["remaining"]):
				pick = p_threat
		if sim.rift_number == 2 and pick.is_empty() and not threat.is_empty() and int(threat["remaining"]) <= int(d.weapon.get("windup", 4)) + d.recovery + 3:
			var side := (int(threat["from"]) + 64) & 255
			return SimInput.pack(Geo.move_for(side), side, 0, 0)
		if not pick.is_empty():
			var away: int = int(pick["from"])
			if sim.rift_number == 2 and d.class_id == "vanguard" and not d.winded and not bool(pick.get("heavy", false)):
				return SimInput.pack(0, (away + 128) & 255, SimInput.HEAVY_GUARD, 0)
			if sim.rift_number == 2:
				var sidestep := (away + 64) & 255 if p_threat.is_empty() else away
				if int(pick["remaining"]) > 5:
					return SimInput.pack(Geo.move_for(sidestep), away, 0, 0)
				away = sidestep
			if d.stamina100 >= Delver.DODGE_COST * 100 and not d.winded:
				return SimInput.pack(Geo.move_for(away), away, SimInput.DODGE, 0)
			if _can_use_active(d) and d.active_id() == "sidestep":
				return SimInput.pack(Geo.move_for(away), away, Delver.ACTIVE_KEY, 0)
	if sim.rift_number == 1 and sim.spoils_end == 0:
		var route := _sealed_route(sim, d)
		if not route.is_empty():
			return route
	# Nearest living monster (approach target) and nearest visible orb (loot target).
	var target: Monster = _cave_target(sim, d) if sim.rift_number == 2 else _nearest_monster(sim, d)
	var scout: Delver = null
	if sim.rift_number == 2:
		for ally in sim.delvers:
			if ally.alive() and ally.class_id == "ranger":
				scout = ally
				break
	var orb: Orb = _nearest_orb(sim, d)
	if target == null and orb == null:
		return SimInput.neutral()
	var m_d2 := 0x7FFFFFFF if target == null else Geo.dist2_px(d.x, d.y, target.x, target.y)
	var o_d2 := 0x7FFFFFFF if orb == null else Geo.dist2_px(d.x, d.y, orb.x, orb.y)
	# Rally to the vanguard before drawing a second pack out of support range.
	if scout == d and target != null and m_d2 > 32 * 32 and m_d2 < 220 * 220:
		if m_d2 > 120 * 120 or target.target == slot or target.state == Monster.ST_IDLE:
			for ally in sim.delvers:
				if ally.alive() and ally.class_id == "vanguard":
					if Geo.dist2_px(d.x, d.y, ally.x, ally.y) > 96 * 96:
						var heading := Geo.heading(d.x, d.y, ally.x, ally.y)
						return _walk(sim, d, ally.x, ally.y, -720 - ally.slot, heading,
								sim.grid.clear_line(d.x, d.y, ally.x, ally.y))
					break
	var cover_threshold := 50
	if sim.rift_number == 2 and d.hp * 100 < d.max_hp * cover_threshold and target != null:
		var cover := _support_move(sim, d, target)
		if not cover.is_empty():
			return cover
	if orb != null and o_d2 <= m_d2:
		var aim := Geo.heading(d.x, d.y, orb.x, orb.y)
		if o_d2 <= _ORB_TOUCH_PX * _ORB_TOUCH_PX:
			return SimInput.pack(0, aim, 0, 0)         # standing on it: the step absorbs it
		return _walk(sim, d, orb.x, orb.y, -orb.id, aim, sim.grid.clear_line(d.x, d.y, orb.x, orb.y))
	if sim.rift_number == 2:
		var learned := true
		for ally in sim.delvers:
			if ally.first_kills_run.size() < 3:
				learned = false
		if learned and orb == null:
			return _retire(sim, d)
	if scout != null and scout != d:
		# Keep the party within first-kill credit range. Let the bow draw each pack.
		var gap := Geo.dist2_px(d.x, d.y, scout.x, scout.y)
		if gap > 128 * 128 or (m_d2 > 56 * 56 and target.state == Monster.ST_IDLE):
			if gap < 28 * 28:
				return SimInput.neutral()
			var toward := Geo.heading(d.x, d.y, scout.x, scout.y)
			return _walk(sim, d, scout.x, scout.y, -100 - scout.slot, toward, sim.grid.clear_line(d.x, d.y, scout.x, scout.y))
	var aim_m := Geo.heading(d.x, d.y, target.x, target.y)
	var reach: int = int(d.weapon.get("range", 24)) - 4
	var sight := sim.grid.clear_line(d.x, d.y, target.x, target.y)
	if sight and scout == d and m_d2 <= reach * reach:
		for offset in range(4, Fx.isqrt(m_d2), 4):
			var tx := Grid.tile_of(d.x + Geo.cos_u(aim_m) * offset)
			var ty := Grid.tile_of(d.y + Geo.sin_u(aim_m) * offset)
			if sim.grid.blocked(tx, ty):
				sight = false
				break
	if sim.rift_number in [1, 2] and sight:
		var key := _essence_button(d, m_d2)
		if key != 0:
			return SimInput.pack(0, aim_m, key, 0)
		if scout == d and target.target == slot and target.kind != "goblin_slinger" and m_d2 < 72 * 72 and target.state != Monster.ST_RECOVER:
			var away := (aim_m + 128) & 255
			for turn: int in [0, 32, -32, 64, -64]:
				var dir := (away + turn) & 255
				if sim.body_fits(d.x + Geo.cos_u(dir) * 18, d.y + Geo.sin_u(dir) * 18, Delver.RADIUS):
					if _can_use_active(d) and target.state == Monster.ST_ENGAGE:
						return SimInput.pack(0, aim_m, Delver.ACTIVE_KEY, 0)
					return SimInput.pack(Geo.move_for(dir), aim_m, 0, 0)
	if m_d2 > reach * reach or not sight:
		return _walk(sim, d, target.x, target.y, target.id, aim_m, sight)
	# In reach: pick the R active when it fits better than a light attack, else attack.
	if _can_use_active(d):
		match d.active_id():
			"shield_bash":
				var a_range: int = int(d.active.get("range", 24))
				var a_arc: int = int(d.active.get("arc", 32))
				if Geo.in_arc(d.x, d.y, aim_m, target.x, target.y, a_range, a_arc):
					return SimInput.pack(0, aim_m, Delver.ACTIVE_KEY, 0)
			"pinning_shot":
				# Pinning Shot stakes a chaser so the Ranger can keep its distance. Only fire
				# when the target is already closing in: staking a dormant monster wastes it.
				if target.state == Monster.ST_CHASE:
					return SimInput.pack(0, aim_m, Delver.ACTIVE_KEY, 0)
	return SimInput.pack(0, aim_m, SimInput.ATTACK, 0)


# ------------------------------------------------------------------ helpers

## The soonest telegraph that will land on `d`, or {}.
## Returns {"from": aim in units from the monster to the delver, "remaining": ticks until the strike}.
static func _telegraph_threat(sim: Sim, d: Delver) -> Dictionary:
	var best: Dictionary = {}
	var best_remaining := 0x7FFFFFFF
	for t: Dictionary in sim.telegraphs:
		var range_px: int = int(t.get("range", 20)) + Delver.RADIUS
		var arc: int = int(t.get("arc", 40))
		var mx: int = int(t["x"])
		var my: int = int(t["y"])
		var aim: int = int(t["aim"])
		var hits := Geo.in_arc(mx, my, aim, d.x, d.y, range_px, arc)
		if String(t.get("shape", "cone")) == "projectile":
			var distance := maxi(1, Fx.isqrt(Geo.dist2_px(mx, my, d.x, d.y)))
			hits = distance <= range_px and Geo.angle_diff(aim, Geo.heading(mx, my, d.x, d.y)) <= 2 + Delver.RADIUS * 41 / distance
		elif String(t.get("shape", "cone")) != "cone":
			hits = false
			for source in sim.monsters:
				if source.id == int(t.get("monster", -1)):
					hits = Ai.in_shape(source, source.attack(), d.x, d.y)
					break
		if not hits:
			continue
		var remaining: int = int(t["total"]) - int(t["elapsed"])
		if remaining < best_remaining:
			best_remaining = remaining
			best = {"from": Geo.heading(mx, my, d.x, d.y), "remaining": remaining, "heavy": t.get("hit", "") == "heavy"}
	return best


## The soonest monster's shot heading at this delver that will reach it inside `react_window`
## ticks, or {}. "from" is a perpendicular heading (dir + 64 units, 90 degrees clockwise) so a
## dodge steps the delver off the shot's line.
static func _projectile_threat(sim: Sim, d: Delver, react_window: int) -> Dictionary:
	var best: Dictionary = {}
	var best_remaining := 0x7FFFFFFF
	var body := Delver.RADIUS + 2
	for p in sim.projectiles:
		if not p.alive or p.monster < 0 or p.speed <= 0:
			continue
		var dir_at_us := Geo.heading(p.x, p.y, d.x, d.y)
		# The angle the shot's line forms with the delver from the muzzle's point of view: as
		# the shot nears, even a small miss becomes a wide angle, so the window loosens with
		# distance. A piercing arrow is ~body wide, so one body's angular tolerance is enough.
		var dist_px: int = Fx.isqrt(Geo.dist2_px(p.x, p.y, d.x, d.y))
		if dist_px <= body:
			var tight: Dictionary = {"from": (p.dir + 64) & 0xFF, "remaining": 0}
			return tight
		# The angular width of the delver's body at this distance, in heading units (256 = full
		# turn, so body / dist radians ~= body * 256 / (2 * pi * dist) ~ body * 41 / dist).
		var tolerance: int = maxi(2, (body * 41) / dist_px)
		if Geo.angle_diff(dir_at_us, p.dir) > tolerance:
			continue
		# How many pixels the shot still has before it falls (range_px - travelled).
		var reach_left: int = p.range_px - p.travelled
		if dist_px - body > reach_left:
			continue
		var remaining: int = dist_px / p.speed
		if remaining > react_window:
			continue
		if remaining < best_remaining:
			best_remaining = remaining
			best = {"from": (p.dir + 64) & 0xFF, "remaining": remaining}
	return best


## The window (in ticks before impact) in which a pilot of this `patience` will dodge.
## Flawless (0) uses the full dodge window; higher patience shortens it. Must leave at least
## one tick so the input lands before the strike.
static func _react_window(patience: int) -> int:
	var base := Delver.DODGE_IMMUNE_UNTIL + 2
	var window := base - patience
	return maxi(1, window)


## Use the locked warning, current Icefall marks and standing pillars from the public arena.
static func _warden_evade(sim: Sim, d: Delver, patience: int) -> PackedByteArray:
	var boss: Monster = null
	for m in sim.monsters:
		if m.kind == "hoarfang" and m.alive():
			boss = m
			break
	if boss == null:
		return PackedByteArray()
	for mark: Dictionary in sim.marks:
		var r := int(mark["radius"]) + 2
		if Geo.dist2_px(d.x, d.y, int(mark["x"]), int(mark["y"])) <= r * r:
			var away := Geo.heading(int(mark["x"]), int(mark["y"]), d.x, d.y)
			return _sidestep(sim, d, away, int(mark["land"]) - sim.tick, patience)
	if boss.w_act < 0 or boss.w_roar > 0 or boss.w_daze > 0:
		return PackedByteArray()
	var rotation: Array = boss.def["phases"][boss.w_phase]["rotation"]
	var action: Dictionary = rotation[boss.w_act]
	var mv: Dictionary = boss.def["moves"][action["do"]]
	var left := int(mv.get("telegraph", 0)) - (boss.w_clock - int(action["at"]))
	if mv["kind"] == "leap" or (mv["kind"] == "howl" and boss.state == Monster.ST_WINDUP):
		if sim.pillar_between(boss.x, boss.y, d.x, d.y):
			return SimInput.neutral()
		var best := 0x7fffffff
		var tx := 0
		var ty := 0
		for pillar: Dictionary in sim.pillars:
			if not bool(pillar["standing"]):
				continue
			var px := (int(pillar["tx"]) + 1) * Grid.TILE << 16
			var py := (int(pillar["ty"]) + 1) * Grid.TILE << 16
			var dir := Geo.heading(boss.x, boss.y, px, py)
			var x := px + Geo.cos_u(dir) * 34
			var y := py + Geo.sin_u(dir) * 34
			var dist := Geo.dist2_px(d.x, d.y, x, y)
			if dist < best and sim.body_fits(x, y, Delver.RADIUS) and sim.pillar_between(boss.x, boss.y, x, y):
				best = dist
				tx = x
				ty = y
		if best < 0x7fffffff:
			return _walk(sim, d, tx, ty, -602, Geo.heading(d.x, d.y, tx, ty), sim.grid.clear_line(d.x, d.y, tx, ty))
	if boss.state != Monster.ST_WINDUP and not boss.w_dashing:
		return PackedByteArray()
	var bearing := Geo.heading(boss.lock_x, boss.lock_y, d.x, d.y)
	var side := (boss.aim + (64 if ((bearing - boss.aim) & 255) < 128 else -64)) & 255
	if mv["kind"] == "cone" and Geo.in_arc(boss.lock_x, boss.lock_y, boss.aim, d.x, d.y, int(mv["range"]), int(mv["arc"])):
		return _sidestep(sim, d, side, left, patience)
	if mv["kind"] == "charge":
		var dx := (d.x - boss.x) >> 16
		var dy := (d.y - boss.y) >> 16
		var lateral := absi((dy * Geo.cos_u(boss.aim) - dx * Geo.sin_u(boss.aim)) >> 16)
		var forward := (dx * Geo.cos_u(boss.aim) + dy * Geo.sin_u(boss.aim)) >> 16
		if lateral <= int(mv["reach"]) + 3 and forward >= -int(mv["reach"]):
			return _sidestep(sim, d, side, left + maxi(0, forward) / int(mv["speed"]), patience)
	return PackedByteArray()


static func _sidestep(sim: Sim, d: Delver, heading: int, left: int, patience: int) -> PackedByteArray:
	if left > int(d.weapon.get("windup", 4)) + d.recovery + 10:
		return PackedByteArray()
	for turn: int in [0, 32, -32, 64, -64, 128]:
		var dir := (heading + turn) & 255
		var x := d.x + Geo.cos_u(dir) * 16
		var y := d.y + Geo.sin_u(dir) * 16
		if sim.body_fits(x, y, Delver.RADIUS) and sim.grid.clear_line(d.x, d.y, x, y):
			var roll := left <= maxi(1, 7 - patience / 2) and not d.winded and d.stamina() >= sim.dodge_cost(d)
			return SimInput.pack(Geo.move_for(dir), dir, SimInput.DODGE if roll else 0, 0)
	return SimInput.neutral()


## Follow the open doors, light the hall fires and warm up before hypothermia deals damage.
## An empty record leaves the next action to the combat pilot.
static func _sealed_route(sim: Sim, d: Delver) -> PackedByteArray:
	var room := "arena"
	for door: Dictionary in sim.doors:
		if not bool(door["open"]):
			if door["id"] == "hall_den":
				room = "hall"
				break
			if door["id"] == "den_arena" and sim.seal_tick < 0:
				room = "den"
	if room == "arena" and sim.seal_tick < 0:
		# Regroup on the den side of the door before the first player starts the seal countdown.
		for door: Dictionary in sim.doors:
			if door["id"] != "den_arena":
				continue
			var gx := (int(door["x"]) * Grid.TILE + int(door["w"]) * Grid.TILE / 2) << 16
			var gy := ((int(door["y"]) + int(door["h"])) * Grid.TILE + Grid.TILE / 2) << 16
			for ally in sim.delvers:
				if ally.alive() and Geo.dist2_px(ally.x, ally.y, gx, gy) > 24 * 24 and ally.y > gy:
					if Geo.dist2_px(d.x, d.y, gx, gy) < 16 * 16:
						return SimInput.neutral()
					return _walk(sim, d, gx, gy, -505, Geo.heading(d.x, d.y, gx, gy), sim.grid.clear_line(d.x, d.y, gx, gy))
	var fight := false
	for m in sim.monsters:
		if m.alive() and String(m.def.get("room", "")) == room:
			fight = true
			break
	var fires: Array[Brazier] = []
	for z in sim.braziers:
		if z.room == room and z.state != Brazier.SPENT:
			fires.append(z)
	if not fires.is_empty():
		var best: Brazier = fires[d.slot % fires.size()]
		var best_dist := Geo.dist2_px(d.x, d.y, best.x(), best.y())
		if room != "hall" or fight:
			for z in fires:
				var dist := Geo.dist2_px(d.x, d.y, z.x(), z.y())
				if (z.lit() and not best.lit()) or (z.lit() == best.lit() and dist < best_dist):
					best = z
					best_dist = dist
		var need_fire := room == "hall" and not fight
		var cold := d.cold >= 420 or (best.lit() and d.cold > 240 and best_dist <= 56 * 56)
		if need_fire or cold:
			if best.lit() and best_dist <= 56 * 56:
				var foe := _nearest_monster(sim, d)
				if foe != null and not need_fire:
					var reach := int(d.weapon.get("range", 24))
					if Geo.dist2_px(d.x, d.y, foe.x, foe.y) <= reach * reach and sim.grid.clear_line(d.x, d.y, foe.x, foe.y):
						return PackedByteArray()
				return SimInput.neutral()
			if not best.lit() and best_dist <= 20 * 20:
				return SimInput.pack(0, d.aim, SimInput.INTERACT, 0)
			var stand_y := best.y() + (Grid.TILE << 16)
			return _walk(sim, d, best.x(), stand_y, -300 - best.id,
				Geo.heading(d.x, d.y, best.x(), stand_y), sim.grid.clear_line(d.x, d.y, best.x(), stand_y))
	if room == "arena" and sim.seal_tick < 0:
		for cell: Dictionary in sim.rift["map"]["rooms"]:
			if cell["id"] == room:
				var gx := (int(cell["x"]) + int(cell["w"]) / 2) * Grid.TILE << 16
				var gy := (int(cell["y"]) + int(cell["h"]) / 2) * Grid.TILE << 16
				return _walk(sim, d, gx, gy, -500, Geo.heading(d.x, d.y, gx, gy), sim.grid.clear_line(d.x, d.y, gx, gy))
	return PackedByteArray()


static func _essence_button(d: Delver, distance2: int) -> int:
	for k in mini(d.bar.size(), Delver.BAR_KEYS.size()):
		var active: Dictionary = d.bar[k]["active"]
		if d.bar_cd[k] > 0 or d.soul100 < int(active.get("cost", 0)) * 100:
			continue
		match String(active["id"]):
			"snare_trap":
				if distance2 < 112 * 112:
					return Delver.BAR_KEYS[k]
			"soft_step":
				if d.hp * 2 < d.max_hp and distance2 < 56 * 56:
					return Delver.BAR_KEYS[k]
			"frost_slam", "winter_howl", "lunge", "glacier_charge":
				var reach := int(active.get("radius", active.get("distance", 48)))
				if distance2 <= reach * reach:
					return Delver.BAR_KEYS[k]
	return 0


## A wounded delver circles a healthier party member instead of taking the next melee hit.
static func _support_move(sim: Sim, d: Delver, target: Monster) -> PackedByteArray:
	var cover: Delver = null
	for ally in sim.delvers:
		if ally.alive() and ally.hp * d.max_hp > (d.hp + 12) * ally.max_hp:
			if cover == null or ally.hp > cover.hp:
				cover = ally
	if cover == null:
		return PackedByteArray()
	var near := _nearest_monster(sim, d)
	var aim := Geo.heading(d.x, d.y, target.x, target.y)
	if near == null:
		return PackedByteArray()
	var closest := Geo.dist2_px(d.x, d.y, near.x, near.y)
	if closest < 70 * 70:
		var best := -0x7fffffff
		var move := 0
		for dir in range(0, 256, 32):
			var x := d.x + Geo.cos_u(dir) * 20
			var y := d.y + Geo.sin_u(dir) * 20
			if not sim.body_fits(x, y, Delver.RADIUS) or not sim.grid.clear_line(d.x, d.y, x, y):
				continue
			var separation := 0x7fffffff
			for m in sim.monsters:
				if m.alive():
					separation = mini(separation, Geo.dist2_px(x, y, m.x, m.y))
			var score := separation - Geo.dist2_px(x, y, cover.x, cover.y) / 6
			if score > best:
				best = score
				move = Geo.move_for(dir)
		return SimInput.pack(move, aim, 0, 0)
	if d.class_id != "ranger" and target.state != Monster.ST_IDLE:
		if Geo.dist2_px(d.x, d.y, cover.x, cover.y) <= 96 * 96:
			return SimInput.pack(0, aim, 0, 0)
		return _walk(sim, d, cover.x, cover.y, -100 - cover.slot,
				Geo.heading(d.x, d.y, cover.x, cover.y), sim.grid.clear_line(d.x, d.y, cover.x, cover.y))
	return PackedByteArray()


static func _retire(sim: Sim, d: Delver) -> PackedByteArray:
	var best := -1
	var gx := d.x
	var gy := d.y
	for room: Dictionary in sim.layout["rooms"]:
		var tx := (int(room["x"]) + int(room["w"]) / 2) << 16
		var ty := (int(room["y"]) + int(room["h"]) / 2) << 16
		var safe := true
		for m in sim.monsters:
			if m.alive() and Geo.dist2_px(m.home_x, m.home_y, tx, ty) <= 250 * 250:
				safe = false
				break
		if not safe:
			continue
		var dist := Geo.dist2_px(d.x, d.y, tx, ty)
		if best < 0 or dist < best:
			best = dist
			gx = tx
			gy = ty
	if best <= 64:
		return SimInput.neutral()
	var heading := Geo.heading(d.x, d.y, gx, gy)
	var rec := _walk(sim, d, gx, gy, -200 - (gx >> 16), heading, sim.grid.clear_line(d.x, d.y, gx, gy))
	if d.stamina() >= 50 and not d.winded and (d.prev_low & SimInput.DODGE) == 0:
		var enemy := _nearest_monster(sim, d)
		if enemy != null and Geo.dist2_px(d.x, d.y, enemy.x, enemy.y) < 96 * 96:
			rec[2] = SimInput.DODGE
	return rec


static func _cave_target(sim: Sim, d: Delver) -> Monster:
	var target: Monster = null
	var best_rank := 99
	var best_dist := 0x7fffffff
	for m in sim.monsters:
		if not m.alive():
			continue
		var dist := Geo.dist2_px(d.x, d.y, m.x, m.y)
		var rank := 12
		if m.state != Monster.ST_IDLE and dist < 180 * 180:
			rank = 0 if m.kind == "goblin_slinger" or m.hp * 3 < m.max_hp else 1
		else:
			for room: Dictionary in sim.layout["rooms"]:
				var x := m.home_x >> 16
				var y := m.home_y >> 16
				if x < int(room["x"]) or x >= int(room["x"]) + int(room["w"]) or y < int(room["y"]) or y >= int(room["y"]) + int(room["h"]):
					continue
				match String(room["role"]):
					"first_fight": rank = 3
					"gallery": rank = 4
					"kennel": rank = 5
				break
		var needs_lesson := false
		for ally in sim.delvers:
			if ally.alive() and not ally.has_killed(m.kind):
				needs_lesson = true
				break
		if not needs_lesson and d.hp * 3 < d.max_hp and m.state == Monster.ST_IDLE:
			rank += 16
		if rank < best_rank or (rank == best_rank and dist < best_dist):
			best_rank = rank
			best_dist = dist
			target = m
	return target


static func _nearest_monster(sim: Sim, d: Delver) -> Monster:
	var pick: Monster = null
	var best := 0x7FFFFFFF
	for m in sim.monsters:
		if not m.alive():
			continue
		var d2 := Geo.dist2_px(d.x, d.y, m.x, m.y)
		if d2 < best:
			best = d2
			pick = m
	return pick


## The nearest orb this delver can see and take, or null. Reads through Sim.orbs_for so
## an owned orb is visible only to its owner (Essence Rules, Orbs view).
static func _nearest_orb(sim: Sim, d: Delver) -> Orb:
	var pick: Orb = null
	var best := 0x7FFFFFFF
	if sim.rift_number == 2 and sim.free_slot(d) < 0:
		return null
	for o in sim.orbs_for(d.slot):
		if sim.rift_number == 2:
			var held := false
			for essence: Dictionary in d.absorbed:
				if essence["id"] == o.essence and essence["colour"] == o.colour:
					held = true
			for essence: Dictionary in d.sheet.get("essences", []):
				if essence["id"] == o.essence and essence["colour"] == o.colour:
					held = true
			if held:
				continue
		var d2 := Geo.dist2_px(d.x, d.y, o.x, o.y)
		if d2 < best:
			best = d2
			pick = o
	return pick


## True when the class R active is ready to fire (cooldown clear, cost paid, not exhausted).
## Mirrors Sim._use_active's checks so the pilot never presses R and loses its tick.
static func _can_use_active(d: Delver) -> bool:
	if d.active.is_empty() or d.active_cd > 0 or d.winded:
		return false
	var cost := int(d.active.get("cost", 0))
	if String(d.active.get("resource", "stamina")) == "soul":
		return d.soul >= cost
	return d.stamina100 >= cost * 100
