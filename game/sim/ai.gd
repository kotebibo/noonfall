class_name Ai
## Monster behaviour (Monster Behaviours): one state machine stepped once per tick, in id order.
## IDLE -> ALERT -> ENGAGE -> INTENT -> WIND-UP -> ACTIVE -> RECOVER -> ENGAGE, with STAGGER,
## SEARCH and RETURN. A monster thinks on ticks where (tick + id) mod 15 = 0: it tests
## detection, tests a target switch (Threat) and recomputes its path. Behaviours: "none" (the
## training dummy), "chaser" (skirmisher), "kiter" (shooter) and "lunger" (the Razorhound).

const THINK_EVERY := 15
const SWITCH_NEAR_PCT := 110     # a challenger within NEAR_PX needs 110% of the current target's threat
const SWITCH_FAR_PCT := 130      # otherwise 130%
const NEAR_PX := 24
const ALERT_TICKS := 12
const PACK_ALERT_PX := 160
const SEARCH_TICKS := 150
const RETURN_QUIET := 30
const RETURN_SPEED_PCT := 150
const RETURN_HEAL_EVERY := 30    # 10% of max HP every 30 ticks in RETURN
const CLOSE_NOTICE_PX := 32      # noticed regardless of walls this close
const SLOT_WAIT_PX := 16         # without an attack slot, wait this far beyond range
const RING_PLACES := 8
const AT_PLACE_PX := 4
const STAGGER_SKILL := 10        # from a delver's heavy attack or skill
const STAGGER_SKILL_HALF := 5    # on variants and the Named
const STAGGER_LIGHT := 4         # from a light hit on grade 9, against a light wind-up only
const DARK_WINDUP := 24          # the dark rule's least warning
const TORCH_NOTICE_PX := 32


static func thinks(sim: Sim, m: Monster) -> bool:
	return (sim.tick + m.id) % THINK_EVERY == 0


static func step(sim: Sim, m: Monster) -> void:
	if not m.alive():
		return
	if m.blink_at == sim.tick:
		sim.blink(m)
	var behaviour := String(m.def.get("behaviour", "none"))
	if behaviour == "warden":
		Warden.step(sim, m)
	elif behaviour == "lord":
		Lord.step(sim, m)
	elif behaviour != "none":
		_step(sim, m, thinks(sim, m))
	m.tick_statuses()   # after acting, so a 45-tick Root holds for 45 of the monster's ticks


