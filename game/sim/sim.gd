class_name Sim
## One run of one party: the whole world, stepped one tick at a time from input records.
## Pure: no nodes, no floats, no clocks. The same script runs in the browser and, headless,
## on the server, which is what makes a run verifiable. Contract C1 in docs/CONTRACTS.md.

const SIM_VERSION := 5           # bump on ANY change that alters results (2 = sheets, 3 = classes, 4 = XP, 5 = orbs)
const SPOILS_TICKS := 900        # the spoils window of a sealed rift
const CONFIG_KEYS: Array[String] = ["party", "rift", "seed"]
const MEMBER_KEYS: Array[String] = ["sheet", "slot"]
const MAX_PARTY := 5

const OUT_RUNNING := 0
const OUT_CLEAR := 1
const OUT_WIPE := 2
const OUT_ENRAGE := 3
const OUT_TIMEOUT := 4
const OUTCOME_NAMES: Array[String] = ["running", "clear", "wipe", "enrage", "timeout"]

const FIRST_ENTITY_ID := 16      # ids 0..4 are the delvers' slots
const XP_RANGE_PX := 240         # party members this close to a kill share its XP
const WARDEN_XP := 3
const WARDEN_XP_DEEP := 5        # floors 8 and deeper
const DEEP_FLOOR := 8
const LORD_XP := 15
const FIRST_LESSON_GRADE := 9    # a first kill of a grade-9 type drops its orb for that delver alone
const RIFT_DROP_MULT := 10       # essence drops are ten times likelier inside a rift
const SPOILS_OFFSET_PX := 16     # held orbs appear this far east of their owner

# read-only views for presentation
var tick: int = 0
var delvers: Array[Delver] = []
var monsters: Array[Monster] = []
var projectiles: Array[Projectile] = []
var orbs: Array[Orb] = []        # read through orbs_for(slot): an owned orb is its owner's alone
var telegraphs: Array[Dictionary] = []
var events: Array[Dictionary] = []

var rift: Dictionary = {}
var rift_number: int = 0
var seed: PackedByteArray = PackedByteArray()
var outcome: int = OUT_RUNNING
var over: bool = false           # the run has ended; with a sealed clear, once the spoils window closed
var clear_tick: int = 0          # the tick the warden fell, 0 if it did not
var spoils_end: int = 0          # a sealed rift's spoils window closes on this tick, 0 when none is open
var deaths: int = 0
var arena_w: int = 0             # pixels
var arena_h: int = 0
var time_limit: int = 0          # ticks

var _rng: Array[Rng] = []        # index = stream id
var _next_id: int = FIRST_ENTITY_ID


## The run of `config` (contract C1), or null when config_error() finds anything wrong with it.
static func create(config: Dictionary) -> Sim:
	if not config_error(config).is_empty():
		return null
	var s := Sim.new()
	s.seed = config["seed"]
	s.rift_number = config["rift"]
	s.rift = Content.rift_by_number(s.rift_number)
	var arena: Dictionary = s.rift.get("arena", {})
	s.arena_w = int(arena.get("w", 480))
	s.arena_h = int(arena.get("h", 288))
	s.time_limit = int(s.rift.get("time_limit", 10800))
	s._rng.resize(Rng.STREAM_NAMES.size())
	for stream_id in range(1, Rng.STREAM_NAMES.size()):
		s._rng[stream_id] = Rng.stream(s.seed, stream_id)
	var party: Array = config.get("party", [])
	var starts: Array = s.rift.get("starts", [])
	for member: Dictionary in party:
		var slot: int = member["slot"]
		var d := Delver.from_sheet(slot, Content.ints(member["sheet"]))
		var start: Dictionary = starts[slot] if slot < starts.size() else {"x": 40 + 20 * slot, "y": 40}
		d.x = int(start.get("x", 40)) << 16
		d.y = int(start.get("y", 40)) << 16
		s.delvers.append(d)
	var players := s.delvers.size()
	for spawn: Dictionary in s.rift.get("monsters", []):
		var m := Monster.spawn(s._next_id, String(spawn.get("kind", "")), int(spawn.get("x", 0)), int(spawn.get("y", 0)),
				players, String(spawn.get("role", "normal")))
		s._next_id += 1
		s.monsters.append(m)
	return s


