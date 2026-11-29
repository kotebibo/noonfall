class_name OverLayer
extends Node2D
## Drawn above the actors: health bars, the party's slot markers, a monster's alert mark and
## stagger, status effects, Bloodscent, the orb and snare hints for the local delver, the
## character-moment toasts, the spoils window, the screen-edge flash of a lethal warning, and an
## arrow at the screen's edge for each ally off screen (T-073), in its slot colour and marker, and
## for an open rift's mouth within its sensing radius (T-076); a local Mender's Mend target (T-075)
## and the hold ring of an orb being absorbed (CR-010).

const MOUTH_SENSE_PX := 480.0     # the mouth shows at the edge of sight from this far
const ABSORB_SECONDS := 20.0 / 30.0

const TOAST_SECONDS := 1.8
const EDGE_FLASH_SECONDS := 0.6
const HINT_PX := 40.0

var view: WorldView = null
var toasts: Array[Dictionary] = []   # {kind, slot, text, sub, t0}
var edge_flash_t0: float = -10.0
var _font: Font = null
var _font_big: Font = null


func _ready() -> void:
	_font = WorldView.small_font()
	_font_big = WorldView.big_font()


## Toasts of one delver queue: each shows alone for TOAST_SECONDS, never stacked on another.
func toast(kind: String, slot: int, text: String, sub: String = "") -> void:
	var start := view.clock
	for t in toasts:
		if int(t["slot"]) == slot:
			start = maxf(start, float(t["t0"]) + TOAST_SECONDS)
	toasts.append({"kind": kind, "slot": slot, "text": text, "sub": sub, "t0": start})


func _draw() -> void:
	if view == null or view.sim() == null:
		return
	var sim := view.sim()
	for m in sim.monsters:
		if view.in_view(view.entity_pos(m.id)):
			_draw_monster_marks(m)
	for d in sim.delvers:
		_draw_delver_marks(d)
	_draw_braziers(sim)
	_draw_bloodscent(sim)
	_draw_hints(sim)
	_draw_toasts()
	_draw_spoils(sim)
	_draw_ally_arrows(sim)
	_draw_mouth_arrow(sim)
	_draw_mend_target(sim)
	_draw_absorbing()
	_draw_edge_flash()


func _top(id: int, fallback: float) -> float:
	var actor := view.actor(id)
	if actor == null or actor.prefix.is_empty():
		return fallback
	var key := actor.strip if not actor.strip.is_empty() else actor.prefix + "_idle"
	return -SpriteBank.pivot(key).y + 2.0


func _draw_monster_marks(m: Monster) -> void:
	if not m.alive():
		return
	var at := view.entity_pos(m.id).round()
	var top := _top(m.id, -30.0)
	if m.hp < m.max_hp or m.boss():
		var w := 24.0 if not m.boss() else 40.0
		_bar(at + Vector2(-w / 2.0, top - 4.0), w, float(m.hp) / float(maxi(1, m.max_hp)), Pal.EMBER)
	if m.state == Monster.ST_ALERT:
		# The 12-tick alert mark.
		var bounce := -2.0 * absf(sin(view.clock * 12.0))
		WorldView.outlined_text(self, _font_big, "!", at + Vector2(0, top - 8.0 + bounce), Pal.WHITE, true)
	elif m.state == Monster.ST_STAGGER:
		for k in 3:
			var a := view.clock * 6.0 + TAU * float(k) / 3.0
			draw_rect(Rect2(at + Vector2(cos(a) * 7.0, top - 4.0 + sin(a) * 2.5) - Vector2(1, 1), Vector2(2, 2)), Pal.LANTERN)


func _draw_delver_marks(d: Delver) -> void:
	var at := view.entity_pos(d.slot).round()
	var colour := Pal.SLOT_COLOURS[d.slot % Pal.SLOT_COLOURS.size()]
	if not d.alive():
		return
	var top := -30.0
	_marker(at + Vector2(0, top - 4.0), Pal.SLOT_MARKERS[d.slot % Pal.SLOT_MARKERS.size()], colour)
	if d.slot != view.local_slot():
		_bar(at + Vector2(-9, top + 1.0), 18.0, float(d.hp) / float(maxi(1, d.max_hp)), Pal.VENOM)
	if d.winded:
		WorldView.outlined_text(self, _font, "winded", at + Vector2(0, 6), Pal.IRON, true)


