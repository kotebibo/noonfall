class_name Sim
## One run of one party: the whole world, stepped one tick at a time from input records.
## Pure: no nodes, no floats, no clocks. The same script runs in the browser and, headless,
## on the server, which is what makes a run verifiable. Contract C1 in docs/CONTRACTS.md.

const SIM_VERSION := 2           # bump on ANY change that alters results (2 = character sheets)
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
	if spoils_end == 0:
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
			if d.state_ticks >= d.recovery:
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


## Applies a monster's hit to a delver: dodge immunity, then armour (PR), then guard, then death.
func hurt_delver(d: Delver, amount: int, by: Monster) -> void:
	if d.immune():
		emit({"type": "dodged", "slot": d.slot, "by": by.id})
		return
	amount = Combat.armoured(amount, d.stat("PR"))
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
	elif tick >= time_limit:
		outcome = OUT_ENRAGE if sealed() else OUT_TIMEOUT
		_end()


func _end() -> void:
	over = true
	emit({"type": "over", "outcome": OUTCOME_NAMES[outcome]})
