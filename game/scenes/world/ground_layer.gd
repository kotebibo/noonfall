class_name GroundLayer
extends Node2D
## What lies on the floor, under the actors: ground shadows (Ink at 40%), snares, the
## telegraphs and their resolve flash, and the essence orbs the local delver can see.

const GHOST_SECONDS := 0.16

var view: WorldView = null
## Telegraphs that just resolved or were cut off: {shape, origin, aim, dims, colour, t0, hit}.
var ghosts: Array[Dictionary] = []


func _draw() -> void:
	if view == null or view.sim() == null:
		return
	var sim := view.sim()
	_draw_shadows(sim)
	_draw_snares(sim)
	for t: Dictionary in sim.telegraphs:
		_draw_telegraph(t)
	_draw_ghosts()
	_draw_orb_shadows(sim)


func _draw_shadows(sim: Sim) -> void:
	for d in sim.delvers:
		var actor := view.actor(d.slot)
		var fade := 1.0 if actor == null else actor.fade
		_ellipse(view.entity_pos(d.slot), 8.0, Color(Pal.SHADOW, Pal.SHADOW.a * fade))
	for m in sim.monsters:
		var actor := view.actor(m.id)
		if actor == null or actor.fade <= 0.0:
			continue
		var rx := 7.0
		if not actor.prefix.is_empty():
			rx = maxf(6.0, float(SpriteBank.frame_size(actor.prefix + "_idle").x) * 0.3)
		_ellipse(view.entity_pos(m.id), rx, Color(Pal.SHADOW, Pal.SHADOW.a * actor.fade))


func _ellipse(at: Vector2, rx: float, colour: Color) -> void:
	draw_set_transform(at.round() + Vector2(0, -1), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, rx, colour)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A telegraph from the sim: geometry, warning and the attack's class and element.
func _draw_telegraph(t: Dictionary) -> void:
	var m := view.monster(int(t.get("monster", -1)))
	var atk: Dictionary = {} if m == null else m.attack()
	var shape := String(t.get("shape", "cone"))
	var origin := Vector2(Fx.to_float(int(t["x"])), Fx.to_float(int(t["y"])))
	var total := float(maxi(1, int(t.get("total", 12))))
	var fill := (float(t.get("elapsed", 0)) + view.alpha) / total
	var hit := String(t.get("hit", atk.get("hit", "")))
	if shape == "snare":
		hit = "light"
	TelegraphPainter.paint(self, shape, origin, int(t.get("aim", 0)), _dims(t, atk), fill,
			Pal.element(String(atk.get("type", "slashing"))), hit, field_of(shape, atk), view.clock)


## Lingering fields are hatched: a snare, or anything active for more than 4 ticks.
static func field_of(shape: String, atk: Dictionary) -> bool:
	return shape == "snare" or int(atk.get("active", 0)) > 4


static func _dims(t: Dictionary, atk: Dictionary) -> Dictionary:
	var d := {}
	for key: String in ["range", "arc", "length", "width", "radius", "ahead", "inner"]:
		if t.has(key):
			d[key] = t[key]
		elif atk.has(key):
			d[key] = atk[key]
	return d


## Called by the world view when a telegraph leaves the sim's list: the shape flashes white if
## its hit landed, and fades if it was cut off (a stagger, a Shield Bash, a death).
func add_ghost(t: Dictionary, m: Monster, resolved: bool) -> void:
	var atk: Dictionary = {} if m == null else m.attack()
	ghosts.append({
		"shape": String(t.get("shape", "cone")),
		"origin": Vector2(Fx.to_float(int(t["x"])), Fx.to_float(int(t["y"]))),
		"aim": int(t.get("aim", 0)), "dims": _dims(t, atk), "resolved": resolved,
		"colour": Pal.element(String(atk.get("type", "slashing"))), "t0": view.clock,
		"hit": String(t.get("hit", "")),
	})


func _draw_ghosts() -> void:
	var keep: Array[Dictionary] = []
	for g in ghosts:
		var age := view.clock - float(g["t0"])
		if age > GHOST_SECONDS:
			continue
		keep.append(g)
		var k := 1.0 - age / GHOST_SECONDS
		if bool(g["resolved"]):
			TelegraphPainter.paint(self, String(g["shape"]), g["origin"], int(g["aim"]), g["dims"], 1.0,
					g["colour"], String(g["hit"]), false, view.clock, k)
		else:
			var c: Color = g["colour"]
			TelegraphPainter.paint(self, String(g["shape"]), g["origin"], int(g["aim"]), g["dims"], 0.0,
					Color(c.lerp(Pal.IRON, 0.6), k), "light", false, view.clock)
	ghosts = keep


func _draw_snares(sim: Sim) -> void:
	var key := "fx/snare_trap"
	var tex := SpriteBank.texture(key)
	for s in sim.snares:
		var at := Vector2(Fx.to_float(s.x), Fx.to_float(s.y)).round()
		var ours := s.owner_slot >= 0
		var frame := 0 if not s.armed() else 1 + SpriteBank.loop_frame(key, view.clock) % 2
		var alpha := 1.0
		if not ours:
			if s.armed():
				alpha = 0.4          # canon shows a goblin's snare while it arms
			else:
				TelegraphPainter.paint(self, "snare", at, 0, {"radius": s.radius},
						1.0 - float(s.arm_left) / 30.0, Pal.SIGNAL, "light", true, view.clock)
		else:
			var slot_colour := Pal.SLOT_COLOURS[s.owner_slot % Pal.SLOT_COLOURS.size()]
			draw_arc(at, float(s.radius), 0.0, TAU, 32, Color(slot_colour, 0.55 if s.armed() else 0.3), 1.0)
		if tex != null:
			draw_texture_rect_region(tex, Rect2(at - SpriteBank.pivot(key), Vector2(SpriteBank.frame_size(key))),
					SpriteBank.region(key, 0, frame), Color(1, 1, 1, alpha))
		if s.disarm_ticks > 0 and s.disarm > 0:
			var p := float(s.disarm_ticks) / float(s.disarm)
			draw_arc(at, 12.0, -PI / 2.0, -PI / 2.0 + TAU * p, 24, Pal.LANTERN, 2.0)


## The ground shadows of the orbs the local delver can see; the orbs float above, in FxLayer.
func _draw_orb_shadows(sim: Sim) -> void:
	var slot := view.local_slot()
	if slot < 0 or slot >= sim.delvers.size():
		return
	for o in sim.orbs_for(slot):
		_ellipse(Vector2(Fx.to_float(o.x), Fx.to_float(o.y)), 5.0, Pal.SHADOW)
