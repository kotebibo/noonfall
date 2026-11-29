class_name RiftLayer
extends Node2D
## The Floor-1 rifts of milestone 4 on screen (T-135), read from the Sim's views and drawn from
## devices.json (T-145): each rift device standing among the actors in its state (the chapel's
## fonts, the quicksilver basin and the drop-hammer anvil, the lodestones and their hum, the lamp
## rack and the oil kegs, the Stele and its offering), the mouth's rim in its rift's colour (iron
## grey for Ser Halrec, crimson for the Duke, frost for the Rimehollow, none for Grusk), Blackdamp's
## clouds, a miner's lamp in each delver's hand, Grusk frozen in the ice until the seal, and the
## channel bar of every Interact hold. The Sim is only read.
##
## The words and the HUD's meters come from WorldView.moment (Hud); the sounds and effects of each
## event from its cues.json row and map_m4.json (WorldView._on_m4_event).

const DEVICES_PATH := "res://assets/sprites/devices.json"
const RIMS := {"frost": Color("2fd0e8"), "iron_grey": Color("8a8f9e"), "crimson": Color("b0203a")}
## Each Interact hold of milestone 4 on a delver: its field, its full length in ticks and its colour.
const HOLDS := [
	["font_ticks", 30, "e02f4f"], ["basin_ticks", 45, "d6eef2"], ["keg_ticks", 30, "f9d25c"],
	["shutter_ticks", 10, "ee8a34"], ["stele_ticks", 30, "f9d25c"], ["key_ticks", 30, "a57be0"],
]
const HUM_TICKS := 36             # a lodestone hums 30 ticks, then the 6-tick slide
const STRUCK_TICKS := 8           # the anvil shows struck this long after it falls
const LAMP_KEY := "tiles/device_miner_lamp"
const ICE_KEY := "tiles/rimehollow_grusk_ice"
const THAW_TICKS := 90            # the ice cracks this long once the seal falls

var view: WorldView = null
var _defs: Dictionary = {}
var _devices: Array[Dictionary] = []   # {node: Sprite2D, kind, key, index, id, x, y}
var _hums: Dictionary = {}             # device index -> the tick its hum began
var _tell: String = ""
var _tell_known: bool = false
var _ice: Sprite2D = null
var _ice_for: int = -1
var _thaw_from: int = -1                # the tick Grusk's thawing began (boss_state thawing), or -1
var _lamps: Dictionary = {}            # slot -> Sprite2D
var _top: Node2D = null                # above the actors: the hold bars


func _init() -> void:
	var raw := FileAccess.get_file_as_string(DEVICES_PATH) if FileAccess.file_exists(DEVICES_PATH) else ""
	var parsed: Variant = JSON.parse_string(raw) if not raw.is_empty() else null
	if parsed is Dictionary:
		_defs = (parsed as Dictionary).get("devices", {})
	_top = Node2D.new()
	_top.draw.connect(_draw_top)


## The layer above the actors (the hold bars), placed by the world view.
func top() -> Node2D:
	return _top


## A new place (the run's start, a rift entered or left, a new floor): its devices.
func rebuild(s: Sim) -> void:
	for dv in _devices:
		if is_instance_valid(dv["node"]):
			(dv["node"] as Node).queue_free()
	_devices.clear()
	_hums.clear()
	if is_instance_valid(_ice):
		_ice.queue_free()
	_ice = null
	_ice_for = -1
	_thaw_from = -1
	for slot: int in _lamps:
		if is_instance_valid(_lamps[slot]):
			(_lamps[slot] as Node).queue_free()
	_lamps.clear()
	_tell_known = false
	var counts := {}
	for dv: Dictionary in s.devices_view():
		var kind := String(dv.get("kind", ""))
		var n := int(counts.get(kind, 0))
		counts[kind] = n + 1
		_add_device(kind, n, String(dv.get("id", "")), Vector2(float(dv["x"]), float(dv["y"]) + Grid.TILE / 2.0 - 1.0))
	if s.rift_now == 0:
		var stele: Variant = s.layout.get("stele")
		if stele is Dictionary and SpriteBank.has(_sheet("stele")):
			_add_device("stele", 0, "stele", Vector2(float((stele as Dictionary)["x"]), float((stele as Dictionary)["y"])))


func _sheet(kind: String) -> String:
	return String((_defs.get(kind, {}) as Dictionary).get("sheet", ""))


func _add_device(kind: String, index: int, id: String, at: Vector2) -> void:
	var key := _sheet(kind)
	if key.is_empty() or not SpriteBank.has(key):
		return
	var node := Sprite2D.new()
	node.texture = SpriteBank.texture(key)
	node.centered = false
	node.region_enabled = true
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.position = at
	node.offset = -SpriteBank.pivot(key)
	node.region_rect = SpriteBank.region(key, 0, 0)
	view.actors.add_child(node)
	_devices.append({"node": node, "kind": kind, "key": key, "index": index, "id": id, "x": at.x, "y": at.y})


