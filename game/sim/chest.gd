class_name Chest
## A chest (Floors 1 and 2, floors.json chest): opened by Interact held still within 16 px for its
## open ticks, it spills shards, goods and at times a piece; a cursed one adds curse stacks to its
## opener and doubles its shards. A Mimic's chest is a hidden monster that wakes as a delver begins
## to open it and spills the chest when it dies. Every field that affects results is written in
## write_state(), in declaration order.

var id: int = 0
var x: int = 0                   # 16.16 pixels
var y: int = 0
var zone: int = 0                # Floorgen.ZONES index
var cursed: bool = false
var mimic: int = -1              # the Mimic's entity id, or -1
var opened: bool = false         # opened, spilt, or woken as a Mimic
var cache: int = -1              # a rift's cache (the Shaft's seam chest): its shards, 0 a Mimic's; -1 a floor chest


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(x)
	w.i(y)
	w.i(zone)
	w.b(cursed)
	w.i(mimic)
	w.b(opened)
	w.i(cache)
