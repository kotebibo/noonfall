class_name GroundLayer
extends Node2D
## What lies on the floor, under the actors: ground shadows (Ink at 40%), snares, the
## telegraphs and their resolve flash, and the essence orbs the local delver can see. On a Bell
## floor also: the Slime's trails, ground zones (the Mire), the traps the party has seen with a
## stepped-on trap's tell and the disarm hold (T-051, T-073), and an open rift's mouth with the
## leader's 90-tick channel (T-052, T-076).
## With the dark (T-149): the ground's own marks (the Sump's bog, the bodies' shadows) are drawn under
## the dark's pass by `decals`; everything else here is drawn over it, so a danger or a find reads at
## full brightness in the mood's dark, and is not drawn at all where the rule's dark hides it (a chest
## or a find in the dark stays unseen; a telegraph, a trap's tell, a ground zone and a goblin's snare
## arming always show).

const TRAP_RING := Color("e02f4f")

const GHOST_SECONDS := 0.16

var view: WorldView = null
## True on a dark floor: the telegraphs are drawn by the DarkLayer, above the mask.
var telegraphs_above: bool = false
var _ci: CanvasItem = self
## Telegraphs that just resolved or were cut off: {shape, origin, aim, dims, colour, t0, hit}.
var ghosts: Array[Dictionary] = []
## The marks of the ground itself, drawn under the dark's pass (WorldView puts it in the tree).
var decals: Decals = null


func _init() -> void:
	decals = Decals.new()
	decals.ground = self


## The ground's own marks, under the dark: the Sump's bog and the bodies' shadows.
class Decals:
	extends Node2D
	var ground: GroundLayer = null

	func _draw() -> void:
		if ground.view == null or ground.view.sim() == null:
			return
		ground._draw_bogs(ground.view.sim(), self)
		ground._draw_shadows(ground.view.sim(), self)


func _draw() -> void:
	if view == null or view.sim() == null:
		return
	var sim := view.sim()
	_draw_trails(sim)
	_draw_zones(sim)
	_draw_mouth(sim)
	_draw_traps(sim)
	_draw_shards(sim)
	_draw_finds(sim)
	_draw_wards(sim)
	_draw_burrows(sim)
	_draw_items(sim)
	_draw_snares(sim)
	if not telegraphs_above:
		draw_telegraphs(self)
	_draw_orb_shadows(sim)


## The Sump's bog (Floor 2, Hazards): murky water over its tiles, slow to wade and half a roll.
func _draw_bogs(sim: Sim, ci: CanvasItem) -> void:
	for b: Array in sim.layout.get("bogs", []):
		var r := Rect2(float(int(b[0]) * Grid.TILE), float(int(b[1]) * Grid.TILE), float(int(b[2]) * Grid.TILE), float(int(b[3]) * Grid.TILE))
		ci.draw_rect(r, Color(Pal.PINE, 0.55))
		ci.draw_rect(r, Color(Pal.GOBLIN, 0.5), false, 1.0)
		var step := 11
		for y in range(int(r.position.y) + 5, int(r.end.y) - 2, step):
			for x in range(int(r.position.x) + 4 + (y / step % 2) * 5, int(r.end.x) - 2, step):
				ci.draw_rect(Rect2(x, y, 2, 1), Color(Pal.VENOM, 0.35))


## The haul's noonshards lying where they fell (T-055), until a delver takes them.
func _draw_shards(sim: Sim) -> void:
	var tex := UiKit.tex("icons/noonshard")
	if tex == null:
		return
	for sh in sim.shards:
		var at := Vector2(Fx.to_float(sh.x), Fx.to_float(sh.y))
		if not _seen(at):
			continue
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
		if not _seen(at):
			continue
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
		if not _seen(at):
			continue
		for k in 3:
			var t := fposmod(view.clock * 1.2 + float(k) / 3.0, 1.0)
			_ellipse(at, 4.0 + 12.0 * t, Color(Pal.TAN, 0.45 * (1.0 - t)))


## The finds of a Bell floor (T-085, T-086): every shut chest (Sim.chest_view, the first frame of
## the opening strip), a cursed one breathing soul violet, a Mimic's lid lifting a pixel every 90
## ticks (a hidden Mimic stands where its chest is); the remains of the fallen (Sim.remains_view,
## the marker strip); and the hold bars of a chest being opened and of remains being taken.
const CHEST_KEY := "fx/world_chest_open"
const REMAINS_KEY := "fx/world_remains_marker"
const MIMIC_TELL_EVERY := 90
const LID_SEAM := 27.0           # the row of the chest strip's first frame where the lid meets the box


