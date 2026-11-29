extends CityPanel
## The Guild's Tithe desk (The Tithe, C18): the character's calendar (twelve entered Bells a year,
## counted only when it enters), the year's Tithe by race, the Bells left to it, a deferral for a
## Beastfolk or an Elf, the debt and its two grace Bells with their surcharge, payment from earned
## shards only, what was paid, and what condemnation means while the owner's switch is off or on.
## The owner may also give the character up here (a surrender, C5 M3).

var _typed: String = ""


func build() -> void:
	var t: Dictionary = state().get("tithe", {}) if state().get("tithe") is Dictionary else {}
	var head := hbox()
	head.add_child(UiKit.icon("ui/bell_tithe_mark", 12))
	heading("The Tithe desk", head)
	if t.is_empty():
		text("The Tithe view does not answer yet (net T-092).", null, UiKit.STEEL)
		return
	var race := String(screen.view.get("race", ""))
	var debt: Variant = t.get("debt")
	if bool(t.get("barred", false)) or debt is Dictionary:
		var banner := TextureRect.new()
		banner.texture = UiKit.tex("ui/tithe_condemned" if bool(t.get("barred", false)) else "ui/tithe_due")
		banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(banner)
	_calendar(t)
	var rate := int(t.get("rate", 100))
	if rate == 0:
		text("A Dragonkin owes no Tithe: each year is recorded at 0, so the chain's year still follows the calendar.", null, UiKit.ICE)
	else:
		# `amount` and `dueAt` are the next year to settle (C18): during a debt that is the owed year,
		# not the calendar's `year`, so the line names the year they are for.
		var row := hbox(null, 6)
		row.add_child(UiKit.label("YEAR %d: %s" % [maxi(1, int(t.get("dueAt", 12)) / 12), CityItems.shards(int(t.get("amount", 0)))], UiKit.WHITE))
		row.add_child(fit(UiKit.label("%s %d%%  /  DUE AT BELL %d, %d LEFT" % [String(Content.race(race).get("name", race)).to_upper(), rate,
			int(t.get("dueAt", 12)), int(t.get("bellsLeft", 12))], UiKit.ICE, true)))
	_earned()
	if debt is Dictionary:
		_debt(debt as Dictionary, t)
	elif rate > 0:
		_defer(t)
	_paid(t)
	_condemnation(t)
	_surrender()


## Twelve months of the year: lit for each Bell entered, the Tithe's mark on the twelfth.
func _calendar(t: Dictionary) -> void:
	var bells := int(t.get("bellsEntered", 0))
	var month := bells % 12
	var row := hbox(null, 1)
	for i in 12:
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(16, 14)
		var bg := TextureRect.new()
		bg.texture = UiKit.tex("ui/bell_month_lit" if i < month else "ui/bell_month_dark")
		cell.add_child(bg)
		if i == 11:
			var mark := UiKit.icon("ui/bell_tithe_mark", 12)
			mark.position = Vector2(2, 1)
			cell.add_child(mark)
		row.add_child(cell)
	row.add_child(UiKit.label(" %d OF 12" % month, UiKit.ICE, true))


func _earned() -> void:
	var row := hbox(null, 4)
	row.add_child(UiKit.icon("ui/tithe_earned_chip", 12))
	row.add_child(UiKit.label("EARNED %s" % CityItems.shards(int(state().get("earned", 0))), UiKit.LANTERN, true))
	row.add_child(UiKit.icon("ui/tithe_marked_chip", 12))
	row.add_child(UiKit.label("MARKED %s" % CityItems.shards(int(state().get("marked", 0))), UiKit.STEEL, true))
	row.add_child(fit(UiKit.label(" ONLY EARNED SHARDS PAY IT, WHOLE", UiKit.STEEL, true)))


func _debt(d: Dictionary, t: Dictionary) -> void:
	var grace := int(d.get("grace", 0))
	var box := PanelContainer.new()
	box.theme_type_variation = "Inset"
	add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	box.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	col.add_child(row)
	row.add_child(UiKit.label("OWED FOR YEAR %d: %s" % [int(d.get("year", int(t.get("year", 1)) - 1)), CityItems.shards(int(d.get("amount", 0)))], UiKit.SIGNAL))
	for g in 2:
		row.add_child(UiKit.icon("ui/tithe_grace_lit" if g < grace else "ui/tithe_grace_dark", 12))
	var lines: PackedStringArray = []
	if bool(t.get("barred", false)):
		lines.append("Both grace Bells are spent: the character is barred from the Bells until it pays.")
	elif grace == 0:
		lines.append("Unpaid at its Bell. Entering the next Bell (grace 1) adds 10%; the one after (grace 2) adds 20%.")
	elif grace == 1:
		lines.append("Grace 1 of 2: the debt is up 10%. At each grace Noonfall it is taken whole if earned shards cover it.")
	else:
		lines.append("Grace 2 of 2: the last. Unpaid after this Noonfall, the character is condemned before its next Bell (C18).")
	lines.append("It must be paid whole; a death never passes it on, the estate pays it first.")
	for l in lines:
		var label := UiKit.label(l, UiKit.ICE, true)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(270, 0)
		col.add_child(label)
	var pay := Button.new()
	pay.text = "Pay %s now" % CityItems.shards(int(d.get("amount", 0)))
	pay.disabled = int(state().get("earned", 0)) < int(d.get("amount", 0))
	pay.pressed.connect(func() -> void: act("tithe/pay", {}, "The Tithe is paid and written on chain."))
	col.add_child(pay)


