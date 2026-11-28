class_name WallLights
extends Node2D
## The wall torches and wall braziers of a lit room (T-149): decoration, placed by the client from the
## floor's layout and its seed, never by the sim, and never on walkable floor. Each piece hangs on the
## north wall face of a lit room (the only wall the three-quarter view shows from inside a room):
## braziers flank the room's corners and its doorways when the room's draw says so, torches run
## between them in even, mirrored steps about the room's middle (where its crystal stands), so the
## rooms read as built. The same floor seed places the same lights on every screen.
## Drawn over the dark's pass at full brightness (they are lights), under the ground and the actors;
## DarkLayer takes their light (the manifest's "light": colour, radius, power) for the mood only.

const TORCH := "tiles/wall_torch"
const BRAZIER := "tiles/wall_brazier"
const STEPS: Array[int] = [7, 8, 9]   # tiles between torches, by the room's draw: pools that touch, not merge
const BRAZIER_PCT := 60               # rooms whose corners and doorways take braziers
const EDGE_GAP := 2                   # no torch within this many tiles of a brazier or a doorway

var view: WorldView = null
## The pieces: {key, foot (the face's foot, world px), phase, light: {at, glow, power, colour}}.
var pieces: Array[Dictionary] = []


## Places the pieces for a run's place: a Bell floor's lit rooms; none in a rift or the yard.
func build(s: Sim, tiles: TileLayer) -> void:
	pieces.clear()
	queue_redraw()
	if s == null or not s.bell_descent() or s.rift_now != 0 or not SpriteBank.has(TORCH):
		return
	var base := seed_hash(s.seed)
	for r: Dictionary in s.layout.get("rooms", []):
		if bool(r.get("lit", false)):
			_room(r, base, tiles)


## A stable number from the floor's seed bytes (presentation only, the same on every screen).
static func seed_hash(seed: PackedByteArray) -> int:
	var h := 2166136261
	for b in seed:
		h = ((h ^ b) * 16777619) & 0x7FFFFFFF
	return h


static func _mix(h: int, k: int) -> int:
	var x := (h ^ (k * 0x45d9f3b)) & 0x7FFFFFFF
	x = ((x >> 16) ^ x) * 0x45d9f3b & 0x7FFFFFFF
	return ((x >> 16) ^ x) & 0x7FFFFFFF


func _room(r: Dictionary, base: int, tiles: TileLayer) -> void:
	var tx0 := int(r["x"]) / Grid.TILE
	var tw := int(r["w"]) / Grid.TILE
	var fy := int(r["y"]) / Grid.TILE - 1        # the north wall's face row
	var draw := _mix(base, int(r.get("id", 0)) + 1)
	var step: int = STEPS[draw % STEPS.size()]
	var braziers := (draw / 7) % 100 < BRAZIER_PCT
	var taken: Dictionary = {}                   # tx -> true: a piece or a doorway's edge
	var openings: Array[int] = []
	for tx in range(tx0, tx0 + tw):
		if not _face(tiles, tx, fy):
			openings.append(tx)
	if braziers:
		for tx: int in [tx0, tx0 + tw - 1]:
			if _face(tiles, tx, fy):
				_put(BRAZIER, tx, fy, draw)
				taken[tx] = true
		for tx in openings:
			for side: int in [tx - 1, tx + 1]:
				if side >= tx0 and side < tx0 + tw and not taken.has(side) and _face(tiles, side, fy) and not openings.has(side):
					_put(BRAZIER, side, fy, draw)
					taken[side] = true
	for tx in openings:
		taken[tx] = true
	# Torches in mirrored pairs about the middle, half a step out, then a step at a time.
	var centre := float(tx0) + float(tw) / 2.0
	var k := 0
	while true:
		var off := float(step) * (float(k) + 0.5)
		if off > float(tw) / 2.0 - 1.0:
			break
		for tx: int in [floori(centre - off), floori(centre + off - 0.001)]:
			if tx >= tx0 and tx < tx0 + tw and _face(tiles, tx, fy) and not _near(taken, tx):
				_put(TORCH, tx, fy, draw + tx)
		k += 1


## A plain stretch of wall face: wall here and above it (where the flame rises), floor below, wall on
## both sides (not a run's rounded end).
static func _face(tiles: TileLayer, tx: int, fy: int) -> bool:
	return tiles.solid(tx, fy) and tiles.solid(tx, fy - 1) and not tiles.solid(tx, fy + 1) and tiles.solid(tx - 1, fy) and tiles.solid(tx + 1, fy)


static func _near(taken: Dictionary, tx: int) -> bool:
	for d in range(-EDGE_GAP, EDGE_GAP + 1):
		if taken.has(tx + d):
			return true
	return false


func _put(key: String, tx: int, fy: int, draw: int) -> void:
	var foot := Vector2(tx * Grid.TILE + Grid.TILE / 2, (fy + 1) * Grid.TILE - 1)
	var info := SpriteBank.info(key)
	var li: Dictionary = info.get("light", {})
	var at_px: Array = li.get("at", [8, 4])
	var top_left := foot - SpriteBank.pivot(key)
	pieces.append({"key": key, "foot": foot, "phase": float(draw % 97) / 97.0,
			"light": {"at": top_left + Vector2(float(at_px[0]), float(at_px[1])), "glow": float(li.get("radius", 72)),
				"power": float(li.get("power", 0.85)), "colour": Pal.named(String(li.get("colour", "flame"))).lerp(Pal.LANTERN, 0.25)}})


## The lights of the pieces that reach `rect`, flickering (DarkLayer bounds and sorts them).
func lights(clock: float, rect: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in pieces:
		var l: Dictionary = p["light"]
		var at: Vector2 = l["at"]
		var glow := float(l["glow"])
		if not rect.grow(glow).has_point(at):
			continue
		var flick := DarkLayer._flicker(clock, int(at.x) * 3 + int(at.y))
		out.append({"at": at, "glow": glow + roundf((flick - 1.0) * 30.0), "power": float(l["power"]) * flick,
				"colour": l["colour"], "rule": 0.0})
	return out


func _process(_delta: float) -> void:
	if not pieces.is_empty():
		queue_redraw()


func _draw() -> void:
	if view == null or pieces.is_empty():
		return
	var rect := Rect2(-view.position, get_viewport_rect().size).grow(32.0)
	for p in pieces:
		var foot: Vector2 = p["foot"]
		if not rect.has_point(foot):
			continue
		var key := String(p["key"])
		var frame := SpriteBank.loop_frame(key, view.clock + float(p["phase"]))
		FxLayer.paint_strip(self, key, 0, frame, foot, 0.0, false, Vector2.ONE, Color.WHITE)
