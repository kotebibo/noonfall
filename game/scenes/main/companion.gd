class_name Companion
## Offline party bots that play like allies (T-190). SheetDriver asks it for every bot slot of an
## offline party run; the record goes through the normal input row, so the simulation sees an
## ordinary player. Reads the simulation only (and Pilot's read-only helpers); never writes to it.
## Online and staked runs never use it, and the reference pilot (Pilot.decide) is untouched.
##
## Each tick, in order:
##  1. Survive: step (or roll) out of a telegraphed shape, a ground mark or a sprung trap before
##     it lands; roll off a monster's shot; the Vanguard raises its shield to a light blow.
##  2. Heal (the Mender): Mend whoever is lowest, the player first when near.
##  3. Retreat a little when badly hurt and something is on it.
##  4. Catch up when left behind (sprinting when far).
##  5. Assist: the monster the player is fighting or aiming at, else one on the player, else one
##     on itself; melee closes in, the Ranger and the Caster keep their distance.
##  6. Follow: a post a little behind the player, so it never walks off alone.
## Every step it takes avoids traps the party has seen and shapes about to land, and a bot that
## has not moved for a while slides round whatever holds it.

const LEASH_PX := 64             # an idle companion walks back once this far from the player
const FAR_PX := 150              # beyond this it drops a fight and catches up
const SPRINT_PX := 210           # beyond this it sprints
const ENGAGE_PX := 150           # it fights monsters this near the player...
const SELF_PX := 72              # ...or awake ones this near itself
const THREAT_PX := 240           # ...or ones this near the player that are fighting it or this bot
const LOOK_TICKS := 18           # shapes landing this soon are stepped out of
const ROLL_AT := 6               # roll once a hit this close cannot be walked out of
const LOW_PCT := 35              # under this a companion backs off whatever is on it
const HEAL_PCT := 70             # the Mender mends an ally under this
const HEAL_LEAD_PCT := 85        # or the player under this
const KITE_PX := 56              # the Ranger and the Caster step back inside this
const DANGER_PX := 200           # monsters farther than this are not read for telegraphs
const STUCK_TICKS := 40
const SLIDE_TICKS := 18
const POSTS: Array[Array] = [[-30, 26], [30, 26], [-58, 40], [58, 40]]   # [turn from behind, px]

static var _run: int = 0
static var _mem: Dictionary = {}     # slot -> memory
static var _lead: Dictionary = {}    # the player's last place and heading


## One C2 record for the bot in `slot`, following the delver in `leader_slot`.
static func decide(sim: Sim, slot: int, leader_slot: int) -> PackedByteArray:
	if slot < 0 or slot >= sim.delvers.size():
		return SimInput.neutral()
	if sim.get_instance_id() != _run:
		_run = sim.get_instance_id()
		_mem.clear()
		_lead.clear()
	var d := sim.delvers[slot]
	if not d.alive():
		return SimInput.neutral()
	var mem: Dictionary = _mem.get(slot, {})
	if mem.is_empty():
		mem = {"ax": d.x, "ay": d.y, "at": sim.tick, "slide": -1, "flip": 1, "focus": -1, "sprint": false}
		_mem[slot] = mem
	var lead := _leader(sim, leader_slot)
	_track(sim, lead)
	mem["sprint"] = false
	var rec := _choose(sim, d, lead, mem)
	rec = _unstick(sim, d, rec, mem)
	return _release(d, rec, bool(mem["sprint"]))


# ------------------------------------------------------------------ the choice

static func _choose(sim: Sim, d: Delver, lead: Delver, mem: Dictionary) -> PackedByteArray:
	var foe := _focus(sim, d, lead, mem)
	var aim := d.aim if foe == null else Geo.heading(d.x, d.y, foe.x, foe.y)
	var dangers := _dangers(sim, d)
	var dodge := _survive(sim, d, lead, dangers, aim)
	if not dodge.is_empty():
		return dodge
	if d.state != Delver.ST_IDLE:
		# A swing or a roll under way: keep facing, hold the attack if the foe is still in reach.
		return SimInput.pack(0, aim, SimInput.ATTACK if foe != null and _in_reach(sim, d, foe) else 0, 0)
	if d.class_id == "mender":
		var mend := _mend(sim, d, lead, dangers)
		if not mend.is_empty():
			return mend
	var gap := 0 if lead == d else _dist(d.x, d.y, lead.x, lead.y)
	if d.hp * 100 < d.max_hp * LOW_PCT:
		var back := _back_off(sim, d, lead, dangers, aim, 60)
		if not back.is_empty():
			return back
	if lead != d and gap > FAR_PX:
		return _go(sim, d, lead.x, lead.y, -5000 - lead.slot, dangers, gap > SPRINT_PX and _clear_of_foes(sim, d, 80), mem)
	if foe != null:
		return _fight(sim, d, lead, foe, dangers, mem)
	return _follow(sim, d, lead, dangers, mem)


