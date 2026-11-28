class_name DarkLayer
extends Node2D
## The dark of the floors and their lights (Light and Hunger, Telegraphs and Fairness; T-107, T-145).
## Presentation only: it reads the sim and never writes it, and nothing here changes a result.
##
## Two darks (dark_mask.gdshader draws both in one full-screen pass):
## - The rule's dark: Ink wherever the sim does not count a point as lit (Sim.is_lit: lit rooms, and
##   every light of Sim.lights(): a delver's own light, a torch, a flare, a brazier). It hides what
##   the dark hides, as it always has: a monster there is drawn as dark as the ground, with no rim.
## - The mood: a lit point is still dark by its floor's mood (Floor 1 80%, deeper floors darker) and
##   lighter near a light, in the light's colour, with flames flickering. Lights the sim does not count
##   (crystals, the Stele, the portal, the wall torches and braziers, glowing devices, bright effects)
##   only lift the mood; they never light a point the rule keeps dark. The Darkness setting lightens
##   the mood only, never the rule.
## Order (WorldView): tiles, decals, the mask (`mask`, this layer's pass), wall lights, the ground,
## the actors, this layer (what the dark never hides), effects, words and bars; the HUD is a
## CanvasLayer of its own and is never dimmed. Delvers and monsters take only ACTOR_KEEP of the mood
## and a faint cold rim (ActorSprite.shade), so a body always reads against the ground.
## Above the dark this layer draws: every telegraph on a dark floor, the glint of an attack that began
## outside every light (with an arrow at the screen's edge when it is off screen), the delvers'
## torches' flames, landed flares, the False Sky's star pools and the portal ring.
## Rifts and the training yard keep their own look: no mood, and no rule unless the rift's field is
## the dark (the Verdigris Shaft), where the sim's lights rule as on a dark floor.

const MAX_LIGHTS := 48
const MAX_ROOMS := 32
const MAX_SHELLS := 32
const MAX_FLOORS := 48
const MAX_FX_LIGHTS := 16
const RULE_ALPHA := 0.86          # the rule's dark, as T-107 drew it
const GLINT_MIN_S := 0.8
## The mood of a lit point by floor number (darkness 0 to 1); deeper floors not listed take MOOD_DEEP.
const MOOD := {1: 0.80, 2: 0.82}
const MOOD_DEEP := 0.86
const MOOD_DARK_RIFT := 0.82      # a rift whose field is the dark (inside its lamps' light)
## A body (a delver, a monster, a chest) takes this share of the ground's mood, so it always reads.
const ACTOR_KEEP := 0.38
const GLOW := 0.16                # how much colour a light adds at its heart (the shader's glow)
const RIM := Color(0.56, 0.69, 0.78, 0.5)   # Ice: the faint cold rim of a body in the mood's dark
## The walls round a lit room that the eye sees by its light (left/right, north, south), in pixels.
const SHELL_SIDE := 32.0
const SHELL_NORTH := 48.0
const SHELL_SOUTH := 32.0
const BANDS := 5.0
## The colour and size of each kind of light (palette colours; radii in world pixels).
const DELVER_GLOW_PX := 28.0      # a delver's lantern glows this far past the radius the sim lights
const CRYSTAL_PX := {"crystal_3": 80.0, "crystal_5": 96.0}
const STELE_PX := 56.0
const PORTAL_PX := 72.0
const MOUTH_PX := 64.0
## Devices that glow (Sim.devices_view kinds, C7 M4): colour name, radius, power; flames and lamps
## flicker. A rift's braziers are lights of the sim already, so "brazier" is not here.
const DEVICE_LIGHTS := {
	"lamp": ["lantern", 56.0, 0.8], "lamp_rack": ["lantern", 40.0, 0.55], "lantern": ["lantern", 64.0, 0.8],
	"stele": ["lantern", 56.0, 0.7], "font": ["soul_light", 40.0, 0.5], "anvil": ["flame", 44.0, 0.6],
	"lodestone": ["soul_light", 36.0, 0.45],
}

