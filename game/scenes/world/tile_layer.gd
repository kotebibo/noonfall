class_name TileLayer
extends Node2D
## The floor and walls of an arena from a tile atlas (tiles/<atlas>_atlas.json). Walls come
## from the rift's grid; outside the arena counts as wall, so every arena gets a rim. In the
## three-quarter view a wall mass shows its top, and its southmost row shows a south face.
## Drawn once per arena: the canvas keeps the commands until the arena changes.
## A generated floor (a Bell descent, T-049) draws each zone from its own atlas variant
## ("<atlas>_<zone>_atlas", same cell layout) by the floor's cell grid, its unlit outer edge on the
## dark floor, a crystal cluster in each lit room (five points in the portal's zone, three
## elsewhere: the tell), the Stele and the shut portal (set_floor).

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
## The web build (single-threaded wasm) draws the floor in CHUNK x CHUNK tile pieces, each its own
## canvas item behind the props, so the renderer skips the pieces out of view (one canvas item for
## a whole floor is walked in full every frame) and a door redraws only the pieces it touches.
static var chunked: bool = OS.has_feature("web")
const CHUNK := 32
var _chunks: Dictionary = {}   # Vector2i chunk origin (tiles) -> Node2D
var _chunk_range: Rect2i = Rect2i()
var _target: CanvasItem = null # where _cell draws: this layer, or the chunk being drawn
## A generated floor: cell (in floor cells) -> its zone's atlas name, the cell size in pixels, the
## unlit cells, and the props (crystal clusters, the Stele, the portal) in pixels.
var zone_atlas: Dictionary = {}     # Vector2i cell -> atlas name
var cell_px: Vector2i = Vector2i(0, 0)
var dark: Dictionary = {}           # Vector2i cell -> true (unlit)
var props: Array[Dictionary] = []   # {kind: crystal_3|crystal_5|stele|portal, x, y, atlas}
var _zone_tex: Dictionary = {}      # atlas name -> Texture2D


## An atlas in a pack that was still on its way is drawn once it arrives.
func _process(_delta: float) -> void:
	if (_tex == null or _zone_tex.values().has(null)) and AssetPacks.generation != _generation:
		_generation = AssetPacks.generation
		_tex = SpriteBank.texture("tiles/%s_atlas" % atlas)
		for name: String in _zone_tex:
			_zone_tex[name] = SpriteBank.texture("tiles/%s_atlas" % name)
		if _tex != null:
			queue_redraw()


## A generated floor's zones and props (WorldView.floor_look builds them from Sim.layout).
func set_floor(look: Dictionary) -> void:
	zone_atlas = look.get("zone_atlas", {})
	cell_px = look.get("cell_px", Vector2i.ZERO)
	dark = look.get("dark", {})
	props.assign(look.get("props", []))
	_zone_tex.clear()
	for name: String in zone_atlas.values():
		if not _zone_tex.has(name):
			_zone_tex[name] = SpriteBank.texture("tiles/%s_atlas" % name)
	queue_redraw()


func _floor_cell_of(tx: int, ty: int) -> Vector2i:
	if cell_px.x <= 0:
		return Vector2i(-1, -1)
	return Vector2i(floori(float(tx * TILE) / cell_px.x), floori(float(ty * TILE) / cell_px.y))


## The atlas texture of a tile: its zone's on a generated floor, else the arena's.
func _tex_at(tx: int, ty: int) -> Texture2D:
	if zone_atlas.is_empty():
		return _tex
	var name: Variant = zone_atlas.get(_floor_cell_of(tx, ty))
	if name == null:
		return _tex
	var t: Texture2D = _zone_tex.get(name)
	return t if t != null else _tex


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
	var before := doors.duplicate(true)
	doors.clear()
	for d: Dictionary in sim_doors:
		doors.append({"x": int(d.get("x", 0)), "y": int(d.get("y", 0)), "w": int(d.get("w", 1)), "h": int(d.get("h", 1)),
				"open": bool(d.get("open", false))})
	if not chunked or _chunks.is_empty() or before.size() != doors.size():
		queue_redraw()
		return
	# Chunked: only the pieces under a door that changed are drawn again.
	for i in doors.size():
		var d := doors[i]
		var b: Dictionary = before[i]
		if d != b:
			_redraw_tiles(Rect2i(int(b["x"]), int(b["y"]), int(b["w"]), int(b["h"])))
			_redraw_tiles(Rect2i(int(d["x"]), int(d["y"]), int(d["w"]), int(d["h"])))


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
	# A rift with an atlas of its own (Sanguine Bastion, the Verdigris Shaft, the Iron Barrow...).
	var table := Content.table("rifts")
	for id: String in table:
		var r: Variant = table[id]
		if r is Dictionary and int((r as Dictionary).get("number", -1)) == int(rift.get("number", -2)) and String((r as Dictionary).get("kind", "")) == String(rift.get("kind", "")):
			if SpriteBank.has("tiles/%s_atlas" % id):
				return id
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
	_target = self
	if _tex == null:
		return
	var x0 := -margin.x
	var x1 := tiles_w + margin.x
	var y0 := -margin.y
	var y1 := tiles_h + margin.z
	if chunked:
		_build_chunks(Rect2i(x0, y0, x1 - x0, y1 - y0))
		for c: Node2D in _chunks.values():
			c.queue_redraw()
	else:
		_target = self
		_draw_cells(x0, x1, y0, y1)
	_draw_props()