## The delver to follow: the player while standing, else the lowest living slot.
static func _leader(sim: Sim, leader_slot: int) -> Delver:
	if leader_slot >= 0 and leader_slot < sim.delvers.size() and sim.delvers[leader_slot].alive():
		return sim.delvers[leader_slot]
	for o in sim.delvers:
		if o.alive():
			return o
	return sim.delvers[0]


## The player's walking heading, so the posts sit behind where it is going.
static func _track(sim: Sim, lead: Delver) -> void:
	if int(_lead.get("tick", -1)) == sim.tick and int(_lead.get("slot", -1)) == lead.slot:
		return
	if int(_lead.get("slot", -1)) != lead.slot:
		_lead = {"slot": lead.slot, "x": lead.x, "y": lead.y, "h": lead.aim}
	_lead["tick"] = sim.tick
	if _dist(lead.x, lead.y, int(_lead["x"]), int(_lead["y"])) >= 6:
		_lead["h"] = Geo.heading(int(_lead["x"]), int(_lead["y"]), lead.x, lead.y)
		_lead["x"] = lead.x
		_lead["y"] = lead.y


# ------------------------------------------------------------------ survive

## Shapes about to land: telegraphed attacks and ground marks (Pilot's own reading of them),
## and sprung traps. Pixel coordinates, Pilot's threat format.
static func _dangers(sim: Sim, d: Delver) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all: Array[Dictionary] = []
	for mk: Dictionary in sim.marks:
		var r := int(mk["land"]) - sim.tick
		all.append({"shape": Pilot.SH_CIRCLE, "x": int(mk["x"]) >> 16, "y": int(mk["y"]) >> 16, "r": int(mk["radius"]),
				"q0": r, "q1": r, "cost": Pilot.HIT_HEAVY, "seen": true, "soft": false})
	for m in sim.monsters:
		# Only what is swinging near this delver (the whole floor's monsters would cost too much).
		if not m.alive() or Geo.dist2_px(d.x, d.y, m.x, m.y) > DANGER_PX * DANGER_PX:
			continue
		if String(m.def.get("behaviour", "")) == "warden":
			Pilot._warden_threats(sim, d, m, 0, 0, all)
		elif m.state == Monster.ST_WINDUP or m.state == Monster.ST_ACTIVE:
			Pilot._monster_threats(sim, d, m, 0, 0, all)
	for t in all:
		if bool(t.get("seen", false)) and not bool(t.get("soft", false)) and int(t["q0"]) <= LOOK_TICKS \
				and int(t["shape"]) != Pilot.SH_HOWL and int(t["shape"]) != Pilot.SH_RAY:
			out.append(t)
	for trap in sim.traps:
		if trap.state == Trap.CLICKED:
			var r := int(trap.def.get("area", trap.def.get("radius", 8)))
			out.append({"shape": Pilot.SH_CIRCLE, "x": trap.x() >> 16, "y": trap.y() >> 16, "r": r,
					"q0": trap.spring_left, "q1": trap.spring_left, "cost": Pilot.HIT_HEAVY, "seen": true, "soft": false})
	return out


