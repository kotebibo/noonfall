class_name Pilot
## A scripted player: produces the input record a simple bot would send this tick.
## Used by tests, by the shared vectors, by offline play (bots fill empty slots) and,
## by pilot_run.gd for the reference pilots of the Margin Rule test (T-029). Reads sim views only.

## Patience sentinel: a pilot that never dodges a telegraph.
const NEVER_DODGES := -1


## Walk to the nearest living monster, face it, and attack when in reach.
## The simple reference pilot used by the golden hash and the determinism test.
static func record(sim: Sim, slot: int) -> PackedByteArray:
	if slot >= sim.delvers.size():
		return SimInput.neutral()
	var d := sim.delvers[slot]
	if not d.alive():
		return SimInput.neutral()
	var target: Monster = null
	var best := 0x7FFFFFFF
	for m in sim.monsters:
		if not m.alive():
			continue
		var d2 := Geo.dist2_px(d.x, d.y, m.x, m.y)
		if d2 < best:
			best = d2
			target = m
	if target == null:
		return SimInput.neutral()
	var aim := Geo.heading(d.x, d.y, target.x, target.y)
	var reach: int = int(d.weapon.get("range", 24)) - 4
	if best > reach * reach:
		return SimInput.pack(Geo.move_for(aim), aim, 0, 0)
	return SimInput.pack(0, aim, SimInput.ATTACK, 0)


## One row of records for every slot, from the simple pilot (used by existing tests).
static func row(sim: Sim) -> PackedByteArray:
	var out := PackedByteArray()
	for d in sim.delvers:
		out.append_array(record(sim, d.slot))
	return out


## The reference pilot for T-029. Reads sim.telegraphs and chooses one C2 record:
##  - if a telegraph will land on this delver and `patience` lets it react, dodge perpendicular;
##  - otherwise approach the nearest living monster and attack when in reach.
## `patience` = how many ticks the pilot will wait before fleeing a telegraph. 0 is flawless
## (dodges as soon as the arc threatens); higher values hold position longer; NEVER_DODGES
## makes the pilot ignore telegraphs entirely (the never-dodges variant used by T-010).
## The cave rooms, braziers, pillars, Winter Howl hide and first-lesson orbs listed in the
## task's goal depend on content that is not yet landed (T-024, T-028, T-009, T-026) and are
## not yet wired here: this build only uses interactions the simulation already exposes.
static func decide(sim: Sim, slot: int, patience: int) -> PackedByteArray:
	if slot >= sim.delvers.size():
		return SimInput.neutral()
	var d := sim.delvers[slot]
	if not d.alive():
		return SimInput.neutral()
	if patience != NEVER_DODGES:
		var threat := _telegraph_threat(sim, d)
		if not threat.is_empty() and d.stamina30 >= Delver.DODGE_COST * 30:
			var remaining: int = int(threat["remaining"])
			var react_window := _react_window(d, patience)
			if remaining <= react_window and d.state == Delver.ST_IDLE:
				var from_aim: int = int(threat["from"])
				var away := (from_aim + 128) & 0xFF
				return SimInput.pack(Geo.move_for(away), away, SimInput.DODGE, 0)
	return record(sim, slot)


# ------------------------------------------------------------------ helpers

## The soonest telegraph that will land on `d`, or {}.
## Returns {"from": aim in units from the monster to the delver, "remaining": ticks until the strike}.
static func _telegraph_threat(sim: Sim, d: Delver) -> Dictionary:
	var best: Dictionary = {}
	var best_remaining := 0x7FFFFFFF
	for t: Dictionary in sim.telegraphs:
		var range_px: int = int(t.get("range", 20)) + Delver.RADIUS
		var arc: int = int(t.get("arc", 40))
		var mx: int = int(t["x"])
		var my: int = int(t["y"])
		var aim: int = int(t["aim"])
		if not Geo.in_arc(mx, my, aim, d.x, d.y, range_px, arc):
			continue
		var remaining: int = int(t["total"]) - int(t["elapsed"])
		if remaining < best_remaining:
			best_remaining = remaining
			best = {"from": Geo.heading(mx, my, d.x, d.y), "remaining": remaining}
	return best


## The window (in ticks before impact) in which a pilot of this `patience` will dodge.
## Flawless (0) uses the full dodge window; higher patience shortens it. Must leave at least
## one tick so the input lands before the strike.
static func _react_window(d: Delver, patience: int) -> int:
	var base := Delver.DODGE_IMMUNE_UNTIL + 2
	var window := base - patience
	return maxi(1, window)
