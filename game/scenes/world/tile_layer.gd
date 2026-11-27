class_name TileLayer
extends Node2D
## The floor and walls of an arena from a tile atlas (tiles/<atlas>_atlas.json). Walls come
## from the rift's grid; outside the arena counts as wall, so every arena gets a rim. In the
## three-quarter view a wall mass shows its top, and its southmost row shows a south face.
## Drawn once per arena: the canvas keeps the commands until the arena changes.

const TILE := 16
const MARGIN_X := 10           # tiles of wall drawn beyond the arena, enough for a wide window
const MARGIN_TOP := 8
const MARGIN_BOTTOM := 6
const WALL_TOPS: Array[String] = ["wall_top_0", "wall_top_1", "wall_top_2"]

## Tiles of wall drawn beyond the arena on each side (left/right, top, bottom).
var margin: Vector3i = Vector3i(MARGIN_X, MARGIN_TOP, MARGIN_BOTTOM)
var atlas: String = "lantern_caves"
var tiles_w: int = 0
var tiles_h: int = 0
var walls: Dictionary = {}     # Vector2i -> true
var doors: Array[Dictionary] = []   # {x, y, w, h (tiles), open}: drawn over the walls they fill
var _tex: Texture2D = null
var _cells: Dictionary = {}    # cell name -> Vector2i (column, row)
var _generation: int = -1      # AssetPacks.generation when the atlas was last looked for


## An atlas in a pack that was still on its way is drawn once it arrives.
func _process(_delta: float) -> void:
	if _tex == null and AssetPacks.generation != _generation:
		_generation = AssetPacks.generation
		_tex = SpriteBank.texture("tiles/%s_atlas" % atlas)
		if _tex != null:
			queue_redraw()


## Arena size in pixels, the wall tiles as [tx, ty] pairs (or a Grid), and the atlas name.
func configure(arena_w: int, arena_h: int, wall_tiles: Array, atlas_name: String) -> void:
	atlas = atlas_name
	tiles_w = ceili(float(arena_w) / TILE)
	tiles_h = ceili(float(arena_h) / TILE)
	walls.clear()
	for pair: Variant in wall_tiles:
		if pair is Vector2i:
			walls[pair] = true
		elif pair is Array:
			var a: Array = pair
			walls[Vector2i(int(a[0]), int(a[1]))] = true
	_load_atlas()
	queue_redraw()


## The rift's doors (Sim.doors): a closed door is a doorway_closed cell on each of its tiles, an
## open one a doorway_open cell, so the way through shows where the wall was.
func set_doors(sim_doors: Array) -> void:
	doors.clear()
	for d: Dictionary in sim_doors:
		doors.append({"x": int(d.get("x", 0)), "y": int(d.get("y", 0)), "w": int(d.get("w", 1)), "h": int(d.get("h", 1)),
				"open": bool(d.get("open", false))})
	queue_redraw()


## The wall tiles of a Sim's grid, as Vector2i.
static func grid_walls(grid: Grid) -> Array:
	var out: Array = []
	if grid == null:
		return out
	if not grid.any_wall:
		return out
	for ty in grid.h:
		for tx in grid.w:
			if grid.wall[grid.key(tx, ty)] == 1:
				out.append(Vector2i(tx, ty))
	return out


## Which atlas an arena uses: the Rimehollow's ice for its rift, cave stone elsewhere.
static func atlas_for(rift: Dictionary) -> String:
	var rift_name := String(rift.get("name", "")).to_lower()
	if rift_name.contains("rime") or String(rift.get("kind", "")) == "sealed":
		return "rimehollow"
	return "lantern_caves"


func _load_atlas() -> void:
	_tex = SpriteBank.texture("tiles/%s_atlas" % atlas)
	_cells.clear()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/tiles/%s_atlas.json" % atlas))
	if parsed is Dictionary:
		var cells: Dictionary = (parsed as Dictionary).get("cells", {})
		for cell: String in cells:
			var c: Dictionary = cells[cell]
			_cells[cell] = Vector2i(int(c.get("col", 0)), int(c.get("row", 0)))


func solid(tx: int, ty: int) -> bool:
	return tx < 0 or ty < 0 or tx >= tiles_w or ty >= tiles_h or walls.has(Vector2i(tx, ty))


