extends SceneTree
## Companion bots against the reference pilot's bots (T-190), headless and off-screen. Offline
## Floor 1 Bell descents of a five-class party: slot 0 stands in for the human (an explorer that
## walks room to room and fights what comes at it, or the reference pilot with --leader pilot),
## the other four are played by Companion.decide and then, on the same seeds, by Pilot.record.
## Prints, per run and in total: bot deaths, the player's death, kills, the bots' mean distance
## from the player and how often one was more than 150 px away.
##   godot --headless --path game -s res://scenes/main/tests/companion_checks.gd -- [--seeds 3] [--ticks 9000] [--leader pilot]
## Ends with COMPANION CHECKS PASSED when the companions die less and stay nearer, else exits 1.

const CLASSES: Array[String] = ["vanguard", "striker", "ranger", "mender", "caster"]

var _started: bool = false
var _rooms_seen: Dictionary = {}


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_main()
	return false


func _main() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := _arg(args, "--seeds", 3)
	var ticks := _arg(args, "--ticks", 9000)
	var leader := "pilot" if args.has("--leader") and args[args.find("--leader") + 1] == "pilot" else "explorer"
	var only := args[args.find("--only") + 1] if args.has("--only") else ""
	var totals := {}
	for mode: String in ["companion", "pilot"]:
		if not only.is_empty() and mode != only:
			continue
		var t := {"bot_deaths": 0, "lead_deaths": 0, "kills": 0, "bot_kills": 0, "dist": 0, "samples": 0, "far": 0, "wipes": 0}
		for s in seeds:
			var r := _run(mode, s + 1, ticks, leader)
			print("%s seed %d: bot deaths %d (ticks %s), player died at %s, kills %d (bots %d), mean distance %d px, far %d%%, bots %d us/tick, sim %d us/tick" % [
					mode, s + 1, r["bot_deaths"], str(r["death_ticks"]), str(r["lead_dead"]), r["kills"], r["bot_kills"],
					r["dist"] / maxi(1, r["samples"]), r["far"] * 100 / maxi(1, r["samples"]),
					r["bots_us"] / maxi(1, r["ticks"]), r["sim_us"] / maxi(1, r["ticks"])])
			for k: String in ["bot_deaths", "kills", "bot_kills", "dist", "samples", "far"]:
				t[k] = int(t[k]) + int(r[k])
			t["lead_deaths"] = int(t["lead_deaths"]) + (0 if r["lead_dead"] is bool else 1)
		totals[mode] = t
		var mins := float(seeds * ticks) / 1800.0
		print("%s TOTAL over %d runs of %d ticks: bot deaths %d (%.2f per 5 min), player deaths %d, kills %d (bots %d), mean distance %d px, far %d%%" % [
				mode, seeds, ticks, t["bot_deaths"], float(t["bot_deaths"]) * 5.0 / mins, t["lead_deaths"], t["kills"], t["bot_kills"],
				int(t["dist"]) / maxi(1, int(t["samples"])), int(t["far"]) * 100 / maxi(1, int(t["samples"]))])
	if totals.size() == 2:
		var c: Dictionary = totals["companion"]
		var p: Dictionary = totals["pilot"]
		var ok := int(c["bot_deaths"]) <= int(p["bot_deaths"]) and int(c["far"]) * int(p["samples"]) < int(p["far"]) * int(c["samples"])
		print("COMPANION CHECKS PASSED" if ok else "COMPANION CHECKS FAILED")
		quit(0 if ok else 1)
		return
	quit(0)


func _arg(args: PackedStringArray, key: String, fallback: int) -> int:
	var at := args.find(key)
	return int(args[at + 1]) if at >= 0 and at + 1 < args.size() else fallback


