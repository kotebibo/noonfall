class_name PlaytestLog
extends Node
## The playtest log (T-138): with --playtest on the command line, one JSON file per session in
## user://playtest/ (on Windows %APPDATA%\Godot\app_userdata\Noonfall\playtest\) with what a
## designer wants to know after someone plays: how long each control took to be first used, every
## death with its cause and tick, how long each zone of the floor took, the hints shown, the keys
## rebound, the presses that did nothing and why, and each run's outcome.
## Presentation only: it listens to the RunDriver's signals and reads the Sim's views; nothing here
## can change a result. Without --playtest every call returns at once.
## The autoload is named Playtest; screens reach it through the static calls below (PlaytestLog.find),
## so scripts that load without the autoloads (headless checks) still compile.

const DIR := "user://playtest"
const FLUSH_EVERY_MS := 5000
const ZONE_EVERY := 15            # ticks between zone checks

var on: bool = false
var path: String = ""
var _t0_ms: int = 0
var _data: Dictionary = {}
var _run: Dictionary = {}          # the run under way, also the last entry of _data.runs
var _run_t0_ms: int = 0
var _driver: RunDriver = null
var _sim_id: int = 0
var _zone: String = ""
var _zone_tick: int = 0
var _last_hit: Dictionary = {}
var _telegraph_at: Dictionary = {}
var _dirty: bool = false
var _last_flush_ms: int = 0


static func find() -> PlaytestLog:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("Playtest") as PlaytestLog


static func is_on() -> bool:
	var p := find()
	return p != null and p.on


## A control was pressed (the HUD, every watched press).
static func control_used(action: String, tick: int) -> void:
	var p := find()
	if p != null:
		p.used(action, tick)


## A press did nothing, and the HUD said why.
static func press_refused(action: String, why: String, tick: int) -> void:
	var p := find()
	if p != null:
		p.refused(action, why, tick)


## A screen's moment worth a line (the title's choice, the options, a rebind, the hints switch).
static func remark(what: String, info: Dictionary = {}) -> void:
	var p := find()
	if p != null:
		p.note(what, info)


## main.gd hands each run's driver here as the run begins.
static func run_began(driver: RunDriver) -> void:
	var p := find()
	if p != null:
		p.watch_run(driver)


func _ready() -> void:
	on = OS.get_cmdline_user_args().has("--playtest")
	if not on:
		set_process(false)
		return
	_t0_ms = Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(DIR)
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	path = DIR.path_join("session-%s.json" % stamp)
	_data = {
		"kind": "noonfall-playtest", "version": 1, "started": Time.get_datetime_string_from_system(false, true),
		"sim_version": Sim.SIM_VERSION, "build": String(ProjectSettings.get_setting("application/config/version", "")),
		"screen": [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y],
		"first_use": {}, "runs": [], "hints": [], "rebinds": [], "refused": [], "notes": [],
	}
	print("PlaytestLog: writing ", ProjectSettings.globalize_path(path))
	_flush(true)


func _process(_delta: float) -> void:
	if _dirty and Time.get_ticks_msec() - _last_flush_ms >= FLUSH_EVERY_MS:
		_flush(true)


func _notification(what: int) -> void:
	if on and (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE):
		_data["ended"] = Time.get_datetime_string_from_system(false, true)
		_flush(true)


## Seconds since the session began, to a tenth.
func _secs() -> float:
	return snappedf((Time.get_ticks_msec() - _t0_ms) / 1000.0, 0.1)


func _run_secs() -> float:
	return snappedf((Time.get_ticks_msec() - _run_t0_ms) / 1000.0, 0.1) if not _run.is_empty() else -1.0


# ---------------------------------------------------------------- what the screens report

## A control was pressed: its first use this session (and in this run) is kept.
func used(action: String, tick: int) -> void:
	if not on:
		return
	var first: Dictionary = _data["first_use"]
	if not first.has(action):
		first[action] = {"session_s": _secs(), "run_s": _run_secs(), "tick": tick, "key": InputCapture.key_name(action)}
		_dirty = true
	if not _run.is_empty():
		var rf: Dictionary = _run["first_use"]
		if not rf.has(action):
			rf[action] = {"run_s": _run_secs(), "tick": tick}
			_dirty = true


