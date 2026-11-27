class_name Pilot
## A scripted player: produces the input record a simple bot would send this tick.
## Used by tests, by the shared vectors, by offline play (bots fill empty slots) and,
## later, as the reference pilots of the Margin Rule test. It reads only public sim state.


## Walk to the nearest living monster, face it, and attack when in reach.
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


## One row of records for every slot.
static func row(sim: Sim) -> PackedByteArray:
	var out := PackedByteArray()
	for d in sim.delvers:
		out.append_array(record(sim, d.slot))
	return out