## Advances exactly one tick. `inputs` holds 4 bytes per party member in slot order.
func step(inputs: PackedByteArray) -> void:
	events.clear()
	if over:
		return
	for d in delvers:
		var at := d.slot * SimInput.SIZE
		if at + SimInput.SIZE <= inputs.size() and SimInput.valid(inputs, at):
			_step_delver(d, inputs[at], inputs[at + 1], inputs[at + 2], inputs[at + 3])
		else:
			_step_delver(d, 0, d.aim, 0, 0)
	_step_projectiles()
	if spoils_end == 0:
		for m in monsters:
			Ai.step(self, m)
	_step_orbs()
	_build_telegraphs()
	tick += 1
	_check_outcome()


func rng(stream_id: int) -> Rng:
	return _rng[stream_id]


func emit(event: Dictionary) -> void:
	event["tick"] = tick
	events.append(event)


## True once the run has ended (a sealed rift: when the spoils window closes).
func is_over() -> bool:
	return over


## The run's result (contracts C1 and C11). `ticks` is the end tick, or the current tick while running.
func result() -> Dictionary:
	var boss_hp := 0
	for m in monsters:
		if m.alive() and _is_boss(m):
			boss_hp += m.hp
	var per_delver: Array = []
	for d in delvers:
		per_delver.append(d.descent_result())
	return {
		"outcome": OUTCOME_NAMES[outcome], "ticks": tick, "clearTick": clear_tick, "deaths": deaths,
		"bossHp": boss_hp, "delvers": per_delver, "items": [],
	}


## True when the rift is sealed (C7 kind "sealed").
func sealed() -> bool:
	return String(rift.get("kind", "")) == "sealed"


static func _is_boss(m: Monster) -> bool:
	return m.role == "warden" or m.role == "lord"


## "" when `config` is a valid C1 config, else the reason. Exactly the keys seed (32 bytes),
## rift (a rift in rifts.json) and party (1 to 5 members, slots 0, 1, 2 ... in order), and each
## member exactly slot and sheet, the sheet in C9 form (Sheet.check). Whole-number floats from
## parsed JSON are accepted in a sheet; anything else of the wrong type is refused.
static func config_error(config: Dictionary) -> String:
	for key: Variant in config:
		if not key is String or not CONFIG_KEYS.has(key):
			return "config has an unknown key " + str(key)
	for key in CONFIG_KEYS:
		if not config.has(key):
			return "config has no " + key
	if not config["seed"] is PackedByteArray or (config["seed"] as PackedByteArray).size() != 32:
		return "seed is not 32 bytes"
	if not config["rift"] is int or Content.rift_by_number(config["rift"]).is_empty():
		return "unknown rift " + str(config["rift"])
	if not config["party"] is Array:
		return "party is not an array"
	var party: Array = config["party"]
	if party.is_empty() or party.size() > MAX_PARTY:
		return "a party has 1 to 5 members"
	for index in party.size():
		if not party[index] is Dictionary:
			return "a member is not an object"
		var member: Dictionary = party[index]
		for key: Variant in member:
			if not key is String or not MEMBER_KEYS.has(key):
				return "member %d has an unknown key %s" % [index, str(key)]
		if not member.get("slot") is int or int(member["slot"]) != index:
			return "member %d is not in slot %d" % [index, index]
		if not member.get("sheet") is Dictionary:
			return "member %d has no sheet" % index
		var why := Sheet.check(Content.ints(member["sheet"]))
		if not why.is_empty():
			return "slot %d: %s" % [index, why]
	return ""


## One sheet hash per slot (contract C9), for the log header.
func sheet_hashes() -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	for d in delvers:
		out.append(Content.sheet_hash(d.sheet, SIM_VERSION))
	return out