static func _survive(sim: Sim, d: Delver, lead: Delver, dangers: Array[Dictionary], aim: int) -> PackedByteArray:
	var can_roll := not d.winded and d.stamina() >= sim.dodge_cost(d) and not d.st.stops("move")
	var shot := Pilot._projectile_threat(sim, d, ROLL_AT + 2)
	if not shot.is_empty() and can_roll and int(shot["remaining"]) <= ROLL_AT:
		var side := int(shot["from"])
		if not sim.body_fits(d.x + Geo.cos_u(side) * 16, d.y + Geo.sin_u(side) * 16, Delver.RADIUS):
			side = (side + 128) & 255
		return SimInput.pack(Geo.move_for(side), aim, SimInput.DODGE, 0)
	var hit: Dictionary = {}
	var px := d.x >> 16
	var py := d.y >> 16
	for t in dangers:
		if not _worth_dodging(d, t):
			continue
		if Pilot._inside(sim, t, px, py, int(t["q0"])) and (hit.is_empty() or int(t["q0"]) < int(hit["q0"])):
			hit = t
	if hit.is_empty():
		return PackedByteArray()
	var q := maxi(0, int(hit["q0"]))
	var way := _escape(sim, d, lead, dangers)
	# The Vanguard takes a light blow on its shield rather than leave the player's side.
	if d.class_id == "vanguard" and int(hit["cost"]) != Pilot.HIT_HEAVY and not d.winded and int(d.weapon.get("guard", 0)) == 1 \
			and d.stamina() >= 20 and (way.is_empty() or q <= 4):
		var from := Geo.heading(d.x, d.y, int(hit["x"]) << 16, int(hit["y"]) << 16)
		if int(hit["shape"]) == Pilot.SH_CIRCLE:
			var near := _nearest_foe(sim, d)
			if near != null:
				from = Geo.heading(d.x, d.y, near.x, near.y)
		return SimInput.pack(0, from, SimInput.HEAVY_GUARD, 0)
	if way.is_empty():
		if can_roll and q <= ROLL_AT:
			var away := (Geo.heading(int(hit["x"]) << 16, int(hit["y"]) << 16, d.x, d.y)) & 255
			return SimInput.pack(Geo.move_for(away), aim, SimInput.DODGE, 0)
		return PackedByteArray()
	var dir := int(way[0])
	var need := int(way[1]) * Fx.TICKS / maxi(1, d.speed) + 1
	if can_roll and q <= ROLL_AT and need > q:
		return SimInput.pack(Geo.move_for(dir), aim, SimInput.DODGE, 0)
	if d.state != Delver.ST_IDLE:
		return SimInput.pack(Geo.move_for(dir), aim, SimInput.DODGE if can_roll and q <= ROLL_AT else 0, 0)
	return SimInput.pack(Geo.move_for(dir), aim, 0, 0)


## Melee bots trade light blows (or they would never swing); heavies, marks and traps are
## always avoided, and the Ranger, the Caster and anyone hurt avoid everything.
static func _worth_dodging(d: Delver, t: Dictionary) -> bool:
	if int(t["cost"]) == Pilot.HIT_HEAVY:
		return true
	if d.class_id == "ranger" or d.class_id == "caster":
		return true
	if d.class_id == "vanguard":
		return true          # guarded, not dodged (see _survive)
	return d.hp * 100 < d.max_hp * 55


## The nearest safe place in reach: [heading, px], or [] when every way is covered.
static func _escape(sim: Sim, d: Delver, lead: Delver, dangers: Array[Dictionary]) -> Array:
	for reach: int in [14, 24, 36]:
		var best := -1
		var best_score := 0x7FFFFFFF
		for k in 16:
			var dir := k * 16
			var x := d.x + Geo.cos_u(dir) * reach
			var y := d.y + Geo.sin_u(dir) * reach
			if not _walkable(sim, d, x, y) or _danger_at(sim, dangers, x, y, reach * Fx.TICKS / maxi(1, d.speed)):
				continue
			var score := _dist(x, y, lead.x, lead.y)
			if score < best_score:
				best_score = score
				best = dir
		if best >= 0:
			return [best, reach]
	return []


static func _danger_at(sim: Sim, dangers: Array[Dictionary], fx: int, fy: int, ticks: int = 0) -> bool:
	var px := fx >> 16
	var py := fy >> 16
	for t in dangers:
		if int(t["q1"]) < ticks - 2:
			continue          # over before we would get there
		if Pilot._inside(sim, t, px, py, maxi(int(t["q0"]), ticks)):
			return true
	return false


## A trap the party has seen (armed, or sprung and counting down) covers this point.
static func _trapped(sim: Sim, fx: int, fy: int) -> bool:
	for trap in sim.traps:
		if not trap.seen or (trap.state != Trap.ARMED and trap.state != Trap.CLICKED):
			continue
		var r := int(trap.def.get("radius", 8)) + Delver.RADIUS
		if trap.state == Trap.CLICKED:
			r = maxi(r, int(trap.def.get("area", 8)) + Delver.RADIUS)
		if Geo.dist2_px(fx, fy, trap.x(), trap.y()) <= r * r:
			return true
	return false


