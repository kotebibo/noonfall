class_name Grid
## The 16 px tile grid of a rift (Monster Behaviours rules 2 and 10): walls, straight tile lines
## (integer Bresenham) and A* paths with four directions, neighbours tried north, east, south,
## west. Outside the arena counts as wall. Rifts list walls as [tx, ty] pairs under "walls".

const TILE := 16

var w: int = 0                   # tiles
var h: int = 0
var wall: PackedByteArray = PackedByteArray()   # 1 per wall tile, by key
var any_wall: bool = false


static func from_rift(rift: Dictionary, arena_w: int, arena_h: int) -> Grid:
	var g := Grid.new()
	g.w = (arena_w + TILE - 1) / TILE
	g.h = (arena_h + TILE - 1) / TILE
	g.wall.resize(g.w * g.h)
	for pair: Array in rift.get("walls", []):
		g.set_wall(int(pair[0]), int(pair[1]), true)
	return g


## A grid that is wall everywhere except the given open rectangles [x, y, w, h] in tiles.
static func from_open(w_tiles: int, h_tiles: int, open: Array) -> Grid:
	var g := Grid.new()
	g.w = w_tiles
	g.h = h_tiles
	g.wall.resize(w_tiles * h_tiles)
	g.wall.fill(1)
	g.any_wall = true
	for r: Array in open:
		for ty in range(int(r[1]), int(r[1]) + int(r[3])):
			for tx in range(int(r[0]), int(r[0]) + int(r[2])):
				if tx >= 0 and ty >= 0 and tx < w_tiles and ty < h_tiles:
					g.wall[g.key(tx, ty)] = 0
	return g


func set_wall(tx: int, ty: int, is_wall: bool) -> void:
	wall[key(tx, ty)] = 1 if is_wall else 0
	any_wall = any_wall or is_wall


func key(tx: int, ty: int) -> int:
	return ty * w + tx


func blocked(tx: int, ty: int) -> bool:
	return tx < 0 or ty < 0 or tx >= w or ty >= h or wall[key(tx, ty)] == 1


## True when a 16.16 point lies on open floor.
func open_at(fx: int, fy: int) -> bool:
	return not blocked(tile_of(fx), tile_of(fy))


## The tile holding a 16.16 position.
static func tile_of(fx: int) -> int:
	return (fx >> 16) / TILE


## True when the straight tile line between two 16.16 points crosses no wall.
func clear_line(ax: int, ay: int, bx: int, by: int) -> bool:
	if not any_wall:
		return true
	var x0 := tile_of(ax)
	var y0 := tile_of(ay)
	var x1 := tile_of(bx)
	var y1 := tile_of(by)
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	while true:
		if blocked(x0, y0):
			return false
		if x0 == x1 and y0 == y1:
			return true
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy
	return true


## Tile keys from the start (excluded) to the goal (included), or [] when there is no way.
## Open nodes are taken by lowest f (cost + Manhattan distance), then the earliest opened.
func find_path(sx: int, sy: int, gx: int, gy: int) -> Array[int]:
	var out: Array[int] = []
	if blocked(gx, gy) or (sx == gx and sy == gy):
		return out
	var start := key(sx, sy)
	var goal := key(gx, gy)
	var g_cost := {start: 0}
	var came := {}
	var heap: Array[Array] = []      # binary heap of [f, order, key], smallest (f, order) on top
	_push(heap, [absi(gx - sx) + absi(gy - sy), 0, start])
	var order := 1
	var closed := {}
	while not heap.is_empty():
		var node: int = _pop(heap)[2]
		if closed.has(node):
			continue
		if node == goal:
			var at := goal
			while at != start:
				out.push_front(at)
				at = came[at]
			return out
		closed[node] = true
		var nx := node % w
		var ny := node / w
		for step: Array in [[0, -1], [1, 0], [0, 1], [-1, 0]]:
			var tx: int = nx + int(step[0])
			var ty: int = ny + int(step[1])
			if blocked(tx, ty):
				continue
			var nk := key(tx, ty)
			var cost: int = g_cost[node] + 1
			if closed.has(nk) or (g_cost.has(nk) and cost >= int(g_cost[nk])):
				continue
			g_cost[nk] = cost
			came[nk] = node
			_push(heap, [cost + absi(gx - tx) + absi(gy - ty), order, nk])
			order += 1
	return out


static func _less(a: Array, b: Array) -> bool:
	return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])


static func _push(heap: Array[Array], item: Array) -> void:
	heap.append(item)
	var k := heap.size() - 1
	while k > 0:
		var parent := (k - 1) / 2
		if not _less(heap[k], heap[parent]):
			break
		var tmp := heap[k]
		heap[k] = heap[parent]
		heap[parent] = tmp
		k = parent


static func _pop(heap: Array[Array]) -> Array:
	var top := heap[0]
	var last: Array = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var k := 0
		while true:
			var l := 2 * k + 1
			var r := l + 1
			var m := k
			if l < heap.size() and _less(heap[l], heap[m]):
				m = l
			if r < heap.size() and _less(heap[r], heap[m]):
				m = r
			if m == k:
				break
			var tmp := heap[k]
			heap[k] = heap[m]
			heap[m] = tmp
			k = m
	return top


## The centre of a tile, in 16.16 pixels.
func centre(tile_key: int) -> Array[int]:
	return [((tile_key % w) * TILE + TILE / 2) << 16, ((tile_key / w) * TILE + TILE / 2) << 16]
