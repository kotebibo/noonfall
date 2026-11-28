class_name Remains
## A dead delver's remains (Ghosts and Remains, the in-party part): its purse, its carried items (the
## bound kit excepted) and its goods, where it fell. A party member takes one thing per 60-tick
## channel of Interact within 24 px, broken by damage: the purse first (80% to the taker, the rest
## destroyed), then the items in entity id order, then the goods by ascending id. Every field that
## affects results is written in write_state(), in declaration order.

const TAKE_TICKS := 60
const REACH_PX := 24
const PURSE_PCT := 80

var id: int = 0
var slot: int = 0                # the dead
var x: int = 0                   # 16.16 pixels
var y: int = 0
var place: int = 0               # 0 the floor, else the open rift's number
var shards: int = 0              # the purse
var grams: int = 0               # its weight
var goods: Array[Dictionary] = []   # [{id, count}] by ascending id


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(slot)
	w.i(x)
	w.i(y)
	w.i(place)
	w.i(shards)
	w.i(grams)
	w.i(goods.size())
	for g in goods:
		w.i(Content.code(String(g["id"])))
		w.i(int(g["count"]))
