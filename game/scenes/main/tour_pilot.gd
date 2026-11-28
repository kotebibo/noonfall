class_name TourPilot
## A test pilot for soak runs and screenshots of a Bell floor (main.gd --tour). The reference pilot
## (Pilot.decide) fights; between fights this one walks to what a first-time player should meet:
## the nearest shut chest, the rift's mouth once it stands (and holds Interact there to channel),
## and, once the rift is done (or there is none) and the floor is past `portal_after`, the portal's
## ring. It only makes input records (C2) from the Sim's views and never writes to the Sim.

const FIGHT_PX := 90             # a living monster this close is fought first
const CHEST_PX := 320            # a shut chest this close is opened on the way
const REPLAN_EVERY := 15

## Bell ticks after which the pilot heads for the portal (when no rift is waiting for it).
static var portal_after: int = 9000
## Straight to the mouth or the portal from the start: no chests, no fights on the way.
static var direct: bool = false
static var _plans: Dictionary = {}       # slot -> {tick, goal, path}


static func decide(sim: Sim, slot: int) -> PackedByteArray:
	if slot < 0 or slot >= sim.delvers.size():
		return SimInput.neutral()
	var d := sim.delvers[slot]
	var fight := Pilot.decide(sim, slot, 0)
	if not d.alive() or sim.rift_now != 0 or not sim.bell_descent():
		return fight
	var goal := _goal(sim, d)
	# On the way to the mouth or the portal nothing stops the party: it runs, and holds on arrival.
	var urgent := not goal.is_empty() and (direct or String(goal["id"]) in ["mouth", "portal"])
	if goal.is_empty() or (not urgent and _danger(sim, d, FIGHT_PX)):
		return fight
	var gx := int(goal["x"]) << 16
	var gy := int(goal["y"]) << 16
	var reach := int(goal["reach"])
	if Geo.dist2_px(d.x, d.y, gx, gy) <= reach * reach:
		# Standing still on the spot: a chest or the mouth wants Interact held, the portal only standing.
		var low := SimInput.INTERACT if bool(goal["hold"]) else 0
		return SimInput.pack(0, d.aim, low, 0)
	return _walk(sim, d, gx, gy, String(goal["id"]))


## A living, unhidden monster near enough to matter, or a telegraph under way.
static func _danger(sim: Sim, d: Delver, px: int) -> bool:
	for m in sim.monsters:
		if not m.alive() or m.hidden or m.burrowed or m.state == Monster.ST_COLLAPSED:
			continue
		if Geo.dist2_px(d.x, d.y, m.x, m.y) <= px * px:
			return true
	return false


static func _goal(sim: Sim, d: Delver) -> Dictionary:
	var entered := not sim.rift_runs.is_empty()
	if sim.mouth_open and not sim.opening.is_empty() and not entered:
		return {"id": "mouth", "x": int(sim.opening["x"]), "y": int(sim.opening["y"]), "reach": 14, "hold": true}
	var best: Chest = null
	var best_d := 0 if direct else CHEST_PX * CHEST_PX
	for c in sim.chests:
		if c.opened:
			continue
		var dd := Geo.dist2_px(d.x, d.y, c.x, c.y)
		if dd < best_d:
			best = c
			best_d = dd
	if best != null:
		return {"id": "chest:%d" % best.id, "x": best.x >> 16, "y": best.y >> 16, "reach": 10, "hold": true}
	var waiting := not sim.opening.is_empty() and not entered and sim.bell_offset + sim.tick < int(sim.opening.get("quake", 0)) + 900
	var portal: Variant = sim.layout.get("portal")
	if portal is Dictionary and bool((portal as Dictionary).get("open", false)) and not waiting \
			and (entered or sim.bell_offset + sim.tick >= portal_after):
		return {"id": "portal", "x": int(portal["x"]), "y": int(portal["y"]), "reach": 20, "hold": false}
	return {}


static func _walk(sim: Sim, d: Delver, gx: int, gy: int, goal: String) -> PackedByteArray:
	var plan: Dictionary = _plans.get(d.slot, {})
	if plan.is_empty() or String(plan["goal"]) != goal or sim.tick - int(plan["tick"]) >= REPLAN_EVERY \
			or int(plan["tick"]) > sim.tick:
		plan = {"tick": sim.tick, "goal": goal, "path": sim.grid.find_path(Grid.tile_of(d.x), Grid.tile_of(d.y),
				Grid.tile_of(gx), Grid.tile_of(gy))}
		_plans[d.slot] = plan
	var path: Array[int] = plan["path"]
	while not path.is_empty():
		var c := sim.grid.centre(path[0])
		if Geo.dist2_px(d.x, d.y, c[0], c[1]) > 16:
			var heading := Geo.heading(d.x, d.y, c[0], c[1])
			return SimInput.pack(Geo.move_for(heading), heading, 0, 0)
		path.remove_at(0)
	var toward := Geo.heading(d.x, d.y, gx, gy)
	return SimInput.pack(Geo.move_for(toward), toward, 0, 0)
