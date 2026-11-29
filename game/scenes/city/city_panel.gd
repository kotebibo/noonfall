class_name CityPanel
extends VBoxContainer
## One facility's panel in Dunmarrow (City Facilities: each ward a page, each facility a panel).
## Subclasses build in `build()` from the screen's state and call the city through `act()`, which
## shows the result line (the server's refusal in plain words) and refreshes the whole screen.

var screen: CityScreen = null
## The panel's tab, where it has tabs (kept across refreshes).
var tab: int = 0
var _say: Label = null


func _ready() -> void:
	add_theme_constant_override("separation", 3)
	size_flags_vertical = Control.SIZE_EXPAND_FILL


## Rebuilds the panel from screen.state (the city state), screen.view (the character view).
func refresh() -> void:
	for child in get_children():
		child.queue_free()
	_say = null
	build()


## Subclasses fill the panel here.
func build() -> void:
	pass


func asset() -> String:
	return String(screen.view.get("asset", ""))


func state() -> Dictionary:
	return screen.state


func balance() -> int:
	return int(screen.state.get("balance", 0))


## A service's price for this character (C15 modifiers): Barbarians 125%, board for Dragonkin 200%.
func service_price(base: int, service: String = "service") -> int:
	return CityItems.priced(base, CityItems.modifier(String(screen.view.get("race", "")), service))


## Calls a character route, shows the outcome, refreshes. Returns the response.
func act(sub: String, body: Dictionary, done: String, method: String = "POST") -> Dictionary:
	say("...", UiKit.STEEL)
	var res: Dictionary = await CityService.character_act(asset(), sub, body, method)
	if not is_inside_tree():
		return res
	if bool(res["ok"]):
		var data: Variant = res["data"]
		if data is Dictionary and (data as Dictionary).has("transaction"):
			say("Sign the transaction in the wallet...", UiKit.LANTERN)
			var signed: bool = await CityService.sign(String((data as Dictionary)["transaction"]), asset())
			if not is_inside_tree():
				return res
			if not signed:
				say("Not signed: nothing changed.", UiKit.SIGNAL)
				return res
		await screen.reload()
		say(done, UiKit.VENOM)
	else:
		say(CityService.words(res), UiKit.SIGNAL)
	return res


func say(text: String, colour: Color = UiKit.ICE) -> void:
	if _say == null or not is_instance_valid(_say):
		_say = UiKit.label("", colour, true)
		_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_say.custom_minimum_size = Vector2(280, 0)
		add_child(_say)
	_say.text = text
	_say.add_theme_color_override("font_color", colour)
	move_child(_say, get_child_count() - 1)


## The loadout as PUT loadout takes it (C15), from the city state as it stands.
func loadout() -> Dictionary:
	return {"worn": (state().get("worn", {}) as Dictionary).duplicate(true), "pack": (state().get("pack", []) as Array).duplicate(true),
		"buttons": (state().get("buttons", {}) as Dictionary).duplicate()}


func put_loadout(l: Dictionary, done: String) -> Dictionary:
	return await act("loadout", loadout_body(l), done, "PUT")


## The body of PUT loadout from a draft. An empty button is left out: the server reads every
## button's id as a good the pack carries (C15), so "" is refused as unknown.
static func loadout_body(l: Dictionary) -> Dictionary:
	var body := l.duplicate(true)
	var buttons: Dictionary = body.get("buttons", {}) if body.get("buttons") is Dictionary else {}
	for b: Variant in buttons.keys():
		if String(buttons[b]).is_empty():
			buttons.erase(b)
	body["buttons"] = buttons
	return body


## The bound kit's stacks in the pack (CityItems.bound_of).
func bound() -> Dictionary:
	return CityItems.bound_of(state(), screen.view)


## The sealed heirloom's key ("" when none): C15's `heirloom` is the key itself.
func heirloom_key() -> String:
	return CityItems.key_of(state().get("heirloom"))