## SHA-256 of the canonical state: sim version, tick, generator states, next id, outcome,
## then delvers in slot order and monsters in id order.
func state_hash() -> PackedByteArray:
	var w := StateWriter.new()
	w.i(SIM_VERSION)
	w.i(tick)
	for stream_id in range(1, _rng.size()):
		w.i(_rng[stream_id].state)
		w.i(_rng[stream_id].inc)
	w.i(_next_id)
	w.i(outcome)
	w.b(over)
	w.i(clear_tick)
	w.i(spoils_end)
	w.i(deaths)
	for d in delvers:
		d.write_state(w)
	# every other entity in id order: each list is in id order, so merge them
	var lists: Array = [monsters, projectiles, orbs]
	var at: Array[int] = [0, 0, 0]
	while true:
		var pick := -1
		for k in lists.size():
			var list: Array = lists[k]
			if at[k] < list.size() and (pick < 0 or list[at[k]].id < (lists[pick] as Array)[at[pick]].id):
				pick = k
		if pick < 0:
			break
		(lists[pick] as Array)[at[pick]].write_state(w)
		at[pick] += 1
	return w.sha256()


## The orbs `slot` can see: those on the ground that are open to anyone or owned by that slot.
func orbs_for(slot: int) -> Array[Orb]:
	var out: Array[Orb] = []
	for o in orbs:
		if o.open_to(slot):
			out.append(o)
	return out


# ------------------------------------------------------------------ delvers

func _step_delver(d: Delver, move: int, aim: int, low: int, high: int) -> void:
	if not d.alive():
		return
	var pressed_low := low & ~d.prev_low
	d.prev_low = low
	d.prev_high = high
	if d.active_cd > 0:
		d.active_cd -= 1
	if d.guard_linger > 0 and not d.guarding:
		d.guard_linger -= 1
	# A tick is idle for stamina when nothing was spent and Guard is down.
	d.idle_ticks = 0 if d.guarding else d.idle_ticks + 1
	if d.idle_ticks > Delver.STAMINA_IDLE_TICKS:
		d.stamina30 = mini(d.max_stamina * 30, d.stamina30 + Delver.STAMINA_REGEN_PER_S)
	_update_winded(d)
	var was_raised := d.guarding
	d.guarding = false
	match d.state:
		Delver.ST_IDLE:
			d.aim = aim
			var holding := int(d.weapon.get("guard", 0)) == 1 and (low & SimInput.HEAVY_GUARD) != 0 and not d.winded
			if holding and d.guard_lower == 0:
				d.guard_held += 1
				d.guarding = d.guard_held >= Delver.GUARD_RAISE_TICKS
				if d.guarding:
					d.guard_linger = Delver.GUARD_LINGER_TICKS
					if not was_raised:
						emit({"type": "guard_up", "slot": d.slot})
				_walk(d, move, Delver.GUARD_SPEED_PCT)
				return
			if was_raised:
				d.guard_lower = Delver.GUARD_LOWER_TICKS
				emit({"type": "guard_down", "slot": d.slot})
			d.guard_held = 0
			if d.guard_lower > 0:
				d.guard_lower -= 1
				_walk(d, move, 100)
			elif (pressed_low & SimInput.DODGE) != 0 and not d.winded and d.stamina30 >= Delver.DODGE_COST * 30:
				_spend(d, Delver.DODGE_COST)
				d.state = Delver.ST_DODGE
				d.state_ticks = 0
				d.dodge_dir = SimInput.move_units(move) if move != 0 else aim
				emit({"type": "dodge", "slot": d.slot})
			elif (pressed_low & Delver.ACTIVE_KEY) != 0 and _use_active(d, move, aim):
				pass
			elif (low & SimInput.ATTACK) != 0:
				d.state = Delver.ST_WINDUP
				d.state_ticks = 0
				emit({"type": "attack_start", "slot": d.slot})
			else:
				_walk(d, move, 100)
		Delver.ST_WINDUP:
			d.state_ticks += 1
			if d.state_ticks >= int(d.weapon.get("windup", 4)):
				_delver_strike(d)
				d.state = Delver.ST_ACTIVE
				d.state_ticks = 1
				if d.state_ticks >= int(d.weapon.get("active", 1)):
					d.state = Delver.ST_RECOVER
					d.state_ticks = 0
		Delver.ST_ACTIVE:
			d.state_ticks += 1
			if d.state_ticks >= int(d.weapon.get("active", 1)):
				d.state = Delver.ST_RECOVER
				d.state_ticks = 0
		Delver.ST_RECOVER:
			d.state_ticks += 1
			if d.state_ticks >= d.recovery:
				d.state = Delver.ST_IDLE
				d.state_ticks = 0
		Delver.ST_DODGE:
			d.state_ticks += 1
			_move(d, d.dodge_dir, d.speed * Delver.DODGE_SPEED_PCT / 100)
			if d.state_ticks >= Delver.DODGE_TICKS:
				d.state = Delver.ST_IDLE
				d.state_ticks = 0
		Delver.ST_SIDESTEP:
			d.state_ticks += 1
			var n := int(d.active.get("ticks", 12))
			_dash(d, d.move_dir, int(d.active.get("distance", 40)), d.state_ticks, n)
			if d.state_ticks >= n:
				d.state = Delver.ST_IDLE
				d.state_ticks = 0


