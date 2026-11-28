class_name Hints
extends Control
## First-time hints (Controls and Feel: the controls explain themselves). Each hint names the key
## that does it, as bound now, the first time its moment comes: "SPACE  ROLL THROUGH IT" the first
## time a wind-up is aimed at you, "F  HOLD TO OPEN" beside a chest, "M  THE MAP" once there is a
## map worth opening. A hint is shown once, ever: what has been shown is kept in user://hints.cfg
## between sessions, and the whole thing can be turned off (or every hint shown again) from sound
## and screen. One hint at a time, above the hotbar; it fades once its action is used.
## Presentation only: it reads the Sim's views and the tick's events and never writes to the Sim.

const PATH := "user://hints.cfg"
## Where shown hints are kept (a check points it elsewhere and sets `loaded` false to read it again).
static var path: String = PATH
const HOLD_S := 7.0              # how long a hint stays when its action is never used
const LEAST_S := 2.0             # a hint stays at least this long, even when its action comes at once
const GAP_S := 0.6               # a pause between two hints
const NEAR_PX := 44.0
## The actions behind the three essence places, in hotbar order (Q, E and C by default).
const ESSENCE_ACTIONS: Array[String] = ["skill_1", "skill_2", "skill_4"]
const STALE_MS := 12000          # a hint that waited longer than this has missed its moment: it waits for the next

## Hints shown this session, for the playtest log: [{id, msec, tick}].
static var shown_log: Array[Dictionary] = []
static var _enabled: bool = true
static var _seen: Dictionary = {}
static var loaded: bool = false

var _queue: Array[Dictionary] = []      # {id, keys, text, done}
var _current: Dictionary = {}
var _left: float = 0.0
var _gap: float = 0.0
var _done: bool = false
var _box: PanelContainer
var _row: HBoxContainer
var _tick: int = 0
var _t_start: int = 0                    # the first tick watched, for "after a while" hints


# ---------------------------------------------------------------- what is kept between sessions

static func _load() -> void:
	if loaded:
		return
	loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	_enabled = bool(cfg.get_value("hints", "enabled", true))
	for id: String in (cfg.get_section_keys("seen") if cfg.has_section("seen") else PackedStringArray()):
		_seen[id] = true


static func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("hints", "enabled", _enabled)
	for id: String in _seen:
		cfg.set_value("seen", id, true)
	cfg.save(path)


static func enabled() -> bool:
	_load()
	return _enabled


static func set_enabled(on: bool) -> void:
	_load()
	_enabled = on
	_save()


## Every hint is new again (sound and screen's "Show every hint again").
static func reset() -> void:
	_load()
	_seen.clear()
	_save()


static func was_shown(id: String) -> bool:
	_load()
	return _seen.has(id)


# ---------------------------------------------------------------- showing

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", UiKit.flat(Color(UiKit.INK, 0.86), UiKit.LANTERN, 1, 3))
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	add_child(_box)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 3)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_row)


## Asks for a hint. `keys` are actions (shown as their bound key) or literal key words in capitals;
## `done` is the action whose use retires it early ("" to let it run its time).
func offer(id: String, keys: Array, text: String, done: String = "") -> void:
	_load()
	if not _enabled or _seen.has(id) or _current.get("id", "") == id:
		return
	for q in _queue:
		if String(q["id"]) == id:
			return
	_queue.append({"id": id, "keys": keys, "text": text, "done": done, "at": Time.get_ticks_msec()})


## True while this hint is on screen or waiting for its turn.
func pending(id: String) -> bool:
	if String(_current.get("id", "")) == id:
		return true
	for q in _queue:
		if String(q["id"]) == id:
			return true
	return false


func _process(delta: float) -> void:
	if not _current.is_empty():
		_left -= delta
		if _left <= 0.0:
			_retire()
		return
	if _gap > 0.0:
		_gap -= delta
		return
	while not _queue.is_empty() and Time.get_ticks_msec() - int(_queue[0]["at"]) > STALE_MS:
		_queue.pop_front()        # not marked shown: its moment will come again
	if not _queue.is_empty() and _enabled:
		_show(_queue.pop_front())


