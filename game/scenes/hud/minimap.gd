class_name Minimap
extends Control
## The minimap of a generated floor (T-073): the rooms and corridors the party has seen this Bell
## (WorldView.seen_rooms, within the light of a living delver), each room in its zone's colour and
## the unlit edge darker, the Stele and the shut portal once seen, and the party as its slot
## colours with the local delver in white. Hidden in a rift run, whose arena is one screen or two.
## M opens the whole map across the middle of the screen (the run does not pause).

const SIZE := Vector2(128, 71)
const BIG_SIZE := Vector2(480, 265)
const ZONE_FILL: Dictionary = {"north": Color("7d5238"), "east": Color("3f7d45"), "south": Color("5b3a8c"),
		"west": Color("566a8c"), "centre": Color("8a8f9e"), "edge": Color("1f2238")}

var world: WorldView = null
var local_slot: int = 0
var big: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE


func area() -> Vector2:
	return BIG_SIZE if big else SIZE


func _process(_delta: float) -> void:
	var s := world.sim() if world != null else null
	visible = s != null and s.layout.has("zones")
	if visible:
		queue_redraw()


func _draw() -> void:
	var s := world.sim()
	var box := area()
	var k := minf(box.x / float(maxi(1, s.arena_w)), box.y / float(maxi(1, s.arena_h)))
	draw_rect(Rect2(Vector2.ZERO, box).grow(1.0), Color(UiKit.INK, 0.85))
	draw_rect(Rect2(Vector2.ZERO, box).grow(1.0), UiKit.SLATE, false, 1.0)
	var rooms: Array = s.layout.get("rooms", [])
	var corridors: Array = s.layout.get("corridors", [])
	for i in corridors.size():
		if world.seen_corridors.has(i):
			var c: Array = corridors[i]
			draw_rect(_scaled(Rect2(float(c[0]), float(c[1]), float(c[2]), float(c[3])), k, 1.0), UiKit.STEEL)
	for i in rooms.size():
		if not world.seen_rooms.has(i):
			continue
		var r: Dictionary = rooms[i]
		var fill: Color = ZONE_FILL.get(String(r.get("zone", "")), UiKit.SLATE)
		if not bool(r.get("lit", true)):
			fill = fill.darkened(0.4)
		var rect := _scaled(Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"])), k, 2.0)
		draw_rect(rect, fill)
		draw_rect(rect, Color(UiKit.RIME, 0.35), false, 1.0)
		match String(r.get("role", "")):
			"stele":
				draw_rect(Rect2(rect.get_center() - Vector2(1, 1), Vector2(2, 2)), UiKit.LANTERN)
			"portal":
				draw_circle(rect.get_center(), 1.5, UiKit.SOUL_LIGHT)
	for d in s.delvers:
		if not d.alive():
			continue
		var at := (Vector2(Fx.to_float(d.x), Fx.to_float(d.y)) * k).round()
		var colour := UiKit.WHITE if d.slot == local_slot else Pal.SLOT_COLOURS[d.slot % Pal.SLOT_COLOURS.size()]
		var r := 2.0 if big else 1.0
		draw_rect(Rect2(at - Vector2(r + 1.0, r + 1.0), Vector2(2.0 * r + 3.0, 2.0 * r + 3.0)), UiKit.INK)
		draw_rect(Rect2(at - Vector2(r, r), Vector2(2.0 * r + 1.0, 2.0 * r + 1.0)), colour)
	if big:
		var head := "SEEN THIS BELL  /  M CLOSES"
		var font := WorldView.small_font()
		draw_string(font, Vector2(4, -4), head, HORIZONTAL_ALIGNMENT_LEFT, -1, WorldView.font_px(font), UiKit.ICE)


## A world rectangle on the map, never thinner than `least` pixels.
static func _scaled(r: Rect2, k: float, least: float) -> Rect2:
	var out := Rect2((r.position * k).floor(), (r.size * k).ceil())
	out.size = Vector2(maxf(out.size.x, least), maxf(out.size.y, least))
	return out