static func _step(sim: Sim, m: Monster, think: bool) -> void:
	var mend: Dictionary = m.def.get("mending", {})
	if not mend.is_empty() and sim.tick % int(mend.get("every", 30)) == 0 and sim.tick >= m.mend_stop and m.hp < m.max_hp \
			and m.state != Monster.ST_COLLAPSED:
		m.hp = mini(m.max_hp, m.hp + int(mend.get("hp", 2)))   # Grave Mending
	if m.st.stops("input"):
		return                     # Pinned (Cairn Golem Essence) or stunned: nothing until it ends
	if m.state == Monster.ST_COLLAPSED:
		# A core (Family - Undead): it lies still for 90 ticks, then rises or stays down.
		m.state_ticks += 1
		if m.state_ticks >= int(m.trait_def("undead_core").get("collapse", 90)):
			sim.rise(m)
		return
	if think and m.opening == false and String(m.def.get("behaviour", "")) == "ambusher" and not m.hidden:
		_try_rehide(sim, m)
	if m.quiet_ticks > 0:
		m.quiet_ticks -= 1
	if m.back_off_cd > 0:
		m.back_off_cd -= 1
	if m.sealed_ticks > 0:
		m.sealed_ticks -= 1
	var rw := m.trait_def("health_rewind")
	if not rw.is_empty() and sim.tick % int(rw.get("every", 10)) == 0:
		m.hp_log.append(m.hp)          # Rewind's record (Family - Constructs, the Hollow Mail)
		if m.hp_log.size() > int(rw.get("back", 300)) / int(rw.get("every", 10)) + 1:
			m.hp_log.pop_front()
	if m.target >= 0 and sim.delvers[m.target].alive():
		m.last_x = sim.delvers[m.target].x
		m.last_y = sim.delvers[m.target].y
	if think and m.state != Monster.ST_WINDUP and m.state != Monster.ST_ACTIVE:
		_retarget(sim, m)
		if String(m.def.get("behaviour", "")) == "kiter" and m.target >= 0:
			_back_off_check(sim, m)
	match m.state:
		Monster.ST_IDLE:
			if m.alert_from >= 0 and m.alert_at < sim.tick:
				var slot := m.alert_from
				m.alert_from = -1
				alert(sim, m, slot)
			elif think and m.quiet_ticks == 0:
				var seen := _detect(sim, m)
				if seen >= 0:
					if m.burrowed:
						_add_to_table(m, seen)
						m.target = seen
						m.burrow_ticks = int((m.def.get("burrow", {}) as Dictionary).get("ticks", 60))
						m.state = Monster.ST_ENGAGE
					elif m.hidden:
						_ambush(sim, m, seen)
					else:
						alert(sim, m, seen)
				elif m.roam >= 0:
					_roam_walk(sim, m, think)
			elif m.roam >= 0 and m.alert_from < 0:
				_roam_walk(sim, m, think)
		Monster.ST_ALERT:
			m.state_ticks += 1
			_face_target(sim, m)
			if m.state_ticks >= ALERT_TICKS:
				_engage(sim, m, think)
		Monster.ST_ENGAGE:
			_engage(sim, m, think)
		Monster.ST_INTENT:
			m.state_ticks += 1
			_face_target(sim, m)       # aim still follows during intent
			if m.state_ticks >= int(m.attack().get("intent", 6)):
				_begin_windup(sim, m)
		Monster.ST_WINDUP:
			m.state_ticks += 1
			if m.state_ticks >= int(m.attack().get("windup", 12)) + m.dark_extra:
				m.state = Monster.ST_ACTIVE
				m.state_ticks = 0
				m.hit_mask = 0
				if m.attack_index == Monster.ATTACK_SNARE:
					sim.lay_snare(m)
					_begin_recovery(sim, m)
				else:
					_active_tick(sim, m)
		Monster.ST_ACTIVE:
			_active_tick(sim, m)
		Monster.ST_RECOVER:
			# Recovery starts on the last active tick, so its ticks are the next `recovery` ones.
			m.state_ticks += 1
			if m.state_ticks > int(m.attack().get("recovery", 20)):
				_engage(sim, m, think)
		Monster.ST_STAGGER:
			# A stagger lands during a delver's step: no action on that tick and the next N - 1.
			m.state_ticks += 1
			if m.state_ticks > m.stagger_len:
				_engage(sim, m, think)
		Monster.ST_SEARCH:
			m.state_ticks += 1
			if think and m.quiet_ticks == 0:
				var seen := _detect(sim, m)
				if seen >= 0:
					_add_to_table(m, seen)
					m.target = seen
					_engage(sim, m, think)
					return
			_walk_to(sim, m, m.last_x, m.last_y, m.move_speed(), think)
			if m.state_ticks >= SEARCH_TICKS:
				_return(sim, m)
		Monster.ST_RETURN:
			m.state_ticks += 1
			if m.state_ticks % RETURN_HEAL_EVERY == 0:
				m.hp = mini(m.max_hp, m.hp + m.max_hp / 10)
			_walk_to(sim, m, m.home_x, m.home_y, m.move_speed() * RETURN_SPEED_PCT / 100, think)
			if Geo.dist2_px(m.x, m.y, m.home_x, m.home_y) <= AT_PLACE_PX * AT_PLACE_PX:
				m.state = Monster.ST_IDLE
				m.state_ticks = 0
				m.quiet_ticks = RETURN_QUIET


# ------------------------------------------------------------------ noticing and threat

## On a think tick: the nearest delver within aggro (224 px for a hound against one under half
## health) with a clear tile line, or within 32 px regardless. Ties go to the lowest slot.
static func _detect(sim: Sim, m: Monster) -> int:
	var best := -1
	var best_d2 := 0
	var heat := not m.trait_def("sees_heat").is_empty()
	for d in sim.delvers:
		if not d.alive() or (d.unseen_ticks > 0 and not heat):
			continue
		var aggro := int(m.def.get("aggro", 112))
		if d.hp * 2 < d.max_hp and m.def.has("aggro_wounded"):
			aggro = int(m.def["aggro_wounded"])
		if d.torch_lit:
			aggro += TORCH_NOTICE_PX        # a lit torch is noticed 32 px sooner
		aggro += int((d.relic_def("far_light").get("drawback", {}) as Dictionary).get("notice", 0))   # №4471
		var d2 := Geo.dist2_px(m.x, m.y, d.x, d.y)
		var near := d2 <= CLOSE_NOTICE_PX * CLOSE_NOTICE_PX
		if not near and (d2 > aggro * aggro or not sim.grid.clear_line(m.x, m.y, d.x, d.y)):
			continue
		if best < 0 or d2 < best_d2:
			best = d.slot
			best_d2 = d2
	return best


static func _add_to_table(m: Monster, slot: int) -> void:
	m.table |= 1 << slot


## Noticed, or struck from IDLE: face the delver, mark for 12 ticks, wake the pack.
static func alert(sim: Sim, m: Monster, slot: int) -> void:
	_add_to_table(m, slot)
	m.target = slot
	m.state = Monster.ST_ALERT
	m.state_ticks = 0
	_face_target(sim, m)
	sim.emit({"type": "alert", "monster": m.id, "slot": slot})
	# A Werewolf's Howl (Family - Beasts): its ALERT wakes every beast within 320 px, any pack.
	var howl := int(m.def.get("howl_px", 0))
	for other in sim.monsters:
		if other == m or not other.alive() or other.state != Monster.ST_IDLE or other.hidden:
			continue
		var d2 := Geo.dist2_px(m.x, m.y, other.x, other.y)
		var pack_mate := other.pack == m.pack and d2 <= PACK_ALERT_PX * PACK_ALERT_PX
		var howled := howl > 0 and String(other.def.get("family", "")) == String(m.def.get("family", "")) and d2 <= howl * howl
		if pack_mate or howled:
			other.alert_from = slot
			other.alert_at = sim.tick


