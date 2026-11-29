class_name InputCapture
extends Node
## Turns keyboard, mouse and gamepad into the 4-byte input record (contract C2).
## Actions are registered here at start-up instead of in project.godot, so bindings are
## readable in one place and never cause merge conflicts in the project file.

const DEADZONE := 0.25           # Controls and Feel: left stick dead zone 25%
const TRIGGER_PRESS := 0.5

## The default mappings of Controls and Feel.
## action -> [keys], [mouse buttons], [joypad buttons], [joypad trigger axes]
const BINDINGS := {
	"move_left": [[KEY_A, KEY_LEFT], [], [], []],
	"move_right": [[KEY_D, KEY_RIGHT], [], [], []],
	"move_up": [[KEY_W, KEY_UP], [], [], []],
	"move_down": [[KEY_S, KEY_DOWN], [], [], []],
	"attack": [[], [MOUSE_BUTTON_LEFT], [JOY_BUTTON_RIGHT_SHOULDER], []],
	"heavy_guard": [[], [MOUSE_BUTTON_RIGHT], [], [JOY_AXIS_TRIGGER_RIGHT]],
	"dodge": [[KEY_SPACE], [], [JOY_BUTTON_LEFT_SHOULDER], []],
	"interact": [[KEY_F], [], [JOY_BUTTON_DPAD_DOWN], []],
	"skill_1": [[KEY_Q], [], [JOY_BUTTON_A], []],          # essence active 1
	"skill_2": [[KEY_E], [], [JOY_BUTTON_B], []],          # essence active 2
	"skill_3": [[KEY_R], [], [JOY_BUTTON_X], []],          # the class active (Delver.ACTIVE_KEY)
	"skill_4": [[KEY_C], [], [JOY_BUTTON_Y], []],          # essence active 3
	"item_1": [[KEY_1], [], [JOY_BUTTON_DPAD_LEFT], []],
	"item_2": [[KEY_2], [], [JOY_BUTTON_DPAD_RIGHT], []],
	"skill_page": [[KEY_SHIFT], [], [], [JOY_AXIS_TRIGGER_LEFT]],
	"ping": [[], [MOUSE_BUTTON_MIDDLE], [JOY_BUTTON_DPAD_UP], []],
	"map": [[KEY_M], [], [JOY_BUTTON_BACK], []],              # the whole map (presentation only)
}

const LOW_BITS := {
	"attack": SimInput.ATTACK, "heavy_guard": SimInput.HEAVY_GUARD, "dodge": SimInput.DODGE,
	"interact": SimInput.INTERACT, "skill_1": SimInput.SKILL_1, "skill_2": SimInput.SKILL_2,
	"skill_3": SimInput.SKILL_3, "skill_4": SimInput.SKILL_4,
}
const HIGH_BITS := {
	"item_1": SimInput.ITEM_1, "item_2": SimInput.ITEM_2, "skill_page": SimInput.SKILL_PAGE, "ping": SimInput.PING,
}

## The keyboard and mouse controls in the order the controls card lists them: a label and the
## actions whose first key or button it shows.
const CARD: Array = [
	["MOVE", ["move_up", "move_left", "move_down", "move_right"]],
	["AIM", []],
	["ATTACK", ["attack"]],
	["HEAVY / GUARD", ["heavy_guard"]],
	["ROLL", ["dodge"]],
	["ESSENCES", ["skill_1", "skill_2", "skill_4"]],
	["CLASS ACTIVE", ["skill_3"]],
	["INTERACT", ["interact"]],
	["PAGE", ["skill_page"]],
	["ITEMS", ["item_1", "item_2"]],
	["PING", ["ping"]],
	["MAP", ["map"]],
]
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "LEFT CLICK", MOUSE_BUTTON_RIGHT: "RIGHT CLICK", MOUSE_BUTTON_MIDDLE: "MIDDLE CLICK",
}

## Where rebound keys and buttons are kept between sessions (a check points it elsewhere).
const CONTROLS_PATH := "user://controls.cfg"
static var controls_path: String = CONTROLS_PATH
## The actions a player may rebind, in the order the Controls page lists them, with their names.
const REBINDABLE: Array = [
	["move_up", "Move up"], ["move_left", "Move left"], ["move_down", "Move down"], ["move_right", "Move right"],
	["attack", "Attack"], ["heavy_guard", "Heavy / guard"], ["dodge", "Roll (hold: sprint)"],
	["interact", "Interact (hold)"], ["skill_1", "Essence 1"], ["skill_2", "Essence 2"], ["skill_4", "Essence 3"],
	["skill_3", "Class skill"], ["skill_page", "Skill page (hold)"], ["item_1", "Item 1"], ["item_2", "Item 2"],
	["ping", "Ping"], ["map", "Map"],
]

