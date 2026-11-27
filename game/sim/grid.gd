class_name Grid
## The 16 px tile grid of a rift (Monster Behaviours rules 2 and 10): walls, straight tile lines
## (integer Bresenham) and A* paths with four directions, neighbours tried north, east, south,
## west. Outside the arena counts as wall. Rifts list walls as [tx, ty] pairs under "walls".

const TILE := 16

var w: int = 0                   # tiles
var h: int = 0
var walls: Dictionary = {}       # tile key -> true
var any_wall: bool = false


static func from_rift(rift: Dictionary, arena_w: int, arena_h: int) -> Grid:
	var g := Grid.new()
	g.w = (arena_w + TILE - 1) / TILE
	g.h = (arena_h + TILE - 1) / TILE
	for pair: Array in rift.get("walls", []):
		g.walls[g.key(int(pair[0]), int(pair[1]))] = true
	g.any_wall = not g.walls.is_empty()
	return g


func key(tx: int, ty: int) -> int:
	return ty * w + tx


func blocked(tx: int, ty: int) -> bool:
	return tx < 0 or ty < 0 or tx >= w or ty >= h or walls.has(key(tx, ty))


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
	var open: Array[Array] = [[absi(gx - sx) + absi(gy - sy), 0, start]]   # [f, order, key]
	var order := 1
	var closed := {}
	while not open.is_empty():
		var best := 0
		for k in range(1, open.size()):
			var a: Array = open[k]
			var b: Array = open[best]
			if a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]):
				best = k
		var node: int = open[best][2]
		open.remove_at(best)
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
			open.append([cost + absi(gx - tx) + absi(gy - ty), order, nk])
			order += 1
	return out


## The centre of a tile, in 16.16 pixels.
func centre(tile_key: int) -> Array[int]:
	return [((tile_key % w) * TILE + TILE / 2) << 16, ((tile_key / w) * TILE + TILE / 2) << 16]