## Called when a delver's hit lands: it enters the table; IDLE alerts; RETURN fights again.
static func on_damaged(sim: Sim, m: Monster, slot: int) -> void:
	_add_to_table(m, slot)
	if m.hidden:
		# Struck first (Monster Behaviours): it loses the Opening Strike and starts in STAGGER.
		m.hidden = false
		m.opening = false
		m.target = slot
		sim.free_slot_of(m)
		m.state = Monster.ST_STAGGER
		m.state_ticks = 0
		m.stagger_len = int(m.def.get("struck_stagger", STAGGER_SKILL))
		sim.emit({"type": "reveal", "monster": m.id, "slot": slot, "struck": true})
		return
	if m.state == Monster.ST_IDLE:
		alert(sim, m, slot)
	elif m.state == Monster.ST_RETURN or m.state == Monster.ST_SEARCH:
		m.target = slot
		_engage(sim, m, false)


## A delver's threat as a comparison counts it: x3 while their Guard is raised and for 45 ticks
## after it is lowered. The stored number does not change (Threat rule 4).
static func counted_threat(sim: Sim, m: Monster, slot: int) -> int:
	var d := sim.delvers[slot]
	return m.threat[slot] * (Delver.GUARD_THREAT_MULT if d.guarding or d.guard_linger > 0 else 1)


## Threat rule 5 on a think tick: a challenger within 24 px needs 110% of the current target's
## counted threat, farther 130%; the highest counted wins, then the lowest slot. Never between
## the first wind-up tick and the last active tick (the caller checks).
static func _retarget(sim: Sim, m: Monster) -> void:
	if m.target < 0 or m.table == 0 or m.pinned_ticks > 0:
		return
	if m.target_summon >= 0 and sim.summon_by_id(m.target_summon).is_empty():
		m.target_summon = -1
	var on_summon := m.target_summon >= 0
	var current := int(m.summon_threat.get(m.target_summon, 0)) if on_summon else counted_threat(sim, m, m.target)
	var pick := m.target
	var pick_summon := m.target_summon
	var pick_threat := current
	for d in sim.delvers:
		if not d.alive() or (d.slot == m.target and not on_summon) or not m.in_table(d.slot) or d.unseen_ticks > 0:
			continue
		var near := Geo.dist2_px(m.x, m.y, d.x, d.y) <= NEAR_PX * NEAR_PX
		var needed := current * (SWITCH_NEAR_PCT if near else SWITCH_FAR_PCT)
		var counted := counted_threat(sim, m, d.slot)
		if counted * 100 >= needed and counted > pick_threat:
			pick = d.slot
			pick_summon = -1
			pick_threat = counted
	# C1 M3: each living summon is its own entry, after the delvers (ties go to the delvers, then to
	# summons by id); wardens and floor lords skip summons.
	if not m.boss():
		for z: Dictionary in sim.summons:
			var id := int(z["id"])
			if int(z["hp"]) <= 0 or id == m.target_summon or not m.summon_threat.has(id):
				continue
			var near := Geo.dist2_px(m.x, m.y, int(z["x"]), int(z["y"])) <= NEAR_PX * NEAR_PX
			var needed := current * (SWITCH_NEAR_PCT if near else SWITCH_FAR_PCT)
			var counted := int(m.summon_threat[id])
			if counted * 100 >= needed and counted > pick_threat:
				pick_summon = id
				pick_threat = counted
	m.target = pick
	m.target_summon = pick_summon


## Threat rule 7, a taunt: the taunter's stored threat rises to the highest stored on the monster,
## and the monster is pinned to them for `ticks` (90): no target checks run while pinned.
static func taunt(sim: Sim, m: Monster, slot: int, ticks: int) -> void:
	if not m.alive() or not sim.delvers[slot].alive():
		return
	var top := 0
	for v in m.threat:
		top = maxi(top, v)
	m.threat[slot] = top
	m.table |= 1 << slot
	m.target = slot
	m.pinned_ticks = ticks
	sim.emit({"type": "taunt", "monster": m.id, "slot": slot, "ticks": ticks})