## A brazier being lit fills a bar over it (channel_ticks of 24); a burning one shows how long
## it has left, and the local delver near an unlit one is told how to light it. (Status
## overlays are effects now: FxLayer plays them from the status events.)
func _draw_braziers(sim: Sim) -> void:
	var slot := view.local_slot()
	var me := view.entity_pos(slot) if slot >= 0 and slot < sim.delvers.size() else Vector2(-9999, -9999)
	var burn_total := float(maxi(1, int((sim.rift.get("braziers", {}) as Dictionary).get("burn", 1800))))
	for z in sim.braziers:
		var at := WorldView.brazier_pos(z)
		if z.channel_slot >= 0 and z.channel_ticks > 0:
			_bar(at + Vector2(-10, -30), 20.0, float(z.channel_ticks) / 24.0, Pal.LANTERN)
		elif z.lit() and z.ticks_left > 0:
			_bar(at + Vector2(-8, -28), 16.0, float(z.ticks_left) / burn_total, Pal.FLAME)
		elif z.state == Brazier.UNLIT and at.distance_to(me) <= 40.0:
			WorldView.outlined_text(self, _font, "Hold %s to light" % _interact(), at + Vector2(0, 10), Pal.LANTERN, true)


## Razorhound essence: the wounded monsters this delver can smell, marked in Ember.
func _draw_bloodscent(sim: Sim) -> void:
	var slot := view.local_slot()
	if slot < 0 or slot >= sim.delvers.size():
		return
	for m in sim.bloodscent_for(slot):
		var at := view.entity_pos(m.id).round() + Vector2(0, -4)
		var r := 10.0 + 2.0 * sin(view.clock * 4.0)
		draw_arc(at, r, 0.0, TAU, 20, Color(Pal.EMBER, 0.7), 1.0)


## Near an orb: which slot it would fill, or that there is none. Near a goblin's snare: how
## to disarm it.
func _draw_hints(sim: Sim) -> void:
	var slot := view.local_slot()
	if slot < 0 or slot >= sim.delvers.size():
		return
	var d := sim.delvers[slot]
	if not d.alive():
		return
	var me := view.entity_pos(slot)
	for o in sim.orbs_for(slot):
		var at := Vector2(Fx.to_float(o.x), Fx.to_float(o.y))
		if at.distance_to(me) > HINT_PX:
			continue
		var essence_name := String(Content.essence(o.essence).get("name", o.essence))
		var free := sim.free_slot(d)
		var line := "No free slot" if free < 0 else "Touch to absorb: slot %d" % (free + 1)
		WorldView.outlined_text(self, _font, essence_name, at + Vector2(0, 12), Pal.essence(o.colour, view.clock), true)
		WorldView.outlined_text(self, _font, line, at + Vector2(0, 19), Pal.IRON if free < 0 else Pal.RIME, true)
	for s in sim.snares:
		if s.owner_slot >= 0:
			continue
		var at := Vector2(Fx.to_float(s.x), Fx.to_float(s.y))
		if at.distance_to(me) <= float(Snare.BESIDE_PX) + 8.0:
			WorldView.outlined_text(self, _font, "Hold %s to disarm" % _interact(), at + Vector2(0, 16), Pal.LANTERN, true)
	# A seen trap that can be disarmed (T-051): its name and the hold, within reach.
	if sim.rift_now == 0:
		for t in sim.traps:
			if not t.seen or t.state != Trap.ARMED:
				continue
			var at := Vector2(Fx.to_float(t.x()), Fx.to_float(t.y()))
			if at.distance_to(me) > float(Trap.BESIDE_PX) + 8.0:
				continue
			var trap_name := String(t.def.get("name", t.kind))
			WorldView.outlined_text(self, _font, trap_name, at + Vector2(0, 14), Pal.SIGNAL, true)
			if int(t.def.get("disarm", 0)) > 0:
				WorldView.outlined_text(self, _font, "Hold %s to disarm" % _interact(), at + Vector2(0, 21), Pal.LANTERN, true)
	# Bell floor finds within reach (T-085, T-086): a shut chest, the fallen's remains, the rift's mouth.
	if sim.rift_now == 0 and sim.bell_descent():
		for c: Dictionary in sim.chest_view():
			var at := Vector2(float(int(c["x"])), float(int(c["y"])))
			if at.distance_to(me) <= 34.0:
				var words := "Cursed chest: hold %s" % _interact() if bool(c.get("cursed", false)) else "Hold %s to open" % _interact()
				WorldView.outlined_text(self, _font, words, at + Vector2(0, 10), Pal.SOUL_LIGHT if bool(c.get("cursed", false)) else Pal.LANTERN, true)
		if sim.mouth_open and not sim.opening.is_empty() and sim.rift_runs.is_empty():
			var at := Vector2(float(sim.opening.get("x", 0)), float(sim.opening.get("y", 0)))
			if at.distance_to(me) <= 48.0:
				WorldView.outlined_text(self, _font, "Hold %s: the party goes in" % _interact(), at + Vector2(0, 22), Pal.SOUL_LIGHT, true)
	for r: Dictionary in sim.remains_view():
		var at := Vector2(float(int(r["x"])), float(int(r["y"])))
		if int(r.get("slot", -1)) != slot and at.distance_to(me) <= 34.0:
			WorldView.outlined_text(self, _font, "Hold %s to take" % _interact(), at + Vector2(0, 17), Pal.RIME, true)


