extends CityPanel
## The items in the wallet (C16, C5 M3): every item asset the wallet owns with its live wear from
## the registry, its state (free, carried, listed, at the Guild), where it was found, and a link
## to it on the chain explorer; the finds still owed until the purse can pay their mint; and the
## purse. Assets are the wallet's, never a character's: they outlive it and are never in a vault.

var _selected: String = ""


func build() -> void:
	var head := hbox()
	head.add_child(UiKit.icon("icons/relic_9311", 16))
	heading("Items in the wallet", head)
	var items: Array = screen.wallet.get("items", []) if screen.wallet.get("items") is Array else []
	if not screen.wallet.has("items"):
		# The wallet view answers (C5) but has no items, owed finds or purse until the chain adds them.
		unavailable("The wallet's item assets, its owed finds and its purse:", "they wait on the chain's item routes and wallet view (T-095, T-100).")
		return
	var list := scroll_list(null, 150)
	if items.is_empty():
		list.add_child(UiKit.label("NO ITEM ASSETS: A FIND IS MINTED WHEN A VERIFIED DESCENT CARRIES IT OUT.", UiKit.STEEL, true))
	for it: Dictionary in items:
		var a := String(it.get("asset", ""))
		var row := item_row(list, it, _line(it), a == _selected)
		wear_bar(row, int(it.get("wear", 0)), maxi(1, CityItems.durability(it)), 36)
		small_button("MORE", func() -> void:
			_selected = a
			refresh(), row)
	for it: Dictionary in items:
		if String(it.get("asset", "")) == _selected:
			_detail(it)
	_owed()


func _line(it: Dictionary) -> String:
	var parts: PackedStringArray = []
	var kind := String(it.get("kind", ""))
	if kind == "equipment":
		parts.append("TIER %d" % int(it.get("tier", 0)))
	parts.append(String(it.get("state", "free")).to_upper())
	if it.has("wear"):
		parts.append("WEAR %d OF %d" % [int(it["wear"]), CityItems.durability(it)])
	if bool(it.get("heirloom", false)):
		parts.append("HEIRLOOM")
	return "  /  ".join(parts)


func _detail(it: Dictionary) -> void:
	var box := PanelContainer.new()
	box.theme_type_variation = "Inset"
	add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	box.add_child(col)
	var a := String(it.get("asset", ""))
	col.add_child(UiKit.label(CityItems.name_of(it).to_upper() + "  /  " + UiKit.short(a, 6), UiKit.WHITE, true))
	var maximum := CityItems.durability(it)
	var wear := int(it.get("wear", maximum))
	var fade := CityItems.fade_pct(wear, maximum)
	col.add_child(UiKit.label("WEAR %d OF %d%s  /  REPAIRED %d OF 3%s" % [wear, maximum, "  /  FADED %d%%" % fade if fade < 100 else "",
		int(it.get("repairs", 0)), "  /  APPRAISED" if bool(it.get("appraised", false)) else ""], UiKit.ICE, true))
	var o: Dictionary = it.get("origin", {}) if it.get("origin") is Dictionary else {}
	if not o.is_empty():
		col.add_child(UiKit.label("FOUND ON DESCENT %d, PLACE %d, BELL %d  /  RUN %s" % [int(o.get("descent", 0)), int(o.get("place", 0)),
			int(o.get("bell", 0)), UiKit.short(String(o.get("runId", "")), 4)], UiKit.ICE, true))
	col.add_child(UiKit.label("ROYALTY 5% ON ANY CORE MARKETPLACE. FROZEN WHILE CARRIED OR LISTED.", UiKit.STEEL, true))
	var row := HBoxContainer.new()
	col.add_child(row)
	var link := Button.new()
	link.theme_type_variation = "Ghost"
	link.text = "ON THE EXPLORER (DEVNET)"
	link.pressed.connect(func() -> void: OS.shell_open(UiKit.explorer("address", a)))
	row.add_child(link)
	if not CityService.is_mock():
		var meta := Button.new()
		meta.theme_type_variation = "Ghost"
		meta.text = "ITS METADATA"
		meta.pressed.connect(func() -> void: OS.shell_open("%s/api/items/%s/metadata.json" % [Api.base_url, a]))
		row.add_child(meta)


func _owed() -> void:
	var owed: Array = screen.wallet.get("owed", []) if screen.wallet.get("owed") is Array else []
	var purse: Dictionary = screen.wallet.get("purse", {}) if screen.wallet.get("purse") is Dictionary else {}
	heading("Owed finds and the purse")
	for o: Dictionary in owed:
		var t := {"id": o.get("id", ""), "tier": o.get("tier", 0)}
		item_row(self, t, "OWED: NEEDS %.4f SOL IN THE PURSE TO MINT" % (float(o.get("needed", 0)) / 1e9))
	if owed.is_empty():
		text("No owed finds.", null, UiKit.STEEL)
	if not purse.is_empty():
		text("The purse holds %.4f SOL: enough for %d mint%s. An owed find is minted by this wallet's next verified record, never otherwise." % [
			float(purse.get("lamports", 0)) / 1e9, int(purse.get("mints", 0)), "" if int(purse.get("mints", 0)) == 1 else "s"], null, UiKit.ICE)