func _show(h: Dictionary) -> void:
	_current = h
	_left = HOLD_S
	_done = false
	_seen[String(h["id"])] = true
	_save()
	shown_log.append({"id": String(h["id"]), "msec": Time.get_ticks_msec(), "tick": _tick})
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	for k: Variant in h["keys"]:
		_row.add_child(keycap(_key_word(String(k))))
	var l := UiKit.hud_label(String(h["text"]), UiKit.RIME)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(l)
	_box.visible = true
	_box.modulate.a = 0.0
	_fit.call_deferred()
	_box.create_tween().tween_property(_box, "modulate:a", 1.0, 0.2)
	var d := SoundDirector.find()
	if d != null:
		d.ui("hover", -8.0)


func _retire() -> void:
	var box := _box
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void: box.visible = false)
	_current = {}
	_gap = GAP_S


## The box hugs its words once the last hint's keys have gone (they leave at the frame's end).
func _fit() -> void:
	_box.size = _box.get_combined_minimum_size()
	_place()


func _place() -> void:
	_box.position = Vector2(floorf((size.x - _box.size.x) / 2.0), 0.0)


## A key as a small cap: its name in white on slate with a lantern rim.
static func keycap(word: String) -> Control:
	var cap := PanelContainer.new()
	cap.add_theme_stylebox_override("panel", UiKit.flat(UiKit.SLATE, UiKit.ICE, 1, 1))
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiKit.label(word, UiKit.WHITE, true)
	cap.add_child(l)
	return cap


static func _key_word(k: String) -> String:
	if InputMap.has_action(k):
		return InputCapture.key_name(k)
	return k


## The player used an action: a hint waiting on it goes (after its least time).
func used(action: String) -> void:
	if _current.is_empty() or String(_current.get("done", "")) != action or _done:
		return
	_done = true
	_left = minf(_left, maxf(0.4, LEAST_S - (HOLD_S - _left)))


# ---------------------------------------------------------------- when each hint comes

