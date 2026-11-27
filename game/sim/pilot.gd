class_name Pilot
## A scripted player: produces the input record a simple bot would send this tick.
## Used by tests, by the shared vectors, by offline play (bots fill empty slots) and,
## by pilot_run.gd for the reference pilots of the Margin Rule test (T-029). Reads sim views only.

## Patience sentinel: a pilot that never dodges a telegraph.
const NEVER_DODGES := -1

const _ORB_TOUCH_PX := Orb.RADIUS + Delver.RADIUS


## Walk to the nearest living monster, face it, and attack when in reach.
## The simple reference pilot used by the golden hash and the determinism test.
## Do not change outputs here: the golden hash, the shared vectors and every `Pilot.row` test
## depend on it tick-for-tick.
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
	var reach: int = int(d.weapon.get("range", 24)) - 4
	if best > reach * reach:
		return SimInput.pack(Geo.move_for(aim), aim, 0, 0)
	return SimInput.pack(0, aim, SimInput.ATTACK, 0)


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
## Cave rooms, braziers, Winter Howl pillars and Hoarfang's patterns depend on content that
## is not yet landed (T-028, T-009); those branches will be added as that content arrives.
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
		if not pick.is_empty():
			var away: int = int(pick["from"])
			if d.stamina30 >= Delver.DODGE_COST * 30 and not d.winded:
				return SimInput.pack(Geo.move_for(away), away, SimInput.DODGE, 0)
			if _can_use_active(d) and d.active_id() == "sidestep":
				return SimInput.pack(Geo.move_for(away), away, Delver.ACTIVE_KEY, 0)
	# Nearest living monster (approach target) and nearest visible orb (loot target).
	var target: Monster = _nearest_monster(sim, d)
	var orb: Orb = _nearest_orb(sim, d)
	if target == null and orb == null:
		return SimInput.neutral()
	var m_d2 := 0x7FFFFFFF if target == null else Geo.dist2_px(d.x, d.y, target.x, target.y)
	var o_d2 := 0x7FFFFFFF if orb == null else Geo.dist2_px(d.x, d.y, orb.x, orb.y)
	if orb != null and o_d2 <= m_d2:
		var aim := Geo.heading(d.x, d.y, orb.x, orb.y)
		if o_d2 <= _ORB_TOUCH_PX * _ORB_TOUCH_PX:
			return SimInput.pack(0, aim, 0, 0)         # standing on it: the step absorbs it
		return SimInput.pack(Geo.move_for(aim), aim, 0, 0)
	var aim_m := Geo.heading(d.x, d.y, target.x, target.y)
	var reach: int = int(d.weapon.get("range", 24)) - 4
	if m_d2 > reach * reach:
		return SimInput.pack(Geo.move_for(aim_m), aim_m, 0, 0)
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
		if not Geo.in_arc(mx, my, aim, d.x, d.y, range_px, arc):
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
	for o in sim.orbs_for(d.slot):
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
