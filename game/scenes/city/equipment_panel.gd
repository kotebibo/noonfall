extends CityPanel
## Equipment (Equipment Tiers, Wear and Repair, C9 M3, C15): the eight slots, each piece's pattern
## and line at its tier, the gear score against 60 x the highest tier worn, an audit preview that
## names the error before the player commits (Budget.audit from the sim, read only, once T-084
## lands; the stand-in rules until then), the load, and wear bars with the fade. Changing gear is
## free in the city; in the Hollow it is the 150-tick channel the HUD shows.

var _draft: Dictionary = {}
var _slot: String = "body"


func build() -> void:
	if _draft.is_empty():
		_draft = loadout()
	var head := hbox()
	head.add_child(UiKit.icon("icons/eq_mail_t1", 16))
	heading("Equipment", head)
	spacer(head)
	var dirty := JSON.stringify(_draft["worn"]) != JSON.stringify(loadout()["worn"])
	small_button("UNDO", func() -> void:
		_draft = {}
		refresh(), head, dirty)
	var audit := _audit()
	var ok := String(audit["code"]).is_empty()
	var save := small_button("SET THE LOADOUT", _save, head, dirty and ok)
	save.add_theme_color_override("font_color", UiKit.LANTERN if dirty and ok else UiKit.STEEL)
	var body := hbox(null, 6)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_doll(body)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 2)
	body.add_child(right)
	_audit_box(right, audit)
	_choices(right)


# ---------------------------------------------------------------- the slots

func _doll(parent: Control) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	parent.add_child(col)
	for slot in CityItems.SLOTS:
		var w: Variant = (_draft["worn"] as Dictionary).get(slot)
		var t: Dictionary = thing(w) if w is Dictionary else {}
		var b := Button.new()
		b.custom_minimum_size = Vector2(104, 24)
		b.focus_mode = Control.FOCUS_NONE
		var key := "ui/city_slot_selected" if slot == _slot else "ui/city_slot"
		for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, UiKit.nine(key))
		var s := slot
		b.pressed.connect(func() -> void:
			_slot = s
			refresh())
		col.add_child(b)
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 3
		h.offset_top = 2
		h.add_theme_constant_override("separation", 3)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var icon := UiKit.icon(CityItems.icon_key(t) if not t.is_empty() else "ui/city_slot", 16)
		icon.modulate = Color(1, 1, 1, 1.0 if not t.is_empty() else 0.25)
		h.add_child(icon)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(words)
		words.add_child(UiKit.label(String(CityItems.SLOT_WORDS[slot]).to_upper(), UiKit.STEEL, true))
		words.add_child(UiKit.label(CityItems.name_of(t).to_upper() if not t.is_empty() else "EMPTY", UiKit.WHITE if not t.is_empty() else UiKit.STEEL, true))
		if t.has("wear") and (CityItems.is_piece(t) or String(t.get("kind", "")) == "relic"):
			var bar := WearBar.new()
			bar.wear = int(t["wear"])
			bar.maximum = CityItems.durability(t)
			bar.position = Vector2(21, 19)
			bar.size = Vector2(80, 3)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(bar)


# ---------------------------------------------------------------- the audit preview

## The band the city's loadout editor is audited at (net T-141): band V, the least restrictive,
## for gear and relics; a rift's own band is checked when its descent locks the sheet.
const EDITOR_BAND := 5
## The band a first pool is held in: told beside the editor's verdict, never refused here.
const POOL_BAND := 1


func _audit() -> Dictionary:
	var worn := {}
	for slot: String in _draft["worn"]:
		worn[slot] = thing((_draft["worn"] as Dictionary)[slot])
	var sheet: Dictionary = {}
	if screen.view.get("sheet") is Dictionary and GearAudit.sim_budget() != null:
		sheet = (screen.view["sheet"] as Dictionary).duplicate(true)
		sheet["items"] = _sheet_items()
	var out := GearAudit.check(worn, EDITOR_BAND, int(screen.view.get("level", 1)), false, sheet)
	var pool := GearAudit.check(worn, POOL_BAND, int(screen.view.get("level", 1)), true, sheet)
	out["pool_code"] = String(pool["code"])
	return out


