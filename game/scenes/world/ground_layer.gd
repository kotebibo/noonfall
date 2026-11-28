class_name GroundLayer
extends Node2D
## What lies on the floor, under the actors: ground shadows (Ink at 40%), snares, the
## telegraphs and their resolve flash, and the essence orbs the local delver can see. On a Bell
## floor also: the Slime's trails, ground zones (the Mire), the traps the party has seen with a
## stepped-on trap's tell and the disarm hold (T-051, T-073), and an open rift's mouth with the
## leader's 90-tick channel (T-052, T-076).

const TRAP_RING := Color("e02f4f")

const GHOST_SECONDS := 0.16

var view: WorldView = null
## True on a dark floor: the telegraphs are drawn by the DarkLayer, above the mask.
var telegraphs_above: bool = false
var _ci: CanvasItem = self
## Telegraphs that just resolved or were cut off: {shape, origin, aim, dims, colour, t0, hit}.
var ghosts: Array[Dictionary] = []


func _draw() -> void:
	if view == null or view.sim() == null:
		return
	var sim := view.sim()
	_draw_trails(sim)
	_draw_zones(sim)
	_draw_mouth(sim)
	_draw_traps(sim)
	_draw_bogs(sim)
	_draw_shards(sim)
	_draw_finds(sim)
	_draw_wards(sim)
	_draw_burrows(sim)
	_draw_shadows(sim)
	_draw_items(sim)
	_draw_snares(sim)
	if not telegraphs_above:
		draw_telegraphs(self)
	_draw_orb_shadows(sim)


## The Sump's bog (Floor 2, Hazards): murky water over its tiles, slow to wade and half a roll.
func _draw_bogs(sim: Sim) -> void:
	for b: Array in sim.layout.get("bogs", []):
		var r := Rect2(float(int(b[0]) * Grid.TILE), float(int(b[1]) * Grid.TILE), float(int(b[2]) * Grid.TILE), float(int(b[3]) * Grid.TILE))
		draw_rect(r, Color(Pal.PINE, 0.55))
		draw_rect(r, Color(Pal.GOBLIN, 0.5), false, 1.0)
		var step := 11
		for y in range(int(r.position.y) + 5, int(r.end.y) - 2, step):
			for x in range(int(r.position.x) + 4 + (y / step % 2) * 5, int(r.end.x) - 2, step):
				draw_rect(Rect2(x, y, 2, 1), Color(Pal.VENOM, 0.35))


## The haul's noonshards lying where they fell (T-055), until a delver takes them.
func _draw_shards(sim: Sim) -> void:
	var tex := UiKit.tex("icons/noonshard")
	if tex == null:
		return
	for sh in sim.shards:
		var at := Vector2(Fx.to_float(sh.x), Fx.to_float(sh.y))
		var bob := floorf(sin(view.clock * 3.0 + float(sh.id)) * 1.5)
		draw_texture_rect(tex, Rect2(at + Vector2(-5, -10 + bob), Vector2(10, 10)), false)


## An Orc Shaman's Warding Chant (T-082): while it is active its family within the radius takes
## less; the circle shows who stands inside it.
func _draw_wards(sim: Sim) -> void:
	for m in sim.monsters:
		if not m.alive() or m.state != Monster.ST_ACTIVE:
			continue
		var atk := m.attack()
		if String(atk.get("shape", "")) != "ward":
			continue
		var at := view.entity_pos(m.id)
		var r := float(int(atk.get("radius", 96)))
		var pulse := 0.5 + 0.5 * sin(view.clock * 4.0)
		draw_circle(at, r, Color(Pal.SOUL_DARK, 0.12 + 0.05 * pulse))
		draw_arc(at, r, 0.0, TAU, 64, Color(Pal.SOUL_LIGHT, 0.55), 1.0)


## A burrowed Shale Wyrm (T-082): unseen and unhittable, but a delver who would spot a trap there
## (24 + 2 x SIX px) sees the ground ripple over it.
func _draw_burrows(sim: Sim) -> void:
	for m in sim.monsters:
		if not m.alive() or not m.burrowed:
			continue
		var near := false
		for d in sim.delvers:
			var sight := 24 + 2 * maxi(0, d.stat("SIX"))
			if d.alive() and Geo.dist2_px(d.x, d.y, m.x, m.y) <= sight * sight:
				near = true
		if not near:
			continue
		var at := view.entity_pos(m.id)
		for k in 3:
			var t := fposmod(view.clock * 1.2 + float(k) / 3.0, 1.0)
			_ellipse(at, 4.0 + 12.0 * t, Color(Pal.TAN, 0.45 * (1.0 - t)))