## Exhausted under 10% of max stamina, and stays so until back to 25% (Stamina and Soul Power).
func _update_winded(d: Delver) -> void:
	var full := d.max_stamina * 30
	if d.winded and d.stamina30 * 100 >= full * Delver.WINDED_UNTIL_PCT:
		d.winded = false
	elif not d.winded and d.stamina30 * 100 < full * Delver.WINDED_BELOW_PCT:
		d.winded = true


func _spend(d: Delver, stamina: int) -> void:
	d.stamina30 = maxi(0, d.stamina30 - stamina * 30)
	d.idle_ticks = 0
	_update_winded(d)


## Walks in the move direction at pct% of speed; half speed again while exhausted.
func _walk(d: Delver, move: int, pct: int) -> void:
	if move == 0:
		return
	var speed := d.speed * pct / 100
	if d.winded:
		speed /= 2
	_move(d, SimInput.move_units(move), speed)


func _move(d: Delver, units: int, speed_px_s: int) -> void:
	var step := (speed_px_s << 16) / Fx.TICKS
	var r := Delver.RADIUS << 16
	d.x = clampi(d.x + Fx.mul(Geo.cos_u(units), step), r, (arena_w << 16) - r)
	d.y = clampi(d.y + Fx.mul(Geo.sin_u(units), step), r, (arena_h << 16) - r)


## Tick k of n of a dash covering exactly total_px pixels.
func _dash(d: Delver, units: int, total_px: int, k: int, n: int) -> void:
	var step := (total_px << 16) * k / n - (total_px << 16) * (k - 1) / n
	var r := Delver.RADIUS << 16
	d.x = clampi(d.x + Fx.mul(Geo.cos_u(units), step), r, (arena_w << 16) - r)
	d.y = clampi(d.y + Fx.mul(Geo.sin_u(units), step), r, (arena_h << 16) - r)


## The class active on R (classes.json, canon section 5). It needs its full cost, a finished
## cooldown and a delver who is not exhausted; the cost is paid and the cooldown starts at once.
## False when it cannot be used, so the press does nothing.
func _use_active(d: Delver, move: int, aim: int) -> bool:
	if d.active_cd > 0 or d.winded:
		return false
	var cost := int(d.active.get("cost", 0))
	var soul := String(d.active.get("resource", "stamina")) == "soul"
	if (soul and d.soul < cost) or (not soul and d.stamina30 < cost * 30):
		return false
	match d.active_id():
		"shield_bash":
			_shield_bash(d)
		"sidestep":
			d.state = Delver.ST_SIDESTEP
			d.state_ticks = 0
			d.move_dir = SimInput.move_units(move) if move != 0 else aim
		"pinning_shot":
			projectiles.append(Projectile.loose(_next_id, d, d.aim, int(d.active.get("damage_pct", 100)), true))
			_next_id += 1
		_:
			return false          # the Mender's and Caster's actives are not in the slice
	if soul:
		d.soul -= cost
	else:
		_spend(d, cost)
	d.active_cd = int(d.active.get("cooldown", 0))
	emit({"type": "active", "slot": d.slot, "id": d.active_id()})
	return true