## The frame a state names in devices.json: a number, or a loop of numbers run at 6 a second.
func _frame(kind: String, state: String) -> int:
	var states: Dictionary = (_defs.get(kind, {}) as Dictionary).get("states", {})
	var f: Variant = states.get(state, 0)
	if f is Array and not (f as Array).is_empty():
		var loop: Array = f
		return int(loop[int(view.clock * 6.0) % loop.size()])
	if f is float or f is int:
		return int(f)
	return 0


# ---------------------------------------------------------------- events

## The events this layer draws from (the world view hands it every M4 event it has no case for).
func on_event(type: String, e: Dictionary, s: Sim) -> void:
	match type:
		"mouth":
			_tell = String(e.get("tell", ""))
			_tell_known = true
		"boss_state":
			if String(e.get("state", "")) == "thawing" and _thaw_from < 0:
				_thaw_from = s.tick
		"hum":
			var at := Vector2(float(int(e.get("x", 0))), float(int(e.get("y", 0))))
			var best := -1
			var best_d := INF
			for k in _devices.size():
				if String(_devices[k]["kind"]) != "lodestone":
					continue
				var dd := at.distance_squared_to(Vector2(float(_devices[k]["x"]), float(_devices[k]["y"])))
				if dd < best_d:
					best_d = dd
					best = k
			if best >= 0:
				_hums[best] = s.tick


# ---------------------------------------------------------------- each frame

func _process(_delta: float) -> void:
	if view == null or view.sim() == null:
		return
	var s := view.sim()
	var me := s.delvers[view.local_slot()] if view.local_slot() < s.delvers.size() else null
	for k in _devices.size():
		var dv: Dictionary = _devices[k]
		var node := dv["node"] as Sprite2D
		if not is_instance_valid(node):
			continue
		node.region_rect = SpriteBank.region(String(dv["key"]), 0, _frame(String(dv["kind"]), _state(s, me, k, dv)))
	_show_ice(s)
	_show_lamps(s)
	queue_redraw()
	_top.queue_redraw()


## A device's state now, from the views: a font the local delver drank from is used; the basin is
## dry once its rite is taken; the anvil warns in its last 36 ticks before it falls; a lodestone hums
## when it pulls; the rack is empty once the lamps are handed out; a keg draws while one is at it.
func _state(s: Sim, me: Delver, k: int, dv: Dictionary) -> String:
	match String(dv["kind"]):
		"font":
			return "used" if me != null and (me.fonts_drunk >> int(dv["index"])) & 1 == 1 else "still"
		"basin":
			var rite := String((Content.table("devices").get("basin", {}) as Dictionary).get("rite", "quicksilver_draught"))
			return "dry" if me != null and (me.rites_run.has(rite) or (me.sheet.get("rites", []) as Array).has(rite)) else "filled"
		"anvil":
			var conf: Dictionary = Content.table("devices").get("anvil", {})
			var every := maxi(1, int(conf.get("every", 300)))
			var clock := s.rift_clock()
			var phase := clock % every
			if clock >= every and phase < STRUCK_TICKS:
				return "struck"
			if phase >= every - int(conf.get("warning", 36)):
				return "warning"
			return "raised"
		"lodestone":
			return "hum" if _hums.has(k) and s.tick - int(_hums[k]) < HUM_TICKS else "idle"
		"lamp_rack":
			for d in s.delvers:
				if d.lamp_oil >= 0:
					return "empty"
			return "full"
		"oil_keg":
			for d in s.delvers:
				if d.keg_ticks > 0 and Vector2(Fx.to_float(d.x), Fx.to_float(d.y)).distance_to(Vector2(float(dv["x"]), float(dv["y"]))) < 40.0:
					return "drawing"
			return "full"
		"stele":
			if not s.stele.is_empty():
				return "offered"
			for d in s.delvers:
				if d.stele_ticks > 0:
					return "glow"
			return "idle"
	var states: Dictionary = (_defs.get(String(dv["kind"]), {}) as Dictionary).get("states", {})
	return String(states.keys().front()) if not states.is_empty() else ""