func _draw_finds(sim: Sim) -> void:
	var mimics := {}
	for m in sim.monsters:
		if m.kind == "mimic" and m.hidden and m.alive():
			mimics[Vector2i(m.x >> 16, m.y >> 16)] = true
	var chest_tex := SpriteBank.texture(CHEST_KEY)
	for c: Dictionary in sim.chest_view():
		var at := Vector2(float(int(c["x"])), float(int(c["y"])))
		if not _seen(at):
			continue
		var lit := _body_modulate(at)
		_ellipse(at, 8.0, Pal.SHADOW)
		if bool(c.get("cursed", false)):
			var breathe := 0.25 + 0.15 * sin(view.clock * 2.0 + float(int(c["id"])))
			_ellipse(at, 13.0, Color(Pal.SOUL_LIGHT, breathe))
		if chest_tex == null:
			draw_rect(Rect2(at - Vector2(7, 10), Vector2(14, 10)), Pal.TAN)
			continue
		var size := Vector2(SpriteBank.frame_size(CHEST_KEY))
		var top := at - SpriteBank.pivot(CHEST_KEY)
		var region := SpriteBank.region(CHEST_KEY, 0, 0)
		if mimics.has(Vector2i(int(c["x"]), int(c["y"]))) and (view.sim().tick % MIMIC_TELL_EVERY) < 6:
			# The Mimic's tell: its lid lifts one pixel off the box for a moment.
			var seam := LID_SEAM
			draw_texture_rect_region(chest_tex, Rect2(top + Vector2(0, seam), Vector2(size.x, size.y - seam)),
					Rect2(region.position + Vector2(0, seam), Vector2(region.size.x, region.size.y - seam)), lit)
			draw_texture_rect_region(chest_tex, Rect2(top - Vector2(0, 1), Vector2(size.x, seam)),
					Rect2(region.position, Vector2(region.size.x, seam)), lit)
		else:
			draw_texture_rect_region(chest_tex, Rect2(top, size), region, lit)
	var marker_tex := SpriteBank.texture(REMAINS_KEY)
	for r: Dictionary in sim.remains_view():
		var at := Vector2(float(int(r["x"])), float(int(r["y"])))
		if not _seen(at):
			continue
		_ellipse(at, 7.0, Color(Pal.IRON, 0.5))
		if marker_tex != null:
			var size := Vector2(SpriteBank.frame_size(REMAINS_KEY))
			draw_texture_rect_region(marker_tex, Rect2(at - SpriteBank.pivot(REMAINS_KEY), size),
					SpriteBank.region(REMAINS_KEY, 0, SpriteBank.loop_frame(REMAINS_KEY, view.clock + float(int(r["id"])) * 0.2)), _body_modulate(at))
		var slot := int(r.get("slot", -1))
		if slot >= 0 and slot < sim.delvers.size():
			WorldView.outlined_text(self, WorldView.small_font(), sim.delvers[slot].name, at + Vector2(0, 9), Pal.IRON, true)
	# The holds under way: a chest's opening (its open ticks) and a take from remains (60 ticks).
	var open_ticks := float(int((Content.floor_by_number(sim.floor).get("chest", {}) as Dictionary).get("open_ticks", 30))) if sim.floor > 0 else 30.0
	for d in sim.delvers:
		if not d.alive():
			continue
		var me := view.entity_pos(d.slot)
		if d.open_chest >= 0 and d.open_ticks > 0:
			_hold_bar(me + Vector2(-10, -40), float(d.open_ticks) / open_ticks, Pal.LANTERN)
		if d.take_ticks > 0:
			_hold_bar(me + Vector2(-10, -40), float(d.take_ticks) / float(Remains.TAKE_TICKS), Pal.RIME)


func _hold_bar(at: Vector2, fraction: float, colour: Color) -> void:
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(22, 4)), Pal.INK)
	draw_rect(Rect2(at, Vector2(20.0 * clampf(fraction, 0.0, 1.0), 2)), colour)


## Every telegraph and its resolve flash on a canvas item: here, or above the dark mask on a dark
## floor (T-107: the mask never hides a danger the sim shows the player).
func draw_telegraphs(ci: CanvasItem) -> void:
	_ci = ci
	for t: Dictionary in view.sim().telegraphs:
		_draw_telegraph(t)
	_draw_ghosts()
	_ci = self


func _draw_shadows(sim: Sim, ci: CanvasItem) -> void:
	for d in sim.delvers:
		var actor := view.actor(d.slot)
		var fade := 1.0 if actor == null else actor.fade
		_ellipse(view.entity_pos(d.slot), 8.0, Color(Pal.SHADOW, Pal.SHADOW.a * fade), ci)
	for m in sim.monsters:
		var actor := view.actor(m.id)
		if actor == null or actor.fade <= 0.0 or not view.in_view(view.entity_pos(m.id)):
			continue
		var rx := 7.0
		if not actor.prefix.is_empty():
			rx = maxf(6.0, float(SpriteBank.frame_size(actor.prefix + "_idle").x) * 0.3)
		_ellipse(view.entity_pos(m.id), rx, Color(Pal.SHADOW, Pal.SHADOW.a * actor.fade), ci)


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
		if not _seen(at + Vector2(8, 8)):
			continue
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
		if t.state != Trap.CLICKED and not _seen(at):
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


func _ellipse(at: Vector2, rx: float, colour: Color, ci: CanvasItem = null) -> void:
	var c: CanvasItem = self if ci == null else ci
	c.draw_set_transform(at.round() + Vector2(0, -1), 0.0, Vector2(1.0, 0.4))
	c.draw_circle(Vector2.ZERO, rx, colour)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## False where the rule's dark hides a point (DarkLayer.seen): what the dark holds is not drawn.
func _seen(at: Vector2) -> bool:
	return view.dark == null or view.dark.seen(at) >= 0.5


## A find on the floor in the mood's dark: lit like a body, a little darker than full, always readable.
func _body_modulate(at: Vector2) -> Color:
	if view.dark == null or not view.dark.active():
		return Color.WHITE
	return DarkLayer.as_modulate(view.dark.body_shade(at))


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
		if not ours and s.armed() and not _seen(at):
			continue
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
		if not it.on_ground or it.held or it.place != sim.rift_now:
			continue
		var at := Vector2(Fx.to_float(it.x), Fx.to_float(it.y)).round()
		if not _seen(at):
			continue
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