## Shield Bash: every monster in a 90 degree cone out to 24 px takes 100% weapon damage, and a
## normal monster's telegraph is interrupted (not a variant's, a Named's, a warden's or a lord's).
func _shield_bash(d: Delver) -> void:
	var range_px := int(d.active.get("range", 24))
	var arc := int(d.active.get("arc", 32))
	for m in monsters:
		if not m.alive() or not Geo.in_arc(d.x, d.y, d.aim, m.x, m.y, range_px, arc):
			continue
		_hit_monster(d, m, int(d.active.get("damage_pct", 100)))
		if m.alive() and m.role == "normal" and m.state == Monster.ST_WINDUP:
			m.state = Monster.ST_RECOVER
			m.state_ticks = 0
			emit({"type": "interrupt", "monster": m.id, "by": d.slot})


## The first active tick of a light attack: a melee weapon hits every monster in its arc, a
## bow looses an arrow.
func _delver_strike(d: Delver) -> void:
	emit({"type": "attack_strike", "slot": d.slot})
	if int(d.weapon.get("speed", 0)) > 0:
		projectiles.append(Projectile.loose(_next_id, d, d.aim, 100, false))
		_next_id += 1
		return
	var range_px: int = int(d.weapon.get("range", 24))
	var arc: int = int(d.weapon.get("arc", 32))
	for m in monsters:
		if m.alive() and Geo.in_arc(d.x, d.y, d.aim, m.x, m.y, range_px, arc):
			_hit_monster(d, m, 100)


## A delver's hit on a monster, by the steps of Damage and Armour: base x skill%, the stat step,
## the class passive (Rear Arc or Steady Aim), then armour. Threat gains the damage removed.
func _hit_monster(d: Delver, m: Monster, skill_pct: int) -> int:
	var base := int(d.weapon.get("base", 10)) * skill_pct / 100
	var weapon_type: int = int(d.weapon.get("type", Combat.TYPE_SLASHING))
	var amount := Combat.physical(base, d.stat("STR"), Combat.type_bonus(weapon_type, d.stats),
			int(m.def.get("pr", 0)), _passive_pct(d, m))
	var removed := mini(amount, m.hp)
	m.hp -= amount
	m.threat[d.slot] += removed
	emit({"type": "hit", "target": m.id, "by": d.slot, "amount": amount})
	if m.hp <= 0:
		m.hp = 0
		m.state = Monster.ST_DEAD
		emit({"type": "death", "target": m.id})
		_monster_fell(m, d)
	return amount


## A kill's experience (Levelling and Experience). Every living delver within 240 px of the
## monster is credited on their own record, whoever struck the blow. A warden pays 3 (5 on
## floors 8 and deeper) and a floor lord 15 on every kill; any other monster pays its grade's
## value (grade 9: 1 ... grade 1: 9) on each delver's first kill of its type, ever.
func _monster_fell(m: Monster, killer: Delver) -> void:
	for d in delvers:
		if not d.alive() or Geo.dist2_px(d.x, d.y, m.x, m.y) > XP_RANGE_PX * XP_RANGE_PX:
			continue
		if m.role == "warden":
			_gain_xp(d, WARDEN_XP_DEEP if int(rift.get("floor", 0)) >= DEEP_FLOOR else WARDEN_XP, "warden")
		elif m.role == "lord":
			_gain_xp(d, LORD_XP, "lord")
		elif not d.has_killed(m.kind):
			d.first_kills_run.append(m.kind)
			d.first_kills_run.sort_custom(func(a: String, b: String) -> bool:
				return int(Content.monster(a).get("number", 0)) < int(Content.monster(b).get("number", 0)))
			emit({"type": "first_kill", "slot": d.slot, "monster": m.kind})
			_gain_xp(d, 10 - int(m.def.get("grade", 9)), "first_kill")
			if int(m.def.get("grade", 9)) == FIRST_LESSON_GRADE:
				_drop_orb(m, d.slot)
	if not m.boss():
		_essence_roll(m, killer)


