class_name WorldView
extends Node2D
## Draws a run. Placeholder shapes until the art arrives, but the structure is final:
## it reads the Sim through a RunDriver, never writes to it, interpolates between ticks so
## 30 simulation ticks look smooth at any frame rate, and reacts to Sim.events.

const TICK_SECONDS := 1.0 / 30.0
const SLOT_COLOURS: Array[Color] = [
	Color("e8b04a"), Color("5fb0e8"), Color("7bd67b"), Color("d77bd6"), Color("e87b6b"),
]
const FLOOR := Color("1b1e2b")
const GRID := Color("242838")
const WALL := Color("3a4058")
const MONSTER := Color("b5503c")
const TELEGRAPH := Color(1.0, 0.25, 0.2, 0.28)
const TELEGRAPH_EDGE := Color(1.0, 0.35, 0.3, 0.9)

var driver: RunDriver = null
var input: InputCapture = null

var _prev: Dictionary = {}        # entity id -> Vector2 at the previous tick
var _curr: Dictionary = {}        # entity id -> Vector2 at the latest tick
var _since_tick: float = 0.0
var _flash: Dictionary = {}       # entity id -> seconds of hit flash left


func bind(run_driver: RunDriver, input_capture: InputCapture) -> void:
	driver = run_driver
	input = input_capture
	driver.started.connect(_on_started)
	driver.ticked.connect(_on_ticked)


func _on_started(sim: Sim) -> void:
	_prev.clear()
	_curr.clear()
	_snapshot(sim)
	_prev = _curr.duplicate()
	# Centre the arena in the 640x360 view.
	position = Vector2((640 - sim.arena_w) / 2.0, (360 - sim.arena_h) / 2.0)


func _on_ticked(sim: Sim) -> void:
	_prev = _curr.duplicate()
	_snapshot(sim)
	_since_tick = 0.0
	for e: Dictionary in sim.events:
		if e.get("type", "") == "hit":
			_flash[int(e["target"])] = 0.12


func _snapshot(sim: Sim) -> void:
	for d in sim.delvers:
		_curr[d.slot] = Vector2(Fx.to_float(d.x), Fx.to_float(d.y))
	for m in sim.monsters:
		_curr[m.id] = Vector2(Fx.to_float(m.x), Fx.to_float(m.y))


func _process(delta: float) -> void:
	if driver == null or driver.sim == null:
		return
	_since_tick += delta
	for id: int in _flash.keys():
		_flash[id] = float(_flash[id]) - delta
		if float(_flash[id]) <= 0.0:
			_flash.erase(id)
	if input != null:
		input.aim_origin = global_position + _pos(driver.local_slot)
		driver.set_input(input.take_record())
	queue_redraw()


func _pos(id: int) -> Vector2:
	var a: Vector2 = _prev.get(id, _curr.get(id, Vector2.ZERO))
	var b: Vector2 = _curr.get(id, a)
	return a.lerp(b, clampf(_since_tick / TICK_SECONDS, 0.0, 1.0))


func _draw() -> void:
	if driver == null or driver.sim == null:
		return
	var sim := driver.sim
	draw_rect(Rect2(0, 0, sim.arena_w, sim.arena_h), FLOOR)
	for gx in range(0, sim.arena_w + 1, 16):
		draw_line(Vector2(gx, 0), Vector2(gx, sim.arena_h), GRID)
	for gy in range(0, sim.arena_h + 1, 16):
		draw_line(Vector2(0, gy), Vector2(sim.arena_w, gy), GRID)
	draw_rect(Rect2(0, 0, sim.arena_w, sim.arena_h), WALL, false, 2.0)
	for t: Dictionary in sim.telegraphs:
		_draw_telegraph(t, sim)
	for m in sim.monsters:
		if not m.alive():
			continue
		var p := _pos(m.id)
		var size := 20.0 if m.role == "warden" else 12.0
		var colour := Color.WHITE if _flash.has(m.id) else MONSTER
		draw_rect(Rect2(p - Vector2(size, size) / 2.0, Vector2(size, size)), colour)
		_draw_bar(p + Vector2(-12, -size / 2.0 - 6), 24, float(m.hp) / float(m.max_hp), Color("d8563f"))
	for d in sim.delvers:
		var p := _pos(d.slot)
		var colour := SLOT_COLOURS[d.slot % SLOT_COLOURS.size()]
		if not d.alive():
			draw_circle(p, 5.0, Color(colour, 0.25))
			continue
		if _flash.has(d.slot):
			colour = Color.WHITE
		if d.immune():
			colour = Color(colour, 0.5)
		draw_circle(p, 6.0, colour)
		var facing := Vector2.from_angle(d.aim / 256.0 * TAU)
		draw_line(p, p + facing * 11.0, colour, 2.0)
		if d.guarding:
			draw_arc(p, 9.0, facing.angle() - 0.9, facing.angle() + 0.9, 8, Color.WHITE, 2.0)
		if d.state == Delver.ST_WINDUP or d.state == Delver.ST_RECOVER:
			var reach := float(d.weapon.get("range", 24))
			if reach <= 48.0:
				draw_arc(p, reach, facing.angle() - 0.6, facing.angle() + 0.6, 10, Color(colour, 0.6), 1.5)
			else:
				draw_line(p + facing * 12.0, p + facing * reach, Color(colour, 0.35), 1.0)
		_draw_bar(p + Vector2(-10, -14), 20, float(d.hp) / float(d.max_hp), Color("6bd66b"))
		if d.slot == driver.local_slot:
			draw_arc(p, 9.0, 0.0, TAU, 20, Color(1, 1, 1, 0.35), 1.0)


