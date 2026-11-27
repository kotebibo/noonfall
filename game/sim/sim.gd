class_name Sim
## One run of one party: the whole world, stepped one tick at a time from input records.
## Pure: no nodes, no floats, no clocks. The same script runs in the browser and, headless,
## on the server, which is what makes a run verifiable. Contract C1 in docs/CONTRACTS.md.

const SIM_VERSION := 1           # bump on ANY change that alters results

const OUT_RUNNING := 0
const OUT_CLEAR := 1
const OUT_WIPE := 2
const OUT_ENRAGE := 3
const OUT_TIMEOUT := 4
const OUTCOME_NAMES: Array[String] = ["running", "clear", "wipe", "enrage", "timeout"]

const FIRST_ENTITY_ID := 16      # ids 0..4 are the delvers' slots
const GUARD_THREAT_MULT := 3

# read-only views for presentation
var tick: int = 0
var delvers: Array[Delver] = []
var monsters: Array[Monster] = []
var projectiles: Array = []
var telegraphs: Array[Dictionary] = []
var events: Array[Dictionary] = []

var rift: Dictionary = {}
var rift_number: int = 0
var run_class: int = 0
var seed: PackedByteArray = PackedByteArray()
var outcome: int = OUT_RUNNING
var deaths: int = 0
var arena_w: int = 0             # pixels
var arena_h: int = 0
var time_limit: int = 0          # ticks

var _rng: Array[Rng] = []        # index = stream id
var _next_id: int = FIRST_ENTITY_ID


static func create(config: Dictionary) -> Sim:
	var s := Sim.new()
	s.seed = config.get("seed", PackedByteArray())
	if s.seed.size() != 32:
		s.seed.resize(32)
	s.rift_number = int(config.get("rift", 0))
	s.run_class = int(config.get("class", 0))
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
		var slot: int = int(member.get("slot", s.delvers.size()))
		var d := Delver.from_kit(slot, String(member.get("kit", "")))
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
	if outcome != OUT_RUNNING:
		return
	for d in delvers:
		var at := d.slot * SimInput.SIZE
		if at + SimInput.SIZE <= inputs.size() and SimInput.valid(inputs, at):
			_step_delver(d, inputs[at], inputs[at + 1], inputs[at + 2], inputs[at + 3])
		else:
			_step_delver(d, 0, d.aim, 0, 0)
	for m in monsters:
		Ai.step(self, m)
	_build_telegraphs()
	tick += 1
	_check_outcome()


func rng(stream_id: int) -> Rng:
	return _rng[stream_id]


func emit(event: Dictionary) -> void:
	event["tick"] = tick
	events.append(event)


func is_over() -> bool:
	return outcome != OUT_RUNNING


func result() -> Dictionary:
	var boss_hp := 0
	for m in monsters:
		if m.alive() and (m.role == "warden" or m.role == "lord"):
			boss_hp += m.hp
	return {"outcome": OUTCOME_NAMES[outcome], "ticks": tick, "deaths": deaths, "bossHp": boss_hp}


func loadout_hashes() -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	for d in delvers:
		out.append(Content.loadout_hash(d.kit_id, SIM_VERSION))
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
	w.i(deaths)
	for d in delvers:
		d.write_state(w)
	for m in monsters:
		m.write_state(w)
	return w.sha256()


# ------------------------------------------------------------------ delvers

