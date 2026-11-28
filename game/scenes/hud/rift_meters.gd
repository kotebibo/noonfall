class_name RiftMeters
extends Control
## The local delver's meters of a milestone-4 rift (T-135), over the hunger bar: the Forsworn Curse
## of Sanguine Bastion (its stacks to 15, a mark at each stage, the stage's name and the damage it
## leaves) and the miner's lamp of the Verdigris Shaft (its oil, shuttered or out). Each shows only
## where the rift has it. Read from the Delver's views; never written.

const W := 56

var _curse: Control
var _curse_fill: HudBar
var _curse_text: Label
var _curse_marks: Array[ColorRect] = []
var _lamp: Control
var _lamp_fill: HudBar
var _lamp_text: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curse = Control.new()
	_curse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curse)
	var ci := UiKit.icon("icons/status_forsworn", 10)
	ci.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ci.size = Vector2(10, 10)
	ci.position = Vector2(0, -1)
	_curse.add_child(ci)
	_curse_fill = HudBar.make("ui/hud_fill_health", W, 8)
	_curse_fill.position = Vector2(12, 0)
	_curse.add_child(_curse_fill)
	_curse_text = UiKit.hud_label("", UiKit.SIGNAL)
	_curse_text.position = Vector2(W + 16, 0)
	_curse.add_child(_curse_text)
	_lamp = Control.new()
	_lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lamp)
	var li := UiKit.icon("icons/lantern_heart", 10)
	if UiKit.tex("icons/miner_lamp") != null:
		li = UiKit.icon("icons/miner_lamp", 10)
	li.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	li.size = Vector2(10, 10)
	li.position = Vector2(0, -1)
	_lamp.add_child(li)
	_lamp_fill = HudBar.make("ui/hud_fill_xp", W, 8)
	_lamp_fill.position = Vector2(12, 0)
	_lamp.add_child(_lamp_fill)
	_lamp_text = UiKit.hud_label("", UiKit.LANTERN)
	_lamp_text.position = Vector2(W + 16, 0)
	_lamp.add_child(_lamp_text)
	_curse.visible = false
	_lamp.visible = false


func show_delver(sim: Sim, d: Delver) -> void:
	var fields: Array = sim.rift.get("fields", []) if sim.rift_now != 0 or not sim.bell_descent() else []
	if sim.bell_descent() and sim.rift_now != 0:
		fields = Content.rift_by_number(sim.rift_now).get("fields", [])
	var row := 0
	_curse.visible = fields.has("forsworn")
	if _curse.visible:
		_curse.position = Vector2(0, -row * 10)
		row += 1
		var f: Dictionary = Content.table("fields").get("forsworn", {})
		var top := int(f.get("max", 15))
		_curse_fill.set_value(d.forsworn, top)
		if _curse_marks.is_empty():
			for st: Variant in f.get("stages", []):
				var from := int((st as Dictionary).get("from", 0))
				if from <= 0 or from >= top:
					continue
				var mk := ColorRect.new()
				mk.color = UiKit.INK
				mk.size = Vector2(1, 8)
				mk.position = Vector2(12 + floorf(float(W) * float(from) / float(top)), 0)
				_curse.add_child(mk)
				_curse_marks.append(mk)
		var stage := sim.curse_stage(d)
		var stages: Array = f.get("stages", [])
		var info: Dictionary = stages[clampi(stage, 0, stages.size() - 1)] if not stages.is_empty() else {}
		_curse_text.text = "%s %d/%d  DEALS %d%%" % [String(info.get("name", "clean")).to_upper(), d.forsworn, top, int(info.get("dealt", 100))]
		_curse_text.add_theme_color_override("font_color", UiKit.VENOM if stage == 0 else (UiKit.FLAME if stage < 3 else UiKit.SIGNAL))
	_lamp.visible = d.lamp_oil >= 0
	if _lamp.visible:
		_lamp.position = Vector2(0, -row * 10)
		var oil_max := int((Content.table("fields").get("dark", {}) as Dictionary).get("oil", 5400))
		_lamp_fill.set_value(d.lamp_oil, oil_max)
		var words := "LAMP " + UiKit.clock(d.lamp_oil)
		var colour := UiKit.LANTERN
		if not d.lamp_open:
			words = "SHUTTERED " + UiKit.clock(d.lamp_oil)
			colour = UiKit.ICE
		elif not d.lamp_lit():
			words = "LAMP OUT" if d.lamp_oil > 0 else "NO OIL"
			colour = UiKit.SIGNAL
		elif d.lamp_oil < 900:
			colour = UiKit.FLAME
		_lamp_text.text = words
		_lamp_text.add_theme_color_override("font_color", colour)