## Threat rule 9: the target left the table, so choose again at once among the rest: the highest
## counted threat, then the nearest, then the lowest slot. -1 when the table is empty.
static func rechoose(sim: Sim, m: Monster) -> int:
	var best := -1
	var best_threat := 0
	var best_d2 := 0
	for d in sim.delvers:
		if not d.alive() or not m.in_table(d.slot) or d.unseen_ticks > 0:
			continue
		var counted := counted_threat(sim, m, d.slot)
		var d2 := Geo.dist2_px(m.x, m.y, d.x, d.y)
		if best < 0 or counted > best_threat or (counted == best_threat and d2 < best_d2):
			best = d.slot
			best_threat = counted
			best_d2 = d2
	# A summon with more threat than every delver is chosen (ties to the delvers; C1 M3).
	m.target_summon = -1
	if best >= 0 and not m.boss():
		for z: Dictionary in sim.summons:
			var id := int(z["id"])
			if int(z["hp"]) > 0 and int(m.summon_threat.get(id, 0)) > best_threat:
				m.target_summon = id
				best_threat = int(m.summon_threat[id])
	return best


# ------------------------------------------------------------------ ambushers and roaming packs

## The reveal is the warning (Monster Behaviours): an ambusher that notices a delver within its
## 40 px shows itself and goes straight into its Opening Strike, with no intent.
static func _ambush(sim: Sim, m: Monster, slot: int) -> void:
	m.hidden = false
	_add_to_table(m, slot)
	m.target = slot
	_face_target(sim, m)
	sim.emit({"type": "reveal", "monster": m.id, "slot": slot, "struck": false})
	if m.opening:
		m.opening = false
		m.attack_index = Monster.ATTACK_OPENING
		_begin_windup(sim, m)
	else:
		alert(sim, m, slot)


## Family - Fey: 300 ticks after it last took damage, an ambusher within 32 px of a wall with no
## delver within 64 px hides again and regains its Opening Strike.
static func _try_rehide(sim: Sim, m: Monster) -> void:
	if m.state != Monster.ST_ENGAGE and m.state != Monster.ST_SEARCH and m.state != Monster.ST_IDLE and m.state != Monster.ST_RETURN:
		return
	if int(m.def.get("hide_after", 300)) <= 0 or sim.tick - m.last_hurt < int(m.def.get("hide_after", 300)):
		return
	var clear := int(m.def.get("hide_clear", 64))
	for d in sim.delvers:
		if d.alive() and Geo.dist2_px(d.x, d.y, m.x, m.y) <= clear * clear:
			return
	if not can_hide(sim, m):
		return
	sim.free_slot_of(m)
	m.hidden = true
	m.opening = true
	m.state = Monster.ST_IDLE
	m.state_ticks = 0
	m.target = -1
	m.table = 0
	sim.emit({"type": "hide", "monster": m.id})


## Where an ambusher can hide (monsters.json hide_in): beside rock (the Burrow Gnome: a wall within
## 32 px), in the dark (the Sabre Cat: outside every light), or always (the Cairn Golem, a cairn).
static func can_hide(sim: Sim, m: Monster) -> bool:
	match String(m.def.get("hide_in", "rock")):
		"dark":
			return not sim.is_lit(m.x, m.y)
		"always":
			return true
	return _near_wall(sim, m, int(m.def.get("hide_wall", 32)))


## True when a wall tile lies within `px` of the monster's centre.
static func _near_wall(sim: Sim, m: Monster, px: int) -> bool:
	return _near_wall_at(sim, m.x, m.y, px)


## True when a wall tile lies within `px` of a point (16.16).
static func _near_wall_at(sim: Sim, x: int, y: int, px: int) -> bool:
	var tx := Grid.tile_of(x)
	var ty := Grid.tile_of(y)
	var reach := px / Grid.TILE + 1
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			if sim.grid.blocked(tx + dx, ty + dy):
				var cx := ((tx + dx) * Grid.TILE + Grid.TILE / 2) << 16
				var cy := ((ty + dy) * Grid.TILE + Grid.TILE / 2) << 16
				var edge := px + Grid.TILE / 2
				if Geo.dist2_px(x, y, cx, cy) <= edge * edge:
					return true
	return false


## A roaming member walks its route at half speed (Monster Behaviours), in id order 24 px apart.
## The leader finds its way to the waypoint once per leg (A* on the tile grid) and follows that
## path, which the sim clears when the leg changes; each other member walks at the one ahead of it
## and holds while that one is within 24 px.
static func _roam_walk(sim: Sim, m: Monster, _think: bool) -> void:
	if m.rooted():
		return
	var goal := sim.roam_waypoint(m.roam)
	var gx := goal[0] << 16
	var gy := goal[1] << 16
	if Geo.dist2_px(m.x, m.y, gx, gy) <= Sim.ROAM_AT_PX * Sim.ROAM_AT_PX:
		return
	var ahead := sim.roam_ahead(m)
	var speed := m.move_speed() / 2
	if ahead != null:
		# A follower walks at the member ahead of it, which keeps to the leader's path.
		if Geo.dist2_px(m.x, m.y, ahead.x, ahead.y) > Sim.ROAM_FOLLOW_PX * Sim.ROAM_FOLLOW_PX:
			_step_dir(sim, m, Geo.heading(m.x, m.y, ahead.x, ahead.y), speed)
		return
	if m.path.is_empty():
		m.path = sim.grid.find_path(Grid.tile_of(m.x), Grid.tile_of(m.y), Grid.tile_of(gx), Grid.tile_of(gy))
	while not m.path.is_empty():
		var c := sim.grid.centre(m.path[0])
		if Geo.dist2_px(m.x, m.y, c[0], c[1]) > AT_PLACE_PX * AT_PLACE_PX:
			gx = c[0]
			gy = c[1]
			break
		m.path.remove_at(0)
	var step := (speed << 16) / Fx.TICKS
	var dist := Fx.isqrt(Geo.dist2_px(m.x, m.y, gx, gy)) << 16
	if dist <= step:
		if sim.body_fits(gx, gy, m.radius):
			m.x = gx
			m.y = gy
		return
	_step_dir(sim, m, Geo.heading(m.x, m.y, gx, gy), speed)


