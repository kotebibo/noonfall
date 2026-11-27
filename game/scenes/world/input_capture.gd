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
]
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "LEFT CLICK", MOUSE_BUTTON_RIGHT: "RIGHT CLICK", MOUSE_BUTTON_MIDDLE: "MIDDLE CLICK",
}

## Where the local delver is on screen, set by the world view; the mouse aims from here.
var aim_origin: Vector2 = Vector2.ZERO
var _aim: int = 0
var _latched_low: int = 0
var _latched_high: int = 0


func _ready() -> void:
	for action: String in BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, DEADZONE)
		var b: Array = BINDINGS[action]
		for key: int in b[0]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key as Key
			InputMap.action_add_event(action, ev)
		for button: int in b[1]:
			var mev := InputEventMouseButton.new()
			mev.button_index = button as MouseButton
			InputMap.action_add_event(action, mev)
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


## The controls card's rows, [label, keys], read from BINDINGS so the card always shows the
## keys that play: "MOVE" -> "WASD", "ESSENCES" -> "Q E C".
static func card_rows() -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	for row: Array in CARD:
		var actions: Array = row[1]
		var names: PackedStringArray = []
		for action: String in actions:
			names.append(first_input_name(action))
		var keys := "MOUSE"
		if row[0] == "MOVE":
			keys = "".join(names)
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
	for action: String in LOW_BITS:
		if event.is_action_pressed(action):
			_latched_low |= int(LOW_BITS[action])
	for action: String in HIGH_BITS:
		if event.is_action_pressed(action):
			_latched_high |= int(HIGH_BITS[action])


## The record for this moment. Call once per frame and hand it to the RunDriver.
func take_record() -> PackedByteArray:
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
