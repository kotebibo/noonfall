class_name BellClock
extends RefCounted
## The Bell's clock for the screens (C12): which Bell is next and when its gate opens and shuts,
## from GET /api/bells/next (C5) or, without the route, from the clock itself (the schedule is
## fixed: Bell b rings at b x 1,800 s UTC and its gate is open for the first 300 s); and a Bell
## descent's floor clock from the sim's views: time left = close_tick - (bell_offset + tick), amber
## at 3,600 ticks left, red at 1,800, a toll each second of the last 300 (cues.json "clock").
## Presentation only: the sim's ticks keep the floor's time, never a wall clock.

const PERIOD_S := 1800
const GATE_S := 300
const TICKS_PER_S := 30


## The Bell whose gate is open at `now_s` (unix seconds), else the next one, in the shape of
## GET /api/bells/next: {bell, ts, gate: {opens, closes}, floors: [{floor, closeTick, closesTs}]},
## plus "source": "clock".
static func schedule(now_s: float) -> Dictionary:
	var b := int(floor(now_s / PERIOD_S))
	if now_s - float(b * PERIOD_S) >= GATE_S:
		b += 1
	var ts := b * PERIOD_S
	var floors: Array = []
	var table := Content.table("floors")
	var keys := table.keys()
	keys.sort()
	for key: String in keys:
		var f: Dictionary = table[key]
		var close := int(f.get("close_tick", 0))
		floors.append({"floor": int(f.get("number", 0)), "closeTick": close, "closesTs": ts + close / TICKS_PER_S})
	floors.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["floor"]) < int(y["floor"]))
	return {"bell": b, "ts": ts, "gate": {"opens": ts, "closes": ts + GATE_S}, "floors": floors, "source": "clock"}


## GET /api/bells/next's answer if it has the C5 shape, else {}.
static func from_api(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d: Dictionary = data
	if not d.get("gate") is Dictionary or not (d.has("bell") and d.has("ts")):
		return {}
	var out := d.duplicate(true)
	out["source"] = "server"
	return out


## Where the gate stands at `now_s`: {open: bool, seconds: to the gate opening, or to it shutting
## while open, fill: 0..1 of the gate's 300 s still left (open) or 0}.
static func gate_state(next: Dictionary, now_s: float) -> Dictionary:
	var gate: Dictionary = next.get("gate", {})
	var opens := float(gate.get("opens", 0))
	var closes := float(gate.get("closes", opens + GATE_S))
	if now_s >= opens and now_s < closes:
		return {"open": true, "seconds": closes - now_s, "fill": (closes - now_s) / maxf(1.0, closes - opens)}
	return {"open": false, "seconds": maxf(0.0, opens - now_s), "fill": 0.0}


## "14:30 UTC" for a unix time.
static func utc_hm(ts: float) -> String:
	var t := Time.get_datetime_dict_from_unix_time(int(ts))
	return "%02d:%02d UTC" % [int(t["hour"]), int(t["minute"])]


## "mm:ss" (or "h:mm:ss") for seconds.
static func span(seconds: float) -> String:
	var s := maxi(0, int(ceil(seconds)))
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%02d:%02d" % [s / 60, s % 60]


# ---------------------------------------------------------------- the floor clock in the Hollow

## Ticks left on the floor of a Bell descent (C1): close_tick - (bell_offset + tick).
static func ticks_left(s: Sim) -> int:
	return maxi(0, s.close_tick - (s.bell_offset + s.tick))


## Ticks until the next floor closes (0 when floors.json has no next floor).
static func next_ticks_left(s: Sim) -> int:
	return maxi(0, s.next_close_tick - (s.bell_offset + s.tick)) if s.next_close_tick > 0 else 0


## "plain", "amber" or "red" for ticks left (cues.json clock: amber 3,600, red 1,800).
static func stage(left: int) -> String:
	var c := Cues.clock()
	if left <= int(c.get("red", 1800)):
		return "red"
	if left <= int(c.get("amber", 3600)):
		return "amber"
	return "plain"


## True on the ticks the clock tolls: each whole second of the last 300 ticks, Noonfall's own excepted.
static func tolls(left: int) -> bool:
	return left > 0 and left <= int(Cues.clock().get("toll", 300)) and left % TICKS_PER_S == 0