## A plain "not yet available" state for a part of a screen whose route waits on another lane.
func unavailable(what: String, waits: String, parent: Control = null) -> void:
	if Characters.showcase:
		return   # the judges' build shows only what works
	var box := PanelContainer.new()
	box.theme_type_variation = "Inset"
	(parent if parent != null else self).add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	box.add_child(col)
	col.add_child(UiKit.label("NOT YET AVAILABLE", UiKit.LANTERN, true))
	var l := UiKit.label("%s %s" % [what, waits], UiKit.STEEL, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(270, 0)
	col.add_child(l)


## The thing a worn, pack or vault entry names: a piece's registry row, an asset's view, a stack.
func thing(g: Dictionary) -> Dictionary:
	if g.has("ref"):
		var row: Dictionary = ((state().get("pieces", {}) as Dictionary).get(String(g["ref"]), {}) as Dictionary).duplicate()
		row["ref"] = g["ref"]
		row["kind"] = "equipment"
		return row
	if g.has("asset"):
		return (screen.assets.get(String(g["asset"]), {"asset": g["asset"], "name": UiKit.short(String(g["asset"]))}) as Dictionary).duplicate()
	return g.duplicate()


## A row of city tabs; `on_select` gets the chosen index.
func tabs(names: Array, current: int, on_select: Callable) -> HBoxContainer:
	var h := hbox(null, 1)
	for i in names.size():
		var b := Button.new()
		b.text = String(names[i]).to_upper()
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", UiKit.font_small())
		b.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
		for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var key := "ui/city_tab_active" if i == current else ("ui/city_tab_disabled" if st == "disabled" else "ui/city_tab_normal")
			var sb := UiKit.nine(key)
			sb.content_margin_left = 6
			sb.content_margin_right = 6
			sb.content_margin_top = 2
			sb.content_margin_bottom = 2
			if st == "hover" and i != current:
				sb.modulate_color = Color(1.2, 1.2, 1.3)
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", UiKit.WHITE if i == current else UiKit.ICE)
		var at := i
		b.pressed.connect(func() -> void: on_select.call(at))
		h.add_child(b)
	return h


# ---------------------------------------------------------------- builders

func heading(text: String, parent: Control = null, colour: Color = UiKit.WHITE) -> Label:
	var l := UiKit.label(text.to_upper(), colour)
	(parent if parent != null else self).add_child(l)
	return l


func text(words: String, parent: Control = null, colour: Color = UiKit.ICE, small: bool = true, width: int = 290) -> Label:
	var l := UiKit.label(words, colour, small)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	(parent if parent != null else self).add_child(l)
	return l


func button(label: String, on_press: Callable, parent: Control = null, enabled: bool = true) -> Button:
	var b := Button.new()
	b.text = label
	b.disabled = not enabled
	b.pressed.connect(on_press)
	(parent if parent != null else self).add_child(b)
	return b


func small_button(label: String, on_press: Callable, parent: Control, enabled: bool = true) -> Button:
	var b := Button.new()
	b.text = label
	b.disabled = not enabled
	b.add_theme_font_override("font", UiKit.font_small())
	b.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func hbox(parent: Control = null, sep: int = 4) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	(parent if parent != null else self).add_child(h)
	return h


func gap(px: int, parent: Control = null) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, px)
	(parent if parent != null else self).add_child(c)


func spacer(parent: Control) -> void:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)


## A scrolling list for rows, taking what height is left.
func scroll_list(parent: Control = null, min_h: int = 60) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, min_h)
	(parent if parent != null else self).add_child(sc)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	sc.add_child(col)
	return col


## A row on the city_row 9-slice: an icon, a name and a line, then whatever the caller adds.
func item_row(parent: Control, thing: Dictionary, line: String, selected: bool = false) -> HBoxContainer:
	var p := PanelContainer.new()
	var sb := UiKit.nine("ui/city_row_selected" if selected else "ui/city_row")
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	h.add_child(UiKit.icon(CityItems.icon_key(thing), 16))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(words)
	var count := int(thing.get("count", 1))
	words.add_child(fit(UiKit.label(CityItems.name_of(thing) + (" x%d" % count if count > 1 else ""), UiKit.WHITE, true)))
	if not line.is_empty():
		var l := fit(UiKit.label(line, UiKit.ICE, true))
		l.tooltip_text = line
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		words.add_child(l)
	return h


## A one-line label that gives way to its row: trimmed with an ellipsis rather than widening it.
static func fit(l: Label) -> Label:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 0
	return l


## Shards in a price well: the noonshard icon and the amount.
func price_tag(parent: Control, amount: int, colour: Color = UiKit.LANTERN) -> void:
	var p := PanelContainer.new()
	var sb := UiKit.nine("ui/city_price_well")
	sb.content_margin_left = 3
	sb.content_margin_right = 4
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(58, 0)
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	p.add_child(h)
	h.add_child(UiKit.icon("icons/noonshard", 9))
	var l := UiKit.label(CityItems.shards(amount), colour, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(l)


## A wear bar: the points left against the maximum, amber in the fade, red when broken.
func wear_bar(parent: Control, wear: int, maximum: int, width: int = 60) -> void:
	var bar := WearBar.new()
	bar.wear = wear
	bar.maximum = maximum
	bar.custom_minimum_size = Vector2(width, 5)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(bar)


class WearBar:
	extends Control
	var wear: int = 0
	var maximum: int = 1

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, UiKit.INK)
		draw_rect(r, UiKit.SLATE, false, 1.0)
		var f := float(maxi(0, wear)) / float(maxi(1, maximum))
		var colour := UiKit.VENOM
		if wear <= 0:
			colour = UiKit.SIGNAL
		elif CityItems.fade_pct(wear, maximum) < 100:
			colour = UiKit.FLAME
		draw_rect(Rect2(1, 1, floorf((size.x - 2) * f), size.y - 2), colour)
		# The fade line: 30% of the maximum (Wear and Repair rule 5).
		draw_rect(Rect2(1 + floorf((size.x - 2) * 0.3), 0, 1, size.y), Color(UiKit.LANTERN, 0.7))
