class_name Monster
## A monster inside the simulation. Plain data; behaviour lives in ai.gd.
## Every field that affects results is written in write_state(), in declaration order.

const ST_IDLE := 0
const ST_CHASE := 1
const ST_WINDUP := 2
const ST_RECOVER := 3
const ST_DEAD := 4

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
