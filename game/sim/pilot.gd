class_name Pilot
## A scripted player: produces the input record a simple bot would send this tick.
## Used by tests, by the shared vectors, by offline play (bots fill empty slots) and,
## later, as the reference pilots of the Margin Rule test (T-029). It reads only public sim
## state; a path it plans is kept per run and slot and re-planned every 15 ticks.

const REPLAN_EVERY := 15
const DODGE_LEAD := 6            # roll this many ticks before a telegraph lands: immune on ticks 1 to 10

static var _plans: Dictionary = {}   # [run id, slot] -> {"tick", "target", "path"}


## Walk to the nearest living monster (by A* round walls where the line is blocked), face it,
## and attack when in reach; roll sideways out of a telegraph about to land on it.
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
	# A heavy telegraph has it in its shape: hold the next swing, then roll sideways just before
	# it lands (immune on roll ticks 1 to 10). Light hits are taken; stamina is kept for heavies.
	var can_roll := not d.winded and d.stamina() >= Delver.DODGE_COST
	for m in sim.monsters:
		if not can_roll or not m.alive() or m.state != Monster.ST_WINDUP:
			continue
		var atk := m.attack()
		if String(atk.get("hit", "")) != "heavy":
			continue
		var shape := String(atk.get("shape", "cone"))
		if not ((shape == "projectile" and m.target == slot) or Ai.in_shape(m, atk, d.x, d.y)):
			continue
		var left := int(atk.get("windup", 12)) - m.state_ticks
		if left <= DODGE_LEAD and d.state == Delver.ST_IDLE:
			var side := (m.aim + 64) & 0xFF
			return SimInput.pack(Geo.move_for(side), aim, SimInput.DODGE, 0)
		if d.state == Delver.ST_IDLE:
			return SimInput.pack(0, aim, 0, 0)
	var reach: int = int(d.weapon.get("range", 24)) - 4
	var sight := sim.grid.clear_line(d.x, d.y, target.x, target.y)
	if best <= reach * reach and sight:
		return SimInput.pack(0, aim, SimInput.ATTACK, 0)
	var move := Geo.move_for(aim)
	var step := (d.speed << 16) / Fx.TICKS
	var units := SimInput.move_units(move)
	if sight and sim.body_fits(d.x + Fx.mul(Geo.cos_u(units), step), d.y + Fx.mul(Geo.sin_u(units), step), Delver.RADIUS):
		return SimInput.pack(move, aim, 0, 0)
	var key := [sim.get_instance_id(), slot]
	var plan: Dictionary = _plans.get(key, {})
	if plan.is_empty() or int(plan["target"]) != target.id or sim.tick - int(plan["tick"]) >= REPLAN_EVERY:
		plan = {"tick": sim.tick, "target": target.id, "path": sim.grid.find_path(Grid.tile_of(d.x), Grid.tile_of(d.y),
				Grid.tile_of(target.x), Grid.tile_of(target.y))}
		_plans[key] = plan
	var path: Array[int] = plan["path"]
	while not path.is_empty():
		var c := sim.grid.centre(path[0])
		if Geo.dist2_px(d.x, d.y, c[0], c[1]) > 64:
			var heading := Geo.heading(d.x, d.y, c[0], c[1])
			return SimInput.pack(Geo.move_for(heading), heading, 0, 0)
		path.remove_at(0)
	return SimInput.pack(Geo.move_for(aim), aim, 0, 0)


## One row of records for every slot.
static func row(sim: Sim) -> PackedByteArray:
	var out := PackedByteArray()
	for d in sim.delvers:
		out.append_array(record(sim, d.slot))
	return out