## The accessibility setting (Sound and screen: Darkness), 1 the floor's own mood, 0 no mood at all.
## Kept by the Sound autoload in user://settings.cfg. It never touches the rule's dark.
static var darkness_setting: float = 1.0
## main.gd --perf: the pass switched off to time the frame without it, and what the pass costs.
static var disabled: bool = false
static var prepare_usec: int = 0
static var last_light_count: int = 0

var view: WorldView = null
## Glints still showing: {monster, x, y, until}.
var glints: Array[Dictionary] = []
## The pass (a ColorRect with dark_mask.gdshader): WorldView puts it in the tree under the ground.
var mask: ColorRect = null

var _above: Above
var _active: bool = false          # a pass is drawn here (a Bell floor, or a dark rift)
var _rule: bool = false            # the sim keeps a dark here
var _all_lit: bool = false
var _mood: float = 0.0             # the mood now, with the setting applied
## This frame's lights: {at, glow, power, colour, rule} (rule: the sim's radius, or 0).
var _lights: Array[Dictionary] = []
var _rooms: Array[Rect2] = []
var _shells: Array[Rect2] = []
var _floors: Array[Rect2] = []
## The same lights packed for the bodies' shading each frame: x, y, glow, power; r, g, b; and the
## sim's own as x, y, rule radius.
var _ls := PackedVector4Array()
var _lc := PackedColorArray()
var _rl := PackedVector3Array()


func _init() -> void:
	mask = ColorRect.new()
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.visible = false
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/dark_mask.gdshader") as Shader
	mat.set_shader_parameter("rule_alpha", RULE_ALPHA)
	mat.set_shader_parameter("glow", GLOW)
	mat.set_shader_parameter("ink", Vector3(Pal.INK.r, Pal.INK.g, Pal.INK.b))
	mask.material = mat


func _ready() -> void:
	_above = Above.new()
	_above.layer = self
	add_child(_above)


## True on a Bell floor outside a rift: the places where the sim keeps a dark (Sim.is_lit).
static func dark_here(s: Sim) -> bool:
	return s != null and s.bell_descent() and s.rift_now == 0


## True in a rift whose field is the dark (the Verdigris Shaft): lit only by the sim's lights.
static func dark_rift(s: Sim) -> bool:
	return s != null and ((s.rift.get("fields", []) as Array).has("dark"))


## The mood of a place before the setting: its floor's on a Bell floor, the dark rift's in one.
static func mood_of(s: Sim) -> float:
	if dark_here(s):
		return float(MOOD.get(s.floor, MOOD_DEEP))
	if dark_rift(s):
		return MOOD_DARK_RIFT
	return 0.0


func clear() -> void:
	glints.clear()


## A glint (C1 M3): an attack began outside every light. It shows at the attacker for at least
## its warning, so the player sees where it comes from.
func add_glint(e: Dictionary) -> void:
	var seconds := maxf(GLINT_MIN_S, float(int(e.get("ticks", 24))) / 30.0)
	glints.append({"monster": int(e.get("monster", -1)), "x": float(int(e.get("x", 0))), "y": float(int(e.get("y", 0))),
		"until": view.clock + seconds, "from": view.clock})


func active() -> bool:
	return _active


## Called by WorldView every frame, before the actors are drawn: what is lit and how, the pass's
## uniforms, and the glints still showing.
func prepare(s: Sim) -> void:
	var t0 := Time.get_ticks_usec()
	_rule = (dark_here(s) or dark_rift(s)) and not disabled
	_active = _rule
	_all_lit = dark_rift(s) and s.tick < s.lit_until
	_mood = mood_of(s) * clampf(darkness_setting, 0.0, 1.0)
	view.ground.telegraphs_above = _active
	mask.visible = _active
	_lights.clear()
	_ls.clear()
	_lc.clear()
	_rl.clear()
	if _active:
		_update(s)
	var now := view.clock
	glints = glints.filter(func(g: Dictionary) -> bool: return float(g["until"]) > now)
	_above.queue_redraw()
	last_light_count = _lights.size()
	prepare_usec += Time.get_ticks_usec() - t0