## Items lying on the ground and the remains of the dead (C1 M3 `ground`, `remains`), once the sim
## keeps them (T-085, T-086): read by name, so this draws nothing until then.
func _draw_finds(sim: Sim) -> void:
	var lying: Variant = sim.get("ground")
	if lying is Array:
		for g: Variant in lying:
			if g is Dictionary:
				var d: Dictionary = g
				var tex := UiKit.tex(CityItems.icon_key({"id": String(d.get("item", ""))}))
				if tex != null:
					draw_texture_rect(tex, Rect2(Vector2(float(int(d.get("x", 0))) - 6.0, float(int(d.get("y", 0))) - 10.0), Vector2(12, 12)), false)
	var dead: Variant = sim.get("remains")
	if dead is Array:
		for r: Variant in dead:
			if r is Dictionary:
				var at := Vector2(float(int((r as Dictionary).get("x", 0))), float(int((r as Dictionary).get("y", 0))))
				_ellipse(at, 7.0, Color(Pal.IRON, 0.5))
				var tex := UiKit.tex("icons/expandable_pack")
				if tex != null:
					draw_texture_rect(tex, Rect2(at - Vector2(6, 9), Vector2(12, 12)), false, Color(0.75, 0.75, 0.8))


## Every telegraph and its resolve flash on a canvas item: here, or above the dark mask on a dark
## floor (T-107: the mask never hides a danger the sim shows the player).
func draw_telegraphs(ci: CanvasItem) -> void:
	_ci = ci
	for t: Dictionary in view.sim().telegraphs:
		_draw_telegraph(t)
	_draw_ghosts()
	_ci = self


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


## Slime tiles (Sim.trails: tile key -> the tick they dry), fading as they dry.
func _draw_trails(sim: Sim) -> void:
	if sim.trails.is_empty() or sim.grid == null:
		return
	var w := maxi(1, sim.grid.w)
	for key: int in sim.trails:
		var left := int(sim.trails[key]) - sim.tick
		if left <= 0:
			continue
		var a := clampf(float(left) / 300.0, 0.25, 1.0)
		var at := Vector2((key % w) * Grid.TILE, (key / w) * Grid.TILE)
		draw_rect(Rect2(at + Vector2(1, 2), Vector2(Grid.TILE - 2, Grid.TILE - 4)), Color(Pal.GOBLIN, 0.35 * a))
		draw_rect(Rect2(at + Vector2(4, 5), Vector2(3, 2)), Color(Pal.VENOM, 0.5 * a))
		draw_rect(Rect2(at + Vector2(10, 9), Vector2(2, 2)), Color(Pal.VENOM, 0.4 * a))


## Ground zones (Sim.zones, pixels): the Mire's pool, its rim brighter as it nears its end.
func _draw_zones(sim: Sim) -> void:
	for z: Dictionary in sim.zones:
		var at := Vector2(float(z.get("x", 0)), float(z.get("y", 0)))
		var r := float(z.get("radius", 32))
		var left := int(z.get("until", 0)) - sim.tick
		var a := clampf(float(left) / 60.0, 0.3, 1.0)
		draw_set_transform(at, 0.0, Vector2(1.0, 0.7))
		draw_circle(Vector2.ZERO, r, Color(Pal.PINE, 0.45 * a))
		draw_circle(Vector2.ZERO, r * 0.7, Color(Pal.GOBLIN, 0.3 * a))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(Pal.VENOM, 0.7 * a), 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The traps the party has seen (Trap.seen), each its icon; a stepped-on trap's tell, a circle
## filling to the spring; a disarm hold's ring; a spent or disarmed trap dimmed. Unseen traps are
## not drawn: finding them is the delver's work (Hazards).
func _draw_traps(sim: Sim) -> void:
	if sim.rift_now != 0:
		return
	for t in sim.traps:
		var at := Vector2(Fx.to_float(t.x()), Fx.to_float(t.y()))
		var r := float(int(t.def.get("area", t.def.get("radius", 8))))
		if t.state == Trap.CLICKED:
			var total := float(maxi(1, int(t.def.get("telegraph", 15))))
			var fill := clampf(1.0 - (float(t.spring_left) - view.alpha) / total, 0.0, 1.0)
			draw_circle(at, r, Color(TRAP_RING, 0.4))
			draw_circle(at, r * fill, Color(TRAP_RING, 0.45))
			draw_arc(at, r, 0.0, TAU, 28, Pal.WHITE, 2.0)
			if String(t.kind) == "dart_wall":
				var y := at.y
				draw_rect(Rect2(float(t.lane_x0 * Grid.TILE), y - 4.0, float((t.lane_x1 - t.lane_x0 + 1) * Grid.TILE), 8.0), Color(TRAP_RING, 0.45))
		if not t.seen and t.state != Trap.CLICKED:
			continue
		var tex := SpriteBank.texture("icons/trap_" + t.kind)
		var dim := t.state == Trap.SPENT or t.state == Trap.DISARMED
		if t.state == Trap.ARMED:
			draw_arc(at, 9.0, 0.0, TAU, 20, Color(TRAP_RING, 0.55), 1.0)
		if tex != null:
			draw_texture(tex, at - Vector2(8, 8), Color(1, 1, 1, 0.4) if dim else Color.WHITE)
		if t.disarm_ticks > 0 and t.state == Trap.ARMED:
			var need := float(maxi(1, int(t.def.get("disarm", 45))))
			draw_arc(at, 11.0, -PI / 2.0, -PI / 2.0 + TAU * float(t.disarm_ticks) / need, 24, Pal.LANTERN, 2.0)


