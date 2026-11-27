class_name TelegraphPainter
## Draws a telegraph from the sim's own geometry (Telegraphs and Fairness): the marker is the
## hitbox, so every shape is exactly the area the simulation tests (centre-point test). The
## shape fills from its origin and is full on the tick the hit lands. Colour carries the
## element, outline carries the answer (solid: roll through; hatched with a double outline:
## a lingering field, walk out), and the edge carries the class:
##   light 1 px, heavy 2 px, crushing a pulsing 3 px, lethal a pulsing 3 px with a skull pip.
## Fills are at least 40% opaque with a light edge, for the projector.

const BASE_ALPHA := 0.2
const FILL_ALPHA := 0.45
const SEGMENTS := 24
const PROJECTILE_LANE := 12     # a shot hits a delver whose centre comes within 6 px


## shape: cone | line | circle | ring | projectile | snare. origin in pixels, aim in angle
## units. dims: range, arc (half-angle in units), length, width, radius, ahead, inner.
## fill 0..1. ghost > 0 draws the resolved shape as a white flash fading out.
static func paint(ci: CanvasItem, shape: String, origin: Vector2, aim: int, dims: Dictionary, fill: float,
		colour: Color, hit_class: String, field: bool, clock: float, ghost: float = 0.0) -> void:
	if shape == "ring" and float(dims.get("inner", 0)) > 0.0:
		_paint_ring(ci, origin + _dir(aim) * float(dims.get("ahead", 0)), float(dims.get("inner", 0)),
				float(dims.get("radius", 32)), fill, colour, hit_class, field, clock, ghost)
		return
	var outline := _outline(shape, origin, aim, dims)
	if outline.size() < 3:
		return
	if ghost > 0.0:
		ci.draw_colored_polygon(outline, Color(1, 1, 1, 0.55 * ghost))
		ci.draw_polyline(_closed(outline), Color(1, 1, 1, ghost), 2.0)
		return
	var f := clampf(fill, 0.0, 1.0)
	ci.draw_colored_polygon(outline, Color(colour, BASE_ALPHA))
	# Below a few per cent the filled part is too thin to triangulate, and too thin to see.
	var filled := _filled(shape, origin, aim, dims, f) if f >= 0.05 else PackedVector2Array()
	if filled.size() >= 3:
		ci.draw_colored_polygon(filled, Color(colour, FILL_ALPHA))
	if field:
		_hatch(ci, shape, origin, aim, dims, Color(colour.lerp(Color.WHITE, 0.3), 0.55))
	var edge := colour.lerp(Color.WHITE, 0.45)
	var width := 1.0
	match hit_class:
		"heavy":
			width = 2.0
		"crushing", "lethal":
			width = 3.0
			edge.a = 0.65 + 0.35 * sin(clock * TAU * 3.0)
	ci.draw_polyline(_closed(outline), edge, width)
	if field:
		var inner := _outline(shape, origin, aim, _shrunk(shape, dims, 3.0))
		if inner.size() >= 3:
			ci.draw_polyline(_closed(inner), edge, 1.0)
	if hit_class == "lethal":
		skull(ci, _centre(shape, origin, aim, dims))


## A hall-wide attack (Hoarfang's Winter Howl): the whole hall is struck except the lee of each
## standing pillar as seen from the warden, the only safe ground. The struck part fills with
## the warning; the lee is left clear and edged in Lantern, the colour of safety. `ghost` > 0
## draws the struck part as the resolve flash.
static func paint_hall(ci: CanvasItem, hall: Rect2, origin: Vector2, blockers: Array[Rect2], fill: float,
		colour: Color, hit_class: String, clock: float, ghost: float = 0.0) -> void:
	if hall.size.x <= 0.0 or hall.size.y <= 0.0:
		return
	var struck: Array[PackedVector2Array] = [_rect_poly(hall)]
	var lees: Array[PackedVector2Array] = []
	for b in blockers:
		var lee := _lee(origin, b)
		for part in Geometry2D.intersect_polygons(lee, _rect_poly(hall)):
			lees.append(part)
		var next: Array[PackedVector2Array] = []
		for poly in struck:
			for part in Geometry2D.clip_polygons(poly, lee):
				if not Geometry2D.is_polygon_clockwise(part):
					next.append(part)
		struck = next
	var f := clampf(fill, 0.0, 1.0)
	if ghost > 0.0:
		for poly in struck:
			ci.draw_colored_polygon(poly, Color(1, 1, 1, 0.4 * ghost))
		ci.draw_rect(hall, Color(1, 1, 1, ghost), false, 2.0)
		return
	var edge := colour.lerp(Color.WHITE, 0.45)
	var width := 1.0
	match hit_class:
		"heavy":
			width = 2.0
		"crushing", "lethal":
			width = 3.0
			edge.a = 0.65 + 0.35 * sin(clock * TAU * 3.0)
	for poly in struck:
		ci.draw_colored_polygon(poly, Color(colour, BASE_ALPHA + (FILL_ALPHA - BASE_ALPHA) * f))
	ci.draw_rect(hall, edge, false, width)
	var safe := Color(Pal.LANTERN, 0.5 + 0.3 * sin(clock * TAU * 2.0))
	for poly in lees:
		ci.draw_colored_polygon(poly, Color(Pal.LANTERN, 0.1))
		ci.draw_polyline(_closed(poly), safe, 1.0)
	# A ring sweeping out from the warden as the warning fills.
	var reach := maxf(hall.size.x, hall.size.y) * f
	ci.draw_arc(origin, maxf(1.0, reach), 0.0, TAU, SEGMENTS * 3, Color(edge, 0.5 * edge.a), 1.0)
	if hit_class == "lethal":
		skull(ci, origin + Vector2(0, -24))