## The character moments: the first kill, the level, the absorbed essence. Drawn over the
## delver they belong to; the HUD may show its own and switch these off (WorldView.world_toasts).
func _draw_toasts() -> void:
	var keep: Array[Dictionary] = []
	for t in toasts:
		var age := view.clock - float(t["t0"])
		if age > TOAST_SECONDS:
			continue
		keep.append(t)
		if not view.world_toasts or age < 0.0:
			continue
		var slot := int(t["slot"])
		var rise := minf(1.0, age / 0.2)
		var a := clampf((TOAST_SECONDS - age) / 0.4, 0.0, 1.0)
		var at := view.entity_pos(slot).round() + Vector2(0, -50.0 - 4.0 * rise)
		if String(t["kind"]) == "first_kill":
			var tex := SpriteBank.texture("ui/hud_first_kill")
			if tex != null:
				var size := tex.get_size()
				draw_texture(tex, (at - Vector2(size.x / 2.0, size.y / 2.0)).round(), Color(1, 1, 1, a))
				WorldView.outlined_text(self, _font, String(t["sub"]), at + Vector2(0, size.y / 2.0 + 6.0), Color(Pal.RIME, a), true)
				continue
		var colour := Pal.LANTERN if String(t["kind"]) == "level" else Pal.SOUL_LIGHT
		WorldView.outlined_text(self, _font_big, String(t["text"]), at, Color(colour, a), true)
		if not String(t["sub"]).is_empty():
			WorldView.outlined_text(self, _font, String(t["sub"]), at + Vector2(0, 8), Color(Pal.RIME, a), true)
	toasts = keep


## The spoils window of a sealed rift: its banner and the time left to take what fell.
func _draw_spoils(sim: Sim) -> void:
	if sim.spoils_end == 0 or not view.world_toasts:
		return
	var left := maxf(0.0, float(sim.spoils_end - sim.tick) - view.alpha)
	paint_spoils(self, Vector2(float(sim.arena_w) / 2.0, 22.0), left)


## The spoils banner, a bar that empties over the window, and the seconds left.
static func paint_spoils(ci: CanvasItem, centre: Vector2, ticks_left: float) -> void:
	var tex := SpriteBank.texture("ui/end_spoils")
	if tex != null:
		ci.draw_texture(tex, (centre - tex.get_size() / 2.0).round())
	var w := 120.0
	var at := centre + Vector2(-w / 2.0, 18.0)
	ci.draw_rect(Rect2(at - Vector2(1, 1), Vector2(w + 2, 4)), Pal.INK)
	ci.draw_rect(Rect2(at, Vector2(w * clampf(ticks_left / float(Sim.SPOILS_TICKS), 0.0, 1.0), 2)), Pal.LANTERN)
	WorldView.outlined_text(ci, WorldView.small_font(), "%d s to take what fell" % ceili(ticks_left / 30.0),
			centre + Vector2(0, 30), Pal.RIME, true)