# ------------------------------------------------------------------ engaging

static func _engage(sim: Sim, m: Monster, think: bool) -> void:
	m.state = Monster.ST_ENGAGE
	m.state_ticks = 0
	if m.target < 0 or not sim.delvers[m.target].alive() or sim.delvers[m.target].unseen_ticks > 0:
		m.target = rechoose(sim, m)
	if m.target < 0:
		m.state = Monster.ST_SEARCH
		m.state_ticks = 0
		return
	if think and not m.never_leash:
		var leash := int(m.def.get("leash", 320))
		if Geo.dist2_px(m.home_x, m.home_y, m.x, m.y) > leash * leash:
			_return(sim, m)
			return
	if m.target_summon >= 0:
		var z := sim.summon_by_id(m.target_summon)
		if not z.is_empty():
			_engage_summon(sim, m, z, think)
			return
		m.target_summon = -1
	var d := sim.delvers[m.target]
	_face_target(sim, m)
	var d2 := Geo.dist2_px(m.x, m.y, d.x, d.y)
	# Lay Snare: once per life, when its health first falls to the threshold.
	var snare: Dictionary = m.def.get("snare", {})
	if not snare.is_empty() and not m.snare_used and m.hp <= int(snare.get("below_hp", 0)):
		m.snare_used = true
		m.attack_index = Monster.ATTACK_SNARE
		m.state = Monster.ST_WINDUP
		m.state_ticks = 0
		m.lock_x = m.x
		m.lock_y = m.y
		sim.emit({"type": "telegraph_start", "monster": m.id, "shape": "snare", "ticks": int(snare.get("windup", 30))})
		return
	match String(m.def.get("behaviour", "chaser")):
		"burrower":
			_engage_burrower(sim, m, d, d2, think)
		"kiter":
			_engage_kiter(sim, m, d, d2, think)
		"lunger":
			_engage_lunger(sim, m, d, d2, think)
		_:
			_engage_chaser(sim, m, d, d2, think)


## A monster fighting a delver's summon (C1 M3) closes on it like a chaser and starts its next
## attack in reach; the attack strikes every summon in its shape (Sim.monster_hits_summons).
static func _engage_summon(sim: Sim, m: Monster, z: Dictionary, think: bool) -> void:
	m.aim = Geo.heading(m.x, m.y, int(z["x"]), int(z["y"]))
	var atk := m.next_attack()
	var start := int(atk.get("starts_within", m.def.get("hold", 20)))
	if not atk.is_empty() and Geo.dist2_px(m.x, m.y, int(z["x"]), int(z["y"])) <= start * start:
		_begin_intent(sim, m, m.next_index())
		return
	if not m.rooted():
		_walk_to(sim, m, int(z["x"]), int(z["y"]), m.move_speed(), think)


## The Shale Wyrm (Family - Beasts): burrowed it is unseen and undamageable, and travels at the
## target underground; after 60 ticks it surfaces into its Burrow Line (24-tick warning, 128 x 16 px),
## Bites twice, and dives again for 60.
static func _engage_burrower(sim: Sim, m: Monster, d: Delver, d2: int, think: bool) -> void:
	if m.burrowed:
		if m.burrow_ticks > 0:
			m.burrow_ticks -= 1
			if d2 > 32 * 32:
				_step_dir(sim, m, Geo.heading(m.x, m.y, d.x, d.y), m.move_speed())
			return
		m.burrowed = false
		m.hidden = false
		m.pattern = 0
		sim.emit({"type": "emerge", "monster": m.id})
		_face_target(sim, m)
		_begin_intent(sim, m, 0)
		return
	if m.pattern == 0 and m.attack_index >= 0:
		# The pattern has come round: it dives.
		m.burrowed = true
		m.hidden = true
		m.burrow_ticks = int((m.def.get("burrow", {}) as Dictionary).get("ticks", 60))
		sim.free_slot_of(m)
		sim.emit({"type": "burrow", "monster": m.id})
		return
	_engage_chaser(sim, m, d, d2, think)