## Grusk the Unthawed holds the Rimehollow on a Bell copy: he stands in the ice at the hall's
## centre, seen from the door, until he thaws (boss_state thawing, else the seal); then the ice
## cracks and falls away.
func _show_ice(s: Sim) -> void:
	var grusk: Monster = null
	for m in s.monsters:
		if m.kind == "grusk" and m.alive():
			grusk = m
			break
	if grusk == null or not SpriteBank.has(ICE_KEY):
		if is_instance_valid(_ice):
			_ice.visible = false
		return
	if not is_instance_valid(_ice) or _ice_for != grusk.id:
		_ice = Sprite2D.new()
		_ice.texture = SpriteBank.texture(ICE_KEY)
		_ice.centered = false
		_ice.region_enabled = true
		_ice.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_ice.offset = -SpriteBank.pivot(ICE_KEY)
		view.actors.add_child(_ice)
		_ice_for = grusk.id
	var start := _thaw_from if _thaw_from >= 0 else s.seal_tick
	var since := s.tick - start if start >= 0 else -1
	var state := "frozen"
	if since >= 0:
		state = "cracking" if since < THAW_TICKS else "thawed"
	_ice.visible = since < THAW_TICKS * 2
	_ice.modulate.a = 1.0 if since < THAW_TICKS else clampf(1.0 - float(since - THAW_TICKS) / float(THAW_TICKS), 0.0, 1.0)
	_ice.position = view.entity_pos(grusk.id) + Vector2(0, 1)
	_ice.region_rect = SpriteBank.region(ICE_KEY, 0, _frame("grusk_ice", state))


## A miner's lamp in the hand of each delver who carries one (the Verdigris Shaft): lit, shuttered
## or put out by Blackdamp. Its light is the dark layer's.
func _show_lamps(s: Sim) -> void:
	if not SpriteBank.has(LAMP_KEY):
		return
	for d in s.delvers:
		var carried := d.lamp_oil >= 0 and d.alive()
		if not carried:
			if _lamps.has(d.slot) and is_instance_valid(_lamps[d.slot]):
				(_lamps[d.slot] as Sprite2D).visible = false
			continue
		var lamp: Sprite2D = _lamps.get(d.slot)
		if not is_instance_valid(lamp):
			lamp = Sprite2D.new()
			lamp.texture = SpriteBank.texture(LAMP_KEY)
			lamp.centered = false
			lamp.region_enabled = true
			lamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			lamp.offset = -SpriteBank.pivot(LAMP_KEY)
			view.actors.add_child(lamp)
			_lamps[d.slot] = lamp
		lamp.visible = true
		var state := "lit" if d.lamp_lit() else ("shut" if not d.lamp_open else "out")
		lamp.region_rect = SpriteBank.region(LAMP_KEY, 0, _frame("lamp", state))
		var side := 1.0 if cos(float(d.aim) / 256.0 * TAU) >= 0.0 else -1.0
		lamp.position = view.entity_pos(d.slot) + Vector2(7.0 * side, 1.0)


# ---------------------------------------------------------------- drawing

## Under the actors: the mouth's rim.
func _draw() -> void:
	if view == null or view.sim() == null:
		return
	var s := view.sim()
	if s.mouth_open and not s.opening.is_empty() and s.rift_now == 0:
		var tell := _tell if _tell_known else String((Content.table("rifts").get(String(s.opening.get("rift", "")), {}) as Dictionary).get("tell", ""))
		if RIMS.has(tell):
			var at := Vector2(float(s.opening.get("x", 0)), float(s.opening.get("y", 0)))
			var rim: Color = RIMS[tell]
			var pulse := 0.5 + 0.5 * sin(view.clock * 2.5)
			draw_arc(at, 20.0, 0.0, TAU, 40, Color(rim, 0.85), 2.0)
			draw_arc(at, 27.0 + 2.0 * pulse, 0.0, TAU, 40, Color(rim, 0.35 + 0.2 * pulse), 1.5)


## Above the actors and the dark: Blackdamp's clouds (a danger the dark never hides, T-107), then
## each Interact hold's bar over the delver holding it.
func _draw_top() -> void:
	if view == null or view.sim() == null:
		return
	var s := view.sim()
	for c: Dictionary in s.clouds:
		if int(c.get("until", 0)) <= s.tick:
			continue
		var at := Vector2(float(int(c["x"])), float(int(c["y"])))
		var r := float(int(c.get("radius", 32)))
		var left := float(int(c["until"]) - s.tick)
		var a := clampf(left / 60.0, 0.0, 1.0)
		for k in 4:
			var wob := Vector2(cos(view.clock * 0.7 + float(k) * 1.7), sin(view.clock * 0.9 + float(k) * 2.3)) * r * 0.12
			_top.draw_circle(at + wob, r * (1.0 - 0.18 * float(k)), Color(0.32, 0.4, 0.3, (0.12 + 0.05 * float(k)) * a))
		_top.draw_arc(at, r, 0.0, TAU, 40, Color(0.55, 0.65, 0.45, 0.45 * a), 1.0)
	for d in view.sim().delvers:
		if not d.alive():
			continue
		for h: Array in HOLDS:
			var v: Variant = d.get(String(h[0]))
			if v is int and int(v) > 0:
				var at := view.entity_pos(d.slot) + Vector2(-10, -44)
				_top.draw_rect(Rect2(at - Vector2(1, 1), Vector2(22, 4)), Pal.INK)
				_top.draw_rect(Rect2(at, Vector2(20.0 * clampf(float(int(v)) / float(int(h[1])), 0.0, 1.0), 2)), Color(String(h[2])))
				break
