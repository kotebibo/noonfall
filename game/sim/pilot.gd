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
	return _walk(sim, d, target.x, target.y, target.id, aim, sight)


static func _walk(sim: Sim, d: Delver, tx: int, ty: int, target_id: int, aim: int, sight: bool) -> PackedByteArray:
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
		if Geo.dist2_px(d.x, d.y, c[0], c[1]) > 64:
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
	if slot < 0 or slot >= sim.delvers.size():
		return SimInput.neutral()
	var d := sim.delvers[slot]
	if not d.alive():
		return SimInput.neutral()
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
		if sim.rift_number == 2 and pick.is_empty() and not threat.is_empty():
			var side := (int(threat["from"]) + 64) & 255
			return SimInput.pack(Geo.move_for(side), side, 0, 0)
		if not pick.is_empty():
			var away: int = int(pick["from"])
			if sim.rift_number == 2 and d.class_id == "vanguard" and not d.winded:
				return SimInput.pack(0, (away + 128) & 255, SimInput.HEAVY_GUARD, 0)
			if sim.rift_number == 2 and d.state == Delver.ST_IDLE:
				var sidestep := (away + 64) & 255 if p_threat.is_empty() else away
				if int(pick["remaining"]) > 5:
					return SimInput.pack(Geo.move_for(sidestep), away, 0, 0)
				away = sidestep
			if d.stamina30 >= Delver.DODGE_COST * 30 and not d.winded:
				return SimInput.pack(Geo.move_for(away), away, SimInput.DODGE, 0)
			if _can_use_active(d) and d.active_id() == "sidestep":
				return SimInput.pack(Geo.move_for(away), away, Delver.ACTIVE_KEY, 0)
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
			for room: Dictionary in sim.layout["rooms"]:
				if room["role"] == "entry":
					var tx := (int(room["x"]) + int(room["w"]) / 2) << 16
					var ty := (int(room["y"]) + int(room["h"]) / 2) << 16
					if Geo.dist2_px(d.x, d.y, tx, ty) < 64:
						return SimInput.neutral()
					return _walk(sim, d, tx, ty, -200, Geo.heading(d.x, d.y, tx, ty), sim.grid.clear_line(d.x, d.y, tx, ty))
	if scout != null and scout != d:
		# Keep the party within first-kill credit range. Let the bow draw each pack.
		var gap := Geo.dist2_px(d.x, d.y, scout.x, scout.y)
		if gap > 72 * 72 or m_d2 > 64 * 64:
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
	if sim.rift_number == 2 and sight:
		var key := _essence_button(d, m_d2)
		if key != 0:
			return SimInput.pack(0, aim_m, key, 0)
		if scout == d and target.kind != "goblin_slinger" and m_d2 < 76 * 76 and target.state != Monster.ST_RECOVER:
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
		if String(t.get("shape", "cone")) != "cone":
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
			best = {"from": Geo.heading(mx, my, d.x, d.y), "remaining": remaining}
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


static func _cave_target(sim: Sim, d: Delver) -> Monster:
	var target: Monster = null
	var best_rank := 99
	var best_dist := 0x7fffffff
	for m in sim.monsters:
		if not m.alive():
			continue
		var dist := Geo.dist2_px(d.x, d.y, m.x, m.y)
		var rank := 8
		if m.state != Monster.ST_IDLE and dist < 180 * 180:
			rank = 0
		else:
			for room: Dictionary in sim.layout["rooms"]:
				var x := m.home_x >> 16
				var y := m.home_y >> 16
				if x < int(room["x"]) or x >= int(room["x"]) + int(room["w"]) or y < int(room["y"]) or y >= int(room["y"]) + int(room["h"]):
					continue
				match String(room["role"]):
					"first_fight": rank = 1
					"gallery": rank = 2
					"kennel": rank = 3
				break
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
	return d.stamina30 >= cost * 30
