class_name Rooms
## The room walk of Seeded Generation (Derivation tree, Room graph), drawn from the layout
## stream in this order: entry, walk, loops, depth, sizes, corridors. Cells are cols x rows,
## each cell_w x cell_h tiles of 16 px; cell index = row x cols + column. Rooms and corridors
## are open floor; everything else is wall.

const N := 0
const E := 1
const S := 2
const W := 3
const CORRIDOR := 3              # tiles wide
const ROOM_W: Array = [16, 13]   # Floor 1's rooms: 16 + below(13) wide,
const ROOM_H: Array = [10, 7]    # 10 + below(7) tall


## Builds the layout. Returns {cols, rows, cell_w, cell_h, order: [cells in walk order],
## rooms: {cell: {x, y, w, h (tiles, absolute), depth, joins: [cells]}}, corridors: [[x, y, w, h]],
## entry, far, loops}.
static func build(layout: Dictionary, rng: Rng) -> Dictionary:
	var cols := int(layout.get("cols", 4))
	var rows := int(layout.get("rows", 3))
	var count := int(layout.get("rooms", 6))
	var cw := int(layout.get("cell_w", 32))
	var ch := int(layout.get("cell_h", 20))
	var joins := {}                    # cell -> Array[int]
	var order: Array[int] = []
	# 2. Entry: the entry row (the last) at column below(cols).
	var entry := (rows - 1) * cols + rng.below(cols)
	order.append(entry)
	joins[entry] = []
	var current := entry
	# 3. Walk.
	while order.size() < count:
		if order.size() >= 2 and rng.below(4) == 0:
			current = order[rng.below(order.size())]
		var free := _free(current, cols, rows, joins)
		if free.is_empty():
			for k in range(order.size() - 1, -1, -1):
				if not _free(order[k], cols, rows, joins).is_empty():
					current = order[k]
					break
			free = _free(current, cols, rows, joins)
		var next: int = free[rng.below(free.size())]
		joins[next] = []
		_join(joins, current, next)
		order.append(next)
		current = next
	# 4. Loops: in cell-index order, east then south, joined when below(4) = 0, at most N / 4.
	var cells: Array[int] = []
	cells.assign(order)
	cells.sort()
	var loops := 0
	var max_loops := count / 4
	for c in cells:
		for dir: int in [E, S]:
			var other := _neighbour(c, dir, cols, rows)
			if other < 0 or not joins.has(other) or (joins[c] as Array).has(other) or loops >= max_loops:
				continue
			if rng.below(4) == 0:
				_join(joins, c, other)
				loops += 1
	# 5. Depth: breadth first from the entry; the far room is the deepest, ties the lowest index.
	var depth := {entry: 0}
	var queue: Array[int] = [entry]
	while not queue.is_empty():
		var c: int = queue.pop_front()
		var next_cells: Array = (joins[c] as Array).duplicate()
		next_cells.sort()
		for o: int in next_cells:
			if not depth.has(o):
				depth[o] = int(depth[c]) + 1
				queue.append(o)
	var far := entry
	for c in cells:
		if int(depth[c]) > int(depth[far]) or (int(depth[c]) == int(depth[far]) and c < far):
			far = c
	# 6. Sizes, in index order.
	var rooms := {}
	for c in cells:
		rooms[c] = room_in_cell(c % cols, c / cols, cw, ch, rng, layout.get("room_w", ROOM_W), layout.get("room_h", ROOM_H))
		rooms[c]["depth"] = int(depth[c])
		rooms[c]["joins"] = (joins[c] as Array).duplicate()
		(rooms[c]["joins"] as Array).sort()
	# 7. Corridors: three tiles wide and straight, one per join, in index order of the lower cell.
	var corridors: Array = []
	for c in cells:
		for o: int in rooms[c]["joins"]:
			if o < c:
				continue
			corridors.append(_corridor(rooms[c], rooms[o], o == c + 1, rng, int(layout.get("pass", CORRIDOR))))
	return {"cols": cols, "rows": rows, "cell_w": cw, "cell_h": ch, "order": order, "rooms": rooms,
			"corridors": corridors, "entry": entry, "far": far, "loops": loops}


