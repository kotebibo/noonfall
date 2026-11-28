class_name ItemDrop
## A dropped item (Rift Loot Rolls, Monster Drops): a warden's relic or riftkey, or a chest's piece,
## lying where it fell for 1,800 ticks or, in a sealed rift, held for the killing blow until the
## spoils window and then set down beside them. Picked up by touch, by its owner. C11 lists every
## mintable one with the slot holding it at the end. Every field that affects results is written in
## write_state(), in declaration order.

const RADIUS := 8
const LIFETIME := 1800

var id: int = 0
var item: String = ""            # items.json or relics.json id
var owner: int = -1              # the only slot that may take it, or -1 for any
var x: int = 0                   # 16.16 pixels
var y: int = 0
var held: bool = false           # held for the spoils window
var on_ground: bool = true
var holder: int = -1             # the slot carrying it, or -1
var place: int = 0               # where it lies: 0 the floor, else the open rift's number
var ticks_left: int = LIFETIME   # on the ground; it vanishes at 0
var rift: String = ""            # a riftkey's rift (C9)
var pattern: String = ""         # a piece's pattern and tier (C9)
var tier: int = 0
var asset: String = ""           # an item asset carried in (C9 asset), "" for a find
var from: int = -1               # the slot that carried it in, -1 for a find (C11 M3)
var index: int = -1              # its place in that sheet's items
var taken: int = -1              # the slot from whose remains its holder took it, or -1
var remains: int = -1            # the remains it lies in (entity id), or -1
var wear: int = -1               # durability left; -1 for what never wears
var wear_start: int = -1
var essence: String = ""         # a filled phial's orb (C9 essence and colour)
var colour: String = ""
var spent: bool = false          # a filled phial opened: not carried out
var seized: bool = false         # a lord's trophy from a kill with no writ (C11 M4)


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(Content.code(item))
	w.i(owner)
	w.i(x)
	w.i(y)
	w.b(held)
	w.b(on_ground)
	w.i(holder)
	w.i(place)
	w.i(ticks_left)
	w.i(int(Content.table("rifts").get(rift, {}).get("number", -1)))
	var patterns: Dictionary = Content.item(item).get("patterns", {})
	var pat: Dictionary = patterns.get(pattern, {})
	w.i(int(pat.get("number", -1)))
	w.i(tier)
	w.i(from)
	w.i(index)
	w.i(taken)
	w.i(remains)
	w.i(wear)
	w.i(wear_start)
	w.i(int(Content.essence(essence).get("number", 0)))
	w.i(Sheet.COLOURS.find(colour) + 1)
	w.b(spent)
	w.b(seized)