## An open rift's mouth (Sim.opening, pixels) once it stands, its sensing glow, and the leader's
## channel (Sim.channel_ticks of 90) as a ring filling round it.
func _draw_mouth(sim: Sim) -> void:
	if not sim.mouth_open or sim.opening.is_empty() or sim.rift_now != 0:
		return
	var at := Vector2(float(sim.opening.get("x", 0)), float(sim.opening.get("y", 0)))
	var pulse := 0.5 + 0.5 * sin(view.clock * 3.0)
	draw_circle(at, 30.0, Color(Pal.SOUL_DARK, 0.25 + 0.1 * pulse))
	draw_circle(at, 18.0, Color(Pal.SOUL_LIGHT, 0.3))
	draw_circle(at, 9.0, Color(Pal.INK, 0.9))
	draw_arc(at, 18.0, 0.0, TAU, 32, Pal.SOUL_LIGHT, 1.5)
	if sim.channel_ticks > 0:
		var f := clampf(float(sim.channel_ticks) / 90.0, 0.0, 1.0)
		draw_arc(at, 24.0, -PI / 2.0, -PI / 2.0 + TAU * f, 40, Pal.LANTERN, 3.0)


func _ellipse(at: Vector2, rx: float, colour: Color) -> void:
	draw_set_transform(at.round() + Vector2(0, -1), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, rx, colour)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A telegraph from the sim: geometry, warning and the attack's class and element.
func _draw_telegraph(t: Dictionary) -> void:
	var m := view.monster(int(t.get("monster", -1)))
	var atk: Dictionary = WorldView.attack_of(m)
	var shape := hall_shape(String(t.get("shape", "cone")))
	var origin := Vector2(Fx.to_float(int(t["x"])), Fx.to_float(int(t["y"])))
	var total := float(maxi(1, int(t.get("total", 12))))
	var fill := (float(t.get("elapsed", 0)) + view.alpha) / total
	var hit := String(t.get("hit", atk.get("hit", "")))
	if shape == "snare":
		hit = "light"
	if shape == "hall":
		# The whole hall (Hoarfang's Winter Howl): everywhere is struck but the lee of a pillar.
		var colour := Pal.element(String(atk.get("type", ""))) if atk.has("type") else Pal.SOUL_LIGHT
		TelegraphPainter.paint_hall(_ci, hall_rect(m), origin, shelters(view.sim()), fill, colour, hit, view.clock)
		return
	TelegraphPainter.paint(_ci, shape, origin, int(t.get("aim", 0)), _dims(t, atk), fill,
			Pal.element(String(atk.get("type", "slashing"))), hit, field_of(shape, atk), view.clock)


## The sim names a hall-wide telegraph "all" (T-109; it was "hall", which is also a room id).
static func hall_shape(shape: String) -> String:
	return "hall" if shape == "all" else shape


## A warden's hall in world pixels (its content's hall: x, y, w, h), or the whole arena.
func hall_rect(m: Monster) -> Rect2:
	var hall: Dictionary = {} if m == null else m.def.get("hall", {})
	if hall.is_empty():
		var s := view.sim()
		return Rect2(0, 0, s.arena_w, s.arena_h)
	return Rect2(float(hall.get("x", 0)), float(hall.get("y", 0)), float(hall.get("w", 0)), float(hall.get("h", 0)))