func _step_delver(d: Delver, move: int, aim: int, low: int, high: int) -> void:
	if not d.alive():
		return
	var pressed_low := low & ~d.prev_low
	d.prev_low = low
	d.prev_high = high
	d.idle_ticks += 1
	if d.idle_ticks > Delver.STAMINA_IDLE_TICKS:
		d.stamina30 = mini(d.max_stamina * 30, d.stamina30 + Delver.STAMINA_REGEN_PER_S)
	d.guarding = false
	match d.state:
		Delver.ST_IDLE:
			d.aim = aim
			if (pressed_low & SimInput.DODGE) != 0 and d.stamina30 >= Delver.DODGE_COST * 30:
				_spend(d, Delver.DODGE_COST)
				d.state = Delver.ST_DODGE
				d.state_ticks = 0
				d.dodge_dir = SimInput.move_units(move) if move != 0 else aim
				emit({"type": "dodge", "slot": d.slot})
			elif (low & SimInput.ATTACK) != 0:
				d.state = Delver.ST_WINDUP
				d.state_ticks = 0
				emit({"type": "attack_start", "slot": d.slot})
			else:
				d.guarding = (low & SimInput.HEAVY_GUARD) != 0 and int(d.weapon.get("guard", 0)) == 1
				if move != 0:
					var pct := Delver.GUARD_SPEED_PCT if d.guarding else 100
					_move(d, SimInput.move_units(move), d.speed * pct / 100)
		Delver.ST_WINDUP:
			d.state_ticks += 1
			if d.state_ticks >= int(d.weapon.get("windup", 4)):
				_delver_strike(d)
				d.state = Delver.ST_RECOVER
				d.state_ticks = 0
		Delver.ST_RECOVER:
			d.state_ticks += 1
			if d.state_ticks >= int(d.weapon.get("recovery", 10)):
				d.state = Delver.ST_IDLE
				d.state_ticks = 0
		Delver.ST_DODGE:
			d.state_ticks += 1
			_move(d, d.dodge_dir, d.speed * Delver.DODGE_SPEED_PCT / 100)
			if d.state_ticks >= Delver.DODGE_TICKS:
				d.state = Delver.ST_IDLE
				d.state_ticks = 0


func _spend(d: Delver, stamina: int) -> void:
	d.stamina30 = maxi(0, d.stamina30 - stamina * 30)
	d.idle_ticks = 0


func _move(d: Delver, units: int, speed_px_s: int) -> void:
	var step := (speed_px_s << 16) / Fx.TICKS
	var r := Delver.RADIUS << 16
	d.x = clampi(d.x + Fx.mul(Geo.cos_u(units), step), r, (arena_w << 16) - r)
	d.y = clampi(d.y + Fx.mul(Geo.sin_u(units), step), r, (arena_h << 16) - r)


func _delver_strike(d: Delver) -> void:
	var range_px: int = int(d.weapon.get("range", 24))
	var arc: int = int(d.weapon.get("arc", 40))
	var base: int = int(d.weapon.get("base", 10))
	var weapon_type: int = int(d.weapon.get("type", Combat.TYPE_SLASHING))
	emit({"type": "attack_strike", "slot": d.slot})
	for m in monsters:
		if not m.alive() or not Geo.in_arc(d.x, d.y, d.aim, m.x, m.y, range_px, arc):
			continue
		var amount := Combat.physical(base, d.stat("STR"), Combat.type_bonus(weapon_type, d.stats), int(m.def.get("pr", 0)))
		m.hp -= amount
		m.threat[d.slot] += amount * (GUARD_THREAT_MULT if int(d.weapon.get("guard", 0)) == 1 else 1)
		emit({"type": "hit", "target": m.id, "by": d.slot, "amount": amount})
		if m.hp <= 0:
			m.hp = 0
			m.state = Monster.ST_DEAD
			emit({"type": "death", "target": m.id})


## Applies a monster's hit to a delver: dodge immunity, then guard, then death.
func hurt_delver(d: Delver, amount: int, by: Monster) -> void:
	if d.immune():
		emit({"type": "dodged", "slot": d.slot, "by": by.id})
		return
	if d.guarding and Geo.angle_diff(d.aim, Geo.heading(d.x, d.y, by.x, by.y)) <= 64 \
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
		deaths += 1
		emit({"type": "death", "target": d.slot})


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


func _check_outcome() -> void:
	var any_delver := false
	for d in delvers:
		if d.alive():
			any_delver = true
			break
	var any_monster := false
	for m in monsters:
		if m.alive():
			any_monster = true
			break
	if not any_delver:
		outcome = OUT_WIPE
	elif not any_monster:
		outcome = OUT_CLEAR
	elif tick >= time_limit:
		outcome = OUT_TIMEOUT
	if outcome != OUT_RUNNING:
		emit({"type": "over", "outcome": OUTCOME_NAMES[outcome]})