## Closes to its hold distance (the attack's own start distance where it has one) and attacks
## when it holds a slot; without one it waits 16 px beyond its range.
static func _engage_chaser(sim: Sim, m: Monster, d: Delver, d2: int, think: bool) -> void:
	var atk := m.next_attack()
	var start := int(atk.get("starts_within", m.def.get("hold", 20)))
	if not atk.is_empty() and d2 <= start * start and sim.take_slot(m, d, atk):
		_begin_intent(sim, m, m.next_index())
		return
	var wait := start if d2 > start * start else start + SLOT_WAIT_PX
	if d2 > wait * wait and not m.rooted():
		_walk_to(sim, m, d.x, d.y, m.move_speed(), think)


## Holds at 96 to 144 px with a clear line; backs away once per 120 ticks from a delver within
## 56 px; cuffs a delver standing within 24 px.
static func _engage_kiter(sim: Sim, m: Monster, d: Delver, d2: int, think: bool) -> void:
	var cuff: Dictionary = m.def.get("cuff", {})
	var within := int(cuff.get("within", 24))
	var nearest := -1
	var nearest_d2 := 0
	for other in sim.delvers:
		if other.alive():
			var od2 := Geo.dist2_px(m.x, m.y, other.x, other.y)
			if nearest < 0 or od2 < nearest_d2:
				nearest = other.slot
				nearest_d2 = od2
	if not cuff.is_empty() and nearest_d2 <= within * within and nearest == m.target and sim.take_slot(m, d, cuff):
		_begin_intent(sim, m, Monster.ATTACK_CUFF)
		return
	if m.back_off > 0:
		m.back_off -= 1
		if not m.rooted():
			var away := (Geo.heading(m.x, m.y, sim.delvers[nearest].x, sim.delvers[nearest].y) + 128) & 0xFF
			_step_dir(sim, m, away, m.move_speed())
		return
	var far := int(m.def.get("hold_max", 144))
	var sight := sim.grid.clear_line(m.x, m.y, d.x, d.y)
	if d2 <= far * far and sight and not m.next_attack().is_empty() and sim.take_slot(m, d, m.next_attack()):
		_begin_intent(sim, m, m.next_index())
		return
	if (d2 > far * far or not sight) and not m.rooted():
		_walk_to(sim, m, d.x, d.y, m.move_speed(), think)


## A shooter's think tick, in any state but wind-up and active: a delver within 56 px starts
## a back-away of up to 60 ticks, at most once per 120. It moves between its attacks.
static func _back_off_check(sim: Sim, m: Monster) -> void:
	var bo: Dictionary = m.def.get("back_off", {})
	if m.back_off > 0 or m.back_off_cd > 0:
		return
	var within := int(bo.get("within", 56))
	for d in sim.delvers:
		if d.alive() and Geo.dist2_px(m.x, m.y, d.x, d.y) <= within * within:
			m.back_off = int(bo.get("ticks", 60))
			m.back_off_cd = int(bo.get("every", 120))
			return


## Before a Lunge the hound runs to the nearest free place of a ring of 8, 56 px from its
## target at 45 degree steps, and starts once it holds the heavy slot; without it, one place
## clockwise per think tick. Before a Bite it closes like a skirmisher.
static func _engage_lunger(sim: Sim, m: Monster, d: Delver, d2: int, think: bool) -> void:
	var atk := m.next_attack()
	if String(atk.get("hit", "light")) != "heavy":
		m.ring = -1
		_engage_chaser(sim, m, d, d2, think)
		return
	var ring_px := int(m.def.get("ring", 56))
	if m.ring < 0:
		m.ring = _free_place(sim, m, d, ring_px)
	var place := _place(d, m.ring, ring_px)
	var at := Geo.dist2_px(m.x, m.y, place[0], place[1]) <= AT_PLACE_PX * AT_PLACE_PX
	if at and sim.take_slot(m, d, atk):
		_face_target(sim, m)
		_begin_intent(sim, m, m.next_index())
		return
	if at and think:
		m.ring = (m.ring + 1) % RING_PLACES       # circling: one place clockwise per think tick
	if not at and not m.rooted():
		_walk_to(sim, m, place[0], place[1], m.move_speed(), think)


static func _place(d: Delver, index: int, ring_px: int) -> Array[int]:
	var units := index * (256 / RING_PLACES)
	return [d.x + Fx.mul(Geo.cos_u(units), ring_px << 16), d.y + Fx.mul(Geo.sin_u(units), ring_px << 16)]


## The nearest place of the ring that no other monster on this target holds; lowest index on ties.
static func _free_place(sim: Sim, m: Monster, d: Delver, ring_px: int) -> int:
	var best := 0
	var best_d2 := -1
	for k in RING_PLACES:
		var taken := false
		for other in sim.monsters:
			if other != m and other.alive() and other.target == m.target and other.ring == k:
				taken = true
		if taken:
			continue
		var p := _place(d, k, ring_px)
		var d2 := Geo.dist2_px(m.x, m.y, p[0], p[1])
		if best_d2 < 0 or d2 < best_d2:
			best = k
			best_d2 = d2
	return best