func _update(s: Sim) -> void:
	var screen := get_viewport_rect().size
	var top_left := -view.position
	mask.position = top_left.floor()
	mask.size = screen.ceil() + Vector2(2, 2)
	var view_rect := Rect2(top_left, screen)
	_gather(s, view_rect)
	_regions(s, view_rect)
	var mat := mask.material as ShaderMaterial
	mat.set_shader_parameter("origin", mask.position)
	mat.set_shader_parameter("rule_on", _rule)
	mat.set_shader_parameter("all_lit", _all_lit)
	mat.set_shader_parameter("mood", _mood)
	var ls := PackedVector4Array()
	var ts := PackedVector4Array()
	for l in _lights:
		var at: Vector2 = l["at"]
		var c: Color = l["colour"]
		ls.append(Vector4(at.x, at.y, float(l["glow"]), float(l["power"])))
		ts.append(Vector4(c.r, c.g, c.b, float(l["rule"])))
		_lc.append(c)
		if float(l["rule"]) > 0.0:
			_rl.append(Vector3(at.x, at.y, float(l["rule"])))
	_ls = ls.duplicate()
	var count := ls.size()
	ls.resize(MAX_LIGHTS)
	ts.resize(MAX_LIGHTS)
	mat.set_shader_parameter("lights", ls)
	mat.set_shader_parameter("tints", ts)
	mat.set_shader_parameter("light_count", count)
	_send(mat, "rooms", "room_count", _rooms, MAX_ROOMS)
	_send(mat, "shells", "shell_count", _shells, MAX_SHELLS)
	_send(mat, "floors", "floor_count", _floors, MAX_FLOORS)


static func _send(mat: ShaderMaterial, name: String, count_name: String, rects: Array[Rect2], most: int) -> void:
	var out := PackedVector4Array()
	for r in rects:
		out.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	var n := out.size()
	out.resize(most)
	mat.set_shader_parameter(name, out)
	mat.set_shader_parameter(count_name, n)


# ------------------------------------------------------------------ the lights

