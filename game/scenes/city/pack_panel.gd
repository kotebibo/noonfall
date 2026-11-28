extends CityPanel
## The pack for the next descent and its two item buttons (Consumables and Tools, C15 PUT loadout,
## C9 M3 `button`): what is carried into the Hollow (at risk) and what stays banked (safe), the
## carry limits, the load, and the next sheet's `items` as loadoutOf builds them. Changes are a
## draft until "Set the loadout"; the server checks the limits and the audit again.

var _draft: Dictionary = {}


func build() -> void:
	if _draft.is_empty():
		_draft = loadout()
	var head := hbox()
	head.add_child(UiKit.icon("icons/expandable_pack", 16))
	heading("Pack and buttons", head)
	spacer(head)
	var dirty := JSON.stringify(_draft) != JSON.stringify(loadout())
	small_button("UNDO", func() -> void:
		_draft = {}
		refresh(), head, dirty)
	var save := small_button("SET THE LOADOUT", _save, head, dirty)
	save.add_theme_color_override("font_color", UiKit.LANTERN if dirty else UiKit.STEEL)
	_buttons()
	var cols := hbox(null, 4)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	left.add_child(fit(UiKit.label("CARRIED: AT RISK", UiKit.FLAME, true)))
	right.add_child(fit(UiKit.label("BANKED: SAFE", UiKit.VENOM, true)))
	var pack_list := scroll_list(left, 120)
	var vault_list := scroll_list(right, 120)
	var held := _held()
	for g: Dictionary in _draft["pack"]:
		var t := thing(g)
		var row := _small_row(pack_list, t, "PIECE, WEAR %d" % int(t.get("wear", 0)) if g.has("ref") else _limit_line(String(t.get("id", "")), int(t.get("count", 1))))
		if g.has("ref"):
			small_button(">", func() -> void: _bank_ref(String(g["ref"])), row)
		else:
			var id := String(g["id"])
			small_button(">", func() -> void: _move(id, -1), row, int(g["count"]) > _bound(id))
	for id: String in held["stacks"]:
		var left_over := int((held["stacks"] as Dictionary)[id]) - _count(id)
		if left_over > 0:
			var row := _small_row(vault_list, {"id": id, "count": left_over}, "")
			small_button("<", func() -> void: _move(id, 1), row, _room(id) > 0)
	for ref: String in held["refs"]:
		if not _carried_ref(ref):
			var row := _small_row(vault_list, thing({"ref": ref}), "PIECE")
			small_button("<", func() -> void: _carry_ref(ref), row)
	_weight()
	_sheet()


