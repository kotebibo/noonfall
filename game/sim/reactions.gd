class_name Reactions
## Per-delver reaction history for resim's output (net's T-064, Anti-bot and Anti-collusion): one
## signed number per heavy telegraph that had the delver in its shape and was answered by a roll,
## the roll's start tick minus the telegraph's land tick (negative: rolled before it landed). It
## reads the re-run's telegraph views and events after each step and changes nothing in the run.

const LATE := 30                 # a roll this many ticks after a landing still answers it

var _pending: Array[Dictionary] = []   # per slot: "monster:land" -> land tick
var out: Array = []                    # per slot: [int]


func _init(players: int) -> void:
	for _k in players:
		_pending.append({})
		out.append([])


## After each step: the rolls it began answer the telegraphs already seen on their delver; then
## the heavy telegraphs standing at the end of the step are noted for each living delver inside.
func observe(sim: Sim) -> void:
	for e: Dictionary in sim.events:
		if String(e.get("type", "")) != "dodge":
			continue
		var slot := int(e["slot"])
		var at := int(e["tick"])
		var seen: Dictionary = _pending[slot]
		var keys := seen.keys()
		keys.sort()
		for key: String in keys:
			if at - int(seen[key]) <= LATE:
				(out[slot] as Array).append(at - int(seen[key]))
			seen.erase(key)
	var now := sim.tick - 1
	for slot in _pending.size():
		var seen: Dictionary = _pending[slot]
		for key: String in seen.keys():
			if now - int(seen[key]) > LATE:
				seen.erase(key)
	for t: Dictionary in sim.telegraphs:
		if String(t.get("hit", "")) != "heavy":
			continue
		var land := now + int(t.get("total", 0)) - int(t.get("elapsed", 0))
		for d in sim.delvers:
			if d.alive() and inside(t, d.x, d.y):
				_pending[d.slot]["%d:%d" % [int(t["monster"]), land]] = land


## True when 16.16 point x, y lies in a telegraph view's shape (cone, line, circle).
static func inside(t: Dictionary, px: int, py: int) -> bool:
	var lx := int(t.get("x", 0))
	var ly := int(t.get("y", 0))
	var aim := int(t.get("aim", 0))
	match String(t.get("shape", "")):
		"cone":
			return Geo.in_arc(lx, ly, aim, px, py, int(t.get("range", 20)), int(t.get("arc", 21)))
		"line":
			var dx := (px - lx) >> 8
			var dy := (py - ly) >> 8
			var c := Geo.cos_u(aim) >> 8
			var s := Geo.sin_u(aim) >> 8
			var along := (dx * c + dy * s) >> 16
			var across := absi(dy * c - dx * s) >> 16
			return along >= 0 and along <= int(t.get("length", 40)) and across * 2 <= int(t.get("width", 12))
		"circle":
			var ahead := int(t.get("ahead", 0))
			var cx := lx + Fx.mul(Geo.cos_u(aim), ahead << 16)
			var cy := ly + Fx.mul(Geo.sin_u(aim), ahead << 16)
			var r := int(t.get("radius", 32))
			return Geo.dist2_px(cx, cy, px, py) <= r * r
	return false