## Every light this frame, bounded: the sim's own first (they rule what is seen), then the lights
## only the eye sees, nearest the middle of the screen first, then the brightest effects.
func _gather(s: Sim, view_rect: Rect2) -> void:
	var clock := view.clock
	# The delvers' own lights follow their drawn positions; the rest of the sim's come as they are.
	var own := 0
	for d in s.delvers:
		if not d.alive():
			continue
		own += 1
		var rule := float(d.light_px())
		var flame := d.torch_lit or d.lamp_lit()
		var colour := Pal.FLAME.lerp(Pal.LANTERN, 0.45) if d.torch_lit else Pal.LANTERN
		var power := 1.0 if flame else 0.85
		var flick := _flicker(clock, d.slot * 31 + 7) if flame else 1.0
		# The rule's radius stays at the feet, where the sim measures it; only the glow flickers.
		_add(view.entity_pos(d.slot), rule + DELVER_GLOW_PX + roundf((flick - 1.0) * 30.0), power * flick, colour, rule)
	var all := s.lights()
	for i in range(own, all.size()):
		var l: Dictionary = all[i]
		var at := Vector2(float(int(l["x"])), float(int(l["y"])))
		var r := float(int(l["radius"]))
		var flick := _flicker(clock, i * 17 + 3)
		_add(at, r + 16.0 + roundf((flick - 1.0) * 30.0), flick, Pal.FLAME.lerp(Pal.LANTERN, 0.3), r)
	# Only the eye's lights from here on, and only those that reach the screen.
	var eye: Array[Dictionary] = []
	var props: Array[Dictionary] = view.tiles.props
	for p in props:
		var kind := String(p["kind"])
		var at := Vector2(float(p["x"]), float(p["y"]))
		match kind:
			"crystal_3", "crystal_5":
				var glow: Color = p.get("glow", Pal.LANTERN)
				var shimmer := 0.94 + 0.06 * sin(clock * 1.3 + at.x * 0.05)
				eye.append(_light(at + Vector2(0, -6), float(CRYSTAL_PX[kind]), 0.9 * shimmer, glow.lerp(Pal.LANTERN, 0.35)))
			"stele":
				eye.append(_light(at + Vector2(0, -14), STELE_PX, 0.7 + 0.08 * sin(clock * 1.7), Pal.LANTERN))
			"portal":
				var open := bool((s.layout.get("portal", {}) as Dictionary).get("open", false))
				eye.append(_light(at, PORTAL_PX, (0.85 if open else 0.45) + 0.1 * sin(clock * 3.0), Pal.SOUL_LIGHT))
	if s.mouth_open and not s.opening.is_empty() and s.rift_now == 0:
		var at := Vector2(float(s.opening.get("x", 0)), float(s.opening.get("y", 0)))
		eye.append(_light(at, MOUTH_PX, 0.7 + 0.15 * sin(clock * 3.0), Pal.SOUL_LIGHT))
	if view.walls != null:
		eye.append_array(view.walls.lights(clock, view_rect))
	for dv: Dictionary in s.devices_view():
		var row: Array = DEVICE_LIGHTS.get(String(dv.get("kind", "")), [])
		if row.is_empty():
			continue
		var at := Vector2(float(int(dv["x"])), float(int(dv["y"])))
		var flick := _flicker(clock, int(dv["x"]) + int(dv["y"])) if String(row[0]) in ["flame", "lantern"] else 1.0
		eye.append(_light(at, float(row[1]), float(row[2]) * flick, Pal.named(String(row[0]))))
	var centre := view_rect.get_center()
	eye = eye.filter(func(l: Dictionary) -> bool: return _reaches(l, view_rect))
	eye.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["at"] as Vector2).distance_squared_to(centre) < (b["at"] as Vector2).distance_squared_to(centre))
	for l in eye:
		if _lights.size() >= MAX_LIGHTS - 4:
			break
		_lights.append(l)
	var fx := view.fx.lights(view_rect)
	fx.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["power"]) > float(b["power"]))
	for k in mini(fx.size(), MAX_FX_LIGHTS):
		if _lights.size() >= MAX_LIGHTS:
			break
		_lights.append(fx[k])


func _add(at: Vector2, glow: float, power: float, colour: Color, rule: float) -> void:
	if _lights.size() < MAX_LIGHTS:
		_lights.append({"at": at, "glow": glow, "power": power, "colour": colour, "rule": rule})


static func _light(at: Vector2, glow: float, power: float, colour: Color) -> Dictionary:
	return {"at": at, "glow": glow, "power": power, "colour": colour, "rule": 0.0}


static func _reaches(l: Dictionary, rect: Rect2) -> bool:
	return rect.grow(float(l["glow"])).has_point(l["at"])


## A gentle flame flicker about 1 (0.82 to 1.04), different for every light.
static func _flicker(clock: float, k: int) -> float:
	var t := clock + float(k) * 0.37
	return 0.95 + 0.05 * sin(t * 9.0) + 0.04 * sin(t * 23.7 + 1.3) - 0.04 * maxf(0.0, sin(t * 3.1))


func _regions(s: Sim, view_rect: Rect2) -> void:
	_rooms.clear()
	_shells.clear()
	_floors.clear()
	if not _rule:
		return
	var r := regions(s, view_rect)
	_rooms.assign(r["rooms"])
	_shells.assign(r["shells"])
	_floors.assign(r["floors"])