## A stable pseudo-random number for a tile, so variants do not shimmer between redraws.
static func _noise(tx: int, ty: int, salt: int) -> int:
	var h := (tx * 73856093) ^ (ty * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16)) % 1000


func _draw() -> void:
	if _tex == null:
		return
	var x0 := -margin.x
	var x1 := tiles_w + margin.x
	var y0 := -margin.y
	var y1 := tiles_h + margin.z
	for ty in range(y0, y1):
		for tx in range(x0, x1):
			_cell(tx, ty, _floor_cell(tx, ty))
	for ty in range(y0, y1):
		for tx in range(x0, x1):
			if solid(tx, ty):
				_cell(tx, ty, _wall_cell(tx, ty))
			else:
				var shade := _shadow_cell(tx, ty)
				if not shade.is_empty():
					_cell(tx, ty, shade)
				if _noise(tx, ty, 5) < 6 and not _near_wall(tx, ty):
					_cell(tx, ty, "pebbles" if _cells.has("pebbles") else "snow_drift")
	for d in doors:
		for dy in int(d["h"]):
			for dx in int(d["w"]):
				var tx := int(d["x"]) + dx
				var ty := int(d["y"]) + dy
				if bool(d["open"]):
					_cell(tx, ty, _floor_cell(tx, ty))
					_cell(tx, ty, "doorway_open")
				else:
					_cell(tx, ty, "doorway_closed")


func _cell(tx: int, ty: int, cell: String) -> void:
	if not _cells.has(cell):
		return
	var c: Vector2i = _cells[cell]
	draw_texture_rect_region(_tex, Rect2(tx * TILE, ty * TILE, TILE, TILE), Rect2(c.x * TILE, c.y * TILE, TILE, TILE))


func _floor_cell(tx: int, ty: int) -> String:
	var n := _noise(tx, ty, 1)
	if n < 560:
		return "floor_0"
	if n < 700:
		return "floor_1"
	if n < 820:
		return "floor_3"
	if n < 900:
		return "floor_2"
	if n < 940:
		return "floor_detail_1"
	# Rubble is left out (fallen rock would read as an obstacle the sim lacks), and the light
	# pool is rare, so it is never mistaken for an orb.
	if n < 994:
		return "floor_1"
	return "floor_detail_0"


func _near_wall(tx: int, ty: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if solid(tx + dx, ty + dy):
				return true
	return false


func _shadow_cell(tx: int, ty: int) -> String:
	var s := solid(tx, ty - 1)
	var e := solid(tx - 1, ty)
	if s and e:
		return "floor_shadow_se"
	if s:
		return "floor_shadow_s"
	if e:
		return "floor_shadow_e"
	return ""


func _wall_cell(tx: int, ty: int) -> String:
	if not solid(tx, ty + 1):
		# The southmost row of a wall mass: its face.
		if not solid(tx - 1, ty):
			return "outer_bl"
		if not solid(tx + 1, ty):
			return "outer_br"
		var face := _noise(tx, ty, 2)
		if face < 80:
			return "wall_face_detail"
		if face < 160:
			return "wall_face_crack"
		return "wall_face_0" if face < 600 else "wall_face_1"
	var north := not solid(tx, ty - 1)
	var east := not solid(tx + 1, ty)
	var west := not solid(tx - 1, ty)
	if north and west:
		return "outer_tl"
	if north and east:
		return "outer_tr"
	if north:
		return "edge_n"
	if east:
		return "edge_e"
	if west:
		return "edge_w"
	if not solid(tx - 1, ty - 1):
		return "inner_tl"
	if not solid(tx + 1, ty - 1):
		return "inner_tr"
	if not solid(tx - 1, ty + 1):
		return "inner_bl"
	if not solid(tx + 1, ty + 1):
		return "inner_br"
	var near_floor := false
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if not solid(tx + dx, ty + dy):
				near_floor = true
	if not near_floor:
		return "wall_top_deep"
	var n := _noise(tx, ty, 3)
	if n < 30:
		return "wall_top_detail"
	return WALL_TOPS[n % WALL_TOPS.size()]