func _audit_box(parent: Control, a: Dictionary) -> void:
	var box := PanelContainer.new()
	box.theme_type_variation = "Inset"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	box.add_child(col)
	var ok := String(a["code"]).is_empty()
	var verdict := UiKit.label("THE AUDIT: " + ("PASSES" if ok else String(a["code"])), UiKit.VENOM if ok else UiKit.SIGNAL, true)
	verdict.tooltip_text = "Checked as the server checks a loadout: gear and relics at band V. A rift's own band is checked at its lock."
	col.add_child(verdict)
	var pool_code := String(a.get("pool_code", ""))
	if ok and not pool_code.is_empty():
		col.add_child(fit(UiKit.label("A BAND I POOL REFUSES IT: " + pool_code, UiKit.FLAME, true)))
	if not ok:
		var why := UiKit.label(String(a["why"]).to_upper(), UiKit.SIGNAL, true)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.custom_minimum_size = Vector2(170, 0)
		col.add_child(why)
	_meter(col, "GEAR", int(a["score"]), int(a["cap"]), "The gear score: the worn lines against 60 x the highest tier worn (%d)" % maxi(1, int(a["tier"])))
	_meter(col, "OFFENCE", int(a["offence"]), int(a["offence_cap"]), "Offence on the weapon line and the relics, against 20 x tier")
	col.add_child(fit(UiKit.label("RELICS %d OF %d  /  AUDIT %d OF %d" % [int(a["relics"]), int(a["relics_cap"]), int(a["relic_audit"]), int(a["allowance"])], UiKit.ICE, true)))
	var grams := 0
	for slot: String in _draft["worn"]:
		grams += CityItems.weight(thing((_draft["worn"] as Dictionary)[slot]))
	for g: Dictionary in _draft["pack"]:
		grams += CityItems.weight(thing(g))
	var sheet: Dictionary = screen.view.get("sheet", {}) if screen.view.get("sheet") is Dictionary else {}
	var l := GearAudit.load_state(grams, int((sheet.get("stats", {}) as Dictionary).get("STR", 10)))
	var colour: Color = [UiKit.VENOM, UiKit.FLAME, UiKit.SIGNAL][int(l["state"])]
	col.add_child(fit(UiKit.label("LOAD %d OF %d KG: %s" % [int(l["kg"]), int(l["capacity"]), String(l["word"])], colour, true)))
	if not Characters.showcase:
		col.add_child(fit(UiKit.label("BY THE SIM'S BUDGET.AUDIT" if String(a["source"]) == "sim" else "STAND-IN UNTIL BUDGET.AUDIT (T-084)", UiKit.STEEL, true)))


func _meter(parent: Control, words: String, value: int, cap: int, note: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.tooltip_text = note
	parent.add_child(row)
	var l := UiKit.label(words, UiKit.ICE, true)
	l.custom_minimum_size = Vector2(40, 0)
	row.add_child(l)
	var bar := Meter.new()
	bar.value = value
	bar.cap = maxi(1, cap)
	bar.custom_minimum_size = Vector2(54, 5)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(fit(UiKit.label("%d OF %d BP" % [value, cap], UiKit.WHITE if value <= cap else UiKit.SIGNAL, true)))


## A budget meter: the share used, Lantern while within the cap, Signal past it.
class Meter:
	extends Control
	var value: int = 0
	var cap: int = 1

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, UiKit.INK)
		draw_rect(r, UiKit.SLATE, false, 1.0)
		var f := clampf(float(value) / float(cap), 0.0, 1.0)
		draw_rect(Rect2(1, 1, floorf((size.x - 2) * f), size.y - 2), UiKit.LANTERN if value <= cap else UiKit.SIGNAL)


# ---------------------------------------------------------------- what may fill the chosen slot

func _choices(parent: Control) -> void:
	parent.add_child(UiKit.label("FOR THE %s SLOT" % String(CityItems.SLOT_WORDS[_slot]).to_upper(), UiKit.WHITE, true))
	var list := scroll_list(parent, 110)
	var worn: Variant = (_draft["worn"] as Dictionary).get(_slot)
	if worn is Dictionary:
		var row := item_row(list, thing(worn), _line(thing(worn)), true)
		small_button("TAKE OFF", func() -> void: _wear(_slot, {}), row, not _kit_only(_slot, worn))
	for g in _candidates(_slot):
		if worn is Dictionary and JSON.stringify(worn) == JSON.stringify(g):
			continue
		var t := thing(g)
		var row := item_row(list, t, _line(t))
		var held: bool = g.has("asset") and String(t.get("state", "free")) != "free"
		small_button("HELD" if held else "WEAR", func() -> void: _wear(_slot, g), row, not held)
	text("Pieces in the pack, the vault and the wallet. Buy tier-1 and tier-2 pieces at the smithy.", list, UiKit.STEEL, true, 180)


## The kit's weapon stays worn unless another weapon replaces it (C9 M3's old-sheet rule).
func _kit_only(slot: String, w: Dictionary) -> bool:
	return slot == "weapon" and w.has("id")