## One room inside the cell at (col, row) of a grid of cw x ch tile cells: width rw[0] + below(rw[1]),
## height rh[0] + below(rh[1]), offsets 2 + below(cw - 3 - width) and 2 + below(ch - 3 - height), in
## that order. Floor 1's cells (32 x 20) give 16 + below(13) by 10 + below(7), offsets below(29 - w)
## and below(17 - h); Floor 2's glades (44 x 28) give 28 + below(13) by 16 + below(9). Tiles are
## absolute in that grid.
static func room_in_cell(col: int, row: int, cw: int, ch: int, rng: Rng, rw: Array = ROOM_W, rh: Array = ROOM_H) -> Dictionary:
	var w := int(rw[0]) + rng.below(int(rw[1]))
	var h := int(rh[0]) + rng.below(int(rh[1]))
	var ox := 2 + rng.below(cw - 3 - w)
	var oy := 2 + rng.below(ch - 3 - h)
	return {"x": col * cw + ox, "y": row * ch + oy, "w": w, "h": h}


## A straight corridor between two rooms in one row of cells (sideways, `a` to the west) or one
## column (`a` to the north), as the room walk joins neighbours.
static func corridor(a: Dictionary, b: Dictionary, sideways: bool, rng: Rng, width: int = CORRIDOR) -> Array[int]:
	return _corridor(a, b, sideways, rng, width)


static func _join(joins: Dictionary, a: int, b: int) -> void:
	(joins[a] as Array).append(b)
	(joins[b] as Array).append(a)


## Neighbouring cells that are not rooms yet, in the order north, east, south, west.
static func _free(c: int, cols: int, rows: int, joins: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for dir: int in [N, E, S, W]:
		var o := _neighbour(c, dir, cols, rows)
		if o >= 0 and not joins.has(o):
			out.append(o)
	return out


static func _neighbour(c: int, dir: int, cols: int, rows: int) -> int:
	var col := c % cols
	var row := c / cols
	match dir:
		N:
			return c - cols if row > 0 else -1
		E:
			return c + 1 if col < cols - 1 else -1
		S:
			return c + cols if row < rows - 1 else -1
		W:
			return c - 1 if col > 0 else -1
	return -1


## A corridor between two joined rooms: across the gap between them, at overlap start +
## below(overlap - 2) along the shared band.
static func _corridor(a: Dictionary, b: Dictionary, sideways: bool, rng: Rng, width: int = CORRIDOR) -> Array[int]:
	# At overlap start + below(overlap - width + 1): for Floor 1's 3-tile corridors, below(overlap - 2).
	if sideways:
		var top := maxi(int(a["y"]), int(b["y"]))
		var bottom := mini(int(a["y"]) + int(a["h"]), int(b["y"]) + int(b["h"]))
		var at := top + rng.below(maxi(1, bottom - top - width + 1))
		var x0 := int(a["x"]) + int(a["w"])
		return [x0, at, int(b["x"]) - x0, width]
	var left := maxi(int(a["x"]), int(b["x"]))
	var right := mini(int(a["x"]) + int(a["w"]), int(b["x"]) + int(b["w"]))
	var at := left + rng.below(maxi(1, right - left - width + 1))
	var y0 := int(a["y"]) + int(a["h"])
	return [at, y0, width, int(b["y"]) - y0]


## The slice's room roles (Floor 1, Hackathon slice): Entry is the walk's first cell; the Rift
## chamber is the far room; the Cache is the lowest-index spare dead end, or if none the deepest
## room that is not the far room; First fight, Gallery and Kennel take the rest by depth
## (ties: lowest index). Returns {cell: role}.
static func roles(built: Dictionary) -> Dictionary:
	var rooms: Dictionary = built["rooms"]
	var entry: int = built["entry"]
	var far: int = built["far"]
	var out := {entry: "entry", far: "rift_chamber"}
	var cells: Array = rooms.keys()
	cells.sort()
	var cache := -1
	for c: int in cells:
		if not out.has(c) and (rooms[c]["joins"] as Array).size() == 1:
			cache = c
			break
	if cache < 0:
		for c: int in cells:
			if not out.has(c) and (cache < 0 or int(rooms[c]["depth"]) > int(rooms[cache]["depth"])):
				cache = c
	if cache >= 0:
		out[cache] = "cache"
	var rest: Array = cells.filter(func(c: int) -> bool: return not out.has(c))
	rest.sort_custom(func(a: int, b: int) -> bool:
		return int(rooms[a]["depth"]) < int(rooms[b]["depth"]) or (int(rooms[a]["depth"]) == int(rooms[b]["depth"]) and a < b))
	var names: Array[String] = ["first_fight", "gallery", "kennel"]
	for k in rest.size():
		out[rest[k]] = names[k] if k < names.size() else "spare"
	return out