## A lethal warning flashes the screen's edges (Telegraphs and Fairness).
func _draw_edge_flash() -> void:
	var age := view.clock - edge_flash_t0
	if age > EDGE_FLASH_SECONDS:
		return
	var a := (1.0 - age / EDGE_FLASH_SECONDS) * (0.6 + 0.4 * sin(age * TAU * 5.0))
	var screen := get_viewport_rect()
	var inv := get_global_transform_with_canvas().affine_inverse()
	var top_left := inv * screen.position
	var size := screen.size
	var c := Color(Pal.SIGNAL, a)
	draw_rect(Rect2(top_left, Vector2(size.x, 4)), c)
	draw_rect(Rect2(top_left + Vector2(0, size.y - 4), Vector2(size.x, 4)), c)
	draw_rect(Rect2(top_left, Vector2(4, size.y)), c)
	draw_rect(Rect2(top_left + Vector2(size.x - 4, 0), Vector2(4, size.y)), c)


## Allies outside the view: an arrow on the screen's edge pointing at each, with its marker.
func _draw_ally_arrows(sim: Sim) -> void:
	var screen := get_viewport_rect()
	var inv := get_global_transform_with_canvas().affine_inverse()
	var view_rect := Rect2(inv * screen.position, screen.size)
	var inner := view_rect.grow(-12.0)
	var centre := view_rect.get_center()
	for d in sim.delvers:
		if d.slot == view.local_slot() or not d.alive():
			continue
		var at := view.entity_pos(d.slot)
		if view_rect.grow(-4.0).has_point(at):
			continue
		var dir := (at - centre).normalized()
		if dir == Vector2.ZERO:
			continue
		# Where the line from the centre to the ally leaves the inner rectangle.
		var tx := (inner.size.x / 2.0) / maxf(0.001, absf(dir.x))
		var ty := (inner.size.y / 2.0) / maxf(0.001, absf(dir.y))
		var tip := centre + dir * minf(tx, ty)
		var colour := Pal.SLOT_COLOURS[d.slot % Pal.SLOT_COLOURS.size()]
		var side := dir.orthogonal()
		var head := PackedVector2Array([tip + dir * 5.0, tip - dir * 3.0 + side * 4.0, tip - dir * 3.0 - side * 4.0])
		var outline := head.duplicate()
		outline.append(head[0])
		draw_colored_polygon(head, colour)
		draw_polyline(outline, Pal.INK, 1.0)
		_marker(tip - dir * 9.0, Pal.SLOT_MARKERS[d.slot % Pal.SLOT_MARKERS.size()], colour)


## An open rift's mouth off screen but within its sensing radius: a soul-violet arrow at the edge.
func _draw_mouth_arrow(sim: Sim) -> void:
	if not sim.mouth_open or sim.opening.is_empty() or sim.rift_now != 0:
		return
	var at := Vector2(float(sim.opening.get("x", 0)), float(sim.opening.get("y", 0)))
	var me := view.entity_pos(view.local_slot())
	if me.distance_to(at) > MOUTH_SENSE_PX:
		return
	var screen := get_viewport_rect()
	var inv := get_global_transform_with_canvas().affine_inverse()
	var view_rect := Rect2(inv * screen.position, screen.size)
	if view_rect.grow(-4.0).has_point(at):
		return
	var centre := view_rect.get_center()
	var dir := (at - centre).normalized()
	var inner := view_rect.grow(-14.0)
	var t := minf((inner.size.x / 2.0) / maxf(0.001, absf(dir.x)), (inner.size.y / 2.0) / maxf(0.001, absf(dir.y)))
	var tip := centre + dir * t
	var side := dir.orthogonal()
	var head := PackedVector2Array([tip + dir * 6.0, tip - dir * 4.0 + side * 5.0, tip - dir * 4.0 - side * 5.0])
	draw_colored_polygon(head, Pal.SOUL_LIGHT)
	var outline := head.duplicate()
	outline.append(head[0])
	draw_polyline(outline, Pal.INK, 1.0)
	WorldView.outlined_text(self, _font, "RIFT", tip - dir * 14.0 + Vector2(0, 3), Pal.SOUL_LIGHT, true)


