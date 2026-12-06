class_name Orb
## An essence orb on the ground (Essence Rules, Essence Drops; contract C1 event "orb").
## It lies where its monster died for 1,800 ticks and is absorbed by touching it while holding
## Interact for 20 ticks (C1 as amended by CR-010, P8). An orb with an owner
## can be seen and taken by that slot alone; owner -1 means anyone. In a sealed rift an orb is
## held until the warden falls, then appears beside its owner for the spoils window.
## Every field that affects results is written in write_state(), in declaration order.

const LIFETIME := 1800           # ticks
const RADIUS := 8                # pixels
const HOLD_TICKS := 20           # Interact held while touching it absorbs it (Essence Rules)

var id: int = 0
var essence: String = ""
var colour: String = ""
var owner: int = -1              # the only slot that can see and take it, or -1 for any
var x: int = 0                   # 16.16 pixels
var y: int = 0
var ticks_left: int = LIFETIME
var held: bool = false           # held for the spoils window, not yet on the ground
var alive: bool = true
var place: int = 0               # where it lies: 0 the floor, else the open rift's number


static func drop(entity_id: int, essence_id: String, colour_id: String, owner_slot: int, px: int, py: int) -> Orb:
	var o := Orb.new()
	o.id = entity_id
	o.essence = essence_id
	o.colour = colour_id
	o.owner = owner_slot
	o.x = px
	o.y = py
	return o


## True when `slot` can see and take this orb now.
func open_to(slot: int) -> bool:
	return alive and not held and (owner == -1 or owner == slot)


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(int(Content.essence(essence).get("number", 0)))
	w.i(Sheet.COLOURS.find(colour) + 1)
	w.i(owner)
	w.i(x)
	w.i(y)
	w.i(ticks_left)
	w.b(held)
	w.b(alive)
	w.i(place)