## One telegraph by its shape (C1 telegraphs view): cone (range, arc as a half-angle in angle
## units), line (length, width from x, y along the aim), circle (radius, centred `ahead` px
## along the aim), projectile (range along the aim), snare (a marker), all (the whole arena).
func _draw_telegraph(t: Dictionary, sim: Sim) -> void:
	var centre := Vector2(Fx.to_float(int(t["x"])), Fx.to_float(int(t["y"])))
	var aim := int(t.get("aim", 0)) / 256.0 * TAU
	var fill := float(t.get("elapsed", 0)) / maxf(1.0, float(t.get("total", 1)))
	match String(t.get("shape", "cone")):
		"cone", "arc":
			_draw_arc_telegraph(t)
		"line", "projectile":
			var length := float(t.get("length", t.get("range", 40)))
			var half := float(t.get("width", 6 if String(t.get("shape", "")) == "projectile" else 12)) / 2.0
			var along := Vector2.from_angle(aim)
			var side := along.orthogonal() * half
			draw_colored_polygon(PackedVector2Array([centre + side, centre + along * length + side,
					centre + along * length - side, centre - side]), TELEGRAPH)
			draw_line(centre, centre + along * length * fill, TELEGRAPH_EDGE, 1.5)
		"circle":
			var at := centre + Vector2.from_angle(aim) * float(t.get("ahead", 0))
			var radius := float(t.get("radius", 32))
			draw_circle(at, radius, TELEGRAPH)
			draw_arc(at, radius * fill, 0.0, TAU, 24, TELEGRAPH_EDGE, 1.5)
		"snare":
			draw_circle(centre, 16.0, TELEGRAPH)
		"all":
			draw_rect(Rect2(0, 0, sim.arena_w, sim.arena_h), Color(TELEGRAPH, TELEGRAPH.a * 0.5))
			draw_rect(Rect2(0, 0, sim.arena_w * fill, 4), TELEGRAPH_EDGE)


func _draw_arc_telegraph(t: Dictionary) -> void:
	var centre := Vector2(Fx.to_float(int(t["x"])), Fx.to_float(int(t["y"])))
	var aim := int(t["aim"]) / 256.0 * TAU
	var half := int(t["arc"]) / 256.0 * TAU
	var radius := float(t["range"])
	var points := PackedVector2Array([centre])
	for k in 13:
		points.append(centre + Vector2.from_angle(aim - half + half * 2.0 * k / 12.0) * radius)
	draw_colored_polygon(points, TELEGRAPH)
	# The filling edge shows how close the strike is.
	var fill := float(t["elapsed"]) / maxf(1.0, float(t["total"]))
	draw_arc(centre, radius * fill, aim - half, aim + half, 12, TELEGRAPH_EDGE, 1.5)


func _draw_bar(at: Vector2, width: float, fraction: float, colour: Color) -> void:
	draw_rect(Rect2(at, Vector2(width, 3)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(at, Vector2(width * clampf(fraction, 0.0, 1.0), 3)), colour)
