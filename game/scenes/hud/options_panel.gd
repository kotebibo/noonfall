class_name OptionsPanel
extends Control
## Sound, screen and controls, on two pages. SOUND AND SCREEN: the five volumes of the mixer (master,
## music, effects, voices, interface), mute, screen shake (Controls and Feel: at most 2 px, and it can
## be turned off), the floors' Darkness (T-149: from the floor's own mood at 100% down to none, for
## eyes that need more light; the rule's dark of an unlit place never changes) and the first-time
## hints (on or off, or every hint shown again). CONTROLS: every
## keyboard and mouse binding, rebound by clicking it and pressing the new key or button (Esc keeps
## the old one), and a reset to the defaults; pads keep their buttons. Every change is kept at once:
## sound in user://settings.cfg by the Sound autoload, keys in user://controls.cfg by InputCapture,
## hints in user://hints.cfg. Opened from the title, and with Esc in a run (the run does not pause:
## the Hollow never waits).

signal closed()

const WIDTH := 300

var _sliders: Dictionary = {}     # group -> HSlider
var _values: Dictionary = {}      # group -> its percent label
var _mute: CheckBox
var _shake: CheckBox
var _darkness: HSlider
var _hints: CheckBox
var _sound_page: VBoxContainer
var _keys_page: VBoxContainer
var _tab_sound: Button
var _tab_keys: Button
var _close_button: Button = null
var _key_buttons: Dictionary = {}  # action -> Button
var _capturing: String = ""        # the action waiting for its new key, or ""


func _enter_tree() -> void:
	InputCapture.suspended += 1


func _exit_tree() -> void:
	InputCapture.suspended = maxi(0, InputCapture.suspended - 1)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	InputCapture.ensure_actions()
	var veil := ColorRect.new()
	veil.color = Color(UiKit.INK, 0.72)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var card := UiKit.panel("ui/lobby_panel", 8)
	centre.add_child(card)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(WIDTH, 0)
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 4)
	col.add_child(tabs)
	_tab_sound = _tab(tabs, "Sound and screen", false)
	_tab_keys = _tab(tabs, "Controls", true)
	_sound_page = _build_sound()
	col.add_child(_sound_page)
	_keys_page = _build_keys()
	col.add_child(_keys_page)
	var note := UiKit.label("KEPT ON THIS MACHINE. THE RUN DOES NOT PAUSE.", UiKit.STEEL, true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(_close)
	col.add_child(close)
	_close_button = close
	_page(false)
	close.grab_focus()


func _tab(parent: Control, text: String, keys: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.pressed.connect(func() -> void: _page(keys))
	parent.add_child(b)
	return b


## Opens on the controls page (the screenshot harness's --controls).
func show_controls() -> void:
	_page(true)


func _page(keys: bool) -> void:
	_sound_page.visible = not keys
	_keys_page.visible = keys
	_tab_sound.button_pressed = not keys
	_tab_keys.button_pressed = keys
	_stop_capture()


func _build_sound() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 4)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 3)
	page.add_child(grid)
	var d := SoundDirector.find()
	for group: String in SoundDirector.GROUPS:
		grid.add_child(UiKit.label(String(SoundDirector.GROUP_NAMES[group]).to_upper(), UiKit.ICE, true))
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 100
		s.step = 5
		s.custom_minimum_size = Vector2(190, 10)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value = roundf(float(d.volumes.get(group, 1.0)) * 100.0) if d != null else 100.0
		grid.add_child(s)
		var v := UiKit.label("%d%%" % int(s.value), UiKit.WHITE, true)
		v.custom_minimum_size = Vector2(26, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(v)
		_sliders[group] = s
		_values[group] = v
		s.value_changed.connect(func(value: float) -> void:
			v.text = "%d%%" % int(value)
			var dd := SoundDirector.find()
			if dd != null:
				dd.set_volume(group, value / 100.0)
				if group != "music" and group != "master":
					dd.ui("click", -4.0))     # hear the level being set
	_add_darkness(d, grid)
	_mute = CheckBox.new()
	_mute.text = "Mute everything"
	_mute.button_pressed = d.muted if d != null else false
	_mute.toggled.connect(func(on: bool) -> void:
		var dd := SoundDirector.find()
		if dd != null:
			dd.set_muted(on))
	page.add_child(_mute)
	_shake = CheckBox.new()
	_shake.text = "Screen shake (2 px at most)"
	_shake.button_pressed = d.shake if d != null else WorldView.shake_enabled
	_shake.toggled.connect(func(on: bool) -> void:
		var dd := SoundDirector.find()
		if dd != null:
			dd.set_shake(on)
		else:
			WorldView.shake_enabled = on)
	page.add_child(_shake)
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 6)
	page.add_child(hint_row)
	_hints = CheckBox.new()
	_hints.text = "First-time hints"
	_hints.button_pressed = Hints.enabled()
	_hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hints.toggled.connect(func(on: bool) -> void:
		Hints.set_enabled(on)
		PlaytestLog.remark("hints", {"enabled": on}))
	hint_row.add_child(_hints)
	var again := Button.new()
	again.text = "Show every hint again"
	again.pressed.connect(func() -> void:
		Hints.reset()
		Hints.set_enabled(true)
		_hints.set_pressed_no_signal(true)
		again.text = "Every hint is new again"
		PlaytestLog.remark("hints_reset"))
	hint_row.add_child(again)
	return page