static func _walkable(sim: Sim, d: Delver, fx: int, fy: int) -> bool:
	return sim.body_fits(fx, fy, Delver.RADIUS) and sim.grid.clear_line(d.x, d.y, fx, fy) and not _trapped(sim, fx, fy)


# ------------------------------------------------------------------ heal and back off

static func _mend(sim: Sim, d: Delver, lead: Delver, dangers: Array[Dictionary]) -> PackedByteArray:
	var ready := d.active_id() == "mend" and d.active_cd <= 0 and not d.winded \
			and d.soul100 >= int(d.active.get("cost", 20)) * 100
	if not ready:
		return PackedByteArray()
	var r := int(d.active.get("range", 64)) - 6
	var pick: Delver = null
	var pick_pct := 101
	for o in sim.delvers:
		if o == d or not o.alive():
			continue
		var pct := o.hp * 100 / maxi(1, o.max_hp)
		var bar := HEAL_LEAD_PCT if o == lead else HEAL_PCT
		if pct >= bar:
			continue
		if o == lead and _dist(d.x, d.y, o.x, o.y) <= r:
			pct -= 30                 # the player first when near
		if pct < pick_pct:
			pick_pct = pct
			pick = o
	if pick == null:
		return PackedByteArray()
	var gap := _dist(d.x, d.y, pick.x, pick.y)
	var aim := Geo.heading(d.x, d.y, pick.x, pick.y)
	if gap <= r and sim.grid.clear_line(d.x, d.y, pick.x, pick.y):
		return SimInput.pack(0, aim, Delver.ACTIVE_KEY, 0)
	if gap <= 200:
		return _go(sim, d, pick.x, pick.y, -5100 - pick.slot, dangers, false, _mem.get(d.slot, {}))
	return PackedByteArray()


## Steps away from whatever is on this delver, towards the player (or the Mender).
static func _back_off(sim: Sim, d: Delver, lead: Delver, dangers: Array[Dictionary], aim: int, near_px: int) -> PackedByteArray:
	var near := _nearest_foe(sim, d)
	if near == null or _dist(d.x, d.y, near.x, near.y) > near_px:
		return PackedByteArray()
	if near.target != d.slot and _dist(d.x, d.y, near.x, near.y) > 36:
		return PackedByteArray()
	var haven: Delver = lead
	for o in sim.delvers:
		if o != d and o.alive() and o.class_id == "mender":
			haven = o
	var best := -1
	var best_score := -0x7FFFFFFF
	for k in 16:
		var dir := k * 16
		var x := d.x + Geo.cos_u(dir) * 20
		var y := d.y + Geo.sin_u(dir) * 20
		if not _walkable(sim, d, x, y) or _danger_at(sim, dangers, x, y):
			continue
		var apart2 := 0x7FFFFFFF
		for m in sim.monsters:
			if _awake_foe(m):
				apart2 = mini(apart2, Geo.dist2_px(x, y, m.x, m.y))
		var score := Fx.isqrt(mini(apart2, 90 * 90)) * 4 - (_dist(x, y, haven.x, haven.y) if haven != d else 0)
		if score > best_score:
			best_score = score
			best = dir
	if best < 0:
		return PackedByteArray()
	return SimInput.pack(Geo.move_for(best), aim, 0, 0)


# ------------------------------------------------------------------ assist

