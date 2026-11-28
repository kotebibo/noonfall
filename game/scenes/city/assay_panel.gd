extends CityPanel
## The Assay House (City Facilities rules 10 to 12, C15): it pays assay for goods (half list; a
## material its grade's shard; a riftkey twice its warden's; a relic its fixed value) and never
## buys a one-digit relic, a filled phial, the kit or a sealed heirloom; an item asset it buys is
## burnt, the owner signing `burn_item`. It resells its stock of goods at list, appraises (3,000)
## and searches a kind's sales and lowest asks (30).

const TABS: Array[String] = ["Sell", "Its stock", "Appraise, search"]

var _stock: Array = []
var _stock_loaded: bool = false
var _search: Dictionary = {}
var _search_id: String = "flare"


func build() -> void:
	var head := hbox()
	head.add_child(UiKit.icon("ui/city_facility_assay", 16))
	heading("The Assay House", head)
	tabs(TABS, tab, func(i: int) -> void:
		tab = i
		refresh())
	match tab:
		0: _sell()
		1: _stock_page()
		2: _services()


# ---------------------------------------------------------------- selling

func _sell() -> void:
	text("It pays assay at once for goods. An asset it buys is burnt (Never Sold): sign burn_item, and the shards land when it confirms.", null, UiKit.STEEL)
	var list := scroll_list(null, 200)
	var bound: Dictionary = state().get("bound", {}) if state().get("bound") is Dictionary else {}
	var heirloom: Variant = state().get("heirloom")
	for where: String in ["pack", "vault"]:
		var goods: Array = state().get("pack", []) if where == "pack" else (state().get("vault", {}) as Dictionary).get("goods", [])
		for g: Dictionary in goods:
			var t := thing(g)
			var value := CityItems.assay(t)
			var count := int(t.get("count", 1))
			var free := count - (int(bound.get(String(t.get("id", "")), 0)) if where == "pack" else 0)
			var line := "%s  /  ASSAY %s%s" % [where.to_upper(), CityItems.shards(value), " EACH" if count > 1 else ""]
			if g.has("ref") and heirloom is Dictionary and String((heirloom as Dictionary).get("ref", "")) == String(g["ref"]):
				line += "  /  SEALED HEIRLOOM"
				free = 0
			var row := item_row(list, t, line)
			if value <= 0:
				row.add_child(UiKit.label("NOT BOUGHT", UiKit.STEEL, true))
				continue
			if free <= 0:
				row.add_child(UiKit.label("BOUND" if not g.has("ref") else "HELD", UiKit.STEEL, true))
				continue
			if g.has("ref"):
				var ref := String(g["ref"])
				small_button("SELL", func() -> void: act("sell", {"ref": ref}, "Sold for %s." % CityItems.shards(value)), row)
			else:
				var id := String(g["id"])
				small_button("SELL 1", func() -> void: act("sell", {"id": id, "count": 1}, "Sold for %s." % CityItems.shards(value)), row)
				if free > 1:
					small_button("ALL %d" % free, func() -> void: act("sell", {"id": id, "count": free}, "Sold for %s." % CityItems.shards(value * free)), row)
	for a: String in screen.assets:
		var it: Dictionary = screen.assets[a]
		var value := CityItems.assay(it)
		var why := ""
		if value <= 0:
			why = "NOT BOUGHT"
		elif bool(it.get("heirloom", false)):
			why = "SEALED"
		elif String(it.get("state", "free")) != "free":
			why = String(it.get("state", "")).to_upper()
		var row := item_row(list, it, "ASSET  /  ASSAY %s  /  BURNT IF SOLD" % CityItems.shards(value))
		if not why.is_empty():
			row.add_child(UiKit.label(why, UiKit.STEEL, true))
		else:
			small_button("SELL", func() -> void: act("sell", {"asset": a}, "Burnt and paid %s." % CityItems.shards(value)), row)


# ---------------------------------------------------------------- its stock