## The Darkness row, in the sliders' grid: 100% is the floor's own mood (the default), lower is lighter.
func _add_darkness(d: SoundDirector, grid: GridContainer) -> void:
	grid.add_child(UiKit.label("DARKNESS", UiKit.ICE, true))
	_darkness = HSlider.new()
	_darkness.min_value = 0
	_darkness.max_value = 100
	_darkness.step = 5
	_darkness.custom_minimum_size = Vector2(190, 10)
	_darkness.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_darkness.value = roundf((d.darkness if d != null else DarkLayer.darkness_setting) * 100.0)
	_darkness.tooltip_text = "How dark the floors' lit places are. Lower is lighter; unlit places stay dark."
	grid.add_child(_darkness)
	var v := UiKit.label("%d%%" % int(_darkness.value), UiKit.WHITE, true)
	v.custom_minimum_size = Vector2(26, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(v)
	_darkness.value_changed.connect(func(value: float) -> void:
		v.text = "%d%%" % int(value)
		var dd := SoundDirector.find()
		if dd != null:
			dd.set_darkness(value / 100.0)
		else:
			DarkLayer.darkness_setting = value / 100.0
		PlaytestLog.remark("darkness", {"value": int(value)}))


func _build_keys() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 4)
	var head := UiKit.label("CLICK A KEY, THEN PRESS THE NEW KEY OR MOUSE BUTTON.  ESC KEEPS THE OLD ONE.", UiKit.ICE, true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 2)
	page.add_child(grid)
	var normal := UiKit.flat(UiKit.DEEP, UiKit.SLATE, 1, 2)
	var hover := UiKit.flat(UiKit.SLATE, UiKit.ICE, 1, 2)
	var waiting := UiKit.flat(UiKit.MAROON, UiKit.LANTERN, 1, 2)
	for row: Array in InputCapture.REBINDABLE:
		var action := String(row[0])
		var name := UiKit.label(String(row[1]).to_upper(), UiKit.ICE, true)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name)
		var b := Button.new()
		b.custom_minimum_size = Vector2(66, 11)
		b.add_theme_font_override("font", UiKit.font_small())
		b.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", waiting)
		b.add_theme_stylebox_override("focus", hover)
		b.pressed.connect(func() -> void: _start_capture(action))
		grid.add_child(b)
		_key_buttons[action] = b
	var reset := Button.new()
	reset.text = "Reset to the defaults"
	reset.pressed.connect(func() -> void:
		InputCapture.reset_bindings()
		PlaytestLog.remark("rebind_reset")
		_refresh_keys())
	page.add_child(reset)
	var pads := UiKit.label("A PAD KEEPS ITS OWN BUTTONS.  ESC ALWAYS OPENS THIS PANEL.", UiKit.STEEL, true)
	pads.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(pads)
	_refresh_keys()
	return page


func _refresh_keys() -> void:
	for action: String in _key_buttons:
		var b: Button = _key_buttons[action]
		var waiting := action == _capturing
		b.text = "PRESS A KEY" if waiting else InputCapture.key_name(action)
		b.add_theme_color_override("font_color", UiKit.LANTERN if waiting else UiKit.WHITE)


func _start_capture(action: String) -> void:
	_capturing = action
	_refresh_keys()


func _stop_capture() -> void:
	_capturing = ""
	if not _key_buttons.is_empty():
		_refresh_keys()


## While a binding waits for its key, the next key or mouse button press is it (Esc keeps the old).
func _input(event: InputEvent) -> void:
	if _capturing.is_empty():
		return
	var key := event as InputEventKey
	var mouse := event as InputEventMouseButton
	if key != null and key.pressed and not key.echo:
		get_viewport().set_input_as_handled()
		if key.keycode == KEY_ESCAPE:
			_stop_capture()
			return
		_bind(key)
	elif mouse != null and mouse.pressed and mouse.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE,
			MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		get_viewport().set_input_as_handled()
		_bind(mouse)


func _bind(event: InputEvent) -> void:
	var action := _capturing
	InputCapture.rebind(action, event)
	PlaytestLog.remark("rebind", {"action": action, "to": InputCapture.key_name(action)})
	_capturing = ""
	_refresh_keys()
	var d := SoundDirector.find()
	if d != null:
		d.ui("confirm", -6.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()


## Opens the panel over `parent` (a screen or the HUD's layer), once.
## A way out above Close (an offline practice run's "Leave the run"), once.
func add_leave(words: String, action: Callable) -> void:
	if _close_button == null or has_meta("leave"):
		return
	set_meta("leave", true)
	var b := Button.new()
	b.text = words
	b.pressed.connect(func() -> void:
		queue_free()
		action.call())
	_close_button.add_sibling(b)
	_close_button.get_parent().move_child(b, _close_button.get_index())


static func open(parent: Node) -> OptionsPanel:
	for child in parent.get_children():
		if child is OptionsPanel:
			return child
	var p := OptionsPanel.new()
	parent.add_child(p)
	PlaytestLog.remark("options")
	return p
