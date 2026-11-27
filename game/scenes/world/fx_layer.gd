class_name FxLayer
extends Node2D
## One-shot effect strips (hits, sparks, dust, bursts), the projectiles in flight and the
## floating numbers and words. Effects are started by the world view from Sim.events; the
## projectiles are drawn where the sim has them, between ticks.

const TEXT_SECONDS := 0.9
const TEXT_RISE := 14.0

var view: WorldView = null
var _fx: Array[Dictionary] = []      # {key, at, t0, angle, flip, tint, follow, scale}
var _texts: Array[Dictionary] = []   # {text, at, t0, colour, seconds, big, follow}
var _font: Font = null
var _font_big: Font = null


func _ready() -> void:
	_font = WorldView.small_font()
	_font_big = WorldView.big_font()


## Plays fx/<name> once at `at`. `follow` >= 0 keeps it on that entity.
func spawn(fx_name: String, at: Vector2, clock: float, angle: float = 0.0, tint: Color = Color.WHITE,
		follow: int = -1, flip: bool = false) -> void:
	var key := "fx/" + fx_name
	if not SpriteBank.has(key):
		return
	_fx.append({"key": key, "at": at, "t0": clock, "angle": angle, "flip": flip, "tint": tint, "follow": follow})


## A floating word or number that rises and fades.
func text(message: String, at: Vector2, colour: Color, clock: float, big: bool = false,
		seconds: float = TEXT_SECONDS, follow: int = -1) -> void:
	# Stack words that land on the same spot in the same moment.
	var lift := 0.0
	for t in _texts:
		if clock - float(t["t0"]) < 0.2 and (t["at"] as Vector2).distance_to(at) < 10.0:
			lift += 8.0
	_texts.append({"text": message, "at": at - Vector2(0, lift), "t0": clock, "colour": colour,
			"seconds": seconds, "big": big, "follow": follow})


func clear() -> void:
	_fx.clear()
	_texts.clear()


func _draw() -> void:
	if view == null:
		return
	var clock := view.clock
	_draw_orbs(view.sim())
	_draw_projectiles()
	var keep: Array[Dictionary] = []
	for e in _fx:
		var key := String(e["key"])
		var age := clock - float(e["t0"])
		if age > SpriteBank.length(key) and not SpriteBank.loops(key):
			continue
		keep.append(e)
		var at: Vector2 = e["at"]
		if int(e["follow"]) >= 0:
			at = view.entity_pos(int(e["follow"]))
		var frame := SpriteBank.once_frame(key, age)
		_strip(key, frame, at, float(e["angle"]), bool(e["flip"]), e["tint"])
	_fx = keep
	var kept_texts: Array[Dictionary] = []
	for t in _texts:
		var age := clock - float(t["t0"])
		var seconds := float(t["seconds"])
		if age > seconds:
			continue
		kept_texts.append(t)
		var at: Vector2 = t["at"]
		if int(t["follow"]) >= 0:
			at = view.entity_pos(int(t["follow"])) + Vector2(0, -30)
		var rise := TEXT_RISE * minf(1.0, age / 0.35)
		var a := clampf((seconds - age) / 0.25, 0.0, 1.0)
		WorldView.outlined_text(self, _font_big if bool(t["big"]) else _font, String(t["text"]),
				at - Vector2(0, rise), Color(t["colour"] as Color, a), true)
	_texts = kept_texts


func _strip(key: String, frame: int, at: Vector2, angle: float, flip: bool, tint: Color) -> void:
	var tex := SpriteBank.texture(key)
	if tex == null:
		return
	var size := Vector2(SpriteBank.frame_size(key))
	var piv := SpriteBank.pivot(key)
	var src := SpriteBank.region(key, 0, frame)
	draw_set_transform(at.round(), angle, Vector2(-1.0 if flip else 1.0, 1.0))
	draw_texture_rect_region(tex, Rect2(-piv, size), src, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_projectiles() -> void:
	var sim := view.sim()
	if sim == null:
		return
	for p in sim.projectiles:
		var at := view.entity_pos(p.id)
		var angle := float(p.dir & 255) / 256.0 * TAU
		if p.monster >= 0:
			var key := "fx/sling_stone"
			_strip(key, SpriteBank.loop_frame(key, view.clock), at, 0.0, false, Color.WHITE)
		else:
			var key := "fx/arrow"
			_strip(key, SpriteBank.loop_frame(key, view.clock), at, angle, false, Pal.RIME if p.pin else Color.WHITE)


## Orbs the local delver can see (Sim.orbs_for): a first-lesson orb is its owner's alone and
## glows for them; the ring empties as the orb's lifetime runs out.
func _draw_orbs(sim: Sim) -> void:
	var slot := view.local_slot()
	if slot < 0 or slot >= sim.delvers.size():
		return
	var key := "fx/orb_float"
	var tex := SpriteBank.texture(key)
	for o in sim.orbs_for(slot):
		var at := Vector2(Fx.to_float(o.x), Fx.to_float(o.y))
		var colour := Pal.essence(o.colour, view.clock)
		var bob := roundf(sin(view.clock * 3.0 + float(o.id)) * 1.5)
		var centre := at + Vector2(0, -6 + bob)
		if o.owner == slot:
			var pulse := 0.5 + 0.5 * sin(view.clock * 5.0)
			draw_circle(centre, 11.0 + pulse * 2.0, Color(colour, 0.12 + 0.1 * pulse))
			draw_circle(centre, 7.0, Color(colour, 0.25))
		if tex != null:
			draw_texture_rect_region(tex, Rect2(centre - SpriteBank.pivot(key), Vector2(SpriteBank.frame_size(key))),
					SpriteBank.region(key, 0, SpriteBank.loop_frame(key, view.clock)), colour)
		var left := float(o.ticks_left) / float(Orb.LIFETIME)
		draw_arc(centre, 9.0, -PI / 2.0, -PI / 2.0 + TAU * left, 32, Color(colour, 0.85), 1.0)
