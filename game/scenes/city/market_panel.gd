extends CityPanel
## The listing board of the Scales (Market and Fees, C17): player trade for shards only, the
## program moving an item asset and the ledger moving the shards. Browse free, cheapest first;
## buy (an asset settles on chain a moment later); list a good stack (up to 20) or an asset (the
## owner signs `list_item`) with the fee previewed (5%, 10% for a Dragonkin seller, burnt); and
## withdraw. The trade gate binds sellers: 14 days, 24 Bells, 10 listings a week. The wallet rail
## (USDC between wallets) stays shut until the owner decides.

const TABS: Array[String] = ["Board", "Sell", "Mine"]
const FILTERS: Array[Array] = [["ALL", ""], ["ARMS", "equipment"], ["RELICS", "relic"], ["DRAUGHTS", "draught"], ["GOODS", "consumable"]]
const BELLS_A_DAY := 48

var _filter: int = 0
var _board: Array = []
var _loaded: bool = false
var _mine: Dictionary = {}
var _offer: Dictionary = {}       # what is being listed: {"id", "count"} or {"asset"}
var _price: int = 0


func build() -> void:
	var head := hbox()
	head.add_child(UiKit.icon("ui/market_price_tag", 16))
	heading("The listing board", head)
	spacer(head)
	head.add_child(_rail("ui/market_rail_shards_on", "SHARDS"))
	var wallet_rail := _rail("ui/market_rail_wallet_off", "USDC")
	wallet_rail.tooltip_text = "The wallet rail (USDC between wallets) stays shut until the owner decides (ROADMAP 12)"
	head.add_child(wallet_rail)
	tabs(TABS, tab, func(i: int) -> void:
		tab = i
		_loaded = false
		refresh())
	if not _loaded:
		_loaded = true
		_load()
		text("Reading the board...", null, UiKit.STEEL)
		return
	match tab:
		0: _board_page()
		1: _sell_page()
		2: _mine_page()
	_footer()


