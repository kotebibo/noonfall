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
## In a hand-built sealed rift with a field (the Rimehollow) the pilot of `_rime` plays instead:
## see the section at the end of this file, where `patience` is also the lateness of every
## punish window.
##
## `lead_ticks` is the look-ahead: how many ticks after `sim.tick` this record will be applied
## (an online client's input delay; 0 offline). The pilot plans for the tick the input lands on:
## every telegraph, ground mark and rotation clock is read that many ticks later. The default 0
## leaves every offline run, the shared vectors and the golden hash unchanged.
static func decide(sim: Sim, slot: int, patience: int, lead_ticks: int = 0) -> PackedByteArray:
	var lead := maxi(0, lead_ticks)
	if sim.rift.has("map") and not sim.braziers.is_empty():
		return _rime(sim, slot, patience, lead)
	var choice := _choose_record(sim, slot, patience, lead)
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
			var roll := patience != NEVER_DODGES and trap.spring_left - lead > 0 and d.stamina() >= sim.dodge_cost(d)
			return SimInput.pack(move, int(choice[1]), SimInput.DODGE if roll else 0, 0)
	return choice


static func _choose_record(sim: Sim, slot: int, patience: int, lead: int = 0) -> PackedByteArray:
	if slot < 0 or slot >= sim.delvers.size():
		return SimInput.neutral()
	var d := sim.delvers[slot]
	if not d.alive():
		return SimInput.neutral()
	# Actions with a wind-up cannot be interrupted. Release one-shot buttons now so the
	# next idle tick gets a fresh press to dodge or use an active.
	if sim.rift_number == 2 and d.state != Delver.ST_IDLE:
		return SimInput.pack(0, d.aim, 0, 0)
	if patience != NEVER_DODGES:
		var react_window := _react_window(patience)
		var threat := _telegraph_threat(sim, d, lead)
		var p_threat := _projectile_threat(sim, d, react_window, lead)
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
			# Lessons learned: walk out of harm's way, unless something is already fighting one of
			# the party and no one is near death (a Slinger's shots and poison
			# reach the retreat and wear a delver down where it stands): then fight it together.
			var attacker := _attacker(sim, d)
			if attacker == null:
				return _retire(sim, d)
			target = attacker
			m_d2 = Geo.dist2_px(d.x, d.y, target.x, target.y)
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
	if sim.rift_number == 2 and sight:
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
static func _telegraph_threat(sim: Sim, d: Delver, lead: int = 0) -> Dictionary:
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
		var remaining: int = int(t["total"]) - int(t["elapsed"]) - lead
		if remaining < best_remaining:
			best_remaining = remaining
			best = {"from": Geo.heading(mx, my, d.x, d.y), "remaining": remaining, "heavy": t.get("hit", "") == "heavy"}
	return best


## The soonest monster's shot heading at this delver that will reach it inside `react_window`
## ticks, or {}. "from" is a perpendicular heading (dir + 64 units, 90 degrees clockwise) so a
## dodge steps the delver off the shot's line.
static func _projectile_threat(sim: Sim, d: Delver, react_window: int, lead: int = 0) -> Dictionary:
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
		var remaining: int = dist_px / p.speed - lead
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


## The awake monster fighting one of the party (aimed at a living delver within 200 px of it),
## nearest to `d` first; null when there is none or anyone standing is under 20% health.
static func _attacker(sim: Sim, d: Delver) -> Monster:
	for ally in sim.delvers:
		if ally.alive() and ally.hp * 100 < ally.max_hp * 20:
			return null
	var pick: Monster = null
	var best := 0x7FFFFFFF
	for m in sim.monsters:
		if not m.alive() or m.target < 0 or not sim.delvers[m.target].alive():
			continue
		if m.state == Monster.ST_IDLE or m.state == Monster.ST_RETURN or m.state == Monster.ST_SEARCH:
			continue
		var prey := sim.delvers[m.target]
		if Geo.dist2_px(prey.x, prey.y, m.x, m.y) > 200 * 200:
			continue
		var d2 := Geo.dist2_px(d.x, d.y, m.x, m.y)
		if d2 < best:
			best = d2
			pick = m
	return pick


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


# ================================================================== the Rimehollow
# A policy for a hand-built sealed rift with a field (Rift - The Rimehollow, Boss - Hoarfang the
# Tyrant). The party follows the doors (each closed door names the room it waits on), lights
# the fires the doors need, keeps warm, regroups before the sealing room, and fights by timing:
# every hit that can land on a delver is predicted from the read-only views (wind-ups locked on
# the monsters, ground marks, the warden's rotation clock), every candidate step is scored
# against them, and an attack starts only when the delver can still walk or roll out of every
# predicted hit once its recovery ends. In the warden's hall one delver holds him beside the
# burning fire (the guard-weapon delver, else the sturdiest melee), the others strike from his
# rear or his side, one fighter lights the next fire before the burning one goes out, and in a
# howl everyone stands in a pillar's shadow.
#
# `patience` here is the pilot's lateness: a telegraph is noticed only once it has shown for
# `patience` ticks (never later than REACT_MIN ticks before it lands), and after each hit it had
# to leave the pilot waits `patience` ticks before it strikes again (every punish window opens
# late). NEVER_DODGES walks to its target and attacks: no step out, no roll, no shelter.
# All geometry is whole pixels; `q` counts steps after the step the record lands on.

const SH_CIRCLE := 0
const SH_CONE := 1
const SH_CHARGE := 2             # a warden's dash: its centre moves along a locked line
const SH_HOWL := 3               # stunned unless a standing pillar is between
const SH_SEG := 4
const SH_FIRE := 5               # soft: a burning fire a mark placed here would put out
const SH_RAY := 6                # soft: the Charge's line through here would break a pillar

const REACT_MIN := 4             # a late pilot still sees a telegraph this long before it lands
const ROLL_LAST := 3             # roll once an unavoidable hit is this close
const LOOK := 64                 # steps of threats weighed
const LOOK_HOWL := 240           # a howl is planned for this far ahead (the walk to a shadow)
const RAY_FROM := 90             # steps before a Charge locks that its line is weighed
const HIT_HEAVY := 10000
const HIT_LIGHT := 2500
const HIT_STUN := 8000
const SOFT_FIRE := 1500
const SOFT_RAY := 4000
const MARGIN := 3                # px of safety on every shape
const WARM_FROM := 540           # cold stacks: go to a fire (Stiff is 600: slower strikes, more cold damage)
const WARM_UNTIL := 60
const RELIGHT_AT := 400          # burn left on the home fire when the next is lit: under half of
                                 # the 900 spent ticks, so its partner on the same wall is ready again
const TANK_POST := 14            # px from the warden's centre: the holder is always the nearest
const REAR_POST := 18
const FAR_FROM_FIRE := 80        # the holder walks a stalking warden back from this far
const NEAR_FIRE := 120           # a fire this near the warden serves the fight
const STANDOFF := 96
const SPOT_EVERY := 10

static var _mem: Dictionary = {}   # sim instance id -> slot -> what the pilot remembers


static func _rime(sim: Sim, slot: int, patience: int, lead: int) -> PackedByteArray:
	if slot < 0 or slot >= sim.delvers.size():
		return SimInput.neutral()
	var d := sim.delvers[slot]
	if not d.alive():
		return SimInput.neutral()
	var mem := _memory(sim, slot)
	if int(mem["t"]) != sim.tick:
		mem["low_before"] = int(mem["low"]) if int(mem["t"]) == sim.tick - 1 else 0
	var out := _rime_record(sim, d, patience, lead, mem)
	mem["t"] = sim.tick
	mem["low"] = int(out[2])
	return out


## Per sim and slot: the buttons sent last tick (an online pilot cannot read them from the sim
## yet), the last tick it had to leave a hit, the warming flag and a cached spot.
static func _memory(sim: Sim, slot: int) -> Dictionary:
	var key := sim.get_instance_id()
	if not _mem.has(key):
		if _mem.size() >= 16:
			_mem.clear()
			_plans.clear()
		_mem[key] = {}
	var runs: Dictionary = _mem[key]
	if not runs.has(slot):
		runs[slot] = {"t": -2, "low": 0, "low_before": 0, "busy": -1000, "warm": false, "go": false, "spot_t": -1000, "spot": [0, 0]}
	return runs[slot]