func _candidates(slot: String) -> Array:
	var fam := "trinket" if slot.begins_with("trinket") else slot
	var out: Array = []
	var cls := Content.class_def(String(screen.view.get("class", "")))
	if slot == "weapon":
		out.append({"id": String(cls.get("weapon", ""))})
	if slot == "body":
		out.append({"id": "plain_clothes"})
	var used := {}
	for s: String in _draft["worn"]:
		var w: Dictionary = (_draft["worn"] as Dictionary)[s]
		used[JSON.stringify(w)] = true
	for list: Array in [_draft["pack"], (state().get("vault", {}) as Dictionary).get("goods", []), loadout()["pack"]]:
		for g: Dictionary in list:
			if g.has("ref") and not used.has(JSON.stringify({"ref": g["ref"]})):
				var t := thing(g)
				if CityItems.slot_family(String(t.get("id", ""))) == fam and not out.has({"ref": g["ref"]}):
					out.append({"ref": g["ref"]})
	for a: String in screen.assets:
		var it: Dictionary = screen.assets[a]
		var kind := String(it.get("kind", ""))
		var fits := (kind == "equipment" and CityItems.slot_family(String(it.get("id", ""))) == fam) \
			or (kind == "relic" and fam in ["head", "hands", "feet", "trinket"] and _relic_slot(it) == fam)
		if fits and not used.has(JSON.stringify({"asset": a})):
			out.append({"asset": a})
	return out


func _relic_slot(it: Dictionary) -> String:
	return String(CityItems.entry(String(it.get("id", ""))).get("slot", "trinket"))


## A piece's line at its tier, faded below 30% (Wear and Repair rule 5), with its wear.
func _line(t: Dictionary) -> String:
	if t.is_empty():
		return ""
	var parts: PackedStringArray = []
	if CityItems.is_piece(t):
		var tier := int(t["tier"])
		var maximum := CityItems.durability(t)
		var wear := int(t.get("wear", maximum))
		var fade := CityItems.fade_pct(wear, maximum)
		var line := CityItems.line(String(t["id"]), String(t["pattern"]))
		for stat: String in line:
			var pts := int(line[stat]) * tier
			if pts > 0 and fade < 100:
				pts = maxi(1, pts * fade / 100)
			parts.append("%s %s%d" % [stat, "+" if pts > 0 else "", pts])
		var words := ", ".join(parts)
		words += "  /  WEAR %d OF %d" % [wear, maximum]
		if fade < 100:
			words += "  /  FADED %d%%" % fade
		if wear <= 0:
			words += "  /  BROKEN"
		words += "  /  %d OF 3 REPAIRS" % int(t.get("repairs", 0))
		return words
	if String(t.get("kind", "")) == "relic":
		return "RELIC  /  %s OF %d" % [str(int(t.get("wear", 0))), CityItems.durability(t)]
	if String(t.get("id", "")) == "plain_clothes":
		return "BOUND: NO LINE, NEVER WEARS"
	return "THE CLASS WEAPON: BOUND, NEVER WEARS"


func _wear(slot: String, g: Dictionary) -> void:
	var worn: Dictionary = _draft["worn"]
	var pack: Array = _draft["pack"]
	var old: Variant = worn.get(slot)
	if old is Dictionary and (old as Dictionary).has("ref"):
		pack.append({"ref": (old as Dictionary)["ref"]})
	if g.is_empty():
		worn.erase(slot)
	else:
		worn[slot] = g.duplicate()
		if g.has("ref"):
			_draft["pack"] = pack.filter(func(p: Dictionary) -> bool: return String(p.get("ref", "")) != String(g["ref"]))
	refresh()


func _save() -> void:
	var res: Dictionary = await put_loadout(_draft.duplicate(true), "Worn for the next descent.")
	if bool(res["ok"]) and is_inside_tree():
		_draft = {}
		refresh()
		say("Worn for the next descent.", UiKit.VENOM)


func _sheet_items() -> Array:
	var out: Array = []
	for slot in CityItems.SLOTS:
		var w: Variant = (_draft["worn"] as Dictionary).get(slot)
		if w is Dictionary:
			var t := thing(w)
			var e := {"id": t.get("id", ""), "count": 1, "slot": slot}
			if CityItems.is_piece(t):
				e["pattern"] = t["pattern"]
				e["tier"] = t["tier"]
				e["wear"] = t.get("wear", 0)
			if (w as Dictionary).has("asset"):
				e["asset"] = (w as Dictionary)["asset"]
			out.append(e)
	for g: Dictionary in _draft["pack"]:
		if not g.has("ref") and not g.has("asset"):
			out.append({"id": g["id"], "count": g["count"]})
	return out