func _rail(key: String, words: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiKit.nine(key)
	sb.content_margin_left = 15
	sb.content_margin_right = 3
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(UiKit.label(words, UiKit.WHITE if key.ends_with("_on") else UiKit.STEEL, true))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


func _load() -> void:
	var board: Dictionary = await CityService.get_route("/api/market")
	var mine: Dictionary = await CityService.get_route(CityService.character_path(asset(), "market"))
	if not is_inside_tree():
		return
	_board = ((board["data"] as Dictionary).get("listings", []) as Array) if bool(board["ok"]) and board["data"] is Dictionary else []
	_mine = mine["data"] if bool(mine["ok"]) and mine["data"] is Dictionary else {}
	if not bool(board["ok"]):
		say(CityService.words(board), UiKit.SIGNAL)
	refresh()


# ---------------------------------------------------------------- the board

func _board_page() -> void:
	var row := hbox(null, 1)
	for i in FILTERS.size():
		var at := i
		var b := small_button(String(FILTERS[i][0]), func() -> void:
			_filter = at
			refresh(), row)
		b.disabled = i == _filter
	var cols := hbox(null, 2)
	for pair: Array in [["ITEM", 132], ["TIER", 24], ["LEFT", 40], ["PRICE", 60]]:
		var l := UiKit.label(String(pair[0]), UiKit.STEEL, true)
		l.custom_minimum_size = Vector2(int(pair[1]), 0)
		cols.add_child(l)
	var list := scroll_list(null, 180)
	var shown := 0
	for l: Dictionary in _board:
		var it: Dictionary = l.get("item", {})
		if not _matches(it):
			continue
		shown += 1
		_listing_row(list, l)
	if shown == 0:
		list.add_child(UiKit.label("NOTHING LISTED OF THAT KIND.", UiKit.STEEL, true))


func _matches(it: Dictionary) -> bool:
	var want := String(FILTERS[_filter][1])
	if want.is_empty():
		return true
	var kind := String(it.get("kind", CityItems.entry(String(it.get("id", ""))).get("kind", "")))
	if want == "consumable":
		return kind in ["consumable", "tool", "material", "scroll"]
	return kind == want


func _listing_row(list: Control, l: Dictionary) -> void:
	var it: Dictionary = l.get("item", {})
	var own := String(l.get("seller", "")) == asset()
	var p := PanelContainer.new()
	var sb := UiKit.nine("ui/market_listing_row_selected" if own else "ui/market_listing_row")
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	list.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	p.add_child(row)
	row.add_child(UiKit.icon(CityItems.icon_key(it), 16))
	var count := int(it.get("count", 1))
	var name := fit(UiKit.label(CityItems.name_of(it).to_upper() + (" X%d" % count if count > 1 else ""), UiKit.WHITE, true))
	name.custom_minimum_size = Vector2(112, 0)
	name.tooltip_text = _detail(it)
	name.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(name)
	var tier := int(it.get("tier", 0))
	var tl := UiKit.label(CityItems.tier_word(tier) if tier > 0 else "-", UiKit.ICE, true)
	tl.custom_minimum_size = Vector2(24, 0)
	row.add_child(tl)
	var left := maxi(0, int(l.get("expiresBell", 0)) - CityItems.bell_now())
	var days := left / BELLS_A_DAY
	var ll := UiKit.label("%d DAY%s" % [days, "" if days == 1 else "S"] if days > 0 else "%d BELLS" % left, UiKit.ICE, true)
	ll.custom_minimum_size = Vector2(40, 0)
	row.add_child(ll)
	price_tag(row, int(l.get("price", 0)), UiKit.LANTERN if int(l.get("price", 0)) <= balance() else UiKit.SIGNAL)
	var id := String(l.get("listing", ""))
	if own:
		row.add_child(UiKit.label("YOURS", UiKit.STEEL, true))
	else:
		small_button("BUY", func() -> void: _buy(id, it), row)


## The live wear and history of an asset, from its item view (C5).
func _detail(it: Dictionary) -> String:
	if not it.has("asset"):
		return CityItems.name_of(it)
	var parts: PackedStringArray = [CityItems.name_of(it)]
	if it.has("wear"):
		parts.append("wear %d of %d, repaired %d" % [int(it["wear"]), CityItems.durability(it), int(it.get("repairs", 0))])
	if bool(it.get("appraised", false)):
		parts.append("appraised")
	var o: Dictionary = it.get("origin", {}) if it.get("origin") is Dictionary else {}
	if not o.is_empty():
		parts.append("found on descent %d at Bell %d" % [int(o.get("descent", 0)), int(o.get("bell", 0))])
	return "; ".join(parts)


func _buy(id: String, it: Dictionary) -> void:
	say("...", UiKit.STEEL)
	var res: Dictionary = await CityService.act("POST", "/api/market/%s/buy" % id, {"character": asset()})
	if not is_inside_tree():
		return
	if not bool(res["ok"]):
		say(CityService.words(res), UiKit.SIGNAL)
		return
	if int(res["status"]) == 202:
		say("Paid. The asset settles on chain: it moves to your wallet in a moment.", UiKit.LANTERN)
		await get_tree().create_timer(2.0).timeout
		if not is_inside_tree():
			return
	_loaded = false
	await screen.reload()
	say("Bought %s." % CityItems.name_of(it).to_lower(), UiKit.VENOM)


# ---------------------------------------------------------------- selling

func _sell_page() -> void:
	var gate: Dictionary = _mine.get("gate", {}) if _mine.get("gate") is Dictionary else {}
	_gate_line(gate)
	var list := scroll_list(null, 110)
	var bound: Dictionary = state().get("bound", {}) if state().get("bound") is Dictionary else {}
	for where: Array in [["PACK", state().get("pack", [])], ["VAULT", (state().get("vault", {}) as Dictionary).get("goods", [])]]:
		for g: Dictionary in where[1]:
			if g.has("ref"):
				continue
			var id := String(g.get("id", ""))
			var free := int(g.get("count", 1)) - (int(bound.get(id, 0)) if String(where[0]) == "PACK" else 0)
			if free <= 0:
				continue
			var offer := {"id": id, "count": mini(free, 20)}
			var row := item_row(list, {"id": id, "count": free}, "%s  /  ASSAY %s EACH" % [where[0], CityItems.shards(CityItems.assay({"id": id}))], _same(offer))
			small_button("CHOOSE", func() -> void: _choose(offer, CityItems.list_price({"id": id}) * mini(free, 20)), row)
	for a: String in screen.assets:
		var it: Dictionary = screen.assets[a]
		var one_digit := String(it.get("kind", "")) == "relic" and int(it.get("number", 0)) < 10
		var held := String(it.get("state", "free")) != "free" or bool(it.get("heirloom", false))
		var row := item_row(list, it, "ASSET  /  WEAR %d OF %d" % [int(it.get("wear", 0)), CityItems.durability(it)], _same({"asset": a}))
		if one_digit:
			row.add_child(UiKit.label("BLIND AUCTION", UiKit.STEEL, true))
		elif held:
			row.add_child(UiKit.label("HELD", UiKit.STEEL, true))
		else:
			small_button("CHOOSE", func() -> void: _choose({"asset": a}, maxi(1, CityItems.assay(it) * 2)), row)
	if _offer.is_empty():
		text("Choose a good stack (20 at most) or an asset. Good pieces go to the Assay House, not the board.", null, UiKit.STEEL)
		return
	_offer_box()


func _same(offer: Dictionary) -> bool:
	return not _offer.is_empty() and JSON.stringify(offer) == JSON.stringify(_offer)


func _choose(offer: Dictionary, price: int) -> void:
	_offer = offer
	_price = price
	refresh()


func _offer_box() -> void:
	var box := PanelContainer.new()
	var sb := UiKit.nine("ui/city_panel_paper", 4)
	box.add_theme_stylebox_override("panel", sb)
	add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	box.add_child(col)
	var thing_now: Dictionary = screen.assets.get(String(_offer.get("asset", "")), _offer) if _offer.has("asset") else _offer
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	col.add_child(row)
	row.add_child(UiKit.icon(CityItems.icon_key(thing_now), 16))
	var name := UiKit.label(CityItems.name_of(thing_now).to_upper() + (" X%d" % int(_offer["count"]) if _offer.has("count") and int(_offer["count"]) > 1 else ""), UiKit.INK, true)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var field := SpinBox.new()
	field.min_value = 1
	field.max_value = 999_999_999
	field.step = 1
	field.value = maxi(1, _price)
	field.custom_minimum_size = Vector2(96, 0)
	field.value_changed.connect(func(v: float) -> void:
		_price = int(v)
		refresh())
	row.add_child(field)
	var race := String(screen.view.get("race", ""))
	var fee := CityMock.fee_for(maxi(1, _price), race)
	var fee_row := HBoxContainer.new()
	fee_row.add_theme_constant_override("separation", 3)
	col.add_child(fee_row)
	fee_row.add_child(UiKit.icon("ui/market_fee_burnt", 12))
	fee_row.add_child(UiKit.label("THE FEE: %d%% OF %s = %s, BURNT. YOU BANK %s." % [10 if race == "dragonkin" else 5, CityItems.shards(_price), CityItems.shards(fee), CityItems.shards(_price - fee)], UiKit.BARK, true))
	col.add_child(UiKit.label("LISTED FOR 336 BELLS (A WEEK). AN ASSET IS FROZEN WHILE LISTED." if _offer.has("asset") else "LISTED FOR 336 BELLS. THE GOODS LEAVE YOUR PACK OR VAULT.", UiKit.BARK, true))
	var go := HBoxContainer.new()
	col.add_child(go)
	var b := Button.new()
	b.text = "List it" + (" (sign list_item)" if _offer.has("asset") else "")
	b.pressed.connect(_list)
	go.add_child(b)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(func() -> void:
		_offer = {}
		refresh())
	go.add_child(cancel)


func _list() -> void:
	var body := _offer.duplicate()
	body["price"] = maxi(1, _price)
	say("...", UiKit.STEEL)
	var res: Dictionary = await CityService.character_act(asset(), "market", body)
	if not is_inside_tree():
		return
	if not bool(res["ok"]):
		say(CityService.words(res), UiKit.SIGNAL)
		return
	var data: Dictionary = res["data"] if res["data"] is Dictionary else {}
	if data.has("transaction"):
		say("Sign list_item in the wallet: the asset is frozen while it is listed...", UiKit.LANTERN)
		var ok: bool = await CityService.sign(String(data["transaction"]), asset())
		if not is_inside_tree():
			return
		if not ok:
			say("Not signed: nothing was listed.", UiKit.SIGNAL)
			return
	_offer = {}
	_loaded = false
	tab = 2
	await screen.reload()
	say("Listed: %s." % String(data.get("listing", "")), UiKit.VENOM)


func _gate_line(gate: Dictionary) -> void:
	if gate.is_empty():
		return
	var open := bool(gate.get("open", false))
	var row := hbox(null, 4)
	row.add_child(UiKit.icon("ui/market_gate_hourglass", 16))
	var words := "THE TRADE GATE IS %s: %d DAYS HELD (14), %d BELLS (24), %d OF 10 LISTINGS THIS WEEK" % [
		"OPEN" if open else "SHUT", int(gate.get("ageDays", 0)), int(gate.get("bells", 0)), int(gate.get("listingsThisWeek", 0))]
	var l := UiKit.label(words, UiKit.VENOM if open else UiKit.SIGNAL, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(270, 0)
	row.add_child(l)


# ---------------------------------------------------------------- my listings

func _mine_page() -> void:
	var gate: Dictionary = _mine.get("gate", {}) if _mine.get("gate") is Dictionary else {}
	_gate_line(gate)
	heading("Open listings")
	var list := scroll_list(null, 90)
	var open: Array = _mine.get("listings", [])
	if open.is_empty():
		list.add_child(UiKit.label("NONE.", UiKit.STEEL, true))
	for l: Dictionary in open:
		var it: Dictionary = l.get("item", {})
		var st := String(l.get("state", "open"))
		var row := item_row(list, it, "%s  /  FEE %s  /  ENDS BELL %d" % [st.to_upper(), CityItems.shards(int(l.get("fee", 0))), int(l.get("expiresBell", 0))])
		price_tag(row, int(l.get("price", 0)))
		var id := String(l.get("listing", ""))
		small_button("WITHDRAW", func() -> void: _withdraw(id), row, st == "open" or st == "pending")
	heading("Sold")
	var sold := scroll_list(null, 50)
	var sales: Array = _mine.get("sales", [])
	if sales.is_empty():
		sold.add_child(UiKit.label("NOTHING SOLD YET.", UiKit.STEEL, true))
	for l: Dictionary in sales:
		var row := item_row(sold, l.get("item", {}), "BANKED %s AFTER THE FEE" % CityItems.shards(int(l.get("price", 0)) - int(l.get("fee", 0))))
		row.add_child(UiKit.icon("ui/market_fee_burnt", 12))


func _withdraw(id: String) -> void:
	say("...", UiKit.STEEL)
	var res: Dictionary = await CityService.act("DELETE", "/api/market/" + id)
	if not is_inside_tree():
		return
	if not bool(res["ok"]):
		say(CityService.words(res), UiKit.SIGNAL)
		return
	_loaded = false
	await screen.reload()
	say("Withdrawn: goods back in the vault, an asset delisted.", UiKit.VENOM)


func _footer() -> void:
	var row := hbox(null, 4)
	row.add_child(UiKit.icon("ui/market_fee_burnt", 12))
	row.add_child(fit(UiKit.label("FEE 5%, BURNT FROM THE SELLER. ONE-DIGIT RELICS: THE BLIND AUCTION.", UiKit.STEEL, true)))
