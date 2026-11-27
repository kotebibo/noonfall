class_name Hud
extends CanvasLayer
## The in-run overlay: the local delver's health and stamina, the run clock, the party,
## and the result banner. Built in code so it has no scene file to conflict over.

var driver: RunDriver = null
var _hp: ColorRect
var _stamina: ColorRect
var _clock: Label
var _party: Label
var _banner: Label


func bind(run_driver: RunDriver) -> void:
	driver = run_driver
	driver.ticked.connect(_on_ticked)
	driver.ended.connect(_on_ended)
	driver.failed.connect(_on_failed)


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_hp = _bar(root, Vector2(12, 12), Color("d8563f"))
	_stamina = _bar(root, Vector2(12, 22), Color("e8c84a"))

	_clock = Label.new()
	_clock.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_clock.position = Vector2(-30, 8)
	_clock.custom_minimum_size = Vector2(60, 0)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_clock)

	_party = Label.new()
	_party.position = Vector2(12, 34)
	_party.add_theme_font_size_override("font_size", 10)
	root.add_child(_party)

	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.position = Vector2(-200, -20)
	_banner.custom_minimum_size = Vector2(400, 40)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 24)
	_banner.visible = false
	root.add_child(_banner)


const BAR_WIDTH := 120.0


## A flat bar: a dark back with a coloured fill whose width is set each tick.
func _bar(parent: Control, at: Vector2, colour: Color) -> ColorRect:
	var back := ColorRect.new()
	back.position = at
	back.size = Vector2(BAR_WIDTH, 6)
	back.color = Color(0, 0, 0, 0.6)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(back)
	var fill := ColorRect.new()
	fill.size = Vector2(BAR_WIDTH, 6)
	fill.color = colour
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(fill)
	return fill


func _on_ticked(sim: Sim) -> void:
	if driver.local_slot < sim.delvers.size():
		var me := sim.delvers[driver.local_slot]
		_hp.size.x = BAR_WIDTH * me.hp / maxi(1, me.max_hp)
		_stamina.size.x = BAR_WIDTH * me.stamina() / maxi(1, me.max_stamina)
	var left := maxi(0, sim.time_limit - sim.tick) / 30
	_clock.text = "%d:%02d" % [left / 60, left % 60]
	var lines: PackedStringArray = []
	for d in sim.delvers:
		lines.append("%s %s  %d/%d" % [">" if d.slot == driver.local_slot else " ", d.class_id, d.hp, d.max_hp])
	_party.text = "\n".join(lines)


func _on_ended(result: Dictionary) -> void:
	_banner.text = "%s  ·  %d ticks  ·  %d deaths\npress Enter" % [String(result["outcome"]).to_upper(), int(result["ticks"]), int(result["deaths"])]
	_banner.visible = true


func _on_failed(reason: String) -> void:
	_banner.text = "Run stopped: %s\npress Enter" % reason
	_banner.visible = true