## A press did nothing, and the screen said why.
func refused(action: String, why: String, tick: int) -> void:
	if not on:
		return
	(_data["refused"] as Array).append({"action": action, "why": why, "tick": tick, "session_s": _secs()})
	_dirty = true


## Anything else worth a line: a screen opened, the map, a setting changed.
func note(what: String, info: Dictionary = {}) -> void:
	if not on:
		return
	var n := info.duplicate()
	n["what"] = what
	n["session_s"] = _secs()
	(_data["notes"] as Array).append(n)
	_dirty = true


# ---------------------------------------------------------------- a run

## main.gd hands every run's driver here as the run begins.
func watch_run(driver: RunDriver) -> void:
	if not on:
		return
	_driver = driver
	driver.started.connect(_on_started)
	driver.ticked.connect(_on_ticked)
	driver.ended.connect(_on_ended)
	driver.failed.connect(func(reason: String) -> void: _on_ended({"outcome": "stopped", "reason": reason}))
	if driver.sim != null:
		_on_started(driver.sim)


func _on_started(sim: Sim) -> void:
	if sim.get_instance_id() == _sim_id:
		return
	_sim_id = sim.get_instance_id()
	_run_t0_ms = Time.get_ticks_msec()
	var party: Array = []
	for d in sim.delvers:
		party.append({"slot": d.slot, "class": d.class_id, "race": d.race_id, "level": d.level, "local": d.slot == _driver.local_slot})
	_run = {"started_s": _secs(), "kind": "bell" if sim.bell_descent() else "rift", "floor": sim.floor,
		"rift": String(sim.rift.get("id", sim.rift_number)), "bell_offset": sim.bell_offset, "seed": sim.seed.hex_encode(),
		"party": party, "first_use": {}, "deaths": [], "zones": {}, "moments": [], "hints_before": Hints.shown_log.size()}
	(_data["runs"] as Array).append(_run)
	_zone = ""
	_last_hit = {}
	_telegraph_at = {}
	_dirty = true


func _on_ticked(sim: Sim) -> void:
	if _run.is_empty() or _run.has("outcome"):
		return
	_run["ticks_seen"] = sim.tick
	var local := _driver.local_slot
	for e: Dictionary in sim.events:
		var type := String(e.get("type", ""))
		match type:
			"telegraph_start":
				_telegraph_at[int(e.get("monster", -1))] = sim.tick
			"hit":
				if int(e.get("target", -1)) == local and local < sim.delvers.size():
					_last_hit = {"amount": int(e.get("amount", 0)), "by": int(e.get("by", -1)), "tick": sim.tick,
						"before": sim.delvers[local].hp + int(e.get("amount", 0))}
			"death":
				var target := int(e.get("target", -1))
				if target >= 0 and target < sim.delvers.size():
					_death(sim, e, target == local)
			"quake", "mouth", "channel", "channel_refused", "rift_enter", "rift_leave", "warden_roll", "portal_ring", "descend", \
					"noonfall", "level", "absorb", "first_kill", "chest", "trap_fired", "curse", "hunger", "pickup", "take":
				var slot := int(e.get("slot", e.get("target", -1)))
				if slot < 0 or slot == local or type in ["quake", "mouth", "rift_enter", "rift_leave", "warden_roll", "portal_ring", "descend", "noonfall", "chest"]:
					var m := {"type": type, "tick": sim.tick, "run_s": _run_secs(), "zone": _zone}
					for k: String in ["essence", "monster", "level", "floor", "rift", "state", "item", "stacks"]:
						if e.has(k):
							m[k] = e[k]
					(_run["moments"] as Array).append(m)
					_dirty = true
	if sim.tick % ZONE_EVERY == 0 and local < sim.delvers.size() and sim.delvers[local].alive():
		_track_zone(sim, sim.delvers[local])


