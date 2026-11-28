extends CityPanel
## A temple of the Triune Lamp (City Facilities rule 4, Essence Deletion and Exchange, C15): an
## essence unmade for 50,000 x 2^deletions (x the modifier), with its name typed, a second ask for
## a warden essence of printed grade 5 or better, and never a floor lord's; and curse stacks cured
## at 300 each, the screen offering stacks - 14, the fewest that end the persistence.

var _slot: int = -1
var _typed: String = ""
var _again: bool = false


func build() -> void:
	var head := hbox()
	head.add_child(UiKit.icon("ui/temple_lamp", 20))
	heading("The temple of the Triune Lamp", head)
	_deletion()
	gap(4)
	_cure()


func _essences() -> Array:
	var list: Array = state().get("essences", []) if state().get("essences") is Array else []
	if list.is_empty():
		list = screen.view.get("essences", []) if screen.view.get("essences") is Array else []
	return list


func _deletions() -> int:
	return int(screen.view.get("deletions", state().get("deletions", 0)))


func _deletion() -> void:
	var n := _deletions()
	var price := service_price(CityMock.SERVICES["deletion"] * (1 << n))
	var row := hbox(null, 6)
	row.add_child(UiKit.label("UNMAKE AN ESSENCE", UiKit.WHITE))
	spacer(row)
	var plaque := PanelContainer.new()
	var sb := UiKit.nine("ui/temple_cost_plaque")
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	plaque.add_theme_stylebox_override("panel", sb)
	row.add_child(plaque)
	plaque.add_child(UiKit.label("%s  (DELETION %d)" % [CityItems.shards(price), n + 1], UiKit.LANTERN, true))
	text("The price doubles with each deletion. The slot is empty again for the next orb; nothing of it is kept.", null, UiKit.STEEL)
	var sockets := hbox(null, 4)
	var essences := _essences()
	if essences.is_empty():
		text("No essence on this soul.", null, UiKit.STEEL)
		return
	for e: Dictionary in essences:
		var slot := int(e.get("slot", 0))
		var b := Button.new()
		b.custom_minimum_size = Vector2(34, 34)
		b.focus_mode = Control.FOCUS_NONE
		var sbx := StyleBoxTexture.new()
		sbx.texture = UiKit.tex("ui/temple_socket")
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, sbx)
		b.modulate = Color(1, 1, 1) if slot == _slot or _slot < 0 else Color(0.6, 0.6, 0.7)
		b.icon = UiKit.tex("icons/" + String(e.get("id", "")))
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = false
		b.tooltip_text = String(Content.essence(String(e.get("id", ""))).get("name", ""))
		b.pressed.connect(func() -> void:
			_slot = slot
			_typed = ""
			_again = false
			refresh())
		sockets.add_child(b)
		var dot := ColorRect.new()
		dot.color = UiKit.ESSENCE_COLOURS.get(String(e.get("colour", "grey")), UiKit.IRON)
		dot.size = Vector2(6, 2)
		dot.position = Vector2(14, 30)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dot)
	var chosen: Dictionary = {}
	for e: Dictionary in essences:
		if int(e.get("slot", -1)) == _slot:
			chosen = e
	if chosen.is_empty():
		text("Choose the essence to unmake.", null, UiKit.ICE)
		return
	var def := Content.essence(String(chosen["id"]))
	var name := String(def.get("name", chosen["id"]))
	var kind := String(def.get("kind", "normal"))
	var grade := int(chosen.get("grade", 9))
	text("%s  /  SLOT %d  /  PRINTED GRADE %d  /  %s" % [name.to_upper(), int(chosen["slot"]) + 1, grade, String(chosen.get("colour", "")).to_upper()], null, UiKit.WHITE)
	if kind == "lord" or kind == "floor_lord":
		text("The temple will not unmake a floor lord's essence.", null, UiKit.SIGNAL)
		return
	var field := LineEdit.new()
	field.placeholder_text = "type: " + name
	field.text = _typed
	field.custom_minimum_size = Vector2(200, 0)
	field.text_changed.connect(func(t: String) -> void: _typed = t)
	add_child(field)
	var strong := kind == "warden" and grade <= 5
	if strong:
		var again := CheckBox.new()
		again.text = "I ask a second time: unmake this warden's essence"
		again.button_pressed = _again
		again.add_theme_font_override("font", UiKit.font_small())
		again.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
		again.toggled.connect(func(on: bool) -> void: _again = on)
		add_child(again)
	var go := hbox()
	var b := button("Unmake it for %s" % CityItems.shards(price), func() -> void: _unmake(int(chosen["slot"]), name, strong), go)
	b.add_theme_color_override("font_color", UiKit.SIGNAL)
	text("Type the name exactly as written: the server refuses anything else (confirm).", null, UiKit.STEEL)


func _unmake(slot: int, name: String, strong: bool) -> void:
	if _typed.strip_edges().to_lower() != name.to_lower():
		say("Type its name exactly: %s." % name, UiKit.SIGNAL)
		return
	if strong and not _again:
		say("A warden essence of grade 5 or better needs the second ask.", UiKit.SIGNAL)
		return
	var res: Dictionary = await act("temple/delete", {"slot": slot, "name": _typed.strip_edges(), "again": _again}, "%s is unmade. The slot is empty." % name)
	if bool(res["ok"]):
		_slot = -1
		_typed = ""
		_again = false
		if CityService.is_mock() and Characters.mock != null:
			_mock_chain_delete(slot)


## OFFLINE MOCK: the chain's delete_essence, written to the mock character too.
func _mock_chain_delete(slot: int) -> void:
	var c := Characters.mock.find(asset())
	if c.is_empty():
		return
	c["essences"] = (c.get("essences", []) as Array).filter(func(e: Dictionary) -> bool: return int(e.get("slot", -1)) != slot)
	c["deletions"] = int(c.get("deletions", 0)) + 1
	Characters.mock.save_state()
	Characters.character_changed.emit(asset())
	await screen.reload()


func _cure() -> void:
	var stacks := int(screen.view.get("curses", screen.view.get("curseStacks", state().get("curses", 0))))
	heading("Cure curse stacks")
	var pips := hbox(null, 1)
	for i in 30:
		pips.add_child(UiKit.icon("ui/temple_curse_pip_on" if i < stacks else "ui/temple_curse_pip_off", 8))
	if stacks == 0:
		text("No curse stacks on this character.", null, UiKit.STEEL)
		return
	var each := 300
	var fewest := maxi(1, stacks - 14)
	text("%d STACKS. 15 OR MORE PERSIST FROM DESCENT TO DESCENT; CURING %d ENDS THE PERSISTENCE." % [stacks, fewest], null, UiKit.ICE)
	var row := hbox()
	for n: int in ([fewest, stacks] if fewest != stacks else [stacks]):
		var price := service_price(each * n)
		var b := small_button("CURE %d FOR %s" % [n, CityItems.shards(price)], func() -> void: act("temple/cure", {"stacks": n}, "%d stacks cured." % n), row)
		b.disabled = price > balance()