## The monster to fight, or null: the one the player is aiming at, one on the player, one on
## this bot, the nearest awake one by the player; sleeping ones only once the player starts it.
static func _focus(sim: Sim, d: Delver, lead: Delver, mem: Dictionary) -> Monster:
	var pick: Monster = null
	var best := 0x7FFFFFFF
	var lead_busy := lead.state == Delver.ST_WINDUP or lead.state == Delver.ST_ACTIVE or lead.state == Delver.ST_RECOVER \
			or (lead.prev_low & SimInput.ATTACK) != 0
	var lead_reach := int(lead.weapon.get("range", 24)) + 24
	for m in sim.monsters:
		if not m.alive() or m.hidden or m.burrowed or m.state == Monster.ST_COLLAPSED:
			continue
		# Squared distances first: most of the floor's monsters are far and cost nothing more.
		var lead2 := Geo.dist2_px(m.x, m.y, lead.x, lead.y)
		var me2 := Geo.dist2_px(m.x, m.y, d.x, d.y)
		if me2 > 220 * 220:
			continue
		var aimed := lead_busy and lead2 <= lead_reach * lead_reach and Geo.angle_diff(lead.aim, Geo.heading(lead.x, lead.y, m.x, m.y)) <= 24
		if not aimed and not _awake_foe(m):
			continue
		# Farther out, only what is shooting at the player or at this bot (a Slinger holds off).
		var on_us := m.target == lead.slot or m.target == d.slot
		if lead2 > ENGAGE_PX * ENGAGE_PX and not (me2 <= SELF_PX * SELF_PX and m.target == d.slot) \
				and not (lead2 <= THREAT_PX * THREAT_PX and on_us):
			continue
		var to_me := Fx.isqrt(me2)
		var score := to_me
		if aimed:
			score -= 90
		if m.target == lead.slot:
			score -= 60
		elif m.target == d.slot:
			score -= 40
		if m.id == int(mem.get("focus", -1)):
			score -= 30
		if not sim.grid.clear_line(d.x, d.y, m.x, m.y):
			score += 40
		if score < best:
			best = score
			pick = m
	mem["focus"] = -1 if pick == null else pick.id
	return pick


static func _awake_foe(m: Monster) -> bool:
	return m.alive() and not m.hidden and not m.burrowed and m.state != Monster.ST_IDLE \
			and m.state != Monster.ST_RETURN and m.state != Monster.ST_COLLAPSED


static func _ranged(d: Delver) -> bool:
	return d.class_id == "ranger" or d.class_id == "caster"


static func _reach(d: Delver) -> int:
	var r := int(d.weapon.get("range", 24))
	return r - 24 if _ranged(d) else r - 4


static func _in_reach(sim: Sim, d: Delver, m: Monster) -> bool:
	var r := _reach(d)
	return Geo.dist2_px(d.x, d.y, m.x, m.y) <= r * r and sim.grid.clear_line(d.x, d.y, m.x, m.y)


static func _fight(sim: Sim, d: Delver, lead: Delver, m: Monster, dangers: Array[Dictionary], mem: Dictionary) -> PackedByteArray:
	var aim := Geo.heading(d.x, d.y, m.x, m.y)
	var gap := _dist(d.x, d.y, m.x, m.y)
	var sight := sim.grid.clear_line(d.x, d.y, m.x, m.y)
	if _ranged(d):
		# Keep the distance: step back from a monster on this bot, then shoot.
		if gap < KITE_PX and (m.target == d.slot or gap < 30):
			var back := _back_off(sim, d, lead, dangers, aim, KITE_PX)
			if not back.is_empty():
				return back
	if gap > _reach(d) or not sight:
		if d.class_id == "vanguard" and m.target == lead.slot and lead != d and sight:
			# Step in front: come at it from the player's side, between the two.
			var h := Geo.heading(m.x, m.y, lead.x, lead.y)
			var fx := m.x + Geo.cos_u(h) * (_reach(d) - 8)
			var fy := m.y + Geo.sin_u(h) * (_reach(d) - 8)
			if sim.body_fits(fx, fy, Delver.RADIUS) and sim.grid.clear_line(d.x, d.y, fx, fy):
				return _go(sim, d, fx, fy, m.id, dangers, false, mem)
		return _go(sim, d, m.x, m.y, m.id, dangers, false, mem)
	var key := _skill(sim, d, m, gap)
	if key != 0:
		return SimInput.pack(0, aim, key, 0)
	return SimInput.pack(0, aim, SimInput.ATTACK, 0)


## A class active or essence skill that fits the moment, or 0.
static func _skill(sim: Sim, d: Delver, m: Monster, gap: int) -> int:
	var bar := Pilot._essence_button(d, gap * gap)
	if bar != 0:
		return bar
	var ready := d.active_cd <= 0 and not d.winded
	if not ready:
		return 0
	var cost := int(d.active.get("cost", 0))
	var soul := String(d.active.get("resource", "stamina")) == "soul"
	if soul and d.soul100 < cost * 100:
		return 0
	if not soul and d.stamina() < cost + sim.dodge_cost(d):
		return 0              # keep a roll in hand
	match d.active_id():
		"shield_bash":
			if Geo.in_arc(d.x, d.y, Geo.heading(d.x, d.y, m.x, m.y), m.x, m.y, int(d.active.get("range", 24)), int(d.active.get("arc", 32))):
				return Delver.ACTIVE_KEY
		"pinning_shot":
			if m.state == Monster.ST_ENGAGE and gap < 110:
				return Delver.ACTIVE_KEY
		"spark":
			if gap <= int(d.active.get("range", 120)) - 8:
				return Delver.ACTIVE_KEY
	return 0