func _defer(t: Dictionary) -> void:
	var left := int(t.get("deferralsLeft", 0))
	var deferred: Variant = t.get("deferred")
	if deferred is Dictionary:
		var d: Dictionary = deferred
		text("Year %d was deferred: its %s falls due with year %d's, paid together as one." % [int(d.get("year", 0)), CityItems.shards(int(d.get("amount", 0))), int(d.get("year", 0)) + 1], null, UiKit.FLAME)
	if CityService.truthy(t.get("deferring")):
		var row := hbox(null, 4)
		row.add_child(UiKit.icon("ui/tithe_notice", 16))
		row.add_child(UiKit.label("YEAR %d WILL BE DEFERRED AT ITS BELL" % int(t.get("year", 1)), UiKit.LANTERN, true))
		return
	if left <= 0:
		return
	var row := hbox(null, 4)
	small_button("DEFER YEAR %d" % int(t.get("year", 1)), func() -> void: act("tithe/defer", {}, "Year %d will be deferred at its Bell." % int(t.get("year", 1))), row,
		not (deferred is Dictionary and int((deferred as Dictionary).get("year", 0)) == int(t.get("year", 1))))
	row.add_child(UiKit.label("%d DEFERRAL%s LEFT IN ITS LIFE" % [left, "" if left == 1 else "S"], UiKit.ICE, true))


func _paid(t: Dictionary) -> void:
	var paid: Array = t.get("paid", [])
	if paid.is_empty():
		return
	heading("Settled years")
	var list := scroll_list(null, 40)
	for p: Dictionary in paid:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		list.add_child(row)
		var deferred := bool(p.get("deferred", false))
		row.add_child(UiKit.label("YEAR %d" % int(p.get("year", 0)), UiKit.WHITE, true))
		row.add_child(UiKit.label("DEFERRED" if deferred else CityItems.shards(int(p.get("amount", 0))), UiKit.FLAME if deferred else UiKit.LANTERN, true))
		row.add_child(UiKit.label("BELL %d" % int(p.get("bell", 0)), UiKit.STEEL, true))
		var tx := String(p.get("tx", ""))
		if not tx.is_empty():
			var link := Button.new()
			link.theme_type_variation = "Ghost"
			link.text = "RECORD_TITHE " + UiKit.short(tx)
			link.pressed.connect(func() -> void: OS.shell_open(UiKit.explorer("tx", tx)))
			row.add_child(link)


func _condemnation(t: Dictionary) -> void:
	var on := bool(t.get("condemns", false))
	text(("Condemnation is on: a character still owing after its second grace Noonfall dies at the Noon Scaffold, and its epitaph names the Tithe." if on
		else "Condemnation waits for the owner's decision: until then a character at the end of grace is barred from the Bells until it pays, and nothing else changes."), null, UiKit.STEEL)
	if CityService.is_mock() and not Characters.showcase:
		var row := hbox()
		var b := small_button("MOCK: TURN TITHE_CONDEMN %s" % ("OFF" if on else "ON"), func() -> void:
			CityService.mock_condemn_switch(not on)
			screen.reload(), row)
		b.add_theme_color_override("font_color", UiKit.LANTERN)


func _surrender() -> void:
	var name := String(screen.view.get("name", ""))
	var row := hbox(null, 4)
	var field := LineEdit.new()
	field.placeholder_text = "type its name to give it up"
	field.text = _typed
	field.custom_minimum_size = Vector2(150, 0)
	field.add_theme_font_override("font", UiKit.font_small())
	field.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
	field.text_changed.connect(func(t: String) -> void: _typed = t)
	row.add_child(field)
	var b := small_button("SURRENDER", func() -> void: _give_up(name), row)
	b.add_theme_color_override("font_color", UiKit.SIGNAL)
	b.tooltip_text = "It dies at once; its estate is settled as a condemned character's is (C19)"


func _give_up(name: String) -> void:
	if _typed.strip_edges() != name:
		say("Type its name exactly: %s." % name, UiKit.SIGNAL)
		return
	say("...", UiKit.STEEL)
	var res: Dictionary = await CityService.act("POST", CityService.character_path(asset(), "surrender"), {"name": _typed.strip_edges()})
	if not is_inside_tree():
		return
	if not bool(res["ok"]):
		say(CityService.words(res), UiKit.SIGNAL)
		return
	say("Sign condemn_character in the wallet...", UiKit.LANTERN)
	var ok: bool = await CityService.sign(String((res["data"] as Dictionary).get("transaction", "")), asset())
	if not is_inside_tree():
		return
	if not ok:
		say("Not signed: the character lives.", UiKit.SIGNAL)
		return
	screen.closed.emit("character")