## Called by the HUD every tick with the local delver: the hints whose moment has come.
func watch(sim: Sim, slot: int, world: WorldView) -> void:
	_tick = sim.tick
	if not _enabled or slot < 0 or slot >= sim.delvers.size():
		return
	if _t_start == 0:
		_t_start = maxi(1, sim.tick)
	var d := sim.delvers[slot]
	var since := sim.tick - _t_start
	if not d.alive():
		_queue.clear()            # nothing to teach the fallen; what was waiting comes again next run
		return
	for e: Dictionary in sim.events:
		_on_event(sim, d, e)
	if since == 15:
		offer("move", ["move_up", "move_left", "move_down", "move_right"], "MOVE.  THE MOUSE AIMS,  %s ATTACKS" % InputCapture.key_name("attack"))
	if sim.bell_descent() and since == 120:
		offer("goal", [], "THE CLOCK, TOP RIGHT: THE TIME LEFT BEFORE NOONFALL CLOSES THE FLOOR")
	if since == 600:
		offer("options", ["ESC"], "SOUND, SCREEN, CONTROLS AND HINTS.  THE RUN DOES NOT PAUSE")
	if since == 1500 and not Input.is_action_pressed("dodge"):
		offer("sprint", ["dodge"], "HOLD WHILE MOVING TO SPRINT (IT COSTS STAMINA)")
	if world != null and sim.layout.has("zones"):
		if world.seen_rooms.size() >= 3 and since >= 300:
			offer("map", ["map"], "THE WHOLE MAP OF THE ROOMS YOU HAVE SEEN", "map")
	var me := Vector2(Fx.to_float(d.x), Fx.to_float(d.y))
	# A wind-up aimed at you: roll through it.
	for t: Dictionary in sim.telegraphs:
		var m := _monster(sim, int(t.get("monster", -1)))
		if m != null and m.target == slot and me.distance_to(Vector2(Fx.to_float(m.x), Fx.to_float(m.y))) < 120.0:
			offer("roll", ["dodge"], "ROLL THROUGH THE RED SHAPE BEFORE IT LANDS: A ROLL CANNOT BE HIT", "dodge")
			if int(d.weapon.get("guard", 0)) == 1 and Hints.was_shown("roll"):
				offer("guard", ["heavy_guard"], "HOLD TO RAISE YOUR SHIELD.  ATTACK FROM GUARD FOR A HEAVY BLOW", "heavy_guard")
			break
	# The class skill, ready, with something to use it on.
	var a := d.active
	if since >= 240 and d.active_cd == 0 and not d.winded and _near_monster(sim, me, 70.0):
		var aname := String(a.get("name", String(a.get("id", "")).replace("_", " "))).to_upper()
		offer("class_skill", ["skill_3"], "%s, YOUR CLASS SKILL, IS READY" % aname, "skill_3")
	if d.bar.size() > Delver.BAR_KEYS.size():
		offer("skill_page", ["skill_page"], "HOLD FOR THE SECOND SKILL PAGE: %s THEN USE SKILLS 4 TO 6" % _essence_keys(), "skill_page")
	if d.winded:
		offer("winded", [], "WINDED: NO ROLL, GUARD OR CLASS SKILL UNTIL THE GREEN BAR REFILLS.  STOP SPENDING")
	if d.hp * 100 < d.max_hp * 35:
		offer("low_health", [], "LOW HEALTH.  BACK OFF: HEALTH COMES BACK ONLY SLOWLY, AND A DEATH IS FOR EVER")
	if d.hunger >= 1:
		var eat := _button_of(d, "ration")
		if eat > 0:
			offer("eat", ["item_%d" % eat], "EAT A RATION", "item_%d" % eat)
		elif d.held_count("ration") > 0:
			offer("rummage", ["skill_page", "item_1"], "HOLD %s AND PRESS %s TO RUMMAGE A RATION ONTO BUTTON 1, THEN PRESS %s TO EAT" % [
					InputCapture.key_name("skill_page"), InputCapture.key_name("item_1"), InputCapture.key_name("item_1")])
	if not d.buttons[0].is_empty() or not d.buttons[1].is_empty():
		offer("items", ["item_1", "item_2"], "USE WHAT IS ON EACH ITEM BUTTON")
	if sim.rift_now != 0:
		return
	# Things to hold Interact beside.
	for c in sim.chests:
		if not c.opened and me.distance_to(Vector2(Fx.to_float(c.x), Fx.to_float(c.y))) < NEAR_PX:
			offer("chest", ["interact"], "HOLD BESIDE THE CHEST, STANDING STILL, TO OPEN IT", "interact")
	for r in sim.remains:
		if r.slot != slot and me.distance_to(Vector2(Fx.to_float(r.x), Fx.to_float(r.y))) < NEAR_PX:
			offer("remains", ["interact"], "HOLD BESIDE THE FALLEN TO TAKE THEIR PURSE AND THINGS", "interact")
	for t in sim.traps:
		if t.seen and t.state == Trap.ARMED and me.distance_to(Vector2(Fx.to_float(t.x()), Fx.to_float(t.y()))) < 60.0:
			offer("trap", ["interact"], "A TRAP.  WALK ROUND IT, OR HOLD BESIDE IT TO DISARM IT", "interact")
	if sim.mouth_open and not sim.opening.is_empty() and sim.rift_runs.is_empty():
		var at := Vector2(float(sim.opening.get("x", 0)), float(sim.opening.get("y", 0)))
		if me.distance_to(at) < 90.0:
			if _leader(sim) == slot:
				offer("mouth", ["interact"], "HOLD AT THE MOUTH FOR 3 S: THE WHOLE PARTY GOES INTO THE RIFT", "interact")
			else:
				offer("mouth_follow", [], "THE RIFT'S MOUTH.  YOUR PARTY'S LEADER HOLDS %s HERE TO TAKE YOU ALL IN" % InputCapture.key_name("interact"))
	var portal: Variant = sim.layout.get("portal")
	if portal is Dictionary and bool((portal as Dictionary).get("open", false)):
		var at := Vector2(float((portal as Dictionary)["x"]), float((portal as Dictionary)["y"]))
		if me.distance_to(at) < 130.0:
			offer("portal", [], "THE PORTAL.  STAND IN ITS RING WITH THE WHOLE LIVING PARTY FOR 3 S TO GO DOWN")
	var stele: Variant = sim.layout.get("stele")
	if stele is Dictionary and me.distance_to(Vector2(float((stele as Dictionary)["x"]), float((stele as Dictionary)["y"]))) < 110.0:
		offer("stele", [], "THE STELE: THE FLOOR'S HEART.  THE PORTAL'S ZONE HAS THE FIVE-POINTED CRYSTALS")
	if _in_dark(sim, me) and not d.torch_lit and (d.torch_burning or d.held_count("torch") > 0):
		offer("torch", ["interact"], "DARK HERE.  HOLD AWAY FROM ANYTHING ELSE TO LIGHT YOUR TORCH", "interact")