## Every kill of a monster with an essence makes one roll on the loot stream: 0.5% for grades 9
## to 7, 1% for 6 to 4, 2% for 3 to 1, ten times that inside a rift (Essence Drops). Wardens and
## floor lords roll their own loot instead. The orb is anyone's, or in a sealed rift the
## killing blow's, held for the spoils window.
func _essence_roll(m: Monster, killer: Delver) -> void:
	if String(m.def.get("essence", "")).is_empty():
		return
	var grade := int(m.def.get("grade", 9))
	var bp := 50 if grade >= 7 else (100 if grade >= 4 else 200)
	if sealed():
		bp *= RIFT_DROP_MULT
	if rng(Rng.STREAM_LOOT).chance_bp(bp):
		_drop_orb(m, killer.slot if sealed() else -1)


## An orb of the monster's essence where it died, lasting 1,800 ticks. Its colour is the
## essence's only colour, or a draw from the loot stream among several.
func _drop_orb(m: Monster, owner: int) -> void:
	var essence := String(m.def.get("essence", ""))
	var colours: Array = Content.essence(essence).get("colours", [])
	if colours.is_empty():
		return
	var colour := String(colours[0] if colours.size() == 1 else colours[rng(Rng.STREAM_LOOT).below(colours.size())])
	var o := Orb.drop(_next_id, essence, colour, owner, m.x, m.y)
	_next_id += 1
	o.held = sealed() and spoils_end == 0
	orbs.append(o)
	if not o.held:
		_emit_orb(o)


func _emit_orb(o: Orb) -> void:
	emit({"type": "orb", "id": o.id, "essence": o.essence, "colour": o.colour, "owner": o.owner, "x": o.x, "y": o.y})


## Orbs age, lapse at 1,800 ticks, and are absorbed by touch: each in id order, by the lowest
## slot it is open to that touches it and can take it. One that cannot be taken passes through.
func _step_orbs() -> void:
	var touch := (Orb.RADIUS + Delver.RADIUS) * (Orb.RADIUS + Delver.RADIUS)
	for o in orbs:
		if o.held:
			continue
		for d in delvers:
			if d.alive() and o.open_to(d.slot) and Geo.dist2_px(d.x, d.y, o.x, o.y) <= touch and _can_absorb(d, o):
				_absorb(d, o)
				break
		if o.alive:
			o.ticks_left -= 1
			if o.ticks_left <= 0:
				o.alive = false
	var kept: Array[Orb] = []
	for o in orbs:
		if o.alive:
			kept.append(o)
	orbs = kept


## Free slots are the delver's level; slots are filled by the sheet and by this run's orbs.
func free_slot(d: Delver) -> int:
	var filled := {}
	for e: Dictionary in d.sheet.get("essences", []):
		filled[int(e["slot"])] = true
	for e in d.absorbed:
		filled[int(e["slot"])] = true
	for s in d.level:
		if not filled.has(s):
			return s
	return -1


## The checks of Essence Rules, in order: a free slot, a race the essence allows, and no skill
## the orb would grant already held.
func _can_absorb(d: Delver, o: Orb) -> bool:
	if free_slot(d) < 0:
		return false
	var def := Content.essence(o.essence)
	var races: Array = def.get("races", [])
	if not races.is_empty() and not races.has(d.race_id):
		return false
	var held := {}
	for e: Dictionary in d.sheet.get("essences", []):
		for skill in _skills(String(e["id"]), String(e["colour"])):
			held[skill] = true
	for e in d.absorbed:
		for skill in _skills(String(e["id"]), String(e["colour"])):
			held[skill] = true
	for skill in _skills(o.essence, o.colour):
		if held.has(skill):
			return false
	return true