static func _rime_record(sim: Sim, d: Delver, patience: int, lead: int, mem: Dictionary) -> PackedByteArray:

	if _busy_left(sim, d) > lead or d.st.stops("input"):
		return SimInput.pack(0, d.aim, 0, 0)
	var never := patience == NEVER_DODGES
	var ctx := {"x": d.x >> 16, "y": d.y >> 16, "x16": d.x, "y16": d.y, "v16": _step16(sim, d), "free": {},
			"lead": lead, "prev": d.prev_low if lead == 0 else int(mem["low_before"])}
	var threats: Array[Dictionary] = []
	if not never:
		threats = _threats(sim, d, patience, lead)
	if d.cold >= WARM_FROM:
		mem["warm"] = true
	elif d.cold <= WARM_UNTIL:
		mem["warm"] = false
	var plan := _rime_plan(sim, d, ctx, threats, mem)
	var target: Monster = plan.get("target", null)
	var aim := d.aim
	if target != null:
		aim = _heading(((target.x - d.x) >> 16), ((target.y - d.y) >> 16))
	# Strike when the moment is safe (or, never dodging, whenever in reach); a delver on its way
	# to light a fire, to warm or to shelter goes there first.
	var travelling := bool(plan.get("travel", false)) and _dist(d.x >> 16, d.y >> 16, int(plan["gx"]), int(plan["gy"])) > 10
	if not travelling:
		var strike := _strike(sim, d, ctx, plan, threats, patience, mem)
		if not strike.is_empty():
			return strike
	# Light the fire this delver was sent to, standing still for the channel.
	var fire: Brazier = plan.get("light", null)
	if fire != null and fire.state == Brazier.UNLIT and Geo.dist2_px(d.x, d.y, fire.x(), fire.y()) <= 20 * 20 \
			and (fire.channel_slot < 0 or fire.channel_slot == d.slot):
		var left := 24 - (fire.channel_ticks if fire.channel_slot == d.slot else 0)
		if never or _commit_ok(sim, d, ctx, threats, left + 1):
			return SimInput.pack(0, _heading((fire.x() - d.x) >> 16, (fire.y() - d.y) >> 16), SimInput.INTERACT, 0)
	return _step_to(sim, d, ctx, plan, threats, aim, mem, never)


## Ticks until the delver acts on input again (an attack, a roll, a dash, a hit-stun).
static func _busy_left(sim: Sim, d: Delver) -> int:
	var cold_rec := int(sim.cold_stage(d).get("recovery", 0))
	var left := 0
	match d.state:
		Delver.ST_WINDUP:
			left = d.attack_windup() - d.state_ticks + d.attack_active() + d.attack_recovery() + cold_rec
		Delver.ST_ACTIVE:
			left = d.attack_active() - d.state_ticks + d.attack_recovery() + cold_rec
		Delver.ST_RECOVER:
			left = d.attack_recovery() + cold_rec - d.state_ticks
		Delver.ST_DODGE:
			left = d.roll_ticks - d.state_ticks
		Delver.ST_SIDESTEP, Delver.ST_LUNGE, Delver.ST_CHARGE:
			left = int(d.dash_def.get("ticks", 12)) - d.state_ticks
	return maxi(left, d.hitstun_ticks)


## Walking speed per tick in 16.16, as Sim._walk computes it (slows, the cold, winded).
static func _step16(sim: Sim, d: Delver) -> int:
	if d.st.stops("move"):
		return 0
	var base := d.speed
	var speed := mini(d.slowed(base), base * int(sim.cold_stage(d).get("speed", 100)) / 100)
	if d.winded:
		speed /= 2
	return (speed << 16) / Fx.TICKS


## A heading in angle units for a pixel offset: the best of 16, then refined to the unit.
static func _heading(dx: int, dy: int) -> int:
	if dx == 0 and dy == 0:
		return 0
	var best := 0
	var best_dot := -0x7FFFFFFFFFFFFFFF
	for u in range(0, 256, 16):
		var v := dx * Geo.cos_u(u) + dy * Geo.sin_u(u)
		if v > best_dot:
			best_dot = v
			best = u
	for step: int in [8, 4, 2, 1]:
		for u: int in [best - step, best + step]:
			var v := dx * Geo.cos_u(u) + dy * Geo.sin_u(u)
			if v > best_dot:
				best_dot = v
				best = u & 255
	return best & 255


static func _dist(ax: int, ay: int, bx: int, by: int) -> int:
	return Fx.isqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay))


# ------------------------------------------------------------------ threats