## The chunks covering `r` (tiles), made again when the floor's size changes.
func _build_chunks(r: Rect2i) -> void:
	if r == _chunk_range and not _chunks.is_empty():
		return
	for c: Node2D in _chunks.values():
		c.queue_free()
	_chunks.clear()
	_chunk_range = r
	var cy := r.position.y
	while cy < r.end.y:
		var cx := r.position.x
		while cx < r.end.x:
			var piece := Node2D.new()
			piece.show_behind_parent = true
			var at := Vector2i(cx, cy)
			piece.draw.connect(func() -> void: _draw_chunk(piece, at))
			add_child(piece)
			_chunks[at] = piece
			cx += CHUNK
		cy += CHUNK


func _draw_chunk(piece: Node2D, at: Vector2i) -> void:
	if _tex == null:
		return
	_target = piece
	_draw_cells(at.x, mini(at.x + CHUNK, _chunk_range.end.x), at.y, mini(at.y + CHUNK, _chunk_range.end.y))
	_target = self


## Redraws the chunks a tile rectangle touches (a door's), or everything when there are none.
func _redraw_tiles(r: Rect2i) -> void:
	if not chunked or _chunks.is_empty():
		queue_redraw()
		return
	for at: Vector2i in _chunks:
		if Rect2i(at, Vector2i(CHUNK, CHUNK)).intersects(r):
			(_chunks[at] as Node2D).queue_redraw()


## The floor, walls, shadows and doors of the tiles in [x0, x1) x [y0, y1), onto _target.
func _draw_cells(x0: int, x1: int, y0: int, y1: int) -> void:
	for ty in range(y0, y1):
		for tx in range(x0, x1):
			_cell(tx, ty, "floor_dark" if not dark.is_empty() and dark.has(_floor_cell_of(tx, ty)) else _floor_cell(tx, ty))
	for ty in range(y0, y1):
		for tx in range(x0, x1):
			if solid(tx, ty):
				_cell(tx, ty, _wall_cell(tx, ty))
			else:
				var shade := _shadow_cell(tx, ty)
				if not shade.is_empty():
					_cell(tx, ty, shade)
				if _noise(tx, ty, 5) < 6 and not _near_wall(tx, ty) and not dark.has(_floor_cell_of(tx, ty)):
					_cell(tx, ty, "pebbles" if _cells.has("pebbles") else "snow_drift")
	for d in doors:
		for dy in int(d["h"]):
			for dx in int(d["w"]):
				var tx := int(d["x"]) + dx
				var ty := int(d["y"]) + dy
				if tx < x0 or tx >= x1 or ty < y0 or ty >= y1:
					continue
				if bool(d["open"]):
					_cell(tx, ty, _floor_cell(tx, ty))
					_cell(tx, ty, "doorway_open")
				else:
					_cell(tx, ty, "doorway_closed")


func _cell(tx: int, ty: int, cell: String) -> void:
	if not _cells.has(cell):
		return
	var c: Vector2i = _cells[cell]
	(_target if _target != null else self).draw_texture_rect_region(_tex_at(tx, ty), Rect2(tx * TILE, ty * TILE, TILE, TILE), Rect2(c.x * TILE, c.y * TILE, TILE, TILE))


## A generated floor's props: crystal clusters with their pool of light, the Stele, the portal.
func _draw_props() -> void:
	for p in props:
		var at := Vector2(float(p["x"]), float(p["y"]))
		var tx := floori(at.x / TILE)
		var ty := floori(at.y / TILE)
		match String(p["kind"]):
			"crystal_3", "crystal_5":
				# The crystal's light: a soft pool on the floor in its zone's colour, then the cluster.
				var glow: Color = p.get("glow", Pal.LANTERN)
				for k in 3:
					draw_circle(at + Vector2(0, 4), 30.0 - 8.0 * k, Color(glow, 0.05 + 0.03 * k))
				_prop_cell(tx, ty, String(p["kind"]), at - Vector2(8, 14), 1.0)
			"portal":
				# Placed and shut (floors.json portal_open 0 in M2): the ring, dim and still.
				draw_circle(at, 26.0, Color(Pal.SOUL_DARK, 0.25))
				_prop_cell(tx, ty, "portal_floor_0", at - Vector2(16, 16), 2.0, Color(0.55, 0.55, 0.65, 1.0))
			"stele":
				# Drawn from devices.json's sheet among the actors (RiftLayer) when the art has it.
				if not SpriteBank.has("tiles/device_stele"):
					_draw_stele(at)


func _prop_cell(tx: int, ty: int, cell: String, top_left: Vector2, scale_by: float, modulate: Color = Color.WHITE) -> void:
	if not _cells.has(cell):
		return
	var c: Vector2i = _cells[cell]
	draw_texture_rect_region(_tex_at(tx, ty), Rect2(top_left, Vector2(TILE, TILE) * scale_by), Rect2(c.x * TILE, c.y * TILE, TILE, TILE), modulate)


## The Stele (Floor 1's centre): a standing slab with the lantern's mark, on its shadow.
func _draw_stele(at: Vector2) -> void:
	var base := at.round()
	draw_rect(Rect2(base + Vector2(-9, -2), Vector2(18, 4)), Color(Pal.INK, 0.4))
	draw_rect(Rect2(base + Vector2(-7, -26), Vector2(14, 26)), Pal.INK)
	draw_rect(Rect2(base + Vector2(-6, -25), Vector2(12, 24)), Pal.SLATE)
	draw_rect(Rect2(base + Vector2(-6, -25), Vector2(3, 24)), Pal.STEEL)
	draw_rect(Rect2(base + Vector2(-6, -25), Vector2(12, 2)), Pal.ICE)
	draw_rect(Rect2(base + Vector2(-1, -19), Vector2(2, 9)), Pal.LANTERN)
	draw_rect(Rect2(base + Vector2(-3, -16), Vector2(6, 2)), Pal.LANTERN)
	draw_circle(base + Vector2(0, -12), 10.0, Color(Pal.LANTERN, 0.08))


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