# ------------------------------------------------------------------ attacking

## Intent begins: the pattern counter advances now, so an attack lost to a stagger is not repeated.
static func _begin_intent(sim: Sim, m: Monster, index: int) -> void:
	m.attack_index = index
	if index >= 0:
		m.pattern = (index + 1) % m.attacks().size()
	m.state = Monster.ST_INTENT
	m.state_ticks = 0
	if int(m.attack().get("intent", 6)) == 0:
		_begin_windup(sim, m)


## The first wind-up tick: facing, aim and shape lock and the warning shows.
static func _begin_windup(sim: Sim, m: Monster) -> void:
	m.state = Monster.ST_WINDUP
	m.state_ticks = 0
	m.lock_x = m.x
	m.lock_y = m.y
	var atk := m.attack()
	# A caster's spell (Monster Behaviours): a circle on the target's position at the lock.
	var reach := int(atk.get("on_target", 0))
	if reach > 0 and m.target >= 0 and sim.delvers[m.target].alive():
		var t := sim.delvers[m.target]
		if Geo.dist2_px(m.x, m.y, t.x, t.y) <= reach * reach:
			m.lock_x = t.x
			m.lock_y = t.y
	# The dark rule (Light and Hunger): an attack whose origin lies outside every light when its
	# wind-up begins warns for at least 24 ticks, and its origin glints.
	var windup := int(atk.get("windup", 12))
	m.dark_extra = 0
	if not sim.is_lit(m.x, m.y):
		m.dark_extra = maxi(0, DARK_WINDUP - windup)
		sim.emit({"type": "glint", "monster": m.id, "x": m.x >> 16, "y": m.y >> 16, "ticks": windup + m.dark_extra})
	sim.emit({"type": "telegraph_start", "monster": m.id, "shape": String(atk.get("shape", "cone")),
			"ticks": windup + m.dark_extra, "attack": String(atk.get("id", ""))})


## One active tick: a projectile leaves on the first; a lunge travels; the shape hits every
## delver whose centre is inside it, each once per attack.
static func _active_tick(sim: Sim, m: Monster) -> void:
	m.state_ticks += 1
	var atk := m.attack()
	if m.state_ticks == 1:
		sim.emit({"type": "strike", "monster": m.id, "attack": String(atk.get("id", "")), "x": m.lock_x >> 16, "y": m.lock_y >> 16, "aim": m.aim})
	var shape := String(atk.get("shape", "cone"))
	if shape == "summon":
		if m.state_ticks == 1:
			sim.summon(m, atk.get("minions", {}))
	elif shape == "ward":
		pass                       # the Warding Chant: its channel is the active ticks (Sim.warded)
	elif shape == "projectile":
		if m.state_ticks == 1:
			sim.loose_monster_shot(m, atk)
	else:
		var travel := int(atk.get("travel", 0))
		if travel > 0:
			_dash(sim, m, travel)
		for d in sim.delvers:
			if d.alive() and (m.hit_mask >> d.slot) & 1 == 0 and in_shape(m, atk, d.x, d.y):
				m.hit_mask |= 1 << d.slot
				sim.monster_hits(d, m, atk)
		if m.state_ticks == 1 and not sim.summons.is_empty():
			sim.monster_hits_summons(m, atk)
	if m.state_ticks >= int(atk.get("active", 2)) and m.state == Monster.ST_ACTIVE:
		_begin_recovery(sim, m)


static func _begin_recovery(sim: Sim, m: Monster) -> void:
	m.state = Monster.ST_RECOVER
	m.state_ticks = 0
	sim.free_slot_of(m)


## True when a point is inside the attack's shape as it locked on the first wind-up tick.
static func in_shape(m: Monster, atk: Dictionary, px: int, py: int) -> bool:
	match String(atk.get("shape", "cone")):
		"cone":
			return Geo.in_arc(m.lock_x, m.lock_y, m.aim, px, py, int(atk.get("range", 20)), int(atk.get("arc", 21)))
		"line":
			var dx := (px - m.lock_x) >> 8          # 8.8 fixed point keeps the products in range
			var dy := (py - m.lock_y) >> 8
			var c := Geo.cos_u(m.aim) >> 8
			var s := Geo.sin_u(m.aim) >> 8
			var along := (dx * c + dy * s) >> 16     # pixels
			var across := absi(dy * c - dx * s) >> 16
			return along >= 0 and along <= int(atk.get("length", 40)) and across * 2 <= int(atk.get("width", 12))
		"circle":
			var ahead := int(atk.get("ahead", 0))
			var cx := m.lock_x + Fx.mul(Geo.cos_u(m.aim), ahead << 16)
			var cy := m.lock_y + Fx.mul(Geo.sin_u(m.aim), ahead << 16)
			var r := int(atk.get("radius", 32))
			return Geo.dist2_px(cx, cy, px, py) <= r * r
	return false


