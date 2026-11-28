class_name Trap
## A floor trap (Hazards, traps.json): it clicks when a delver steps on it, warns for its telegraph
## (at least 15 ticks, seen or unseen), then fires once on whoever stands in its area. A delver
## within 24 + 2 x SIX px draws it for the whole party; holding Interact beside a drawn trap for its
## disarm ticks removes it, where the trap allows. Every field that affects results is written in
## write_state(), in declaration order.

const ARMED := 0
const CLICKED := 1               # stepped on: its telegraph is counting down
const SPENT := 2
const DISARMED := 3
const BESIDE_PX := 24            # a disarm is held from within 24 px

var id: int = 0
var kind: String = ""            # traps.json id
var def: Dictionary = {}
var tx: int = 0                  # its tile
var ty: int = 0
var lane_x0: int = 0             # a dart wall's lane: the room's tiles along its row
var lane_x1: int = 0
var state: int = ARMED
var seen: bool = false           # drawn for the party
var spring_left: int = 0
var by_slot: int = -1            # the delver who stepped on it
var disarm_slot: int = -1
var disarm_ticks: int = 0


static func place(entity_id: int, kind_id: String, tile_x: int, tile_y: int) -> Trap:
	var t := Trap.new()
	t.id = entity_id
	t.kind = kind_id
	t.def = Content.table("traps").get(kind_id, {})
	t.tx = tile_x
	t.ty = tile_y
	return t


## Its centre, 16.16 pixels.
func x() -> int:
	return (tx * Grid.TILE + Grid.TILE / 2) << 16


func y() -> int:
	return (ty * Grid.TILE + Grid.TILE / 2) << 16


## The damage of its band (one value a band, I to V).
func damage(band: int) -> int:
	var column: Array = def.get("damage", [0])
	return int(column[clampi(band, 1, column.size()) - 1])


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(int(def.get("number", 0)))
	w.i(tx)
	w.i(ty)
	w.i(state)
	w.b(seen)
	w.i(spring_left)
	w.i(by_slot)
	w.i(disarm_slot)
	w.i(disarm_ticks)
