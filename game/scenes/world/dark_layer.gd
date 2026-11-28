class_name DarkLayer
extends Node2D
## The dark of a Bell floor (Light and Hunger, Telegraphs and Fairness, T-107). Drawn over the
## tiles, the ground and the actors, under the effects: Ink wherever the sim does not count a
## point as lit (Sim.is_lit: lit rooms, and every light of Sim.lights(): an unlit delver's 32 px,
## a torch's 96, flares, braziers, crystals). Above the mask it draws what the dark must never
## hide: every telegraph, the glint of an attack that began outside every light (with an arrow at
## the screen's edge when it is off screen), the torches' flames, landed flares, the star pools of
## the False Sky (their brightest star faces the portal) and the portal ring. Presentation only:
## it reads the sim and never writes it.

const MAX_LIGHTS := 48
const MAX_ROOMS := 96
const DARK_ALPHA := 0.86
const GLINT_MIN_S := 0.8

var view: WorldView = null
## Glints still showing: {monster, x, y, until}.
var glints: Array[Dictionary] = []

var _mask: ColorRect
var _above: Above
var _active: bool = false


func _ready() -> void:
	_mask = ColorRect.new()
	_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/dark_mask.gdshader") as Shader
	mat.set_shader_parameter("shade", Color(UiKit.INK, DARK_ALPHA))
	_mask.material = mat
	add_child(_mask)
	_above = Above.new()
	_above.layer = self
	add_child(_above)


## True on a Bell floor outside a rift: the places where the sim keeps a dark (Sim.is_lit).
static func dark_here(s: Sim) -> bool:
	return s != null and s.bell_descent() and s.rift_now == 0


func clear() -> void:
	glints.clear()


## A glint (C1 M3): an attack began outside every light. It shows at the attacker for at least
## its warning, so the player sees where it comes from.
func add_glint(e: Dictionary) -> void:
	var seconds := maxf(GLINT_MIN_S, float(int(e.get("ticks", 24))) / 30.0)
	glints.append({"monster": int(e.get("monster", -1)), "x": float(int(e.get("x", 0))), "y": float(int(e.get("y", 0))),
		"until": view.clock + seconds, "from": view.clock})


func _process(_delta: float) -> void:
	if view == null or view.sim() == null:
		return
	var s := view.sim()
	_active = dark_here(s)
	view.ground.telegraphs_above = _active
	_mask.visible = _active
	if _active:
		_update_mask(s)
	var now := view.clock
	glints = glints.filter(func(g: Dictionary) -> bool: return float(g["until"]) > now)
	_above.queue_redraw()