## The skill ids an essence grants in a colour: its passive and that colour's actives
## (a rainbow warden essence grants every active it has).
static func _skills(essence: String, colour: String) -> Array[String]:
	var def := Content.essence(essence)
	var out: Array[String] = [String((def.get("passive", {}) as Dictionary).get("id", ""))]
	var actives: Dictionary = def.get("actives", {})
	for c: String in actives:
		if c == colour or colour == "rainbow":
			for a: Dictionary in actives[c]:
				out.append(String(a.get("id", "")))
	return out


func _absorb(d: Delver, o: Orb) -> void:
	var index := free_slot(d)
	var grade := int(Content.essence(o.essence).get("grade", 9))
	d.absorbed.append({"slot": index, "id": o.essence, "colour": o.colour, "grade": grade})
	o.alive = false
	emit({"type": "absorb", "slot": d.slot, "essence": o.essence, "colour": o.colour, "index": index})


## The spoils window opens: every held orb appears beside its owner, or lapses if its owner fell.
func _release_spoils() -> void:
	for o in orbs:
		if not o.held:
			continue
		o.held = false
		if o.owner < 0 or not delvers[o.owner].alive():
			o.alive = false
			continue
		var d := delvers[o.owner]
		o.x = mini(d.x + (SPOILS_OFFSET_PX << 16), (arena_w << 16) - (Orb.RADIUS << 16))
		o.y = d.y
		_emit_orb(o)


## XP lands at once; a threshold crossed opens a slot and its soul power on this tick.
## Health is not refilled. Soul power rises by what the level adds, to the new maximum.
func _gain_xp(d: Delver, amount: int, why: String) -> void:
	if amount <= 0:
		return
	d.xp += amount
	emit({"type": "xp", "slot": d.slot, "amount": amount, "why": why})
	var reached := Delver.level_for(d.xp)
	while d.level < reached:
		d.level += 1
		var max_before := d.max_soul
		d.max_soul = Delver.BASE_SOUL + d.stat("SOUL") + Delver.level_soul(d.level)
		d.soul += d.max_soul - max_before
		emit({"type": "level", "slot": d.slot, "level": d.level})


## Rear Arc: x125% from a monster's rear half. Steady Aim: x115% on a target more than 96 px away.
func _passive_pct(d: Delver, m: Monster) -> int:
	match d.passive_id():
		"rear_arc":
			if Geo.angle_diff(m.aim, Geo.heading(m.x, m.y, d.x, d.y)) > Delver.GUARD_FRONT:
				return int(d.passive.get("damage_pct", 100))
		"steady_aim":
			var r := int(d.passive.get("range", 96))
			if Geo.dist2_px(d.x, d.y, m.x, m.y) > r * r:
				return int(d.passive.get("damage_pct", 100))
	return 100


## Arrows fly `speed` px a tick, checked every 2 px, and hit the first living monster (lowest id)
## whose body they enter; they fall at their range or the arena's edge.
func _step_projectiles() -> void:
	for p in projectiles:
		var steps := p.speed / Projectile.SUBSTEP_PX
		for _s in steps:
			p.x += Fx.mul(Geo.cos_u(p.dir), Projectile.SUBSTEP_PX << 16)
			p.y += Fx.mul(Geo.sin_u(p.dir), Projectile.SUBSTEP_PX << 16)
			p.travelled += Projectile.SUBSTEP_PX
			for m in monsters:
				if m.alive() and Geo.dist2_px(p.x, p.y, m.x, m.y) <= Monster.RADIUS * Monster.RADIUS:
					_arrow_hits(p, m)
					break
			if not p.alive:
				break
			if p.travelled >= p.range_px or p.x < 0 or p.y < 0 or p.x > (arena_w << 16) or p.y > (arena_h << 16):
				p.alive = false
				break
	var flying: Array[Projectile] = []
	for p in projectiles:
		if p.alive:
			flying.append(p)
	projectiles = flying


