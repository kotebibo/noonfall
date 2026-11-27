class_name Geo
## Whole-number geometry in angle units (0..255; 0 east, 64 south, 128 west, 192 north).
## Positions are 16.16 fixed-point pixels.


## cos of an angle in units, in 16.16.
static func cos_u(units: int) -> int:
	return SineTable.VALUES[(((units & 0xFF) * 16) + 1024) & 4095]


## sin of an angle in units, in 16.16.
static func sin_u(units: int) -> int:
	return SineTable.VALUES[((units & 0xFF) * 16) & 4095]


## Squared distance between two points, in whole pixels squared (inputs are fixed point).
static func dist2_px(ax: int, ay: int, bx: int, by: int) -> int:
	var dx := (bx - ax) >> 16
	var dy := (by - ay) >> 16
	return dx * dx + dy * dy


## The angle in units that points from (ax, ay) towards (bx, by).
## Found by testing all 256 headings for the largest dot product, so it needs no arctangent.
## Ties resolve to the lowest unit, which keeps it deterministic.
static func heading(ax: int, ay: int, bx: int, by: int) -> int:
	var dx := (bx - ax) >> 8  # keep 8 fractional bits; plenty for a heading
	var dy := (by - ay) >> 8
	if dx == 0 and dy == 0:
		return 0
	var best := 0
	var best_dot := -0x7FFFFFFFFFFFFFFF
	for u in 256:
		var d := dx * cos_u(u) + dy * sin_u(u)
		if d > best_dot:
			best_dot = d
			best = u
	return best


## The smallest difference between two headings, 0..128.
static func angle_diff(a: int, b: int) -> int:
	var d := absi((a & 0xFF) - (b & 0xFF))
	return d if d <= 128 else 256 - d


## The move value (1..16) closest to a heading in units.
static func move_for(units: int) -> int:
	return (((units + 8) & 0xFF) >> 4) + 1


## True when point (bx, by) lies within `range_px` of (ax, ay) and within `arc` units either side of `aim`.
static func in_arc(ax: int, ay: int, aim: int, bx: int, by: int, range_px: int, arc: int) -> bool:
	if dist2_px(ax, ay, bx, by) > range_px * range_px:
		return false
	if arc >= 128:
		return true
	return angle_diff(aim, heading(ax, ay, bx, by)) <= arc