func _on_event(sim: Sim, d: Delver, e: Dictionary) -> void:
	var slot := d.slot
	match String(e.get("type", "")):
		"orb":
			var owner := int(e.get("owner", -1))
			if owner == -1 or owner == slot:
				offer("orb", [], "AN ESSENCE ORB.  WALK INTO IT TO ABSORB ITS SKILL")
		"absorb":
			if int(e.get("slot", -1)) == slot:
				var index := int(e.get("index", 0))
				var action := ESSENCE_ACTIONS[index % 3]
				var keys: Array = [action] if index < 3 else ["skill_page", action]
				offer("essence_key", keys, "YOUR NEW ESSENCE SKILL.  IT SPENDS SOUL, THE VIOLET BAR", action)
		"level":
			if int(e.get("slot", -1)) == slot:
				offer("level", [], "LEVEL UP: A NEW ESSENCE SLOT.  ABSORB ANOTHER ORB TO FILL IT")
		"quake":
			offer("quake", [], "A RIFT'S MOUTH OPENS ON THIS FLOOR.  A VIOLET ARROW POINTS TO IT WHEN YOU ARE NEAR")
		"curse":
			if int(e.get("slot", -1)) == slot:
				offer("curse", [], "CURSED.  EACH STACK WEAKENS YOU; AT 15 STACKS YOU ARE WITHERED")
		"death":
			var target := int(e.get("target", -1))
			if target >= 0 and target < sim.delvers.size() and target != slot and d.alive():
				offer("ally_down", [], "AN ALLY FELL.  THEIR HAUL LIES WITH THEIR REMAINS")
		"trap_seen":
			offer("trap", ["interact"], "A TRAP.  WALK ROUND IT, OR HOLD BESIDE IT TO DISARM IT", "interact")
		"hunger":
			if int(e.get("slot", -1)) == slot and String(e.get("state", "")) != "fed" and _button_of(d, "ration") == 0 and d.held_count("ration") > 0:
				offer("rummage", ["skill_page", "item_1"], "HOLD %s AND PRESS %s TO RUMMAGE A RATION ONTO BUTTON 1, THEN PRESS %s TO EAT" % [
						InputCapture.key_name("skill_page"), InputCapture.key_name("item_1"), InputCapture.key_name("item_1")])


## The first living slot: the one whose Interact channels the mouth (Sim._step_opening).
static func _leader(sim: Sim) -> int:
	for d in sim.delvers:
		if d.alive():
			return d.slot
	return -1


static func _monster(sim: Sim, id: int) -> Monster:
	for m in sim.monsters:
		if m.id == id:
			return m
	return null


static func _near_monster(sim: Sim, me: Vector2, px: float) -> bool:
	for m in sim.monsters:
		if m.alive() and not m.hidden and me.distance_to(Vector2(Fx.to_float(m.x), Fx.to_float(m.y))) < px:
			return true
	return false


## The item button (1 or 2) holding this stack with some left, or 0.
static func _button_of(d: Delver, id: String) -> int:
	for b in d.buttons.size():
		if d.buttons[b] == id and d.held_count(id) > 0:
			return b + 1
	return 0


static func _essence_keys() -> String:
	return "%s %s %s" % [InputCapture.key_name("skill_1"), InputCapture.key_name("skill_2"), InputCapture.key_name("skill_4")]


## Inside a room the floor leaves unlit (the outer edge), by the layout's rooms.
static func _in_dark(sim: Sim, me: Vector2) -> bool:
	for r: Dictionary in sim.layout.get("rooms", []):
		if Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"])).has_point(me):
			return not bool(r.get("lit", true))
	return false