## A stagger cancels intent or wind-up (never active ticks): 10 ticks from a delver's skill,
## 5 on variants and the Named, none on wardens and lords; 4 from a light hit on a grade-9
## monster against a light wind-up only. True when it took hold.
static func stagger(sim: Sim, m: Monster, from_skill: bool) -> bool:
	if not m.alive() or m.boss():
		return false
	var channel := m.state == Monster.ST_ACTIVE and String(m.attack().get("shape", "")) == "ward"
	if m.state != Monster.ST_INTENT and m.state != Monster.ST_WINDUP and not channel:
		return false
	var ticks := 0
	if from_skill:
		ticks = STAGGER_SKILL_HALF if m.role == "variant" or m.role == "named" else STAGGER_SKILL
	elif int(m.def.get("grade", 9)) == 9 and m.state == Monster.ST_WINDUP and String(m.attack().get("hit", "")) == "light":
		ticks = STAGGER_LIGHT
	if ticks == 0:
		return false
	sim.free_slot_of(m)
	m.state = Monster.ST_STAGGER
	m.state_ticks = 0
	m.stagger_len = ticks
	sim.emit({"type": "stagger", "monster": m.id, "ticks": ticks})
	return true


# ------------------------------------------------------------------ moving

static func _return(sim: Sim, m: Monster) -> void:
	sim.free_slot_of(m)
	m.threat.fill(0)
	m.table = 0
	m.target = -1
	m.ring = -1
	m.path.clear()
	m.state = Monster.ST_RETURN
	m.state_ticks = 0


static func _face_target(sim: Sim, m: Monster) -> void:
	if m.target >= 0:
		var d := sim.delvers[m.target]
		m.aim = Geo.heading(m.x, m.y, d.x, d.y)


## Moves towards a point: straight when the tile line is clear, else along an A* path
## recomputed on think ticks.
static func _walk_to(sim: Sim, m: Monster, tx: int, ty: int, speed_px_s: int, think: bool) -> void:
	if m.rooted():
		return
	var gx := tx
	var gy := ty
	var step := (speed_px_s << 16) / Fx.TICKS
	var direct := Geo.heading(m.x, m.y, tx, ty)
	var straight := sim.grid.clear_line(m.x, m.y, tx, ty) and sim.body_fits(
			m.x + Fx.mul(Geo.cos_u(direct), step), m.y + Fx.mul(Geo.sin_u(direct), step), m.radius)
	if not straight:
		# A wall in the way, or a body that would catch on an edge: follow the A* path.
		if think or m.path.is_empty():
			m.path = sim.grid.find_path(Grid.tile_of(m.x), Grid.tile_of(m.y), Grid.tile_of(tx), Grid.tile_of(ty))
		while not m.path.is_empty():
			var c := sim.grid.centre(m.path[0])
			if Geo.dist2_px(m.x, m.y, c[0], c[1]) > AT_PLACE_PX * AT_PLACE_PX:
				gx = c[0]
				gy = c[1]
				break
			m.path.remove_at(0)
	else:
		m.path.clear()
	if Geo.dist2_px(m.x, m.y, gx, gy) == 0:
		return
	var heading := Geo.heading(m.x, m.y, gx, gy)
	var dist := Fx.isqrt(Geo.dist2_px(m.x, m.y, gx, gy)) << 16
	if dist <= step:
		if sim.body_fits(gx, gy, m.radius):
			m.x = gx
			m.y = gy
		return
	_step_dir(sim, m, heading, speed_px_s)


## One active tick of a lunge: `travel` px along the locked aim, measured from the lock point so
## the whole lunge covers exactly travel x active pixels; a wall stops it.
static func _dash(sim: Sim, m: Monster, travel: int) -> void:
	var gone := (travel * m.state_ticks) << 16
	var nx := m.lock_x + Fx.mul(Geo.cos_u(m.aim), gone)
	var ny := m.lock_y + Fx.mul(Geo.sin_u(m.aim), gone)
	var r := m.radius << 16
	nx = clampi(nx, r, (sim.arena_w << 16) - r)
	ny = clampi(ny, r, (sim.arena_h << 16) - r)
	if not sim.body_fits(nx, ny, m.radius):
		return
	m.x = nx
	m.y = ny


## One tick of movement along a heading; a wall stops it, or it slides along one axis.
static func _step_dir(sim: Sim, m: Monster, heading: int, speed_px_s: int) -> void:
	var step := (speed_px_s << 16) / Fx.TICKS
	var nx := m.x + Fx.mul(Geo.cos_u(heading), step)
	var ny := m.y + Fx.mul(Geo.sin_u(heading), step)
	var r := m.radius << 16
	nx = clampi(nx, r, (sim.arena_w << 16) - r)
	ny = clampi(ny, r, (sim.arena_h << 16) - r)
	if sim.body_fits(nx, ny, m.radius):
		m.x = nx
		m.y = ny
	elif sim.body_fits(nx, m.y, m.radius):
		m.x = nx
	elif sim.body_fits(m.x, ny, m.radius):
		m.y = ny
