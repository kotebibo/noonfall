class_name BellPanel
extends PanelContainer
## The next Bell, in the lobby (T-072; C5 GET /api/bells/next, C12): when it rings, the gate's
## countdown on the gate bar (shut: the time until it opens; open: what is left of its five
## minutes, the fill turning to closing and then last), and when Floor 1 closes. When the gate
## opens the Bell rings: its stinger, with the bell swinging and the words as its visual twin.
## It reads the server's answer when the route answers and the fixed schedule otherwise
## (Bell b rings at b x 1,800 s UTC), and asks again at each Bell.

const ASK_TIMEOUT_S := 3.0
const CLOSING_S := 60.0          # the fill turns to "closing" for the gate's last minute
const LAST_S := 10.0             # and to "last" for its last ten seconds

var _next: Dictionary = {}
var _asked_for: int = -1         # the Bell last asked about
var _was_open: bool = false
var _ringing: float = 0.0
var _bell: TextureRect
var _gate_icon: TextureRect
var _title: Label
var _gate_line: Label
var _floor_line: Label
var _bar: HudBar
var _room_bell: int = 0          # the room's own Bell (C4 lobby "bell"), 0 when it has none


func _ready() -> void:
	add_theme_stylebox_override("panel", UiKit.nine("ui/lobby_panel", 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_bell = TextureRect.new()
	_bell.texture = UiKit.frame("ui/bell_bell", 0)
	_bell.custom_minimum_size = Vector2(24, 24)
	_bell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_bell)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_title = UiKit.label("THE NEXT BELL", UiKit.WHITE)
	col.add_child(_title)
	var gate_row := HBoxContainer.new()
	gate_row.add_theme_constant_override("separation", 4)
	col.add_child(gate_row)
	_gate_icon = UiKit.icon("ui/bell_gate_shut", 16)
	gate_row.add_child(_gate_icon)
	_bar = HudBar.make("ui/bell_fill_open", 160, 10)
	_bar.frame_key = "ui/bell_gate_frame"
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gate_row.add_child(_bar)
	_gate_line = UiKit.label("", UiKit.ICE, true)
	_gate_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gate_row.add_child(_gate_line)
	_floor_line = UiKit.label("", UiKit.STEEL, true)
	col.add_child(_floor_line)
	_next = BellClock.schedule(_now())
	_was_open = bool(BellClock.gate_state(_next, _now())["open"])     # a gate already open rang before
	_ask()
	_show()


## The room's Bell from the lobby message (C4 as amended), once the relay sends it.
func set_room_bell(bell: int) -> void:
	_room_bell = bell
	_show()


## The Bell a party post is made for: the open Bell, or the next (C5 POST /api/rooms {bell}).
func next_bell() -> int:
	return int(_next.get("bell", 0))


static func _now() -> float:
	return Time.get_unix_time_from_system()


## GET /api/bells/next; without the route (or the server) the schedule stands.
func _ask() -> void:
	var bell := int(_next.get("bell", 0))
	if bell == _asked_for:
		return
	_asked_for = bell
	var res: Dictionary = await Api.get_json("/api/bells/next", ASK_TIMEOUT_S)
	if not is_inside_tree():
		return
	var got := BellClock.from_api(res.get("data"))
	if bool(res.get("ok", false)) and not got.is_empty():
		_next = got
		_show()


func _process(delta: float) -> void:
	var now := _now()
	var gate := BellClock.gate_state(_next, now)
	var open := bool(gate["open"])
	if not open and now >= float((_next.get("gate", {}) as Dictionary).get("closes", 0)):
		# This Bell's gate has shut: the next Bell.
		_next = BellClock.schedule(now)
		_ask()
		gate = BellClock.gate_state(_next, now)
		open = bool(gate["open"])
	if open and not _was_open:
		_ring()
	_was_open = open
	if _ringing > 0.0:
		_ringing -= delta
		var frames := UiKit.frame_count("ui/bell_bell")
		_bell.texture = UiKit.frame("ui/bell_bell", int((1.0 - _ringing / 3.0) * 8.0 * float(frames)) % maxi(1, frames))
		if _ringing <= 0.0:
			_bell.texture = UiKit.frame("ui/bell_bell", 0)
	_show_gate(gate)


## The gate opens: the Bell rings (its stinger), and the bell swings for its three tolls.
func _ring() -> void:
	_ringing = 3.0
	var d := SoundDirector.find()
	if d != null:
		d.stinger("bell")


func _show() -> void:
	if _title == null:
		return
	var bell := int(_next.get("bell", 0))
	var label := "THE BELL OF %s" % BellClock.utc_hm(float(_next.get("ts", 0)))
	if _room_bell > 0 and _room_bell != bell:
		label = "THIS ROOM'S BELL: %s" % BellClock.utc_hm(float(_room_bell * BellClock.PERIOD_S))
	_title.text = label
	var parts: PackedStringArray = []
	for f: Dictionary in _next.get("floors", []):
		var closes := float(f.get("closesTs", float(_next.get("ts", 0)) + float(f.get("closeTick", 0)) / BellClock.TICKS_PER_S))
		parts.append("FLOOR %d CLOSES %s" % [int(f.get("floor", 0)), BellClock.utc_hm(closes)])
	if String(_next.get("source", "")) == "clock":
		parts.append("BY THIS MACHINE'S CLOCK")
	_floor_line.text = "  /  ".join(parts)


func _show_gate(gate: Dictionary) -> void:
	var secs := float(gate["seconds"])
	if bool(gate["open"]):
		_gate_icon.texture = UiKit.tex("ui/bell_gate_open")
		_bar.set_fill("ui/bell_fill_last" if secs <= LAST_S else ("ui/bell_fill_closing" if secs <= CLOSING_S else "ui/bell_fill_open"))
		_bar.set_value(int(float(gate["fill"]) * 1000.0), 1000)
		_gate_line.text = "THE GATE IS OPEN  %s" % BellClock.span(secs)
		_gate_line.add_theme_color_override("font_color", UiKit.SIGNAL if secs <= LAST_S else (UiKit.LANTERN if secs <= CLOSING_S else UiKit.VENOM))
	else:
		_gate_icon.texture = UiKit.tex("ui/bell_gate_shut")
		_bar.set_value(0, 1)
		_gate_line.text = "THE GATE OPENS IN %s" % BellClock.span(secs)
		_gate_line.add_theme_color_override("font_color", UiKit.ICE)