func _arrow_hits(p: Projectile, m: Monster) -> void:
	p.alive = false
	var d := delvers[p.slot]
	_hit_monster(d, m, p.skill_pct)
	if p.pin and m.alive():
		if m.role == "normal":
			if m.root(int(d.active.get("root_ticks", 45))):
				emit({"type": "status", "target": m.id, "status": "root", "ticks": m.root_ticks})
		else:
			m.numb(Monster.NUMB_BASE_TICKS)
			emit({"type": "status", "target": m.id, "status": "numb", "ticks": m.numb_ticks})


## Applies a monster's hit to a delver: dodge immunity, then armour (PR), then guard, then death.
func hurt_delver(d: Delver, amount: int, by: Monster) -> void:
	if d.immune():
		emit({"type": "dodged", "slot": d.slot, "by": by.id})
		return
	amount = Combat.armoured(amount, d.stat("PR"))
	if d.guarding and Geo.angle_diff(d.aim, Geo.heading(d.x, d.y, by.x, by.y)) <= Delver.GUARD_FRONT \
			and d.stamina30 >= Delver.GUARD_BLOCK_COST * 30:
		amount = maxi(1, amount / 2)
		_spend(d, Delver.GUARD_BLOCK_COST)
		emit({"type": "blocked", "slot": d.slot, "by": by.id})
	d.hp -= amount
	emit({"type": "hit", "target": d.slot, "by": by.id, "amount": amount})
	if d.hp <= 0:
		d.hp = 0
		d.state = Delver.ST_DEAD
		d.guarding = false
		d.death_tick = tick
		d.death_cause = by.kind
		deaths += 1
		emit({"type": "death", "target": d.slot, "cause": by.kind})


# ------------------------------------------------------------------ world

## Telegraphs are derived from monster state each tick, so they are not part of the hash.
func _build_telegraphs() -> void:
	telegraphs.clear()
	for m in monsters:
		if m.state == Monster.ST_WINDUP:
			var atk := m.attack()
			telegraphs.append({
				"monster": m.id, "shape": "arc", "x": m.x, "y": m.y, "aim": m.aim,
				"range": int(atk.get("range", 20)), "arc": int(atk.get("arc", 40)),
				"elapsed": m.state_ticks, "total": int(atk.get("windup", 15)),
			})


## How a run ends (contract C1). A sealed rift: the warden's death sets clearTick, makes the
## outcome "clear" and opens the spoils window, in which no monster acts; the run ends when it
## closes. Reaching the time limit first is an enrage. Any other rift: clearTick is the warden's
## death tick if it has one, and the run ends only at the timer ("timeout") or at a wipe.
## A wipe or an enrage opens no window.
func _check_outcome() -> void:
	if spoils_end != 0:
		if tick >= spoils_end:
			_end()
		return
	if clear_tick == 0:
		var had_boss := false
		var boss_alive := false
		for m in monsters:
			if _is_boss(m):
				had_boss = true
				boss_alive = boss_alive or m.alive()
		if had_boss and not boss_alive:
			clear_tick = tick
	var any_delver := false
	for d in delvers:
		if d.alive():
			any_delver = true
			break
	if not any_delver:
		outcome = OUT_WIPE
		if sealed():
			clear_tick = 0
		_end()
	elif sealed() and clear_tick != 0:
		outcome = OUT_CLEAR
		spoils_end = tick + SPOILS_TICKS
		emit({"type": "spoils", "ticks": SPOILS_TICKS})
		_release_spoils()
	elif tick >= time_limit:
		outcome = OUT_ENRAGE if sealed() else OUT_TIMEOUT
		_end()


func _end() -> void:
	over = true
	emit({"type": "over", "outcome": OUTCOME_NAMES[outcome]})