## Rebinds made this session, for the playtest log: [{action, from, to}].
static var rebinds: Array[Dictionary] = []
## Goes up whenever a binding changes, so what shows key names can tell when to read them again.
static var version: int = 0
## Panels open over a run (sound, screen and controls): while any is, the delver stands still and a
## click on the panel is never an attack. The run itself goes on.
static var suspended: int = 0


## Where the local delver is on screen, set by the world view; the mouse aims from here.
var aim_origin: Vector2 = Vector2.ZERO
var _aim: int = 0
var _latched_low: int = 0
var _latched_high: int = 0


func _ready() -> void:
	ensure_actions()


## Registers every action with its default keys, buttons and pad inputs, then applies the
## player's own keyboard and mouse bindings from CONTROLS_PATH. Safe to call more than once.
static func ensure_actions() -> void:
	var added := false
	for action: String in BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, DEADZONE)
		_add_defaults(action, true)
		added = true
	if added:
		_load_saved()


static func _add_defaults(action: String, pads: bool) -> void:
	var b: Array = BINDINGS[action]
	for key: int in b[0]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key as Key
		InputMap.action_add_event(action, ev)
	for button: int in b[1]:
		var mev := InputEventMouseButton.new()
		mev.button_index = button as MouseButton
		InputMap.action_add_event(action, mev)
	if not pads:
		return
	for pad: int in b[2]:
		var jev := InputEventJoypadButton.new()
		jev.button_index = pad as JoyButton
		InputMap.action_add_event(action, jev)
	for axis: int in b[3]:
		var aev := InputEventJoypadMotion.new()
		aev.axis = axis as JoyAxis
		aev.axis_value = 1.0
		InputMap.action_add_event(action, aev)
		InputMap.action_set_deadzone(action, TRIGGER_PRESS)


## The keyboard and mouse inputs of an action (pads are left as they are).
static func desk_events(action: String) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	if not InputMap.has_action(action):
		return out
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			out.append(ev)
	return out


## Binds `event` (a key or a mouse button) to `action` as its one desk input, keeping its pad
## inputs. Another action holding the same input loses it, so one press never means two things.
## Saved at once.
static func rebind(action: String, event: InputEvent) -> void:
	ensure_actions()
	var from := key_name(action)
	var bound: InputEvent = null
	if event is InputEventKey:
		var k := InputEventKey.new()
		var code := (event as InputEventKey).physical_keycode
		k.physical_keycode = code if code != KEY_NONE else (event as InputEventKey).keycode
		bound = k
	elif event is InputEventMouseButton:
		var m := InputEventMouseButton.new()
		m.button_index = (event as InputEventMouseButton).button_index
		bound = m
	if bound == null:
		return
	for other: String in BINDINGS:
		for ev in desk_events(other):
			if _same(ev, bound):
				InputMap.action_erase_event(other, ev)
	for ev in desk_events(action):
		InputMap.action_erase_event(action, ev)
	InputMap.action_add_event(action, bound)
	rebinds.append({"action": action, "from": from, "to": key_name(action)})
	version += 1
	save_bindings()


## Every action back to the keys of Controls and Feel.
static func reset_bindings() -> void:
	ensure_actions()
	for action: String in BINDINGS:
		for ev in desk_events(action):
			InputMap.action_erase_event(action, ev)
		_add_defaults(action, false)
	rebinds.append({"action": "all", "from": "custom", "to": "defaults"})
	version += 1
	save_bindings()


static func save_bindings() -> void:
	var cfg := ConfigFile.new()
	for action: String in BINDINGS:
		var list: PackedStringArray = []
		for ev in desk_events(action):
			if ev is InputEventKey:
				list.append("key:%d" % int((ev as InputEventKey).physical_keycode))
			elif ev is InputEventMouseButton:
				list.append("mouse:%d" % int((ev as InputEventMouseButton).button_index))
		cfg.set_value("bindings", action, list)
	cfg.save(controls_path)


static func _load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(controls_path) != OK or not cfg.has_section("bindings"):
		return
	for action: String in cfg.get_section_keys("bindings"):
		if not BINDINGS.has(action):
			continue
		var list: Variant = cfg.get_value("bindings", action, [])
		if not (list is PackedStringArray or list is Array):
			continue
		for ev in desk_events(action):
			InputMap.action_erase_event(action, ev)
		for item: Variant in list:
			var parts := String(item).split(":")
			if parts.size() != 2 or not parts[1].is_valid_int():
				continue
			if parts[0] == "key":
				var k := InputEventKey.new()
				k.physical_keycode = int(parts[1]) as Key
				InputMap.action_add_event(action, k)
			elif parts[0] == "mouse":
				var m := InputEventMouseButton.new()
				m.button_index = int(parts[1]) as MouseButton
				InputMap.action_add_event(action, m)