## The standing pillars as rectangles: what a hall-wide attack cannot see past.
static func shelters(s: Sim) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for p: Dictionary in s.pillars:
		if bool(p.get("standing", true)):
			out.append(Rect2(int(p["tx"]) * Grid.TILE, int(p["ty"]) * Grid.TILE, Grid.TILE * 2, Grid.TILE * 2))
	return out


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
	var atk: Dictionary = WorldView.attack_of(m)
	var shape := hall_shape(String(t.get("shape", "cone")))
	ghosts.append({
		"shape": shape,
		"origin": Vector2(Fx.to_float(int(t["x"])), Fx.to_float(int(t["y"]))),
		"aim": int(t.get("aim", 0)), "dims": _dims(t, atk), "resolved": resolved,
		"colour": Pal.element(String(atk.get("type", "slashing"))) if shape != "hall" or atk.has("type") else Pal.SOUL_LIGHT,
		"t0": view.clock, "hit": String(t.get("hit", "")),
		"hall": hall_rect(m) if shape == "hall" else Rect2(), "shelters": shelters(view.sim()) if shape == "hall" else [],
	})


func _draw_ghosts() -> void:
	var keep: Array[Dictionary] = []
	for g in ghosts:
		var age := view.clock - float(g["t0"])
		if age > GHOST_SECONDS:
			continue
		keep.append(g)
		var k := 1.0 - age / GHOST_SECONDS
		if String(g["shape"]) == "hall":
			if bool(g["resolved"]):
				var sh: Array[Rect2] = []
				sh.assign(g["shelters"])
				TelegraphPainter.paint_hall(_ci, g["hall"], g["origin"], sh, 1.0, g["colour"], String(g["hit"]), view.clock, k)
			continue
		if bool(g["resolved"]):
			TelegraphPainter.paint(_ci, String(g["shape"]), g["origin"], int(g["aim"]), g["dims"], 1.0,
					g["colour"], String(g["hit"]), false, view.clock, k)
		else:
			var c: Color = g["colour"]
			TelegraphPainter.paint(_ci, String(g["shape"]), g["origin"], int(g["aim"]), g["dims"], 0.0,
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


## Items lying on the ground (Sim.items): the item's icon on a shadow, the drop sparkle
## (world:item_drop_sparkle) looping over it, and a ring in its owner's colour when only one
## delver may take it.
func _draw_items(sim: Sim) -> void:
	var sparkle := String(FxBook.entry(FxBook.world_key("item_drop_sparkle")).get("cast", "fx/world_item_sparkle"))
	for it in sim.items:
		if not it.on_ground:
			continue
		var at := Vector2(Fx.to_float(it.x), Fx.to_float(it.y)).round()
		var bob := roundf(sin(view.clock * 2.5 + float(it.id)) * 1.0)
		_ellipse(at, 6.0, Pal.SHADOW)
		if it.owner >= 0:
			var colour := Pal.SLOT_COLOURS[it.owner % Pal.SLOT_COLOURS.size()]
			draw_arc(at + Vector2(0, -1), 9.0, 0.0, TAU, 24, Color(colour, 0.6), 1.0)
		var icon := item_icon(it.item)
		var tex := SpriteBank.texture(icon) if not icon.is_empty() else null
		if tex != null:
			var size := Vector2(SpriteBank.frame_size(icon))
			var scale_by := minf(1.0, 16.0 / maxf(size.x, size.y))
			draw_texture_rect_region(tex, Rect2(at + Vector2(-size.x * scale_by / 2.0, -size.y * scale_by - 3.0 + bob), size * scale_by),
					SpriteBank.region(icon, 0, 0))
		else:
			draw_circle(at + Vector2(0, -7 + bob), 4.0, Pal.LANTERN)
		if SpriteBank.has(sparkle):
			FxLayer.paint_strip(self, sparkle, 0, SpriteBank.loop_frame(sparkle, view.clock + float(it.id) * 0.3),
					at + Vector2(0, -8 + bob), 0.0, false, Vector2.ONE, Color.WHITE)


## The icon of an item id: icons/<id>, a relic's icons/relic_<number>, a weapon's or armour's
## tier icon, or the unknown relic.
static func item_icon(item_id: String) -> String:
	if SpriteBank.has("icons/" + item_id):
		return "icons/" + item_id
	var def := Content.item(item_id)
	var relic := "icons/relic_%d" % int(def.get("number", 0))
	if SpriteBank.has(relic):
		return relic
	var eq := "icons/eq_%s_t%d" % [String(def.get("family", item_id)), int(def.get("tier", 1))]
	if SpriteBank.has(eq):
		return eq
	return "icons/relic_unknown" if SpriteBank.has("icons/relic_unknown") else ""


## The ground shadows of the orbs the local delver can see; the orbs float above, in FxLayer.
func _draw_orb_shadows(sim: Sim) -> void:
	var slot := view.local_slot()
	if slot < 0 or slot >= sim.delvers.size():
		return
	for o in sim.orbs_for(slot):
		_ellipse(Vector2(Fx.to_float(o.x), Fx.to_float(o.y)), 5.0, Pal.SHADOW)