# ------------------------------------------------------------------ follow and walk

static func _follow(sim: Sim, d: Delver, lead: Delver, dangers: Array[Dictionary], mem: Dictionary) -> PackedByteArray:
	if lead == d:
		return SimInput.pack(0, d.aim, 0, 0)
	var k := 0
	for o in sim.delvers:
		if o == d:
			break
		if o != lead and o.alive():
			k += 1
	var post: Array = POSTS[k % POSTS.size()]
	var ring := _ring(sim)
	if not ring.is_empty() and _dist(lead.x, lead.y, int(ring[0]), int(ring[1])) <= int(ring[2]) + 8:
		# The player waits in the portal's ring: everyone must stand in it to descend.
		var inside := int(ring[2]) - 14
		if _dist(d.x, d.y, int(ring[0]), int(ring[1])) <= inside:
			return SimInput.pack(0, Geo.heading(d.x, d.y, int(ring[0]), int(ring[1])), 0, 0)
		return _go(sim, d, int(ring[0]), int(ring[1]), -6100, dangers, false, mem)
	var behind := (int(_lead.get("h", lead.aim)) + 128 + int(post[0])) & 255
	if d.class_id == "vanguard":
		# The shield walks a step ahead of the player, to meet what comes first.
		post = [0, 30]
		behind = int(_lead.get("h", lead.aim)) & 255
	var gx := lead.x
	var gy := lead.y
	for px: int in [int(post[1]), int(post[1]) / 2]:
		var x := lead.x + Geo.cos_u(behind) * px
		var y := lead.y + Geo.sin_u(behind) * px
		if sim.body_fits(x, y, Delver.RADIUS) and sim.grid.clear_line(lead.x, lead.y, x, y) and not _trapped(sim, x, y):
			gx = x
			gy = y
			break
	var gap := _dist(d.x, d.y, lead.x, lead.y)
	var off := _dist(d.x, d.y, gx, gy)
	var face := int(_lead.get("h", lead.aim))
	if bool(mem.get("settled", false)) and gap <= LEASH_PX and off <= 30:
		return SimInput.pack(0, face, 0, 0)
	mem["settled"] = off <= 8
	if mem["settled"]:
		return SimInput.pack(0, face, 0, 0)
	return _go(sim, d, gx, gy, -6000 - lead.slot, dangers, false, mem)


## Walks towards a point: straight when the way is clear, by Pilot's A* round walls otherwise,
## never into a seen trap or a shape about to land.
static func _go(sim: Sim, d: Delver, gx: int, gy: int, goal_id: int, dangers: Array[Dictionary], sprint: bool, mem: Dictionary) -> PackedByteArray:
	var heading := Geo.heading(d.x, d.y, gx, gy)
	var sight := sim.grid.clear_line(d.x, d.y, gx, gy)
	var rec := Pilot._walk(sim, d, gx, gy, goal_id, heading, sight, true)
	if rec[0] == 0:
		return rec
	var dir := _steer(sim, d, SimInput.move_units(rec[0]), dangers)
	if dir < 0:
		return SimInput.pack(0, heading, 0, 0)
	var low := 0
	if sprint and not d.winded and d.stamina() > 40:
		low = SimInput.DODGE
		mem["sprint"] = true
	return SimInput.pack(Geo.move_for(dir), dir, low, 0)


## The wanted heading, or the nearest one beside it whose next steps are free of seen traps and
## shapes about to land; -1 when none is.
static func _steer(sim: Sim, d: Delver, want: int, dangers: Array[Dictionary]) -> int:
	var here_bad := _danger_at(sim, dangers, d.x, d.y) or _trapped(sim, d.x, d.y)
	for turn: int in [0, 16, -16, 32, -32, 48, -48, 64, -64]:
		var dir := (want + turn) & 255
		var x := d.x + Geo.cos_u(dir) * 10
		var y := d.y + Geo.sin_u(dir) * 10
		if turn != 0 and not sim.body_fits(x, y, Delver.RADIUS):
			continue
		if here_bad or (not _trapped(sim, x, y) and not _danger_at(sim, dangers, x, y, 4)):
			return dir
	return -1