func _run(mode: String, n: int, ticks: int, leader: String) -> Dictionary:
	var seed := PackedByteArray()
	for k in 32:
		seed.append((k * 37 + 11 + n * 7) & 0xFF)
	var party: Array = []
	for i in CLASSES.size():
		party.append({"slot": i, "sheet": Content.baseline(CLASSES[i] + "_b1")})
	var sim := Sim.create(_bell_config(seed, party))
	_rooms_seen.clear()
	var out := {"bot_deaths": 0, "death_ticks": [], "lead_dead": false, "kills": 0, "bot_kills": 0, "dist": 0, "samples": 0, "far": 0,
			"bots_us": 0, "sim_us": 0, "ticks": 0}
	for t in ticks:
		if sim.is_over():
			break
		var row := PackedByteArray()
		var t0 := Time.get_ticks_usec()
		var bots_us := 0
		for d in sim.delvers:
			if d.slot == 0:
				row.append_array(Pilot.record(sim, 0) if leader == "pilot" else _explorer(sim))
				t0 = Time.get_ticks_usec()
			elif mode == "companion":
				row.append_array(Companion.decide(sim, d.slot, 0))
			else:
				row.append_array(Pilot.record(sim, d.slot))
		bots_us = Time.get_ticks_usec() - t0
		var t1 := Time.get_ticks_usec()
		sim.step(row)
		out["sim_us"] = int(out["sim_us"]) + Time.get_ticks_usec() - t1
		out["bots_us"] = int(out["bots_us"]) + bots_us
		out["ticks"] = int(out["ticks"]) + 1
		for e: Dictionary in sim.events:
			if String(e.get("type", "")) != "death":
				continue
			var target := int(e.get("target", -1))
			if target >= 0 and target < Sim.FIRST_ENTITY_ID:
				if target == 0:
					out["lead_dead"] = "%d (%s)" % [sim.tick, String(e.get("cause", ""))]
				else:
					out["bot_deaths"] = int(out["bot_deaths"]) + 1
					(out["death_ticks"] as Array).append("%d %s" % [sim.tick, String(e.get("cause", ""))])
			else:
				out["kills"] = int(out["kills"]) + 1
				if int(e.get("by", -1)) > 0:
					out["bot_kills"] = int(out["bot_kills"]) + 1
		var lead := sim.delvers[0]
		if sim.tick % 15 == 0 and lead.alive():
			for d in sim.delvers:
				if d.slot == 0 or not d.alive():
					continue
				var gap := Fx.isqrt(Geo.dist2_px(d.x, d.y, lead.x, lead.y))
				out["dist"] = int(out["dist"]) + gap
				out["samples"] = int(out["samples"]) + 1
				if gap > 150:
					out["far"] = int(out["far"]) + 1
	return out


## A stand-in human: fights what is awake near it (with the reference pilot's simple moves),
## otherwise walks to the nearest room it has not yet been in.
func _explorer(sim: Sim) -> PackedByteArray:
	var d := sim.delvers[0]
	if not d.alive():
		return SimInput.neutral()
	for m in sim.monsters:
		if m.alive() and not m.hidden and m.state != Monster.ST_IDLE and m.state != Monster.ST_RETURN \
				and Geo.dist2_px(d.x, d.y, m.x, m.y) < (200 * 200 if m.target == 0 else 110 * 110):
			return Pilot.record(sim, 0)
	var rooms: Array = sim.layout.get("rooms", [])
	var best := -1
	var best_d := 0x7FFFFFFF
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		var cx := (int(room["x"]) + int(room["w"]) / 2) << 16
		var cy := (int(room["y"]) + int(room["h"]) / 2) << 16
		var g := Geo.dist2_px(d.x, d.y, cx, cy)
		if g < 24 * 24:
			_rooms_seen[i] = true
		if _rooms_seen.has(i):
			continue
		if g < best_d:
			best_d = g
			best = i
	if best < 0:
		_rooms_seen.clear()
		return SimInput.neutral()
	var r: Dictionary = rooms[best]
	var gx := (int(r["x"]) + int(r["w"]) / 2) << 16
	var gy := (int(r["y"]) + int(r["h"]) / 2) << 16
	var aim := Geo.heading(d.x, d.y, gx, gy)
	return Pilot._walk(sim, d, gx, gy, -9000 - best, aim, sim.grid.clear_line(d.x, d.y, gx, gy), true)


## SheetDriver.bell_config, inlined (a -s script is compiled before the scene scripts' autoloads).
func _bell_config(seed: PackedByteArray, party: Array) -> Dictionary:
	var party_seed := PackedByteArray()
	for b in seed:
		party_seed.append((b * 7 + 3) & 0xFF)
	var next_seeds: Array = []
	for n: int in Sim.floors_below(1):
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(seed + ("floor:%d" % n).to_utf8_buffer())
		next_seeds.append(h.finish())
	return {"seed": seed, "party_seed": party_seed, "floor": 1, "bell": 0, "next_seeds": next_seeds,
		"bell_offset": 0, "tether": true, "rift_cooldown": 0, "party": party}