## The lit rooms, the walls round them and the unlit floor near those walls that reach `view_rect`
## (each list bounded for the pass): {rooms, shells, floors}.
static func regions(s: Sim, view_rect: Rect2) -> Dictionary:
	var lit_rooms: Array[Rect2] = []
	var shells: Array[Rect2] = []
	var floors: Array[Rect2] = []
	var out := {"rooms": lit_rooms, "shells": shells, "floors": floors}
	var unlit: Array[Rect2] = []
	for r: Dictionary in s.layout.get("rooms", []):
		var rect := Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"]))
		if not bool(r.get("lit", false)):
			unlit.append(rect)
			continue
		var shell := Rect2(rect.position - Vector2(SHELL_SIDE, SHELL_NORTH), rect.size + Vector2(SHELL_SIDE * 2.0, SHELL_NORTH + SHELL_SOUTH))
		if not shell.intersects(view_rect):
			continue
		if lit_rooms.size() < MAX_ROOMS:
			lit_rooms.append(rect)
		if shells.size() < MAX_SHELLS:
			shells.append(shell)
	if shells.is_empty():
		return out
	for c: Array in s.layout.get("corridors", []):
		unlit.append(Rect2(float(c[0]), float(c[1]), float(c[2]), float(c[3])))
	for f in unlit:
		if floors.size() >= MAX_FLOORS or not f.intersects(view_rect):
			continue
		for sh in shells:
			if f.intersects(sh):
				floors.append(f)
				break
	return out


# ------------------------------------------------------------------ what the other layers ask

## How seen a point is by the rule: 1 lit, 0 dark, in the pass's four steps (1 where no rule).
func seen(p: Vector2) -> float:
	if not _active or not _rule or _all_lit:
		return 1.0
	return rule_seen(p, _rooms, _rl)


## The rule's test as the pass makes it: inside a lit room, or within a sim light's radius (x, y,
## radius), fading over 10 px in four steps. Only the sim's own lights count for it.
static func rule_seen(p: Vector2, rooms: Array[Rect2], rule_lights: PackedVector3Array) -> float:
	var q := p.floor() + Vector2(0.5, 0.5)
	for r in rooms:
		if r.has_point(q):
			return 1.0
	var lit := 0.0
	for l in rule_lights:
		lit = maxf(lit, 1.0 - clampf((Vector2(l.x, l.y).distance_to(q) - l.z) / 10.0, 0.0, 1.0))
	return floorf(lit * 4.0 + 0.5) / 4.0


## The ground's light at a point as the pass draws it: rgb the colour it adds, a how dark it is.
func ground_shade(p: Vector2) -> Color:
	return _shade(p, 1.0)


## A body's light at its feet (a delver, a monster, a chest): it takes only ACTOR_KEEP of the mood,
## and all of the rule's dark (what the dark hides stays hidden).
func body_shade(p: Vector2) -> Color:
	return _shade(p, ACTOR_KEEP)


func _shade(p: Vector2, keep: float) -> Color:
	if not _active:
		return Color(0, 0, 0, 0)
	var rule := seen(p)
	var bright := 0.0
	var add := Color(0, 0, 0)
	for i in _ls.size():
		var l := _ls[i]
		var t := 1.0 - Vector2(l.x, l.y).distance_to(p) / l.z
		if t <= 0.0:
			continue
		var w := ceilf(t * BANDS) / BANDS * l.w
		bright += w
		add += _lc[i] * w
	var a := lerpf(RULE_ALPHA, _mood * keep * (1.0 - clampf(bright, 0.0, 1.0)), rule)
	var g := GLOW * rule
	return Color(minf(add.r, 1.5) * g, minf(add.g, 1.5) * g, minf(add.b, 1.5) * g, a)


## The faint cold rim of a body in the mood's dark: none where the rule hides it or the light is full.
func rim_at(p: Vector2, shade: Color) -> Color:
	if not _active or _mood <= 0.01 or seen(p) < 1.0:
		return Color(RIM, 0.0)
	return Color(RIM, RIM.a * clampf(shade.a / (_mood * ACTOR_KEEP), 0.0, 1.0))


## What a modulate does to a sprite that has no shader of its own (a prop): the shade as a multiply.
static func as_modulate(shade: Color) -> Color:
	var k := 1.0 - shade.a
	return Color(k + shade.r, k + shade.g, k + shade.b, 1.0)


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
