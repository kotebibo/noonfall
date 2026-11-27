class_name Monster
## A monster inside the simulation. Plain data; behaviour lives in ai.gd.
## Every field that affects results is written in write_state(), in declaration order.

const ST_IDLE := 0
const ST_CHASE := 1
const ST_WINDUP := 2
const ST_RECOVER := 3
const ST_DEAD := 4

const RADIUS := 8                # body radius in pixels, for arrows
const HARD_CONTROL_IMMUNE := 90  # after a Root ends, no Root for 90 ticks (Status Effects)
const NUMB_SLOW_PCT := 20
const NUMB_BASE_TICKS := 45     # Numb's base length (Status Effects)
const SLOW_CAP_PCT := 50

# identity (fixed at creation)
var id: int = 0
var kind: String = ""
var number: int = 0              # the monster's stable number from monsters.json
var def: Dictionary = {}
var role: String = "normal"      # normal | variant | named | warden | lord
var max_hp: int = 0
var home_x: int = 0
var home_y: int = 0

# state
var x: int = 0                   # 16.16 pixels
var y: int = 0
var aim: int = 0
var hp: int = 0
var state: int = ST_IDLE
var state_ticks: int = 0
var target: int = -1             # slot of the delver it is fighting, or -1
var threat: Array[int] = []      # one entry per party slot
var retarget_in: int = 0
var root_ticks: int = 0          # Root: no movement; may still strike
var root_immune: int = 0         # ticks of Root immunity left
var numb_ticks: int = 0          # Numb: -20% move speed (half for wardens and lords)


static func spawn(entity_id: int, kind_id: String, px: int, py: int, players: int, role_name: String) -> Monster:
	var m := Monster.new()
	m.id = entity_id
	m.kind = kind_id
	m.def = Content.monster(kind_id)
	m.number = int(m.def.get("number", 0))
	m.role = role_name
	m.max_hp = Combat.scaled_hp(int(m.def.get("hp", 1)), role_name, players)
	m.hp = m.max_hp
	m.x = px << 16
	m.y = py << 16
	m.home_x = m.x
	m.home_y = m.y
	m.threat.resize(players)
	m.threat.fill(0)
	return m


func alive() -> bool:
	return state != ST_DEAD


func attack() -> Dictionary:
	return def.get("attack", {})


func boss() -> bool:
	return role == "warden" or role == "lord"


## A status length after resistance: base x (100 - R) / 100, never below 25% of base (Status Effects).
static func status_length(base: int, resist_pct: int) -> int:
	return maxi(base * 25 / 100, base * (100 - clampi(resist_pct, 0, 100)) / 100)


## Roots for `base` ticks unless immune. Wardens and lords are immune to hard control; a variant
## or a Named takes it for half. MR resists at MR / 2 percent. True when it took hold.
func root(base: int) -> bool:
	if boss() or root_immune > 0:
		return false
	var ticks := status_length(base, int(def.get("mr", 0)) / 2)
	if role == "variant" or role == "named":
		ticks /= 2
	root_ticks = maxi(root_ticks, ticks)
	return true


## Numb for `base` ticks (RES_POISON resists it); the stronger length stays.
func numb(base: int) -> void:
	numb_ticks = maxi(numb_ticks, status_length(base, int(def.get("res_poison", 0))))


## Move speed after slows, in pixels per second.
func move_speed() -> int:
	var slow := 0
	if numb_ticks > 0:
		slow += NUMB_SLOW_PCT / 2 if boss() else NUMB_SLOW_PCT
	return int(def.get("speed", 48)) * (100 - mini(slow, SLOW_CAP_PCT)) / 100


## Counts statuses down by one tick; called once per tick before the monster acts.
func tick_statuses() -> void:
	if root_ticks > 0:
		root_ticks -= 1
		if root_ticks == 0:
			root_immune = HARD_CONTROL_IMMUNE
	elif root_immune > 0:
		root_immune -= 1
	if numb_ticks > 0:
		numb_ticks -= 1


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(number)
	w.i(x)
	w.i(y)
	w.i(aim)
	w.i(hp)
	w.i(state)
	w.i(state_ticks)
	w.i(target)
	for t in threat:
		w.i(t)
	w.i(retarget_in)
	w.i(root_ticks)
	w.i(root_immune)
	w.i(numb_ticks)