## A bot that wanted to move but has not for STUCK_TICKS slides sideways for a moment.
static func _unstick(sim: Sim, d: Delver, rec: PackedByteArray, mem: Dictionary) -> PackedByteArray:
	if sim.tick < int(mem["slide"]):
		var dir := (int(mem["slide_dir"])) & 255
		if sim.body_fits(d.x + Geo.cos_u(dir) * 8, d.y + Geo.sin_u(dir) * 8, Delver.RADIUS) and not _trapped(sim, d.x + Geo.cos_u(dir) * 8, d.y + Geo.sin_u(dir) * 8):
			return SimInput.pack(Geo.move_for(dir), rec[1], 0, 0)
		mem["slide"] = -1
	if rec[0] == 0 or d.state != Delver.ST_IDLE or (rec[2] & SimInput.HEAVY_GUARD) != 0:
		mem["ax"] = d.x
		mem["ay"] = d.y
		mem["at"] = sim.tick
		return rec
	if _dist(d.x, d.y, int(mem["ax"]), int(mem["ay"])) >= 8:
		mem["ax"] = d.x
		mem["ay"] = d.y
		mem["at"] = sim.tick
		return rec
	if sim.tick - int(mem["at"]) < STUCK_TICKS:
		return rec
	var want := SimInput.move_units(rec[0])
	var flip := int(mem["flip"])
	mem["flip"] = -flip
	mem["at"] = sim.tick
	for turn: int in [64 * flip, -64 * flip, 96 * flip, -96 * flip, 128]:
		var dir := (want + turn) & 255
		if sim.body_fits(d.x + Geo.cos_u(dir) * 8, d.y + Geo.sin_u(dir) * 8, Delver.RADIUS):
			mem["slide"] = sim.tick + SLIDE_TICKS
			mem["slide_dir"] = dir
			Pilot._plans.erase([sim.get_instance_id(), d.slot])
			return SimInput.pack(Geo.move_for(dir), rec[1], 0, 0)
	return rec


## One-shot buttons must be let go between presses (the simulation acts on a press): a roll,
## the class active and the essence keys held last tick are released this tick. A sprint holds
## the roll button on purpose.
static func _release(d: Delver, rec: PackedByteArray, sprint: bool) -> PackedByteArray:
	var once := Delver.ACTIVE_KEY
	for k: int in Delver.BAR_KEYS:
		once |= k
	if not sprint:
		once |= SimInput.DODGE
	rec[2] = rec[2] & ~(d.prev_low & once)
	return rec


# ------------------------------------------------------------------ small helpers

## The open portal's ring on this floor: [x, y (16.16), radius px], or [].
static func _ring(sim: Sim) -> Array:
	if sim.rift_now != 0 or sim.next_seeds.is_empty() or not sim.layout.has("portal"):
		return []
	if int(_lead.get("ring_floor", -1)) != sim.floor:
		var f := Content.floor_by_number(sim.floor)
		_lead["ring_floor"] = sim.floor
		_lead["ring_r"] = int((f.get("portal_ring", {}) as Dictionary).get("radius", 48)) if int(f.get("portal_open", 0)) == 1 else 0
	if int(_lead["ring_r"]) <= 0:
		return []
	var portal: Dictionary = sim.layout["portal"]
	return [int(portal["x"]) << 16, int(portal["y"]) << 16, int(_lead["ring_r"])]


static func _nearest_foe(sim: Sim, d: Delver) -> Monster:
	var pick: Monster = null
	var best := 0x7FFFFFFF
	for m in sim.monsters:
		if not _awake_foe(m):
			continue
		var g := Geo.dist2_px(d.x, d.y, m.x, m.y)
		if g < best:
			best = g
			pick = m
	return pick


static func _clear_of_foes(sim: Sim, d: Delver, px: int) -> bool:
	var near := _nearest_foe(sim, d)
	return near == null or _dist(d.x, d.y, near.x, near.y) > px


## Distance in whole pixels between two 16.16 points.
static func _dist(ax: int, ay: int, bx: int, by: int) -> int:
	return Fx.isqrt(Geo.dist2_px(ax, ay, bx, by))