## Which zone the local delver stands in (the room's zone; a corridor keeps the last), or the rift.
func _track_zone(sim: Sim, d: Delver) -> void:
	var zone := _zone
	if sim.rift_now != 0:
		zone = "rift:" + String(Content.rift_by_number(sim.rift_now).get("name", sim.rift_now))
	elif sim.bell_descent():
		var me := Vector2(Fx.to_float(d.x), Fx.to_float(d.y))
		for r: Dictionary in sim.layout.get("rooms", []):
			if Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"])).has_point(me):
				zone = String(r.get("zone", ""))
				if String(r.get("role", "")) == "stele":
					zone = "stele"
				break
	else:
		zone = String(sim.rift.get("name", "the rift"))
	if zone.is_empty():
		return
	var zones: Dictionary = _run["zones"]
	if zone != _zone:
		if not _zone.is_empty() and zones.has(_zone):
			(zones[_zone] as Dictionary)["ticks"] = int((zones[_zone] as Dictionary)["ticks"]) + sim.tick - _zone_tick
		if not zones.has(zone):
			zones[zone] = {"first_tick": sim.tick, "first_run_s": _run_secs(), "ticks": 0, "visits": 0}
		(zones[zone] as Dictionary)["visits"] = int((zones[zone] as Dictionary)["visits"]) + 1
		_zone = zone
		_zone_tick = sim.tick
		_dirty = true
	(zones[zone] as Dictionary)["last_tick"] = sim.tick


func _death(sim: Sim, e: Dictionary, local: bool) -> void:
	var target := int(e.get("target", -1))
	var d := sim.delvers[target]
	var cause := String(e.get("cause", ""))
	var rec := {"slot": target, "class": d.class_id, "local": local, "tick": sim.tick, "run_s": _run_secs(),
		"cause": cause, "cause_name": String(Content.monster(cause).get("name", cause)), "zone": _zone,
		"floor_clock": UiKit.clock(maxi(0, sim.time_limit - sim.tick)) if sim.bell_descent() else ""}
	if local and not _last_hit.is_empty():
		rec["last_hit"] = _last_hit.duplicate()
		var by := int(_last_hit.get("by", -1))
		if _telegraph_at.has(by):
			rec["warned_ticks"] = int(_last_hit["tick"]) - int(_telegraph_at[by])
	(_run["deaths"] as Array).append(rec)
	_dirty = true
	_flush(true)


func _on_ended(result: Dictionary) -> void:
	if _run.is_empty() or _run.has("outcome"):
		return
	if not _zone.is_empty() and (_run["zones"] as Dictionary).has(_zone) and _driver != null and _driver.sim != null:
		var z: Dictionary = (_run["zones"] as Dictionary)[_zone]
		z["ticks"] = int(z["ticks"]) + _driver.sim.tick - _zone_tick
	_run["outcome"] = String(result.get("outcome", "stopped"))
	_run["ended_s"] = _secs()
	_run["run_s"] = _run_secs()
	for k: String in ["ticks", "clearTick", "deaths", "reason"]:
		if result.has(k):
			_run[k] = result[k]
	for r: Variant in result.get("delvers", []):
		if r is Dictionary and _driver != null and int((r as Dictionary).get("slot", -1)) == _driver.local_slot:
			var mine: Dictionary = r
			_run["local"] = {"alive": bool(mine.get("alive", true)), "xp_gained": int(mine.get("xpGained", 0)),
				"level": int(mine.get("level", 0)), "shards": int(mine.get("shards", 0)), "curses": int(mine.get("curses", 0)),
				"first_kills": mine.get("firstKills", []), "essences": (mine.get("essences", []) as Array).size()}
	if _driver != null and _driver.sim != null:
		_run["floor_reached"] = _driver.sim.floor
	_flush(true)


# ---------------------------------------------------------------- the file

func _flush(force: bool = false) -> void:
	if not on or path.is_empty() or (not force and not _dirty):
		return
	_data["hints"] = Hints.shown_log.duplicate(true)
	_data["hints_enabled"] = Hints.enabled()
	_data["rebinds"] = InputCapture.rebinds.duplicate(true)
	_data["session_s"] = _secs()
	var counts := {}
	for r: Dictionary in _data["refused"]:
		counts[String(r["why"])] = int(counts.get(String(r["why"]), 0)) + 1
	_data["refused_counts"] = counts
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data, "  "))
		f.close()
	_dirty = false
	_last_flush_ms = Time.get_ticks_msec()