static func _same(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return (a as InputEventKey).physical_keycode == (b as InputEventKey).physical_keycode
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false


## The name of one input, in capitals, as the keyboard's own layout prints it: "SPACE", "LEFT CLICK".
static func event_name(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var code := (ev as InputEventKey).physical_keycode
		if code == KEY_NONE:
			return OS.get_keycode_string((ev as InputEventKey).keycode).to_upper()
		# The key's own label in the keyboard's layout (a headless run has no keyboard to ask, and the
		# web's display server cannot: it would print an error each time).
		var shown := KEY_NONE if DisplayServer.get_name() == "headless" or OS.has_feature("web") else DisplayServer.keyboard_get_keycode_from_physical(code)
		return OS.get_keycode_string(shown if shown != KEY_NONE else code).to_upper()
	if ev is InputEventMouseButton:
		var b := int((ev as InputEventMouseButton).button_index)
		return String(MOUSE_NAMES.get(b, "MOUSE %d" % b))
	return "-"


## The first key or mouse button bound to an action now (after any rebinding), in capitals.
static func key_name(action: String) -> String:
	ensure_actions()
	var evs := desk_events(action)
	if evs.is_empty():
		return "UNBOUND"
	return event_name(evs[0])


## The controls card's rows, [label, keys], read from the bindings in play (the player's own
## after rebinding) so the card always shows the keys that play: "MOVE" -> "WASD", "ESSENCES" -> "Q E C".
static func card_rows() -> Array[PackedStringArray]:
	ensure_actions()
	var rows: Array[PackedStringArray] = []
	for row: Array in CARD:
		var actions: Array = row[1]
		var names: PackedStringArray = []
		for action: String in actions:
			names.append(key_name(action))
		var keys := "MOUSE"
		if row[0] == "MOVE":
			var short := true
			for n in names:
				short = short and n.length() == 1
			keys = "".join(names) if short else " ".join(names)
		elif not names.is_empty():
			keys = " ".join(names)
		rows.append(PackedStringArray([String(row[0]), keys]))
	return rows


## The first key (or else mouse button) bound to an action by default, in capitals.
static func first_input_name(action: String) -> String:
	var b: Array = BINDINGS.get(action, [[], [], [], []])
	if not (b[0] as Array).is_empty():
		return OS.get_keycode_string(int(b[0][0]) as Key).to_upper()
	if not (b[1] as Array).is_empty():
		return String(MOUSE_NAMES.get(int(b[1][0]), "MOUSE"))
	return "-"


## A tap that starts and ends between two records must still be seen once, so presses are
## latched here and cleared when a record is taken.
func _input(event: InputEvent) -> void:
	if suspended > 0:
		return
	for action: String in LOW_BITS:
		if event.is_action_pressed(action):
			_latched_low |= int(LOW_BITS[action])
	for action: String in HIGH_BITS:
		if event.is_action_pressed(action):
			_latched_high |= int(HIGH_BITS[action])


## The record for this moment. Call once per frame and hand it to the RunDriver.
func take_record() -> PackedByteArray:
	if suspended > 0:
		_latched_low = 0
		_latched_high = 0
		return SimInput.pack(0, _aim, 0, 0)
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if dir == Vector2.ZERO and stick.length() > DEADZONE:
		dir = stick
	var move := 0
	if dir != Vector2.ZERO:
		move = (roundi(dir.angle() / TAU * 16.0) & 15) + 1
	var right := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if right.length() > DEADZONE:
		_aim = roundi(right.angle() / TAU * 256.0) & 255
	else:
		var to_mouse := get_viewport().get_mouse_position() - aim_origin
		if to_mouse.length() > 2.0:
			_aim = roundi(to_mouse.angle() / TAU * 256.0) & 255
	var low := _latched_low
	var high := _latched_high
	for action: String in LOW_BITS:
		if Input.is_action_pressed(action):
			low |= int(LOW_BITS[action])
	for action: String in HIGH_BITS:
		if Input.is_action_pressed(action):
			high |= int(HIGH_BITS[action])
	_latched_low = 0
	_latched_high = 0
	return SimInput.pack(move, _aim, low, high)