func _update_mask(s: Sim) -> void:
	var screen := get_viewport_rect().size
	var top_left := -view.position
	_mask.position = top_left.floor()
	_mask.size = screen.ceil() + Vector2(2, 2)
	var mat := _mask.material as ShaderMaterial
	mat.set_shader_parameter("origin", _mask.position)
	# The delvers' own lights follow their drawn positions; the rest come from the sim as they are.
	var lights := PackedVector4Array()
	var own := 0
	for d in s.delvers:
		if d.alive() and lights.size() < MAX_LIGHTS:
			var at := view.entity_pos(d.slot)
			lights.append(Vector4(at.x, at.y, float(d.light_px()), 0.0))
			own += 1
	var all := s.lights()
	for i in range(own, all.size()):
		if lights.size() >= MAX_LIGHTS:
			break
		var l: Dictionary = all[i]
		lights.append(Vector4(float(int(l["x"])), float(int(l["y"])), float(int(l["radius"])), 0.0))
	var count := lights.size()
	lights.resize(MAX_LIGHTS)
	mat.set_shader_parameter("lights", lights)
	mat.set_shader_parameter("light_count", count)
	var rooms := PackedVector4Array()
	var view_rect := Rect2(top_left, screen)
	for r: Dictionary in s.layout.get("rooms", []):
		if not bool(r.get("lit", false)) or rooms.size() >= MAX_ROOMS:
			continue
		var rect := Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"]))
		if rect.intersects(view_rect):
			rooms.append(Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	var room_count := rooms.size()
	rooms.resize(MAX_ROOMS)
	mat.set_shader_parameter("rooms", rooms)
	mat.set_shader_parameter("room_count", room_count)


## What is drawn above the mask.
class Above:
	extends Node2D
	var layer: DarkLayer = null

	func _draw() -> void:
		var view := layer.view
		if view == null or view.sim() == null:
			return
		var s := view.sim()
		if layer._active:
			_star_pools(s)
			view.ground.draw_telegraphs(self)
		_portal_ring(s)
		_flares(s)
		_torches(s)
		_glints(s)

	## The False Sky's star pools (T-081): a pool in each glade, its brightest star toward the portal.
	func _star_pools(s: Sim) -> void:
		if s.floor < 2:
			return
		for r: Dictionary in s.layout.get("rooms", []):
			if not r.has("star"):
				continue
			var c := Vector2(float(r["x"]) + float(r["w"]) / 2.0, float(r["y"]) + float(r["h"]) / 2.0)
			var twinkle := 0.75 + 0.25 * sin(layer.view.clock * 2.0 + c.x * 0.01)
			draw_set_transform(c, 0.0, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 13.0, Color(UiKit.DEEP, 0.55))
			draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 24, Color(UiKit.STEEL, 0.45), 1.0)
			draw_set_transform(Vector2.ZERO)
			for k in 5:
				var a := float(k) * 1.3 + 0.4
				var p := c + Vector2(cos(a) * 7.0, sin(a) * 3.0)
				draw_rect(Rect2(p.floor(), Vector2.ONE), Color(UiKit.RIME, 0.5 * twinkle))
			var dir := int(r["star"]) * TAU / 8.0
			var bright := c + Vector2(cos(dir) * 9.0, sin(dir) * 4.5)
			draw_rect(Rect2(bright.floor() - Vector2(1, 1), Vector2(3, 3)), Color(UiKit.LANTERN, 0.9 * twinkle))
			draw_rect(Rect2(bright.floor() - Vector2(0, 2), Vector2(1, 5)), Color(UiKit.WHITE, 0.6 * twinkle))
			draw_rect(Rect2(bright.floor() - Vector2(2, 0), Vector2(5, 1)), Color(UiKit.WHITE, 0.6 * twinkle))

	## The descent ring round the portal (T-081): its radius, brighter while the party holds it.
	func _portal_ring(s: Sim) -> void:
		var portal: Variant = s.layout.get("portal")
		if not portal is Dictionary or not bool((portal as Dictionary).get("open", false)):
			return
		var ring: Dictionary = Content.floor_by_number(s.floor).get("portal_ring", {}) if s.floor > 0 else {}
		if ring.is_empty():
			return
		var at := Vector2(float(int((portal as Dictionary)["x"])), float(int((portal as Dictionary)["y"])))
		var r := float(int(ring.get("radius", 48)))
		var pulse := 0.5 + 0.5 * sin(layer.view.clock * 3.0)
		draw_arc(at, r, 0.0, TAU, 48, Color(UiKit.SOUL_LIGHT, 0.35 + 0.25 * pulse), 1.0)
		draw_arc(at, r - 3.0, 0.0, TAU, 48, Color(UiKit.SOUL_DARK, 0.3), 1.0)
		# The hold (T-081: Sim.ring_ticks of the ring's 90): the ring fills as the party holds it.
		var held: Variant = s.get("ring_ticks")
		if held is int and int(held) > 0:
			var f := clampf(float(int(held)) / float(int(ring.get("ticks", 90))), 0.0, 1.0)
			draw_arc(at, r + 2.0, -PI / 2.0, -PI / 2.0 + TAU * f, 48, UiKit.LANTERN, 2.0)

	func _flares(s: Sim) -> void:
		var tex := UiKit.tex("icons/flare")
		for f: Dictionary in s.flares:
			var at := Vector2(float(int(f["x"])), float(int(f["y"])))
			if s.tick <= int(f.get("lands", 0)):
				var left := float(int(f["lands"]) - s.tick)
				draw_circle(at + Vector2(0, -left * 2.0), 2.0, UiKit.FLAME)
				draw_arc(at, 6.0, 0.0, TAU, 12, Color(UiKit.FLAME, 0.6), 1.0)
				continue
			var flick := 0.8 + 0.2 * sin(layer.view.clock * 17.0 + at.x)
			draw_circle(at, 5.0, Color(UiKit.LANTERN, 0.35 * flick))
			if tex != null:
				draw_texture(tex, at - Vector2(8, 12))

	func _torches(s: Sim) -> void:
		for d in s.delvers:
			if not d.alive() or not d.torch_lit:
				continue
			var at := layer.view.entity_pos(d.slot) + Vector2(5, -14)
			var flick := int(layer.view.clock * 12.0 + d.slot) % 3
			draw_rect(Rect2(at + Vector2(0, 2), Vector2(1, 4)), UiKit.LEATHER)
			draw_rect(Rect2(at + Vector2(-1, -1 - flick * 0.5), Vector2(3, 3)), UiKit.FLAME)
			draw_rect(Rect2(at + Vector2(0, -2 - flick), Vector2(1, 2)), UiKit.LANTERN)

	## Each glint: a star at the attacker, pulsing for its warning; an arrow at the edge when off screen.
	func _glints(s: Sim) -> void:
		var view := layer.view
		var screen := Rect2(-view.position, view.get_viewport_rect().size)
		for g: Dictionary in layer.glints:
			var id := int(g["monster"])
			var m := view.monster(id)
			var at := view.entity_pos(id) + Vector2(0, -10) if m != null and m.alive() else Vector2(float(g["x"]), float(g["y"]) - 10.0)
			var t := view.clock - float(g["from"])
			var k := 0.5 + 0.5 * sin(t * 18.0)
			var size := 3.0 + 2.0 * k
			draw_rect(Rect2(at - Vector2(0.5, size), Vector2(1, size * 2.0)), Color(UiKit.WHITE, 0.95))
			draw_rect(Rect2(at - Vector2(size, 0.5), Vector2(size * 2.0, 1)), Color(UiKit.WHITE, 0.95))
			draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), UiKit.SIGNAL)
			draw_arc(at, 6.0 + 3.0 * k, 0.0, TAU, 16, Color(UiKit.SIGNAL, 0.6), 1.0)
			if not screen.grow(-8.0).has_point(at):
				var c := screen.get_center()
				var dir := (at - c).normalized()
				var edge := c + dir * minf((screen.size.x / 2.0 - 10.0) / maxf(0.001, absf(dir.x)), (screen.size.y / 2.0 - 10.0) / maxf(0.001, absf(dir.y)))
				var side := Vector2(-dir.y, dir.x)
				draw_colored_polygon(PackedVector2Array([edge + dir * 6.0, edge - dir * 3.0 + side * 4.0, edge - dir * 3.0 - side * 4.0]), UiKit.SIGNAL)
