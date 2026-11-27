class_name Delver
## A player character inside the simulation. Plain data plus its derived values.
## Every field that affects results is written in write_state(), in declaration order.

const ST_IDLE := 0
const ST_WINDUP := 1
const ST_RECOVER := 2
const ST_DODGE := 3
const ST_DEAD := 4

const BASE_HP := 120
const HP_PER_BON := 3
const BASE_STAMINA := 100
const STAMINA_PER_END := 2
const BASE_SOUL := 20
const BASE_SPEED := 72           # pixels per second
const SPEED_CAP_PCT := 30
const DODGE_COST := 25
const DODGE_TICKS := 14
const DODGE_IMMUNE_UNTIL := 10   # immune on dodge ticks 1..10
const DODGE_SPEED_PCT := 220
const STAMINA_REGEN_PER_S := 20
const STAMINA_IDLE_TICKS := 30
const GUARD_SPEED_PCT := 50
const GUARD_BLOCK_COST := 10
const RADIUS := 6                # collision radius in pixels

# identity (fixed at creation)
var slot: int = 0
var kit_id: String = ""
var stats: Dictionary = {}
var weapon: Dictionary = {}
var max_hp: int = 0
var max_stamina: int = 0
var max_soul: int = 0
var speed: int = 0               # pixels per second

# state
var x: int = 0                   # 16.16 pixels
var y: int = 0
var aim: int = 0                 # angle units
var hp: int = 0
var stamina30: int = 0           # stamina x 30, so regeneration per tick is a whole number
var soul: int = 0
var state: int = ST_IDLE
var state_ticks: int = 0         # ticks spent in the current state
var dodge_dir: int = 0
var guarding: bool = false
var idle_ticks: int = 0          # ticks since stamina was last spent
var prev_low: int = 0
var prev_high: int = 0


static func from_kit(slot_index: int, id: String) -> Delver:
	var d := Delver.new()
	var kit := Content.kit(id)
	d.slot = slot_index
	d.kit_id = id
	d.stats = kit.get("stats", {})
	d.weapon = kit.get("weapon", {})
	d.max_hp = BASE_HP + HP_PER_BON * d.stat("BON")
	d.max_stamina = BASE_STAMINA + STAMINA_PER_END * d.stat("END")
	var level: int = int(kit.get("level", 1))
	var level_bonus := 0
	for l in range(2, level + 1):
		level_bonus += 10 if l <= 5 else 30
	d.max_soul = BASE_SOUL + d.stat("SOUL") + level_bonus
	d.speed = BASE_SPEED * (100 + mini(d.stat("AGI") / 2, SPEED_CAP_PCT)) / 100
	d.hp = d.max_hp
	d.stamina30 = d.max_stamina * 30
	d.soul = d.max_soul
	return d


func stat(code: String) -> int:
	return int(stats.get(code, 0))


func alive() -> bool:
	return state != ST_DEAD


func stamina() -> int:
	return stamina30 / 30


## True while a dodge roll makes the delver immune to hits.
func immune() -> bool:
	return state == ST_DODGE and state_ticks >= 1 and state_ticks <= DODGE_IMMUNE_UNTIL


func write_state(w: StateWriter) -> void:
	w.i(slot)
	w.i(x)
	w.i(y)
	w.i(aim)
	w.i(hp)
	w.i(stamina30)
	w.i(soul)
	w.i(state)
	w.i(state_ticks)
	w.i(dodge_dir)
	w.b(guarding)
	w.i(idle_ticks)
	w.i(prev_low)
	w.i(prev_high)
