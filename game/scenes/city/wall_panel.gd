extends CityPanel
## The Noon Wall in the First Gateward (Dunmarrow rule 5, Character Records, C5 M2
## GET /api/epitaphs): the dead by level, then the most recent, each with its cause (the Hollow,
## the Tithe, a surrender), the tick and the input hash that let anyone re-run its last descent,
## and an heir's arrow where one character's heir rolled the next (C19 lineage).

var _epitaphs: Array = []
var _loaded: bool = false
var _unavailable: bool = false


func build() -> void:
	var head := hbox()
	head.add_child(UiKit.icon("ui/wall_wreath", 16))
	heading("The Noon Wall", head)
	spacer(head)
	var candle := TextureRect.new()
	candle.texture = UiKit.frame("ui/wall_candle", int(Time.get_ticks_msec() / 400) % 2)
	head.add_child(candle)
	if not _loaded:
		_loaded = true
		_load()
		text("Reading the wall...", null, UiKit.STEEL)
		return
	text("The dead of every wallet, by level and then the most recent. Each names how it ended; a death in the Hollow keeps the input hash that re-runs it.", null, UiKit.STEEL)
	if _unavailable:
		unavailable("The wall's epitaphs (GET /api/epitaphs):", "they wait on the chain's character history index (T-069).")
		return
	var list := scroll_list(null, 240)
	if _epitaphs.is_empty():
		list.add_child(UiKit.label("THE WALL IS BARE.", UiKit.STEEL, true))
	var parents := {}
	for e: Dictionary in _epitaphs:
		if e.get("parent") is String:
			parents[String(e["parent"])] = String(e.get("name", ""))
	for e: Dictionary in _epitaphs:
		_plaque(list, e, String(parents.get(String(e.get("asset", "")), "")))


func _load() -> void:
	var res: Dictionary = await CityService.get_route("/api/epitaphs?limit=50")
	if not is_inside_tree():
		return
	_epitaphs = ((res["data"] as Dictionary).get("epitaphs", []) as Array) if bool(res["ok"]) and res["data"] is Dictionary else []
	_unavailable = CityService.is_unavailable(res)
	if not bool(res["ok"]) and not _unavailable:
		say(CityService.words(res), UiKit.SIGNAL)
	refresh()


## How a death reads: the Hollow by its monster, the Tithe (65,281), a surrender (65,282).
static func cause_words(cause: Variant) -> Array:
	var c := str(cause)
	if c == "tithe" or c == "65281":
		return ["CONDEMNED FOR THE TITHE", "ui/wall_cause_tithe"]
	if c == "surrender" or c == "65282":
		return ["GIVEN UP BY ITS OWNER", "ui/wall_cause_tithe"]
	if c == "gift" or c == "65283":
		return ["THE LAST GIFT", "ui/wall_cause_gift"]
	var name := String(Content.monster(c).get("name", c.replace("_", " ")))
	return ["IN THE HOLLOW, TO " + name.to_upper() if not c.is_empty() else "IN THE HOLLOW", "ui/wall_cause_hollow"]


func _plaque(list: Control, e: Dictionary, heir_name: String) -> void:
	var p := PanelContainer.new()
	var sb := UiKit.nine("ui/wall_plaque")
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	list.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	p.add_child(row)
	var face := TextureRect.new()
	face.texture = UiKit.face(String(e.get("race", "")), String(e.get("class", "")), 0, true)
	face.custom_minimum_size = Vector2(22, 22)
	row.add_child(face)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var race := String(e.get("race", ""))
	var cls := String(e.get("class", ""))
	col.add_child(fit(UiKit.label("%s  /  %s %s, LEVEL %d" % [String(e.get("name", "")).to_upper(), String(Content.race(race).get("name", race)).to_upper(),
		String(Content.class_def(cls).get("name", cls)).to_upper(), int(e.get("level", 1))], UiKit.WHITE, true)))
	var cause := cause_words(e.get("cause"))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 3)
	col.add_child(line)
	line.add_child(UiKit.icon(String(cause[1]), 12))
	var detail := String(cause[0])
	if int(e.get("tick", 0)) > 0:
		detail += "  /  TICK %d" % int(e["tick"])
	var hash := String(e.get("inputHash", ""))
	if not hash.is_empty():
		detail += "  /  " + UiKit.short(hash, 4)
	line.add_child(fit(UiKit.label(detail, UiKit.ICE, true)))
	if not heir_name.is_empty():
		var heir := HBoxContainer.new()
		heir.add_theme_constant_override("separation", 3)
		col.add_child(heir)
		heir.add_child(UiKit.icon("ui/wall_heir_arrow", 12))
		heir.add_child(UiKit.label("ITS HEIR ROLLED %s" % heir_name.to_upper(), UiKit.LANTERN, true))
	var when := int(e.get("diedTs", 0))
	if when > 0:
		var ago := maxi(0, int(Time.get_unix_time_from_system()) - when)
		var words := "%dH AGO" % (ago / 3600) if ago < 86400 * 2 else "%dD AGO" % (ago / 86400)
		row.add_child(UiKit.label(words, UiKit.STEEL, true))
	var a := String(e.get("asset", ""))
	var link := Button.new()
	link.theme_type_variation = "Ghost"
	link.text = "CHAIN"
	link.tooltip_text = "The epitaph's account on Explorer (devnet)"
	link.pressed.connect(func() -> void: OS.shell_open(UiKit.explorer("address", a)))
	row.add_child(link)