## The shadow a rectangle casts away from a point: the quad from its two outermost corners
## (as seen from the point) out to far beyond any hall.
static func _lee(origin: Vector2, b: Rect2) -> PackedVector2Array:
	var corners: Array[Vector2] = [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]
	var mid := (b.get_center() - origin).angle()
	var lo := corners[0]
	var hi := corners[0]
	var lo_a := INF
	var hi_a := -INF
	for c in corners:
		var a := wrapf((c - origin).angle() - mid, -PI, PI)
		if a < lo_a:
			lo_a = a
			lo = c
		if a > hi_a:
			hi_a = a
			hi = c
	var far := 4000.0
	return PackedVector2Array([lo, lo + (lo - origin).normalized() * far, hi + (hi - origin).normalized() * far, hi])


static func _rect_poly(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## A ring (a shockwave: safe inside or beyond) drawn as quads, filling from its inner edge out.
static func _paint_ring(ci: CanvasItem, c: Vector2, inner: float, outer: float, fill: float, colour: Color,
		hit_class: String, field: bool, clock: float, ghost: float) -> void:
	if ghost > 0.0:
		_ring_quads(ci, c, inner, outer, Color(1, 1, 1, 0.55 * ghost))
		ci.draw_arc(c, outer, 0.0, TAU, SEGMENTS * 2, Color(1, 1, 1, ghost), 2.0)
		ci.draw_arc(c, inner, 0.0, TAU, SEGMENTS * 2, Color(1, 1, 1, ghost), 2.0)
		return
	_ring_quads(ci, c, inner, outer, Color(colour, BASE_ALPHA))
	var f := clampf(fill, 0.0, 1.0)
	if f >= 0.05:
		_ring_quads(ci, c, inner, inner + (outer - inner) * f, Color(colour, FILL_ALPHA))
	var edge := colour.lerp(Color.WHITE, 0.45)
	var width := 1.0
	match hit_class:
		"heavy":
			width = 2.0
		"crushing", "lethal":
			width = 3.0
			edge.a = 0.65 + 0.35 * sin(clock * TAU * 3.0)
	ci.draw_arc(c, outer, 0.0, TAU, SEGMENTS * 2, edge, width)
	ci.draw_arc(c, inner, 0.0, TAU, SEGMENTS * 2, edge, width)
	if field:
		ci.draw_arc(c, outer - 3.0, 0.0, TAU, SEGMENTS * 2, edge, 1.0)
	if hit_class == "lethal":
		skull(ci, c + Vector2(0, -(inner + outer) * 0.5))


static func _ring_quads(ci: CanvasItem, c: Vector2, inner: float, outer: float, colour: Color) -> void:
	for k in SEGMENTS:
		var a0 := TAU * float(k) / float(SEGMENTS)
		var a1 := TAU * float(k + 1) / float(SEGMENTS)
		ci.draw_colored_polygon(PackedVector2Array([
			c + Vector2.from_angle(a0) * inner, c + Vector2.from_angle(a0) * outer,
			c + Vector2.from_angle(a1) * outer, c + Vector2.from_angle(a1) * inner]), colour)


## The full shape as a polygon, in pixels.
static func _outline(shape: String, origin: Vector2, aim: int, dims: Dictionary) -> PackedVector2Array:
	var dir := _dir(aim)
	match shape:
		"cone":
			return _cone(origin, aim, int(dims.get("arc", 21)), float(dims.get("range", 20)), 0.0)
		"line":
			return _rect(origin, dir, float(dims.get("length", 40)), float(dims.get("width", 12)))
		"projectile":
			return _rect(origin, dir, float(dims.get("range", 160)), PROJECTILE_LANE)
		"circle", "snare":
			return _circle(origin + dir * float(dims.get("ahead", 0)), float(dims.get("radius", 16)))
		"ring":
			return _ring(origin + dir * float(dims.get("ahead", 0)), float(dims.get("inner", 0)), float(dims.get("radius", 32)))
	return PackedVector2Array()


## The part of the shape filled so far: from the origin outwards (from the inner edge of a ring).
static func _filled(shape: String, origin: Vector2, aim: int, dims: Dictionary, f: float) -> PackedVector2Array:
	if f <= 0.0:
		return PackedVector2Array()
	var dir := _dir(aim)
	match shape:
		"cone":
			return _cone(origin, aim, int(dims.get("arc", 21)), float(dims.get("range", 20)) * f, 0.0)
		"line":
			return _rect(origin, dir, float(dims.get("length", 40)) * f, float(dims.get("width", 12)))
		"projectile":
			return _rect(origin, dir, float(dims.get("range", 160)) * f, PROJECTILE_LANE)
		"circle", "snare":
			return _circle(origin + dir * float(dims.get("ahead", 0)), float(dims.get("radius", 16)) * f)
		"ring":
			var inner := float(dims.get("inner", 0))
			var outer := float(dims.get("radius", 32))
			return _ring(origin + dir * float(dims.get("ahead", 0)), inner, inner + (outer - inner) * f)
	return PackedVector2Array()


static func _shrunk(shape: String, dims: Dictionary, by: float) -> Dictionary:
	var d := dims.duplicate()
	match shape:
		"circle", "snare", "ring":
			d["radius"] = maxf(1.0, float(dims.get("radius", 16)) - by)
			if dims.has("inner"):
				d["inner"] = float(dims.get("inner", 0)) + by
		"line":
			d["width"] = maxf(1.0, float(dims.get("width", 12)) - by * 2.0)
		"cone":
			d["range"] = maxf(1.0, float(dims.get("range", 20)) - by)
	return d


static func _centre(shape: String, origin: Vector2, aim: int, dims: Dictionary) -> Vector2:
	var dir := _dir(aim)
	match shape:
		"cone":
			return origin + dir * float(dims.get("range", 20)) * 0.55
		"line":
			return origin + dir * float(dims.get("length", 40)) * 0.5
		"projectile":
			return origin + dir * float(dims.get("range", 160)) * 0.5
		"circle", "ring", "snare":
			return origin + dir * float(dims.get("ahead", 0))
	return origin


static func _dir(aim: int) -> Vector2:
	return Vector2.from_angle(float(aim & 255) / 256.0 * TAU)


static func _cone(origin: Vector2, aim: int, arc: int, radius: float, _inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if radius <= 0.0:
		return pts
	if arc >= 128:
		return _circle(origin, radius)
	var a := float(aim & 255) / 256.0 * TAU
	var half := float(arc) / 256.0 * TAU
	pts.append(origin)
	var steps := maxi(4, int(SEGMENTS * half / PI) + 2)
	for k in steps + 1:
		pts.append(origin + Vector2.from_angle(a - half + 2.0 * half * float(k) / float(steps)) * radius)
	return pts


static func _rect(origin: Vector2, dir: Vector2, length: float, width: float) -> PackedVector2Array:
	var side := Vector2(-dir.y, dir.x) * width * 0.5
	var tip := origin + dir * length
	return PackedVector2Array([origin + side, tip + side, tip - side, origin - side])


static func _circle(centre: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if radius <= 0.0:
		return pts
	for k in SEGMENTS:
		pts.append(centre + Vector2.from_angle(TAU * float(k) / float(SEGMENTS)) * radius)
	return pts


static func _ring(centre: Vector2, inner: float, outer: float) -> PackedVector2Array:
	if inner <= 0.0:
		return _circle(centre, outer)
	var pts := PackedVector2Array()
	for k in SEGMENTS + 1:
		pts.append(centre + Vector2.from_angle(TAU * float(k) / float(SEGMENTS)) * outer)
	for k in range(SEGMENTS, -1, -1):
		pts.append(centre + Vector2.from_angle(TAU * float(k) / float(SEGMENTS)) * inner)
	return pts


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	if out.size() > 0:
		out.append(out[0])
	return out


## Diagonal hatching for a lingering field, clipped to circles and lines exactly.
static func _hatch(ci: CanvasItem, shape: String, origin: Vector2, aim: int, dims: Dictionary, colour: Color) -> void:
	match shape:
		"circle", "snare", "ring":
			var c := origin + _dir(aim) * float(dims.get("ahead", 0))
			var r := float(dims.get("radius", 16))
			var u := Vector2(1, 1).normalized()
			var v := Vector2(-1, 1).normalized()
			var s := -r
			while s <= r:
				var half := sqrt(maxf(0.0, r * r - s * s))
				ci.draw_line(c + v * s - u * half, c + v * s + u * half, colour, 1.0)
				s += 5.0
		"line", "projectile":
			var dir := _dir(aim)
			var length := float(dims.get("length", dims.get("range", 40)))
			var width := float(dims.get("width", PROJECTILE_LANE))
			var side := Vector2(-dir.y, dir.x)
			var at := 0.0
			while at <= length:
				var a := origin + dir * at - side * width * 0.5
				var b := origin + dir * minf(length, at + width) + side * width * 0.5
				ci.draw_line(a, b, colour, 1.0)
				at += 5.0


## The lethal pip: a 7 x 7 skull in White on Ink.
static func skull(ci: CanvasItem, at: Vector2) -> void:
	var o := (at - Vector2(3.5, 3.5)).round()
	ci.draw_rect(Rect2(o - Vector2(1, 1), Vector2(9, 9)), Pal.INK)
	var rows: Array[String] = [".#####.", "#######", "#..#..#", "#######", ".##.##.", ".#####.", ".#.#.#."]
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			if row[x] == "#":
				ci.draw_rect(Rect2(o + Vector2(x, y), Vector2(1, 1)), Pal.WHITE)
