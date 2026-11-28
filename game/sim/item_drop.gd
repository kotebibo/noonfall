class_name ItemDrop
## A dropped item (Rift Loot Rolls): a warden's relic, lying where it fell or, in a sealed rift,
## held for the killing blow until the spoils window and then set down beside them. Picked up by
## touch, by its owner. C11 lists every mintable one with the slot holding it at the end.
## Every field that affects results is written in write_state(), in declaration order.

const RADIUS := 8

var id: int = 0
var item: String = ""            # items.json id
var owner: int = -1              # the only slot that may take it, or -1 for any
var x: int = 0                   # 16.16 pixels
var y: int = 0
var held: bool = false           # held for the spoils window
var on_ground: bool = true
var holder: int = -1             # the slot carrying it, or -1
var place: int = 0               # where it lies: 0 the floor, else the open rift's number


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(int(Content.item(item).get("number", 0)))
	w.i(owner)
	w.i(x)
	w.i(y)
	w.b(held)
	w.b(on_ground)
	w.i(holder)
	w.i(place)
