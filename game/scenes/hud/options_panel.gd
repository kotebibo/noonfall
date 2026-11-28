class_name OptionsPanel
extends Control
## Sound and screen: the five volumes of the mixer (master, music, effects, voices, interface),
## mute, and screen shake (Controls and Feel: at most 2 px, and it can be turned off). Every change
## is kept at once in user://settings.cfg by the Sound autoload. Opened from the title, and with
## Esc in a run (the run does not pause: the Hollow never waits).

signal closed()

const WIDTH := 220

var _sliders: Dictionary = {}     # group -> HSlider
var _values: Dictionary = {}      # group -> its percent label
var _mute: CheckBox
var _shake: CheckBox


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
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
	var head := UiKit.label("SOUND AND SCREEN", UiKit.WHITE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 3)
	col.add_child(grid)
	var d := SoundDirector.find()
	for group: String in SoundDirector.GROUPS:
		grid.add_child(UiKit.label(String(SoundDirector.GROUP_NAMES[group]).to_upper(), UiKit.ICE, true))
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 100
		s.step = 5
		s.custom_minimum_size = Vector2(120, 10)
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
	_mute = CheckBox.new()
	_mute.text = "Mute everything"
	_mute.button_pressed = d.muted if d != null else false
	_mute.toggled.connect(func(on: bool) -> void:
		var dd := SoundDirector.find()
		if dd != null:
			dd.set_muted(on))
	col.add_child(_mute)
	_shake = CheckBox.new()
	_shake.text = "Screen shake (2 px at most)"
	_shake.button_pressed = d.shake if d != null else WorldView.shake_enabled
	_shake.toggled.connect(func(on: bool) -> void:
		var dd := SoundDirector.find()
		if dd != null:
			dd.set_shake(on)
		else:
			WorldView.shake_enabled = on)
	col.add_child(_shake)
	var note := UiKit.label("KEPT ON THIS MACHINE. THE RUN DOES NOT PAUSE.", UiKit.STEEL, true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(_close)
	col.add_child(close)
	close.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()


## Opens the panel over `parent` (a screen or the HUD's layer), once.
static func open(parent: Node) -> OptionsPanel:
	for child in parent.get_children():
		if child is OptionsPanel:
			return child
	var p := OptionsPanel.new()
	parent.add_child(p)
	return p