## Every hit that may land on `d`: {shape, ..., q0, q1 (steps after the record lands), cost,
## seen (noticed: used for stepping out), soft (positioning only, never blocks a strike)}.
## Hits not telegraphed yet (the warden's next moves, a monster's next swing) are included
## unseen: they only stop the pilot starting what it could not leave in time.
static func _threats(sim: Sim, d: Delver, patience: int, lead: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var delay := maxi(0, patience)
	for mk: Dictionary in sim.marks:
		var r := int(mk["land"]) - sim.tick
		var total := int(mk["total"])
		_add(out, {"shape": SH_CIRCLE, "x": int(mk["x"]) >> 16, "y": int(mk["y"]) >> 16, "r": int(mk["radius"]),
				"q0": r - lead, "q1": r - lead, "cost": HIT_HEAVY, "seen": total - r >= _notice(delay, total), "soft": false})
	for m in sim.monsters:
		if not m.alive():
			continue
		if String(m.def.get("behaviour", "")) == "warden":
			_warden_threats(sim, d, m, delay, lead, out)
		else:
			_monster_threats(sim, d, m, delay, lead, out)
	return out


static func _notice(delay: int, total: int) -> int:
	return mini(delay, maxi(0, total - REACT_MIN))


static func _add(out: Array[Dictionary], t: Dictionary) -> void:
	if int(t["q1"]) >= 0 and int(t["q0"]) <= LOOK:
		out.append(t)


static func _shape_of(atk: Dictionary, lx: int, ly: int, aim: int) -> Dictionary:
	match String(atk.get("shape", "cone")):
		"circle":
			var ahead := int(atk.get("ahead", 0))
			return {"shape": SH_CIRCLE, "x": lx + (Geo.cos_u(aim) * ahead >> 16), "y": ly + (Geo.sin_u(aim) * ahead >> 16),
					"r": int(atk.get("radius", 32))}
		"line":
			var length := int(atk.get("length", 40))
			return {"shape": SH_SEG, "x": lx, "y": ly, "x2": lx + (Geo.cos_u(aim) * length >> 16),
					"y2": ly + (Geo.sin_u(aim) * length >> 16), "r": int(atk.get("width", 12)) / 2}
	return {"shape": SH_CONE, "x": lx, "y": ly, "aim": aim, "r": int(atk.get("range", 20)), "arc": int(atk.get("arc", 21))}


static func _monster_threats(sim: Sim, d: Delver, m: Monster, delay: int, lead: int, out: Array[Dictionary]) -> void:
	var acting := m.state == Monster.ST_INTENT or m.state == Monster.ST_WINDUP or m.state == Monster.ST_ACTIVE
	var atk := m.attack() if acting else m.next_attack()
	if atk.is_empty() or String(atk.get("shape", "cone")) == "projectile" or m.attack_index == Monster.ATTACK_SNARE:
		return
	var windup := int(atk.get("windup", 12))
	var active := int(atk.get("active", 2))
	var cost := HIT_HEAVY if String(atk.get("hit", "")) == "heavy" else HIT_LIGHT
	if m.state == Monster.ST_WINDUP or m.state == Monster.ST_ACTIVE:
		var winding := m.state == Monster.ST_WINDUP
		var r0 := windup - m.state_ticks - 1 if winding else 0
		var r1 := r0 + active - 1 if winding else active - m.state_ticks - 1
		var t := _shape_of(atk, m.lock_x >> 16, m.lock_y >> 16, m.aim)
		t["q0"] = r0 - lead
		t["q1"] = r1 - lead
		t["cost"] = cost
		t["soft"] = false
		t["seen"] = not winding or m.state_ticks >= _notice(delay, windup)
		_add(out, t)
		return
	if m.target != d.slot:
		return
	# Not telegraphed yet: the soonest it could land on this delver standing still.
	var intent := int(atk.get("intent", 6))
	var start := int(atk.get("starts_within", m.def.get("hold", 20)))
	var dist := _dist(m.x >> 16, m.y >> 16, d.x >> 16, d.y >> 16)
	var px_tick := maxi(1, m.move_speed() / Fx.TICKS)
	var engage := 0
	match m.state:
		Monster.ST_INTENT:
			engage = -1
		Monster.ST_RECOVER:
			engage = maxi(0, int(atk.get("recovery", 20)) - m.state_ticks)
		Monster.ST_ALERT:
			engage = maxi(0, Ai.ALERT_TICKS - m.state_ticks - 1)
		Monster.ST_STAGGER:
			engage = maxi(0, m.stagger_len - m.state_ticks)
		Monster.ST_ENGAGE:
			engage = 0
		_:
			return
	var lock := maxi(0, intent - m.state_ticks - 1) if engage < 0 else engage + (maxi(0, dist - start) + px_tick - 1) / px_tick + intent
	var h := _heading((d.x - m.x) >> 16, (d.y - m.y) >> 16)
	var near := mini(dist, start)
	var t := _shape_of(atk, (d.x - Geo.cos_u(h) * near) >> 16, (d.y - Geo.sin_u(h) * near) >> 16, h)
	t["q0"] = lock + windup - lead
	t["q1"] = lock + windup + active - 1 - lead
	t["cost"] = cost
	t["soft"] = false
	t["seen"] = false
	_add(out, t)


## The warden's moves from its rotation clock: the one under way with its locked shape, the
## next ones as they will lock (a Cleave at the nearest, a Charge at the farthest, a volley
## where this delver will stand, a howl from where he will stand).
static func _warden_threats(sim: Sim, d: Delver, m: Monster, delay: int, lead: int, out: Array[Dictionary]) -> void:
	if not m.w_started:
		return
	var phases: Array = m.def.get("phases", [])
	var phase := m.w_phase
	var clock := m.w_clock
	var base := 0
	if m.w_roar > 0:
		phase += 1
		clock = 0
		base = m.w_roar
	elif m.w_daze > 0:
		base = m.w_daze
	if phase >= phases.size():
		return
	var rotation: Array = phases[phase].get("rotation", [])
	var cycle := int(phases[phase].get("cycle", 300))
	var moves: Dictionary = m.def.get("moves", {})
	var hall := sim.hall_origin(m)
	var cx := m.x >> 16
	var cy := m.y >> 16
	for lap in 2:
		for k in rotation.size():
			var at := int(rotation[k]["at"]) + lap * cycle
			var until := (int(rotation[k + 1]["at"]) if k + 1 < rotation.size() else cycle) + lap * cycle
			if until <= clock:
				continue
			var begin := base + at - clock          # the step its first tick runs on; negative: under way
			if begin - lead > LOOK_HOWL:
				return
			var begun := at < clock
			var mv: Dictionary = moves.get(String(rotation[k]["do"]), {})
			if begin - lead > LOOK and String(mv.get("kind", "")) != "howl" and String(mv.get("kind", "")) != "leap":
				continue
			var tel := int(mv.get("telegraph", 0))
			var seen := begun and clock - at >= _notice(delay, tel)
			match String(mv.get("kind", "")):
				"leap":
					var to: Array = mv.get("to", [0, 0])
					cx = hall[0] + int(to[0])
					cy = hall[1] + int(to[1])
				"cone":
					var t := {"shape": SH_CONE, "r": int(mv.get("range", 72)), "arc": int(mv.get("arc", 32)),
							"q0": begin + tel - lead, "q1": begin + tel - lead, "cost": HIT_HEAVY, "seen": seen, "soft": false}
					if begun:
						t["x"] = m.lock_x >> 16
						t["y"] = m.lock_y >> 16
						t["aim"] = m.aim
					else:
						var pick := Warden.pick(sim, m, String(mv.get("target", "nearest")))
						if pick < 0:
							continue
						t["x"] = m.x >> 16
						t["y"] = m.y >> 16
						t["aim"] = _heading((sim.delvers[pick].x - m.x) >> 16, (sim.delvers[pick].y - m.y) >> 16)
					_add(out, t)
				"charge":
					if begun and not m.w_dashing and clock - at > tel:
						continue                     # the dash is over
					var speed := int(mv.get("speed", 8))
					var dash := begin + tel
					var ox := m.x >> 16
					var oy := m.y >> 16
					var aim := 0
					var length := 0
					var pillar := -1
					if begun:
						ox = m.lock_x >> 16
						oy = m.lock_y >> 16
						aim = m.aim
						length = _dist(ox, oy, m.w_end_x >> 16, m.w_end_y >> 16)
						pillar = m.w_charge_pillar
					else:
						var far := Warden.pick(sim, m, String(mv.get("target", "farthest")))
						if far < 0:
							continue
						aim = _heading((sim.delvers[far].x - m.x) >> 16, (sim.delvers[far].y - m.y) >> 16)
						var end := _ray(sim, ox, oy, aim, m.radius)
						length = end[0]
						pillar = end[1]
						# Whoever may be the farthest when it locks keeps a line that ends on a wall.
						var far_d := _dist(ox, oy, sim.delvers[far].x >> 16, sim.delvers[far].y >> 16)
						if begin - lead >= 0 and begin - lead <= RAY_FROM and _dist(ox, oy, d.x >> 16, d.y >> 16) + 24 >= far_d:
							_add(out, {"shape": SH_RAY, "x": ox, "y": oy, "r": m.radius, "q0": begin - lead, "q1": begin - lead,
									"cost": SOFT_RAY, "seen": true, "soft": true})
					var steps := maxi(1, (length + speed - 1) / speed)
					_add(out, {"shape": SH_CHARGE, "x": ox, "y": oy, "aim": aim, "len": length, "speed": speed,
							"d0": dash - lead, "r": int(mv.get("reach", 20)), "q0": dash - lead, "q1": dash + steps - 1 - lead,
							"cost": HIT_HEAVY, "seen": seen, "soft": false})
					if pillar >= 0 and (not begun or clock - at <= tel):
						var shards: Dictionary = mv.get("shards", {})
						var p: Dictionary = sim.pillars[pillar]
						_add(out, {"shape": SH_CIRCLE, "x": (int(p["tx"]) + 1) * Grid.TILE, "y": (int(p["ty"]) + 1) * Grid.TILE,
								"r": int(shards.get("radius", 40)), "q0": dash - lead, "q1": dash - lead, "cost": HIT_LIGHT,
								"seen": seen, "soft": false})
				"volley":
					var every := int(mv.get("every", 24))
					for i in int(mv.get("volleys", 3)):
						var place := begin + every * i
						if place < 0:
							continue                 # placed: it is one of sim.marks
						_add(out, {"shape": SH_CIRCLE, "x": d.x >> 16, "y": d.y >> 16, "r": int(mv.get("radius", 32)),
								"q0": place + tel - lead, "q1": place + tel - lead, "cost": HIT_HEAVY, "seen": false, "soft": false})
						if int(mv.get("snuff", 0)) > 0 and place - lead >= 0 and place - lead <= 24:
							for z in sim.braziers:
								if z.lit():
									_add(out, {"shape": SH_FIRE, "x": z.x() >> 16, "y": z.y() >> 16, "r": int(mv.get("radius", 32)) + 3,
											"q0": place - lead, "q1": place - lead, "cost": SOFT_FIRE, "seen": true, "soft": true})
				"howl":
					var q := begin + tel - lead
					if q >= 0:
						out.append({"shape": SH_HOWL, "x": cx, "y": cy, "q0": q, "q1": q, "cost": HIT_STUN, "seen": q <= LOOK, "soft": false})


## A body of `radius` px moving from (x, y) along `aim`: [pixels until it is stopped, the
## standing pillar that stops it or -1]. Walls of its room, fires (solid tiles) and pillars are
## boxes grown by the radius (Sim.body_fits tests the four points of the body).
static func _ray(sim: Sim, x: int, y: int, aim: int, radius: int) -> Array[int]:
	var c := Geo.cos_u(aim)
	var s := Geo.sin_u(aim)
	var room := ""
	for r: Dictionary in sim.rift["map"]["rooms"]:
		var rx := int(r["x"]) * Grid.TILE
		var ry := int(r["y"]) * Grid.TILE
		if x >= rx and x < rx + int(r["w"]) * Grid.TILE and y >= ry and y < ry + int(r["h"]) * Grid.TILE:
			room = String(r["id"])
	var rect := _room_rect(sim, room)
	var wall := _leave(x, y, c, s, rect[0] + radius, rect[1] + radius, rect[0] + rect[2] - radius, rect[1] + rect[3] - radius)
	var best := wall
	var hit := -1
	for z in sim.braziers:
		var e := _enter_plus(x, y, c, s, z.tx * Grid.TILE, z.ty * Grid.TILE, (z.tx + 1) * Grid.TILE, (z.ty + 1) * Grid.TILE, radius)
		if e >= 0 and e < best:
			best = e
			hit = -1
	for k in sim.pillars.size():
		var p: Dictionary = sim.pillars[k]
		if not bool(p["standing"]):
			continue
		var tx := int(p["tx"]) * Grid.TILE
		var ty := int(p["ty"]) * Grid.TILE
		var e := _enter_plus(x, y, c, s, tx, ty, tx + 2 * Grid.TILE, ty + 2 * Grid.TILE, radius)
		if e >= 0 and e < best:
			best = e
			hit = k
	return [maxi(0, best), hit]


## As _enter for a box grown by `r` along each axis apart (the four points Sim.body_fits tests).
static func _enter_plus(x: int, y: int, c: int, s: int, x0: int, y0: int, x1: int, y1: int, r: int) -> int:
	var a := _enter(x, y, c, s, x0 - r, y0, x1 + r, y1)
	var b := _enter(x, y, c, s, x0, y0 - r, x1, y1 + r)
	if a < 0:
		return b
	if b < 0:
		return a
	return mini(a, b)


## Pixels along (c, s) (16.16) from (x, y) until the point leaves the box, 0 if outside.
static func _leave(x: int, y: int, c: int, s: int, x0: int, y0: int, x1: int, y1: int) -> int:
	var t := 0x7FFFFFFF
	if c > 0:
		t = mini(t, ((x1 - x) << 16) / c)
	elif c < 0:
		t = mini(t, ((x0 - x) << 16) / c)
	if s > 0:
		t = mini(t, ((y1 - y) << 16) / s)
	elif s < 0:
		t = mini(t, ((y0 - y) << 16) / s)
	return maxi(0, t)


## Pixels along (c, s) from (x, y) until the point enters the box: 0 if inside, -1 if never.
static func _enter(x: int, y: int, c: int, s: int, x0: int, y0: int, x1: int, y1: int) -> int:
	var lo := -0x7FFFFFFF
	var hi := 0x7FFFFFFF
	if c == 0:
		if x < x0 or x > x1:
			return -1
	else:
		var a := ((x0 - x) << 16) / c
		var b := ((x1 - x) << 16) / c
		lo = maxi(lo, mini(a, b))
		hi = mini(hi, maxi(a, b))
	if s == 0:
		if y < y0 or y > y1:
			return -1
	else:
		var a := ((y0 - y) << 16) / s
		var b := ((y1 - y) << 16) / s
		lo = maxi(lo, mini(a, b))
		hi = mini(hi, maxi(a, b))
	if lo > hi or hi < 0:
		return -1
	return maxi(0, lo)


# ------------------------------------------------------------------ shapes and paths

static func _in_cone(lx: int, ly: int, aim: int, x: int, y: int, reach: int, arc: int) -> bool:
	var dx := x - lx
	var dy := y - ly
	var d2 := dx * dx + dy * dy
	var r := reach + MARGIN
	if d2 > r * r:
		return false
	if arc >= 128 or d2 <= 4 * MARGIN * MARGIN:
		return true
	var dist := Fx.isqrt(d2)
	var wide := mini(127, arc + 1 + MARGIN * 41 / maxi(1, dist))
	return dx * Geo.cos_u(aim) + dy * Geo.sin_u(aim) >= dist * Geo.cos_u(wide)


## True when the point (whole pixels) is inside threat `t` on step `q`.
static func _inside(sim: Sim, t: Dictionary, x: int, y: int, q: int) -> bool:
	match int(t["shape"]):
		SH_CIRCLE, SH_FIRE:
			var dx := x - int(t["x"])
			var dy := y - int(t["y"])
			var r := int(t["r"]) + MARGIN
			return dx * dx + dy * dy <= r * r
		SH_CONE:
			return _in_cone(int(t["x"]), int(t["y"]), int(t["aim"]), x, y, int(t["r"]), int(t["arc"]))
		SH_CHARGE:
			var travel := mini(int(t["speed"]) * (q - int(t["d0"]) + 1), int(t["len"]))
			if travel < 0:
				return false
			var bx := int(t["x"]) + (Geo.cos_u(int(t["aim"])) * travel >> 16)
			var by := int(t["y"]) + (Geo.sin_u(int(t["aim"])) * travel >> 16)
			var r := int(t["r"]) + MARGIN
			return (x - bx) * (x - bx) + (y - by) * (y - by) <= r * r
		SH_HOWL:
			return not sim.pillar_between(int(t["x"]) << 16, int(t["y"]) << 16, x << 16, y << 16)
		SH_SEG:
			return _seg_dist2(x, y, int(t["x"]), int(t["y"]), int(t["x2"]), int(t["y2"])) <= (int(t["r"]) + MARGIN) * (int(t["r"]) + MARGIN)
		SH_RAY:
			if x == int(t["x"]) and y == int(t["y"]):
				return false
			return _ray(sim, int(t["x"]), int(t["y"]), _heading(x - int(t["x"]), y - int(t["y"])), int(t["r"]))[1] >= 0
	return false


static func _seg_dist2(px: int, py: int, ax: int, ay: int, bx: int, by: int) -> int:
	var vx := bx - ax
	var vy := by - ay
	var len2 := vx * vx + vy * vy
	var wx := px - ax
	var wy := py - ay
	if len2 == 0:
		return wx * wx + wy * wy
	var tt := clampi((wx * vx + wy * vy) * 1024 / len2, 0, 1024)
	var cx := ax + vx * tt / 1024 - px
	var cy := ay + vy * tt / 1024 - py
	return cx * cx + cy * cy


## Free 16.16 pixels a walk can go along heading k x 16 from where the delver stands (to 96 px).
static func _free(sim: Sim, ctx: Dictionary, k: int) -> int:
	var free: Dictionary = ctx["free"]
	if free.has(k):
		return int(free[k])
	var c := Geo.cos_u(k * 16)
	var s := Geo.sin_u(k * 16)
	var dist := 0
	while dist < 96 and sim.body_fits(int(ctx["x16"]) + c * (dist + 4), int(ctx["y16"]) + s * (dist + 4), Delver.RADIUS):
		dist += 4
	free[k] = dist << 16
	return dist << 16


## Where candidate k (-1 stand, 0..15 walk heading k x 16; roll: a dodge that way) puts the
## delver after step q, in whole pixels.
static func _at(sim: Sim, ctx: Dictionary, k: int, q: int, roll: bool = false) -> Array[int]:
	if k < 0:
		return [int(ctx["x"]), int(ctx["y"])]
	var travel := 0
	if roll:
		var px := mini(q, Delver.DODGE_IMMUNE_UNTIL) * Delver.ROLL_IMMUNE_PX
		var rec: Array[int] = [0, 2, 4, 5, 6]
		px += rec[clampi(q - Delver.DODGE_IMMUNE_UNTIL, 0, 4)]
		travel = mini(px << 16, _free(sim, ctx, k))
	else:
		travel = mini((q + 1) * int(ctx["v16"]), _free(sim, ctx, k))
	return [(int(ctx["x16"]) + Fx.mul(Geo.cos_u(k * 16), travel)) >> 16, (int(ctx["y16"]) + Fx.mul(Geo.sin_u(k * 16), travel)) >> 16]


## The first step on which candidate k is caught by `t` (-1 if never). A roll is immune on its
## ticks 1 to 10, except to soft threats, which only weigh positions.
static func _first_hit(sim: Sim, ctx: Dictionary, t: Dictionary, k: int, roll: bool) -> int:
	var q0 := maxi(0, int(t["q0"]))
	var q1 := int(t["q1"])
	var stride := 1 if q1 - q0 <= 12 else 2
	var q := q0
	while q <= q1:
		if not (roll and not bool(t["soft"]) and q >= 1 and q <= Delver.DODGE_IMMUNE_UNTIL):
			var p := _at(sim, ctx, k, q, roll)
			if _inside(sim, t, p[0], p[1], q):
				return q
		if q == q1:
			break
		q = mini(q + stride, q1)
	return -1


## True when a delver standing still until step `from` can still walk out of `t` before it
## lands at step `hit` (eight headings tried).
static func _walk_out(sim: Sim, ctx: Dictionary, t: Dictionary, from: int, hit: int) -> bool:
	var v := int(ctx["v16"])
	for k in range(0, 16, 2):
		var caught := false
		for q in range(hit, int(t["q1"]) + 1):
			var travel := mini((q - from + 1) * v, _free(sim, ctx, k))
			var x := (int(ctx["x16"]) + Fx.mul(Geo.cos_u(k * 16), travel)) >> 16
			var y := (int(ctx["y16"]) + Fx.mul(Geo.sin_u(k * 16), travel)) >> 16
			if _inside(sim, t, x, y, q):
				caught = true
				break
			if int(t["shape"]) != SH_CHARGE:
				break
		if not caught:
			return true
	return false


## True when a roll may start `at` steps after the record lands (stamina, cooldown, not winded).
static func _roll_ready(sim: Sim, d: Delver, ctx: Dictionary, at: int) -> bool:
	return not d.winded and not d.st.stops("roll") and d.stamina100 >= sim.dodge_cost(d) * 100 \
			and sim.tick + int(ctx["lead"]) + at >= d.roll_ready


## True when standing still for `dur` steps leaves time to walk or roll out of every known hit.
static func _commit_ok(sim: Sim, d: Delver, ctx: Dictionary, threats: Array[Dictionary], dur: int) -> bool:
	var can_roll := _roll_ready(sim, d, ctx, dur)
	for t in threats:
		if bool(t["soft"]) and int(t["shape"]) != SH_FIRE and int(t["shape"]) != SH_RAY:
			continue
		var hit := _first_hit(sim, ctx, t, -1, false)
		if hit < 0:
			continue
		if hit <= dur:
			return false
		if int(t["shape"]) == SH_FIRE or int(t["shape"]) == SH_RAY:
			if not _walk_out(sim, ctx, t, dur, hit):
				return false
			continue
		if int(t["shape"]) == SH_HOWL:
			if hit - dur < 60:
				return false
			continue
		if can_roll and hit - dur <= Delver.DODGE_IMMUNE_UNTIL:
			continue
		if not _walk_out(sim, ctx, t, dur, hit):
			return false
	return true


# ------------------------------------------------------------------ acting

## An attack record when the plan's target can be struck now and the moment is safe, else [].
static func _strike(sim: Sim, d: Delver, ctx: Dictionary, plan: Dictionary, threats: Array[Dictionary], patience: int,
		mem: Dictionary) -> PackedByteArray:
	var never := patience == NEVER_DODGES
	var picks: Array[Monster] = []
	var first: Monster = plan.get("target", null)
	if first != null:
		picks.append(first)
	if bool(plan.get("any", true)):
		for m in sim.monsters:
			if m.alive() and m != first:
				picks.append(m)
	var prev := int(ctx["prev"])
	var cold_rec := int(sim.cold_stage(d).get("recovery", 0))
	var ranged := int(d.weapon.get("speed", 0)) > 0
	for m in picks:
		var tx := m.x >> 16
		var ty := m.y >> 16
		var dist := _dist(int(ctx["x"]), int(ctx["y"]), tx, ty)
		if ranged:
			if dist > 150 or (m != first and dist > 110) or not sim.grid.clear_line(d.x, d.y, m.x, m.y):
				continue
			var lead_at := _lead_point(sim, m, int(d.weapon.get("windup", 8)) + dist / maxi(1, int(d.weapon.get("speed", 8))))
			tx = lead_at[0]
			ty = lead_at[1]
		else:
			var slack := 2 + (2 * int(d.weapon.get("windup", 4)) if _moving(sim, m) else 0)
			if dist > int(d.weapon.get("range", 24)) - slack:
				continue
		var aim := _heading(tx - int(ctx["x"]), ty - int(ctx["y"]))
		# An instant active that adds damage, keeping the stamina for a roll.
		if not never and _can_use_active(d) and (prev & Delver.ACTIVE_KEY) == 0 \
				and d.stamina100 >= (int(d.active.get("cost", 0)) + sim.dodge_cost(d)) * 100:
			match d.active_id():
				"shield_bash":
					if dist <= int(d.active.get("range", 24)) - 2:
						return SimInput.pack(0, aim, Delver.ACTIVE_KEY, 0)
				"pinning_shot":
					if ranged and dist <= 140:
						return SimInput.pack(0, aim, Delver.ACTIVE_KEY, 0)
		var dur := int(d.weapon.get("windup", 4)) + int(d.weapon.get("active", 1)) + d.recovery + cold_rec
		if not never:
			if patience > 0 and sim.tick - int(mem["busy"]) <= patience:
				return PackedByteArray()
			if not _commit_ok(sim, d, ctx, threats, dur):
				continue
		return SimInput.pack(0, aim, SimInput.ATTACK, 0)
	return PackedByteArray()


## True when a monster is walking this tick (a warden stalking, a monster closing in).
static func _moving(sim: Sim, m: Monster) -> bool:
	if m.boss():
		return _warden_move(m) == "stalk" and m.w_daze == 0 and m.w_roar == 0 and _far_from_prey(sim, m)
	return m.state == Monster.ST_ENGAGE and m.target >= 0 and _far_from_prey(sim, m)


static func _far_from_prey(sim: Sim, m: Monster) -> bool:
	var best := 0x7FFFFFFF
	for d in sim.delvers:
		if d.alive():
			best = mini(best, Geo.dist2_px(m.x, m.y, d.x, d.y))
	var reach := m.radius + Delver.RADIUS + Warden.STALK_REACH
	return best > reach * reach


## Where a moving monster will be in `ticks` (it walks at its speed along its aim).
static func _lead_point(sim: Sim, m: Monster, ticks: int) -> Array[int]:
	var x := m.x >> 16
	var y := m.y >> 16
	if not _moving(sim, m):
		return [x, y]
	var px := m.move_speed() * ticks / Fx.TICKS
	return [x + (Geo.cos_u(m.aim) * px >> 16), y + (Geo.sin_u(m.aim) * px >> 16)]


## True when the warden stands where his phase's leap takes him and a Charge follows later in
## the cycle (the howl and Icefall are cast from there).
static func _at_leap_point(m: Monster) -> bool:
	var phases: Array = m.def.get("phases", [])
	if m.w_phase >= phases.size() or m.w_roar > 0:
		return false
	var rotation: Array = phases[m.w_phase].get("rotation", [])
	var moves: Dictionary = m.def.get("moves", {})
	var hall: Dictionary = m.def.get("hall", {})
	var to: Array = []
	var charge_at := -1
	for e: Dictionary in rotation:
		var mv: Dictionary = moves.get(String(e["do"]), {})
		if String(mv.get("kind", "")) == "leap":
			to = mv.get("to", [])
		elif String(mv.get("kind", "")) == "charge":
			charge_at = int(e["at"])
	if to.is_empty() or charge_at < 0 or m.w_clock > charge_at:
		return false
	var lx := int(hall.get("x", 0)) + int(to[0])
	var ly := int(hall.get("y", 0)) + int(to[1])
	return Geo.dist2_px(m.x, m.y, lx << 16, ly << 16) <= 40 * 40


## The kind of the warden's move under way ("stalk", "cone" ...).
static func _warden_move(m: Monster) -> String:
	var phases: Array = m.def.get("phases", [])
	if m.w_phase >= phases.size():
		return ""
	var rotation: Array = phases[m.w_phase].get("rotation", [])
	var a := 0
	for k in rotation.size():
		if int(rotation[k]["at"]) <= m.w_clock:
			a = k
	var mv: Dictionary = (m.def.get("moves", {}) as Dictionary).get(String(rotation[a]["do"]), {})
	return String(mv.get("kind", ""))


## A step towards the plan's goal: the best of standing and 16 headings against every noticed
## hit, or a roll when the best still meets one about to land.
static func _step_to(sim: Sim, d: Delver, ctx: Dictionary, plan: Dictionary, threats: Array[Dictionary], aim: int,
		mem: Dictionary, never: bool) -> PackedByteArray:
	var gx := int(plan["gx"])
	var gy := int(plan["gy"])
	var wp := _waypoint(sim, d, gx, gy)
	var x := int(ctx["x"])
	var y := int(ctx["y"])
	var gap := _dist(x, y, gx, gy)
	var seen: Array[Dictionary] = []
	for t in threats:
		if bool(t["seen"]):
			seen.append(t)
	if seen.is_empty():
		if gap <= 2:
			return SimInput.pack(0, aim, 0, 0)
		return SimInput.pack(Geo.move_for(_heading(wp[0] - x, wp[1] - y)), aim, 0, 0)
	var v := maxi(1, int(ctx["v16"]))
	var n := clampi((_dist(x, y, wp[0], wp[1]) << 16) / v, 1, 8)
	var best_k := -1
	var best := 0x7FFFFFFF
	var best_threat := 0
	var real_stand := 0
	for k in range(-1, 16):
		var cost := 0
		for t in seen:
			if _first_hit(sim, ctx, t, k, false) >= 0:
				cost += int(t["cost"])
				if k < 0 and not bool(t["soft"]):
					real_stand += int(t["cost"])
		var p := _at(sim, ctx, k, n - 1)
		var total := cost + _dist(p[0], p[1], wp[0], wp[1]) * 8
		if gap <= 2 and k < 0:
			total -= 4
		if total < best:
			best = total
			best_k = k
			best_threat = cost
	if real_stand >= HIT_LIGHT:
		mem["busy"] = sim.tick
	# Still caught: roll at the last safe tick, or the Striker's Sidestep when the roll is spent.
	if best_threat >= HIT_LIGHT and not never:
		var soon := 0x7FFFFFFF
		for t in seen:
			if not bool(t["soft"]):
				var h := _first_hit(sim, ctx, t, best_k, false)
				if h >= 0:
					soon = mini(soon, h)
		if soon >= 1 and soon <= ROLL_LAST:
			var prev := int(ctx["prev"])
			if _roll_ready(sim, d, ctx, 0) and (prev & SimInput.DODGE) == 0:
				var roll_k := -1
				var roll_best := best_threat
				for k in range(16):
					var cost := 0
					for t in seen:
						if _first_hit(sim, ctx, t, k, true) >= 0:
							cost += int(t["cost"])
					var p := _at(sim, ctx, k, 14, true)
					cost += _dist(p[0], p[1], wp[0], wp[1])
					if cost < roll_best:
						roll_best = cost
						roll_k = k
				if roll_k >= 0:
					mem["busy"] = sim.tick
					return SimInput.pack(roll_k + 1, aim, SimInput.DODGE, 0)
			if d.active_id() == "sidestep" and _can_use_active(d) and (prev & Delver.ACTIVE_KEY) == 0 and best_k >= 0:
				mem["busy"] = sim.tick
				return SimInput.pack(best_k + 1, aim, Delver.ACTIVE_KEY, 0)
	if best_k < 0:
		return SimInput.pack(0, aim, 0, 0)
	return SimInput.pack(best_k + 1, aim, 0, 0)


## The next point on the way to (gx, gy) in whole pixels: straight when the line is clear,
## else along a cached A* path (replanned every REPLAN_EVERY ticks or when the goal moves).
static func _waypoint(sim: Sim, d: Delver, gx: int, gy: int) -> Array[int]:
	if sim.grid.clear_line(d.x, d.y, gx << 16, gy << 16) and _body_line(sim, d.x >> 16, d.y >> 16, gx, gy):
		return [gx, gy]
	var key := [sim.get_instance_id(), d.slot]
	var goal := Grid.tile_of(gx << 16) * 4096 + Grid.tile_of(gy << 16)
	var plan: Dictionary = _plans.get(key, {})
	if plan.is_empty() or int(plan["target"]) != goal or sim.tick - int(plan["tick"]) >= REPLAN_EVERY:
		plan = {"tick": sim.tick, "target": goal, "path": sim.grid.find_path(Grid.tile_of(d.x), Grid.tile_of(d.y),
				Grid.tile_of(gx << 16), Grid.tile_of(gy << 16))}
		_plans[key] = plan
	var path: Array[int] = plan["path"]
	while not path.is_empty():
		var c := sim.grid.centre(path[0])
		if Geo.dist2_px(d.x, d.y, c[0], c[1]) > 64:
			return [c[0] >> 16, c[1] >> 16]
		path.remove_at(0)
	return [gx, gy]


## True when a delver's body fits all along the straight line to (gx, gy) (sampled every 4 px).
static func _body_line(sim: Sim, x: int, y: int, gx: int, gy: int) -> bool:
	var dist := _dist(x, y, gx, gy)
	var n := mini(dist / 4, 24)
	for k in range(1, n + 1):
		if not sim.body_fits((x + (gx - x) * k / n) << 16, (y + (gy - y) * k / n) << 16, Delver.RADIUS):
			return false
	return true


# ------------------------------------------------------------------ the plan

## Where to go, what to strike and what to light: {gx, gy, target, light, any}.
static func _rime_plan(sim: Sim, d: Delver, ctx: Dictionary, threats: Array[Dictionary], mem: Dictionary) -> Dictionary:
	var seal: Dictionary = sim.rift.get("seal", {})
	var room := _objective(sim)
	if room != String(seal.get("room", "")):
		return _room_plan(sim, d, room, mem)
	if sim.first_in < 0:
		return _regroup_plan(sim, d, mem)
	return _hall_plan(sim, d, ctx, threats, mem)


## The room the party must finish next: the one named by the first closed door's rule, else
## the room the rift seals.
static func _objective(sim: Sim) -> String:
	var seal: Dictionary = sim.rift.get("seal", {})
	for door: Dictionary in sim.doors:
		if bool(door["open"]) or typeof(door["opens"]) != TYPE_DICTIONARY:
			continue
		if String(door["id"]) == String(seal.get("shuts", "")) and sim.seal_tick >= 0:
			continue
		var rule: Dictionary = door["opens"]
		return String(rule.get("clear", rule.get("lit", "")))
	return String(seal.get("room", ""))


static func _room_rect(sim: Sim, room: String) -> Array[int]:
	for r: Dictionary in sim.rift["map"]["rooms"]:
		if String(r["id"]) == room:
			return [int(r["x"]) * Grid.TILE, int(r["y"]) * Grid.TILE, int(r["w"]) * Grid.TILE, int(r["h"]) * Grid.TILE]
	return [0, 0, 0, 0]


## This delver's place among the living, in slot order.
static func _rank(sim: Sim, d: Delver) -> int:
	var n := 0
	for other in sim.delvers:
		if other == d:
			return n
		if other.alive():
			n += 1
	return n


## A room before the sealed one: fight what lives there, light its fires (the ones its door
## needs, or to keep warm: the archer lights during a fight), warm at the nearest burning fire.
static func _room_plan(sim: Sim, d: Delver, room: String, mem: Dictionary) -> Dictionary:
	var seal_room := String((sim.rift.get("seal", {}) as Dictionary).get("room", ""))
	var foes: Array[Monster] = []
	for m in sim.monsters:
		if m.alive() and String(m.def.get("room", "")) == room:
			foes.append(m)
	var unlit: Array[Brazier] = []
	var lit: Array[Brazier] = []
	for z in sim.braziers:
		if z.room == seal_room:
			continue
		if z.lit():
			lit.append(z)
		elif z.state == Brazier.UNLIT and z.room == room:
			unlit.append(z)
	var target: Monster = null if foes.is_empty() else _pick_foe(sim, d, foes)
	var needs_fire := false
	for door: Dictionary in sim.doors:
		if not bool(door["open"]) and typeof(door["opens"]) == TYPE_DICTIONARY and String((door["opens"] as Dictionary).get("lit", "")) == room:
			needs_fire = true
	if not unlit.is_empty():
		if foes.is_empty() and (needs_fire or lit.is_empty()):
			var mine: Brazier = unlit[_rank(sim, d) % unlit.size()]
			var stand := _beside(sim, mine)
			return {"gx": stand[0], "gy": stand[1], "light": mine, "target": null, "travel": true}
		if not foes.is_empty() and d.slot == _lighter(sim, _tank(sim)) and not _hunted(sim, d):
			var near := _nearest_fire(d, unlit)
			var stand := _beside(sim, near)
			return {"gx": stand[0], "gy": stand[1], "light": near, "target": target, "travel": true}
	if bool(mem["warm"]) and not lit.is_empty():
		var spot := _beside(sim, _nearest_fire(d, lit))
		return {"gx": spot[0], "gy": spot[1], "target": target, "travel": true}
	if target != null:
		var goal := _approach(sim, d, target)
		return {"gx": goal[0], "gy": goal[1], "target": target}
	if not lit.is_empty():
		var spot := _beside(sim, _nearest_fire(d, lit))
		return {"gx": spot[0], "gy": spot[1], "target": null}
	var rect := _room_rect(sim, room)
	return {"gx": rect[0] + rect[2] / 2, "gy": rect[1] + rect[3] / 2, "target": null}


## True when an awake monster is closing on this delver (within 64 px and aimed at it).
static func _hunted(sim: Sim, d: Delver) -> bool:
	for m in sim.monsters:
		if m.alive() and m.target == d.slot and m.state != Monster.ST_IDLE and not m.boss() 				and Geo.dist2_px(d.x, d.y, m.x, m.y) < 64 * 64:
			return true
	return false


static func _nearest_fire(d: Delver, fires: Array[Brazier]) -> Brazier:
	var near := fires[0]
	for z in fires:
		if Geo.dist2_px(d.x, d.y, z.x(), z.y()) < Geo.dist2_px(d.x, d.y, near.x(), near.y()):
			near = z
	return near


## A standing point beside a fire (one tile off it, towards its room's middle) in whole pixels.
static func _beside(sim: Sim, z: Brazier) -> Array[int]:
	var rect := _room_rect(sim, z.room)
	var mx := rect[0] + rect[2] / 2
	var my := rect[1] + rect[3] / 2
	var zx := z.x() >> 16
	var zy := z.y() >> 16
	var h := _heading(mx - zx, my - zy)
	for turn: int in [0, 16, -16, 32, -32, 64, -64]:
		var x := zx + (Geo.cos_u(h + turn) * 15 >> 16)
		var y := zy + (Geo.sin_u(h + turn) * 15 >> 16)
		if sim.body_fits(x << 16, y << 16, Delver.RADIUS):
			return [x, y]
	return [zx, zy + Grid.TILE]


## The foe to fight: one closing on this delver, else the one nearest the party's holder.
static func _pick_foe(sim: Sim, d: Delver, foes: Array[Monster]) -> Monster:
	var tank := _tank(sim)
	var anchor := d if tank < 0 else sim.delvers[tank]
	var best: Monster = null
	var best_score := 0x7FFFFFFFFFFF
	for m in foes:
		var score := Geo.dist2_px(anchor.x, anchor.y, m.x, m.y)
		if m.target == d.slot and m.state != Monster.ST_IDLE and Geo.dist2_px(d.x, d.y, m.x, m.y) < 72 * 72:
			score -= 0x10000000
		if m.state == Monster.ST_IDLE:
			score += 0x1000000
		if best == null or score < best_score:
			best = m
			best_score = score
	return best


## Where to stand to strike `m`: melee just inside its reach, an archer at its standoff.
static func _approach(sim: Sim, d: Delver, m: Monster) -> Array[int]:
	var mx := m.x >> 16
	var my := m.y >> 16
	var x := d.x >> 16
	var y := d.y >> 16
	var dist := _dist(mx, my, x, y)
	var h := _heading(x - mx, y - my)
	if int(d.weapon.get("speed", 0)) > 0:
		if dist >= 64 and dist <= 140 and sim.grid.clear_line(d.x, d.y, m.x, m.y):
			return [x, y]
		for turn: int in [0, 16, -16, 32, -32, 48, -48, 64, -64]:
			var px := mx + (Geo.cos_u(h + turn) * STANDOFF >> 16)
			var py := my + (Geo.sin_u(h + turn) * STANDOFF >> 16)
			if sim.body_fits(px << 16, py << 16, Delver.RADIUS) and sim.grid.clear_line(m.x, m.y, px << 16, py << 16):
				return [px, py]
		return [mx, my]
	var reach := int(d.weapon.get("range", 24)) - 6
	return [mx + (Geo.cos_u(h) * reach >> 16), my + (Geo.sin_u(h) * reach >> 16)]


## Before the sealed room: the party gathers at the fire nearest its door (the first of them
## lights it), warms there, and walks in together once everyone stands warm beside it.
static func _regroup_plan(sim: Sim, d: Delver, mem: Dictionary) -> Dictionary:
	var seal: Dictionary = sim.rift.get("seal", {})
	var seal_room := String(seal.get("room", ""))
	var door: Dictionary = {}
	for k: Dictionary in sim.doors:
		if String(k["id"]) == String(seal.get("shuts", "")):
			door = k
	var rect := _room_rect(sim, seal_room)
	var dx := (int(door.get("x", 0)) * 2 + int(door.get("w", 2))) * Grid.TILE / 2
	var dy := (int(door.get("y", 0)) * 2 + int(door.get("h", 2))) * Grid.TILE / 2
	var h := _heading(dx - (rect[0] + rect[2] / 2), dy - (rect[1] + rect[3] / 2))
	var inside := {"gx": dx - (Geo.cos_u(h) * 48 >> 16), "gy": dy - (Geo.sin_u(h) * 48 >> 16), "target": null}
	var fire: Brazier = null
	for z in sim.braziers:
		if z.room != seal_room and z.state != Brazier.SPENT:
			if fire == null or Geo.dist2_px(z.x(), z.y(), dx << 16, dy << 16) < Geo.dist2_px(fire.x(), fire.y(), dx << 16, dy << 16):
				fire = z
	var gx := dx + (Geo.cos_u(h) * 28 >> 16)
	var gy := dy + (Geo.sin_u(h) * 28 >> 16)
	var near := 24
	if fire != null:
		var spot := _beside(sim, fire)
		gx = spot[0]
		gy = spot[1]
		near = 40
	if bool(mem["go"]):
		return inside
	for other in sim.delvers:
		if other.alive() and (other.cold > 2 * WARM_UNTIL or Geo.dist2_px(other.x, other.y, gx << 16, gy << 16) > near * near):
			var lights := fire != null and not fire.lit() and _rank(sim, d) == 0
			return {"gx": gx, "gy": gy, "target": null, "light": fire if lights else null, "travel": true}
	mem["go"] = true                 # everyone is warm and here: walk in together, no turning back
	return inside


## The party's holder: the guard-weapon delver, else the sturdiest melee, else the first standing.
static func _tank(sim: Sim) -> int:
	var best := -1
	for d in sim.delvers:
		if d.alive() and int(d.weapon.get("guard", 0)) == 1:
			return d.slot
	for d in sim.delvers:
		if d.alive() and int(d.weapon.get("speed", 0)) == 0 and (best < 0 or d.max_hp > sim.delvers[best].max_hp):
			best = d.slot
	if best < 0:
		for d in sim.delvers:
			if d.alive():
				return d.slot
	return best


## Who lights the next fire: the standing archer who is not the holder, else the first other.
static func _lighter(sim: Sim, tank: int) -> int:
	for d in sim.delvers:
		if d.alive() and d.slot != tank and int(d.weapon.get("speed", 0)) > 0:
			return d.slot
	for d in sim.delvers:
		if d.alive() and d.slot != tank:
			return d.slot
	return tank


static func _warden(sim: Sim) -> Monster:
	for m in sim.monsters:
		if m.alive() and String(m.def.get("behaviour", "")) == "warden":
			return m
	return null


## The fire the hall fight stands by: the burning one nearest the warden (more burn left on a tie).
static func _fight_fire(sim: Sim, room: String, bx: int, by: int) -> Brazier:
	var best: Brazier = null
	var best_d := 0
	for z in sim.braziers:
		if z.room != room or not z.lit():
			continue
		var dist := Geo.dist2_px(z.x(), z.y(), bx, by)
		if best == null or dist < best_d or (dist == best_d and z.ticks_left > best.ticks_left):
			best = z
			best_d = dist
	return best


## The fire to light now: when the home fire is nearly out (RELIGHT_AT) or none burns, the
## unlit one nearest it (nearest the warden when none burns) that is not out of use.
static func _next_fire(sim: Sim, room: String, home: Brazier, bx: int, by: int) -> Brazier:
	var nx := bx
	var ny := by
	if home != null:
		if home.ticks_left > RELIGHT_AT:
			return null
		for z in sim.braziers:
			if z.room == room and z.lit() and z != home and z.ticks_left > RELIGHT_AT:
				return null
		nx = home.x()
		ny = home.y()
	var best: Brazier = null
	for z in sim.braziers:
		if z.room == room and z.state == Brazier.UNLIT:
			if best == null or Geo.dist2_px(z.x(), z.y(), nx, ny) < Geo.dist2_px(best.x(), best.y(), nx, ny):
				best = z
	return best


## The home fire: the burning one with the most burn left (the archer stands by it, so the
## warden's Charges bring the fight there).
static func _home_fire(sim: Sim, room: String) -> Brazier:
	var best: Brazier = null
	for z in sim.braziers:
		if z.room == room and z.lit() and (best == null or z.ticks_left > best.ticks_left):
			best = z
	return best


## The warden's hall: shelter before a howl, light the next fire, warm up, then the formation:
## the holder at his side, the striker at his rear, the archer in the pocket behind the home
## fire, so that he is the farthest and the warden's Charge at him ends on that fire.
static func _hall_plan(sim: Sim, d: Delver, ctx: Dictionary, threats: Array[Dictionary], mem: Dictionary) -> Dictionary:
	var room := String((sim.rift.get("seal", {}) as Dictionary).get("room", ""))
	var boss := _warden(sim)
	if boss == null:
		return _spoils_plan(sim, d)
	var x := int(ctx["x"])
	var y := int(ctx["y"])
	var tank := _tank(sim)
	var home := _home_fire(sim, room)
	var near := _fight_fire(sim, room, boss.x, boss.y)
	var v := maxi(1, int(ctx["v16"]))
	# A howl: be in a pillar's shadow on the tick it resolves.
	for t in threats:
		if int(t["shape"]) == SH_HOWL:
			var shelter := _shelter(sim, d, int(t["x"]), int(t["y"]))
			if not shelter.is_empty():
				var trip := (_dist(x, y, shelter[0], shelter[1]) << 16) / v
				if int(t["q0"]) <= trip * 5 / 4 + 20:
					return {"gx": shelter[0], "gy": shelter[1], "target": boss, "travel": true}
	# The next fire, lit by its lighter before the home fire goes out.
	var lighter := _lighter(sim, tank)
	var next: Brazier = null
	if sim.seal_tick >= 0:           # the seal lights the first one
		next = _next_fire(sim, room, home, boss.x, boss.y)
	if next != null and lighter == d.slot:
		var stand := _beside(sim, next)
		return {"gx": stand[0], "gy": stand[1], "light": next, "target": boss, "travel": true}
	# Cold: the burning fire nearest the warden (or this delver, when none is near him).
	var warm := near
	if warm == null or Geo.dist2_px(warm.x(), warm.y(), boss.x, boss.y) > NEAR_FIRE * NEAR_FIRE:
		warm = _fight_fire(sim, room, d.x, d.y)
	var melee := int(d.weapon.get("speed", 0)) == 0
	var stalking := _warden_move(boss) == "stalk" and boss.w_daze == 0 and boss.w_roar == 0
	if bool(mem["warm"]) and warm != null and Geo.dist2_px(d.x, d.y, warm.x(), warm.y()) > 50 * 50:
		var bf := _dist(boss.x >> 16, boss.y >> 16, warm.x() >> 16, warm.y() >> 16)
		if melee and bf <= 70:
			# Warm and still in reach: his side towards the fire.
			var hf := _heading((warm.x() - boss.x) >> 16, (warm.y() - boss.y) >> 16)
			var post := TANK_POST if d.slot == tank else REAR_POST
			return {"gx": (boss.x >> 16) + (Geo.cos_u(hf) * post >> 16), "gy": (boss.y >> 16) + (Geo.sin_u(hf) * post >> 16), "target": boss}
		if d.slot != tank or stalking or d.cold >= 2 * WARM_FROM:
			var spot := _beside(sim, warm)
			return {"gx": spot[0], "gy": spot[1], "target": boss, "travel": true}
	# The warden at his leap point, far from the home fire, with a Charge still to come: the
	# melee wait on the home fire's near side for the Charge at the archer to bring him back.
	if melee and home != null and _at_leap_point(boss) and Geo.dist2_px(boss.x, boss.y, home.x(), home.y()) > 120 * 120:
		var hc := _heading((boss.x - home.x()) >> 16, (boss.y - home.y()) >> 16)
		var wait_r := 36 if d.slot == tank else 48
		var wx := (home.x() >> 16) + (Geo.cos_u(hc) * wait_r >> 16)
		var wy := (home.y() >> 16) + (Geo.sin_u(hc) * wait_r >> 16)
		if sim.body_fits(wx << 16, wy << 16, Delver.RADIUS):
			return {"gx": wx, "gy": wy, "target": boss}
	if d.slot == tank:
		# Walk a stalking warden back to the home fire; else hold him at his side.
		if home != null and stalking and Geo.dist2_px(boss.x, boss.y, home.x(), home.y()) > FAR_FROM_FIRE * FAR_FROM_FIRE:
			var lead_to := _beside(sim, home)
			return {"gx": lead_to[0], "gy": lead_to[1], "target": boss}
		return _hold_plan(sim, d, boss, near)
	var adds: Array[Monster] = []
	for m in sim.monsters:
		if m.alive() and m != boss and String(m.def.get("room", "")) == room:
			adds.append(m)
	if not adds.is_empty() and (int(d.weapon.get("speed", 0)) == 0 or _hunted(sim, d) or home == null):
		var target := _pick_foe(sim, d, adds)
		var goal := _approach(sim, d, target)
		return {"gx": goal[0], "gy": goal[1], "target": target}
	var tank_d := 0x7FFFFFFF
	if tank >= 0 and tank != d.slot:
		tank_d = _dist(boss.x >> 16, boss.y >> 16, sim.delvers[tank].x >> 16, sim.delvers[tank].y >> 16)
	if int(d.weapon.get("speed", 0)) > 0:
		var charge_due := false
		for t in threats:
			if int(t["shape"]) == SH_CHARGE:
				charge_due = true
		var spot := _pocket(sim, d, boss, home, tank_d, mem, charge_due)
		# The pocket is what keeps the fight by the fire and the pillars whole when a Charge
		# locks: with one due, walk there before shooting again.
		var far_off := _dist(x, y, spot[0], spot[1]) > 30
		return {"gx": spot[0], "gy": spot[1], "target": boss if adds.is_empty() else _pick_foe(sim, d, adds),
				"travel": far_off}
	var rear := _rear_spot(sim, boss, tank_d)
	return {"gx": rear[0], "gy": rear[1], "target": boss}


## The holder: beside the warden, square to the fire next to him (the side with more room), so
## his Cleave at the holder sweeps neither the fire's pocket nor his rear.
static func _hold_plan(sim: Sim, d: Delver, boss: Monster, fire: Brazier) -> Dictionary:
	var bx := boss.x >> 16
	var by := boss.y >> 16
	var rect := _room_rect(sim, String((sim.rift.get("seal", {}) as Dictionary).get("room", "")))
	var mx := rect[0] + rect[2] / 2
	var my := rect[1] + rect[3] / 2
	var h := _heading((d.x >> 16) - bx, (d.y >> 16) - by)
	if fire != null and Geo.dist2_px(fire.x(), fire.y(), boss.x, boss.y) <= NEAR_FIRE * NEAR_FIRE:
		var hf := _heading((fire.x() >> 16) - bx, (fire.y() >> 16) - by)
		var best := -1
		for side: int in [64, -64]:
			var hs := (hf + side) & 255
			var px := bx + (Geo.cos_u(hs) * TANK_POST >> 16)
			var py := by + (Geo.sin_u(hs) * TANK_POST >> 16)
			var room_left := -_dist(px, py, mx, my)
			if not sim.body_fits(px << 16, py << 16, Delver.RADIUS):
				room_left -= 10000
			if best < 0 or room_left > best:
				best = room_left
				h = hs
	return {"gx": bx + (Geo.cos_u(h) * TANK_POST >> 16), "gy": by + (Geo.sin_u(h) * TANK_POST >> 16), "target": boss}


## The archer's pocket: a point near the home fire with a clear shot at the warden, out of his
## front, farther from him than the holder, where his Charge would stop short of it (on the
## fire or a wall, never a pillar). Kept for SPOT_EVERY ticks.
static func _pocket(sim: Sim, d: Delver, boss: Monster, home: Brazier, tank_d: int, mem: Dictionary, charge_due: bool) -> Array[int]:
	if sim.tick - int(mem["spot_t"]) < SPOT_EVERY:
		var kept: Array = mem["spot"]
		return [int(kept[0]), int(kept[1])]
	var bx := boss.x >> 16
	var by := boss.y >> 16
	var best: Array[int] = [d.x >> 16, d.y >> 16]
	var best_score := -0x7FFFFFFF
	var cx := bx if home == null else home.x() >> 16
	var cy := by if home == null else home.y() >> 16
	for ring: int in ([STANDOFF] if home == null else [26, 40, 54]):
		for k in range(0, 256, 16):
			var px := cx + (Geo.cos_u(k) * ring >> 16)
			var py := cy + (Geo.sin_u(k) * ring >> 16)
			if not sim.body_fits(px << 16, py << 16, Delver.RADIUS):
				continue
			var bd := _dist(px, py, bx, by)
			if tank_d != 0x7FFFFFFF and bd < tank_d + 14:
				continue
			var score := -_dist(px, py, d.x >> 16, d.y >> 16) / 2
			if not sim.grid.clear_line(px << 16, py << 16, boss.x, boss.y):
				score -= 1500
			if Geo.angle_diff(boss.aim, _heading(px - bx, py - by)) < 56:
				score -= 2000
			var ray := _ray(sim, bx, by, _heading(px - bx, py - by), boss.radius)
			if ray[1] >= 0:
				score -= 6000
			elif ray[0] > bd + 24:
				score -= 400                 # a Charge would run past: the fight leaves the fire
			if bd < 40:
				score -= 600
			if score > best_score:
				best_score = score
				best = [px, py]
	# No Charge due and the warden out of bow range from the pocket: shoot from nearer, on the
	# home side.
	if not charge_due and home != null and _dist(best[0], best[1], bx, by) > 140:
		var hx := home.x() >> 16
		var hy := home.y() >> 16
		var near_score := -0x7FFFFFFF
		for k in range(0, 256, 16):
			var px := bx + (Geo.cos_u(k) * 110 >> 16)
			var py := by + (Geo.sin_u(k) * 110 >> 16)
			if not sim.body_fits(px << 16, py << 16, Delver.RADIUS) or not sim.grid.clear_line(px << 16, py << 16, boss.x, boss.y):
				continue
			var score := -_dist(px, py, hx, hy)
			if Geo.angle_diff(boss.aim, _heading(px - bx, py - by)) < 56:
				score -= 2000
			if score > near_score:
				near_score = score
				best = [px, py]
	mem["spot_t"] = sim.tick
	mem["spot"] = best
	return best


## Behind the warden: opposite his aim, just outside the holder (but always in reach).
static func _rear_spot(sim: Sim, boss: Monster, tank_d: int) -> Array[int]:
	var bx := boss.x >> 16
	var by := boss.y >> 16
	var post := REAR_POST
	if tank_d != 0x7FFFFFFF:
		post = clampi(tank_d + 4, REAR_POST, 19)
	for turn: int in [0, 24, -24, 48, -48]:
		var h := (boss.aim + 128 + turn) & 255
		var px := bx + (Geo.cos_u(h) * post >> 16)
		var py := by + (Geo.sin_u(h) * post >> 16)
		if sim.body_fits(px << 16, py << 16, Delver.RADIUS):
			return [px, py]
	return [bx, by]


## The shadow point of a standing pillar for a howl from (cx, cy): the nearest, weighted
## towards the home fire the fight returns to.
static func _shelter(sim: Sim, d: Delver, cx: int, cy: int) -> Array[int]:
	var k := _shelter_pillar(sim, d, cx, cy, [] as Array[int])
	if k < 0:
		return []
	return _shadow_point(sim, k, cx, cy)


static func _shelter_pillar(sim: Sim, d: Delver, cx: int, cy: int, taken: Array[int]) -> int:
	var best := -1
	var best_d := 0x7FFFFFFF
	for k in sim.pillars.size():
		if taken.has(k) or not bool(sim.pillars[k]["standing"]):
			continue
		var pt := _shadow_point(sim, k, cx, cy)
		if pt.is_empty():
			continue
		var dist := _dist(d.x >> 16, d.y >> 16, pt[0], pt[1])
		var home := _home_fire(sim, String((sim.rift.get("seal", {}) as Dictionary).get("room", "")))
		if home != null:
			dist += _dist(home.x() >> 16, home.y() >> 16, pt[0], pt[1]) / 2
		if dist < best_d:
			best_d = dist
			best = k
	return best


## The point 30 px beyond pillar k from (cx, cy), when it fits and lies in the pillar's shadow.
static func _shadow_point(sim: Sim, k: int, cx: int, cy: int) -> Array[int]:
	var p: Dictionary = sim.pillars[k]
	var px := (int(p["tx"]) + 1) * Grid.TILE
	var py := (int(p["ty"]) + 1) * Grid.TILE
	var h := _heading(px - cx, py - cy)
	var sx := px + (Geo.cos_u(h) * 30 >> 16)
	var sy := py + (Geo.sin_u(h) * 30 >> 16)
	if not sim.body_fits(sx << 16, sy << 16, Delver.RADIUS) or not sim.pillar_between(cx << 16, cy << 16, sx << 16, sy << 16):
		return []
	return [sx, sy]


## After the clear: walk to this delver's held orb or item.
static func _spoils_plan(sim: Sim, d: Delver) -> Dictionary:
	var gx := d.x >> 16
	var gy := d.y >> 16
	var best := 0x7FFFFFFF
	for o in sim.orbs_for(d.slot):
		var dist := Geo.dist2_px(d.x, d.y, o.x, o.y)
		if dist < best:
			best = dist
			gx = o.x >> 16
			gy = o.y >> 16
	for it in sim.items:
		if it.on_ground and not it.held and (it.owner < 0 or it.owner == d.slot):
			var dist := Geo.dist2_px(d.x, d.y, it.x, it.y)
			if dist < best:
				best = dist
				gx = it.x >> 16
				gy = it.y >> 16
	return {"gx": gx, "gy": gy, "target": null, "any": false}