## A local Mender's Mend target, mirrored from the sim's rule for the eye only (a living ally other
## than the healer within the active's range, the one nearest the aim): a green ring under it,
## dim while Mend is cooling down or the soul power is short. The heal event is what happened.
func _draw_mend_target(sim: Sim) -> void:
	var slot := view.local_slot()
	if slot < 0 or slot >= sim.delvers.size():
		return
	var d := sim.delvers[slot]
	if not d.alive() or String(d.active.get("kind", "")) != "heal":
		return
	var r := float(int(d.active.get("range", 64)))
	var me := view.entity_pos(slot)
	var aim := WorldView.aim_radians(d.aim)
	var best := -1
	var best_diff := 0.0
	for o in sim.delvers:
		if o.slot == slot or not o.alive():
			continue
		var to := view.entity_pos(o.slot) - me
		if to.length_squared() > r * r:
			continue
		var diff := absf(angle_difference(aim, to.angle()))
		if best < 0 or diff < best_diff:
			best = o.slot
			best_diff = diff
	if best < 0:
		return
	var ready := d.active_cd <= 0 and d.soul >= int(d.active.get("cost", 0))
	var at := view.entity_pos(best)
	var c := Color(Pal.VENOM, 0.9 if ready else 0.35)
	draw_arc(at + Vector2(0, -1), 9.0, 0.0, TAU, 24, c, 1.5)
	draw_rect(Rect2(at + Vector2(-1, -16), Vector2(3, 7)), c)
	draw_rect(Rect2(at + Vector2(-3, -14), Vector2(7, 3)), c)


## CR-010: an orb being absorbed fills a ring round the delver over its 20-tick hold.
func _draw_absorbing() -> void:
	for slot: int in view.absorbing:
		var info: Dictionary = view.absorbing[slot]
		var f := clampf((view.clock - float(info.get("t0", view.clock))) / ABSORB_SECONDS, 0.0, 1.0)
		var at := view.entity_pos(slot) + Vector2(0, -12)
		draw_arc(at, 12.0, 0.0, TAU, 24, Color(Pal.INK, 0.6), 3.0)
		draw_arc(at, 12.0, -PI / 2.0, -PI / 2.0 + TAU * f, 24, Pal.SOUL_LIGHT, 2.0)


## The key that interacts, as bound now ("F" unless rebound).
static func _interact() -> String:
	return InputCapture.key_name("interact")


func _bar(at: Vector2, width: float, fraction: float, colour: Color) -> void:
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(width + 2, 4)), Pal.INK)
	draw_rect(Rect2(at, Vector2(width * clampf(fraction, 0.0, 1.0), 2)), colour)


## The party's head markers: blue circle, orange triangle, green square, pink diamond, yellow star.
func _marker(at: Vector2, shape: String, colour: Color) -> void:
	var pts := PackedVector2Array()
	match shape:
		"circle":
			draw_circle(at, 3.5, Pal.INK)
			draw_circle(at, 2.5, colour)
			return
		"triangle":
			pts = PackedVector2Array([at + Vector2(0, -3), at + Vector2(3, 2), at + Vector2(-3, 2)])
		"square":
			draw_rect(Rect2(at - Vector2(3.5, 3.5), Vector2(7, 7)), Pal.INK)
			draw_rect(Rect2(at - Vector2(2.5, 2.5), Vector2(5, 5)), colour)
			return
		"diamond":
			pts = PackedVector2Array([at + Vector2(0, -3.5), at + Vector2(3.5, 0), at + Vector2(0, 3.5), at + Vector2(-3.5, 0)])
		_:
			for k in 10:
				var r := 4.0 if k % 2 == 0 else 1.8
				pts.append(at + Vector2.from_angle(-PI / 2.0 + TAU * float(k) / 10.0) * r)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_colored_polygon(pts, colour)
	draw_polyline(closed, Pal.INK, 1.0)
