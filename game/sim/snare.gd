class_name Snare
## The goblin snare (Family - Goblins rule 3, Hazards): it arms 30 ticks after it is placed;
## stepped on (a delver within 16 px) it warns for 15 ticks, then roots whoever stands in it for
## 60 ticks; it lasts 900 ticks unsprung and is disarmed by holding Interact for 45 ticks beside it.
## Every field that affects results is written in write_state(), in declaration order.

const BESIDE_PX := 24            # "from beside it": within 24 px, but not within the trigger radius

var id: int = 0
var by: String = ""              # content id of the monster that laid it
var owner_slot: int = -1         # a delver's Snare Trap: the slot that laid it; it catches monsters
var boss_numb: int = 60          # a warden or lord that touches a delver's trap is Numbed instead
var x: int = 0                   # 16.16 pixels
var y: int = 0
var arm_left: int = 30
var life_left: int = 900
var radius: int = 16
var root: int = 60
var disarm: int = 45
var spring: int = 15             # a goblin snare's warning once stepped on (Hazards)
var spring_left: int = 0
var disarm_slot: int = -1        # the delver disarming it
var disarm_ticks: int = 0
var alive: bool = true
var laid_at: int = 0             # the tick it was laid: it starts arming on the next


static func lay(entity_id: int, m: Monster, def: Dictionary) -> Snare:
	var s := Snare.new()
	s.id = entity_id
	s.by = m.kind
	s.x = m.x
	s.y = m.y
	s.arm_left = int(def.get("arm", 30))
	s.life_left = int(def.get("lasts", 900))
	s.radius = int(def.get("radius", 16))
	s.root = int(def.get("root", 60))
	s.disarm = int(def.get("disarm", 45))
	s.spring = int(def.get("spring", 15))
	return s


## A delver's Snare Trap (Goblin Essence): laid at their feet, it catches the first monster to
## come within its trigger radius.
static func trap(entity_id: int, d: Delver, def: Dictionary) -> Snare:
	var s := Snare.new()
	s.id = entity_id
	s.owner_slot = d.slot
	s.x = d.x
	s.y = d.y
	s.arm_left = int(def.get("arm", 30))
	s.life_left = int(def.get("lasts", 900))
	s.radius = int(def.get("radius", 16))
	s.root = int(def.get("root", 60))
	s.boss_numb = int(def.get("boss_numb", 60))
	return s


func armed() -> bool:
	return alive and arm_left == 0


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(owner_slot)
	w.i(x)
	w.i(y)
	w.i(arm_left)
	w.i(life_left)
	w.i(disarm_slot)
	w.i(disarm_ticks)
	w.b(alive)
	w.i(laid_at)
	w.i(spring_left)