func _small_row(list: Control, t: Dictionary, line: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	list.add_child(row)
	row.add_child(UiKit.icon(CityItems.icon_key(t), 12))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var n := int(t.get("count", 1))
	words.add_child(fit(UiKit.label(CityItems.name_of(t) + (" x%d" % n if n > 1 else ""), UiKit.WHITE, true)))
	if not line.is_empty():
		words.add_child(fit(UiKit.label(line, UiKit.STEEL, true)))
	return row


# ---------------------------------------------------------------- the two buttons

func _buttons() -> void:
	var row := hbox(null, 6)
	for b: String in ["1", "2"]:
		var cur := String((_draft["buttons"] as Dictionary).get(b, ""))
		var slot := PanelContainer.new()
		slot.add_theme_stylebox_override("panel", UiKit.nine("ui/hud_hotbar_slot", 2))
		slot.custom_minimum_size = Vector2(20, 20)
		slot.add_child(UiKit.icon(CityItems.icon_key({"id": cur}) if not cur.is_empty() else "ui/city_slot", 16))
		row.add_child(slot)
		var pick := OptionButton.new()
		pick.add_theme_font_override("font", UiKit.font_small())
		pick.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
		pick.custom_minimum_size = Vector2(92, 0)
		pick.clip_text = true
		pick.fit_to_longest_item = false
		pick.add_item("ITEM %s: EMPTY" % b, 0)
		var ids: Array[String] = [""]
		for g: Dictionary in _draft["pack"]:
			var id := String(g.get("id", ""))
			if g.has("ref") or not CityItems.can_button(id) or ids.has(id):
				continue
			ids.append(id)
			pick.add_item("ITEM %s: %s" % [b, CityItems.name_of({"id": id}).to_upper()], ids.size() - 1)
			if id == cur:
				pick.select(ids.size() - 1)
		var which := b
		pick.item_selected.connect(func(i: int) -> void:
			var buttons: Dictionary = _draft["buttons"]
			buttons[which] = ids[i]
			var other := "2" if which == "1" else "1"
			if not ids[i].is_empty() and String(buttons.get(other, "")) == ids[i]:
				buttons[other] = ""
			refresh())
		row.add_child(pick)
	row.tooltip_text = "In the Hollow, Skill page + Item 1 or 2 rummages the next consumable onto that button."


# ---------------------------------------------------------------- the draft

func _held() -> Dictionary:
	var stacks := {}
	var refs: Array[String] = []
	for list: Array in [state().get("pack", []), (state().get("vault", {}) as Dictionary).get("goods", [])]:
		for g: Dictionary in list:
			if g.has("ref"):
				refs.append(String(g["ref"]))
			elif g.has("id"):
				stacks[String(g["id"])] = int(stacks.get(String(g["id"]), 0)) + int(g.get("count", 1))
	return {"stacks": stacks, "refs": refs}


func _count(id: String) -> int:
	for g: Dictionary in _draft["pack"]:
		if String(g.get("id", "")) == id and not g.has("ref"):
			return int(g.get("count", 1))
	return 0


func _bound(id: String) -> int:
	var bound: Dictionary = state().get("bound", {}) if state().get("bound") is Dictionary else {}
	return int(bound.get(id, 0))


func _room(id: String) -> int:
	var room := 99
	if CityItems.carry(id) > 0:
		room = CityItems.carry(id) - _count(id)
	var shared := CityItems.shared_limit(id)
	if not shared.is_empty():
		var n := 0
		for g: Dictionary in _draft["pack"]:
			if g.has("id") and CityItems.shared_limit(String(g["id"])) == shared:
				n += int(g.get("count", 1))
		room = mini(room, int(CityItems.SHARED_LIMITS.get(shared, 6)) - n)
	return room


func _limit_line(id: String, n: int) -> String:
	if id.is_empty():
		return "PIECE"
	var shared := CityItems.shared_limit(id)
	if not shared.is_empty():
		return "%sS: 6 IN ALL" % shared.to_upper()
	var lim := CityItems.carry(id)
	var words := "%d OF %d" % [n, lim] if lim > 0 else "WEIGHT ONLY"
	if _bound(id) > 0:
		words += "  /  %d BOUND" % _bound(id)
	return words


func _move(id: String, delta: int) -> void:
	var pack: Array = _draft["pack"]
	for i in pack.size():
		var g: Dictionary = pack[i]
		if String(g.get("id", "")) == id and not g.has("ref"):
			g["count"] = int(g["count"]) + delta
			if int(g["count"]) <= 0:
				pack.remove_at(i)
				var buttons: Dictionary = _draft["buttons"]
				for b: String in ["1", "2"]:
					if String(buttons.get(b, "")) == id:
						buttons[b] = ""
			refresh()
			return
	if delta > 0:
		pack.append({"id": id, "count": delta})
	refresh()


func _carried_ref(ref: String) -> bool:
	for g: Dictionary in _draft["pack"]:
		if String(g.get("ref", "")) == ref:
			return true
	return false


func _bank_ref(ref: String) -> void:
	_draft["pack"] = (_draft["pack"] as Array).filter(func(g: Dictionary) -> bool: return String(g.get("ref", "")) != ref)
	refresh()


func _carry_ref(ref: String) -> void:
	(_draft["pack"] as Array).append({"ref": ref})
	refresh()


func _save() -> void:
	var l := _draft.duplicate(true)
	var res: Dictionary = await put_loadout(l, "The loadout is set for the next descent.")
	if bool(res["ok"]) and is_inside_tree():
		_draft = {}
		refresh()
		say("The loadout is set for the next descent.", UiKit.VENOM)


# ---------------------------------------------------------------- the load and the next sheet

func _weight() -> void:
	var grams := 0
	for slot: String in _draft["worn"]:
		grams += CityItems.weight(thing((_draft["worn"] as Dictionary)[slot]))
	for g: Dictionary in _draft["pack"]:
		grams += CityItems.weight(thing(g))
	var sheet: Dictionary = screen.view.get("sheet", {}) if screen.view.get("sheet") is Dictionary else {}
	var l := GearAudit.load_state(grams, int((sheet.get("stats", {}) as Dictionary).get("STR", 10)))
	var colour: Color = [UiKit.VENOM, UiKit.FLAME, UiKit.SIGNAL][int(l["state"])]
	add_child(UiKit.label("LOAD %d OF %d KG  /  %s" % [int(l["kg"]), int(l["capacity"]), String(l["word"])], colour, true))


## The C9 `items` of the next sheet from the draft, in the sheet's order: worn by slot, button 1,
## button 2, then the rest by id.
func _sheet() -> void:
	var parts: PackedStringArray = []
	for slot in CityItems.SLOTS:
		var w: Variant = (_draft["worn"] as Dictionary).get(slot)
		if w is Dictionary:
			parts.append("%s (%s)" % [CityItems.name_of(thing(w)).to_lower(), slot])
	var b1 := String((_draft["buttons"] as Dictionary).get("1", ""))
	var b2 := String((_draft["buttons"] as Dictionary).get("2", ""))
	var rest: Array[String] = []
	for g: Dictionary in _draft["pack"]:
		var id := String(g.get("id", ""))
		var words := "%s x%d" % [CityItems.name_of(thing(g)).to_lower(), int(g.get("count", 1))]
		if not g.has("ref") and id == b1:
			parts.append(words + " [1]")
		elif not g.has("ref") and id == b2:
			rest.push_front(words + " [2]")
		else:
			rest.append(words)
	var buttoned := rest.filter(func(w: String) -> bool: return w.ends_with("[2]"))
	var plain := rest.filter(func(w: String) -> bool: return not w.ends_with("[2]"))
	plain.sort()
	for w: String in buttoned + plain:
		parts.append(w)
	text("THE NEXT SHEET'S ITEMS: " + ", ".join(parts).to_upper(), null, UiKit.ICE)
