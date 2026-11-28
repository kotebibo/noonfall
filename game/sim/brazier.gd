class_name Brazier
## A Rimehollow brazier (Rift - The Rimehollow rule 6): one solid tile. A delver within 24 px
## lights it with a 24-tick channel (Interact held), broken by moving, rolling or being hit. It
## burns for 1,800 ticks, then lies spent for 900 and cannot be lit. A lit brazier warms delvers
## within 64 px. Every field that affects results is written in write_state(), in declaration order.

const UNLIT := 0
const LIT := 1
const SPENT := 2

var id: int = 0
var name: String = ""            # H1, H2, D1, A1 ... from the map
var room: String = ""
var tx: int = 0                  # its tile
var ty: int = 0
var state: int = UNLIT
var ticks_left: int = 0          # of burning or of being spent
var channel_slot: int = -1       # the delver lighting it
var channel_ticks: int = 0


func x() -> int:
	return (tx * Grid.TILE + Grid.TILE / 2) << 16


func y() -> int:
	return (ty * Grid.TILE + Grid.TILE / 2) << 16


func lit() -> bool:
	return state == LIT


func light(burn: int) -> void:
	state = LIT
	ticks_left = burn
	channel_slot = -1
	channel_ticks = 0


## Smothered (Grusk): put out at once and spent for `spent` ticks.
func smother(spent: int) -> void:
	state = SPENT
	ticks_left = spent
	channel_slot = -1
	channel_ticks = 0


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(state)
	w.i(ticks_left)
	w.i(channel_slot)
	w.i(channel_ticks)