func _stock_page() -> void:
	text("Goods the house bought, resold at list into the pack.", null, UiKit.STEEL)
	var list := scroll_list(null, 220)
	if not _stock_loaded:
		_stock_loaded = true
		_load_stock()
		list.add_child(UiKit.label("READING THE STOCK...", UiKit.STEEL, true))
		return
	if _stock.is_empty():
		list.add_child(UiKit.label("THE SHELVES ARE BARE.", UiKit.STEEL, true))
	for s: Dictionary in _stock:
		var t: Dictionary = {"id": s.get("id", ""), "count": s.get("count", 1)}
		if s.has("ref"):
			t = (s["piece"] as Dictionary).duplicate() if s.get("piece") is Dictionary else {"id": "", "name": "A good piece"}
		var line := "%s  /  LIST %s" % ["ONE PIECE" if s.has("ref") else "%d ON THE SHELF" % int(s.get("count", 1)), CityItems.shards(int(s.get("price", 0)))]
		var row := item_row(list, t, line)
		price_tag(row, int(s.get("price", 0)))
		var body := {"from": "assay", "count": 1, "to": "pack"}
		if s.has("ref"):
			body["ref"] = s["ref"]
		else:
			body["id"] = s["id"]
		small_button("BUY", func() -> void:
			_stock_loaded = false
			act("buy", body, "Bought from the house's stock."), row)


func _load_stock() -> void:
	var res: Dictionary = await CityService.get_route("/api/city/assay")
	if not is_inside_tree():
		return
	_stock = res["data"] if bool(res["ok"]) and res["data"] is Array else []
	if not bool(res["ok"]):
		say(CityService.words(res), UiKit.SIGNAL)
	refresh()


# ---------------------------------------------------------------- appraisal and search

func _services() -> void:
	var appraisal := service_price(CityMock.SERVICES["appraisal"])
	heading("Appraisal, %s" % CityItems.shards(appraisal))
	text("Reads a secret relic's number and certifies a piece's wear and repairs for a buyer.", null, UiKit.STEEL)
	var list := scroll_list(null, 90)
	var any := false
	for g: Dictionary in _pieces():
		var t := thing(g)
		any = true
		var done := bool(t.get("appraised", false))
		var row := item_row(list, t, "WEAR %d OF %d  /  %d REPAIRS%s" % [int(t.get("wear", 0)), CityItems.durability(t), int(t.get("repairs", 0)), "  /  CERTIFIED" if done else ""])
		if not done:
			small_button("APPRAISE", func() -> void: act("appraise", g, "Appraised and certified."), row)
	if not any:
		list.add_child(UiKit.label("NOTHING TO APPRAISE.", UiKit.STEEL, true))
	gap(2)
	heading("Search, %s" % CityItems.shards(service_price(CityMock.SERVICES["search"])))
	var row := hbox()
	var pick := OptionButton.new()
	pick.add_theme_font_override("font", UiKit.font_small())
	pick.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
	var ids: Array[String] = []
	for id: String in Content.table("items"):
		if int(Content.item(id).get("price", 0)) > 0:
			ids.append(id)
	for i in ids.size():
		pick.add_item(CityItems.name_of({"id": ids[i]}), i)
		if ids[i] == _search_id:
			pick.select(i)
	pick.item_selected.connect(func(i: int) -> void: _search_id = ids[i])
	row.add_child(pick)
	small_button("SEARCH", _do_search, row)
	if not _search.is_empty():
		var sales: Array = _search.get("sales", [])
		var asks: Array = _search.get("asks", [])
		text("%s: LAST %d SALES %s" % [CityItems.name_of({"id": String(_search.get("id", ""))}).to_upper(), sales.size(),
			", ".join(sales.map(func(s: Dictionary) -> String: return "%s FOR %d" % [CityItems.shards(int(s.get("price", 0))), int(s.get("count", 1))]))], null, UiKit.ICE)
		text("LOWEST ASKS: " + (", ".join(asks.map(func(l: Dictionary) -> String: return CityItems.shards(int(l.get("price", 0))))) if not asks.is_empty() else "NONE ON THE BOARD"), null, UiKit.ICE)


func _pieces() -> Array:
	var out: Array = []
	for slot: String in state().get("worn", {}):
		var w: Dictionary = (state()["worn"] as Dictionary)[slot]
		if w.has("ref"):
			out.append({"ref": w["ref"]})
	for list: Array in [state().get("pack", []), (state().get("vault", {}) as Dictionary).get("goods", [])]:
		for g: Dictionary in list:
			if g.has("ref"):
				out.append({"ref": g["ref"]})
	for a: String in screen.assets:
		out.append({"asset": a})
	return out


func _do_search() -> void:
	var res: Dictionary = await act("search", {"id": _search_id}, "The house's clerk reads the ledgers.")
	if not is_inside_tree():
		return
	if bool(res["ok"]) and res["data"] is Dictionary and (res["data"] as Dictionary).get("search") is Dictionary:
		_search = (res["data"] as Dictionary)["search"]
		refresh()
		say("Searched.", UiKit.VENOM)
