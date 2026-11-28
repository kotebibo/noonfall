extends CityPanel
## The stalls (Consumables and Tools, Currency and Prices): every good items.json marks `sold`
## "stall", at its list price, into the pack up to its carry limit (the six draughts share 6), or
## into the vault (C15 POST buy). Greenward's stall is the same counter with only the rations.
## The canon's prices never move: torch 300, ration 100, small draught 800.

var _counts: Dictionary = {}
var _to_vault: bool = false


func build() -> void:
	var green := String(get_meta("page", "")) == "greenstall"
	var head := hbox()
	head.add_child(UiKit.icon("icons/ration" if green else "icons/torch", 16))
	heading("Greenward's ration stall" if green else "The stalls of the First Gateward", head)
	text("The cheapest rations in the city, at list." if green else "List prices, never marked up. A good goes into the pack up to its carry limit, or into the vault.", null, UiKit.STEEL)
	var into := hbox()
	into.add_child(UiKit.label("INTO THE", UiKit.ICE, true))
	tabs(["Pack", "Vault"], 1 if _to_vault else 0, func(i: int) -> void:
		_to_vault = i == 1
		refresh())
	var t := get_child(get_child_count() - 1)
	remove_child(t)
	into.add_child(t)
	var list := scroll_list(null, 150)
	for id in _goods(green):
		_row(list, id)
	_weight()


func _goods(green: bool) -> Array[String]:
	var out: Array[String] = []
	for id: String in Content.table("items"):
		var e := Content.item(id)
		if String(e.get("sold", "")) == "stall" and int(e.get("price", 0)) > 0 and (not green or id == "ration"):
			out.append(id)
	out.sort_custom(func(a: String, b: String) -> bool: return _price(a) < _price(b) or (_price(a) == _price(b) and a < b))
	return out


## The server's list price when it has answered GET /api/city/prices, else the content's.
func _price(id: String) -> int:
	var goods: Dictionary = screen.price_list.get("goods", {}) if screen.price_list.get("goods") is Dictionary else {}
	if goods.has(id):
		return int((goods[id] as Dictionary).get("price", 0))
	return int(Content.item(id).get("price", 0))


func _in_pack(id: String) -> int:
	var n := 0
	for g: Dictionary in state().get("pack", []):
		if String(g.get("id", "")) == id and not g.has("ref"):
			n += int(g.get("count", 1))
	return n


func _shared_in_pack(limit: String) -> int:
	var n := 0
	for g: Dictionary in state().get("pack", []):
		if g.has("id") and CityItems.shared_limit(String(g["id"])) == limit:
			n += int(g.get("count", 1))
	return n


func _row(list: Control, id: String) -> void:
	var lim := CityItems.carry(id)
	var shared := CityItems.shared_limit(id)
	var have := _in_pack(id)
	var line := "PACK %d" % have
	if not shared.is_empty():
		line += "  /  %sS %d OF %d" % [shared.to_upper(), _shared_in_pack(shared), int(CityItems.SHARED_LIMITS.get(shared, 6))]
	elif lim > 0:
		line += " OF %d" % lim
	else:
		line += ", NO LIMIT"
	line += "  /  %d G" % int(Content.item(id).get("weight", 0))
	var row := item_row(list, {"id": id}, line)
	var n := int(_counts.get(id, 1))
	small_button("-", func() -> void:
		_counts[id] = maxi(1, n - 1)
		refresh(), row, n > 1)
	var nl := UiKit.label(str(n), UiKit.WHITE, true)
	nl.custom_minimum_size = Vector2(10, 0)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(nl)
	var room := _room(id)
	small_button("+", func() -> void:
		_counts[id] = n + 1
		refresh(), row, _to_vault or n < room)
	price_tag(row, _price(id) * n, UiKit.LANTERN if _price(id) * n <= balance() else UiKit.SIGNAL)
	small_button("BUY", func() -> void: _buy(id, n), row)


## How many more the pack takes under the item's own limit and its shared one (99: weight only).
func _room(id: String) -> int:
	var room := 99
	var lim := CityItems.carry(id)
	if lim > 0:
		room = lim - _in_pack(id)
	var shared := CityItems.shared_limit(id)
	if not shared.is_empty():
		room = mini(room, int(CityItems.SHARED_LIMITS.get(shared, 6)) - _shared_in_pack(shared))
	return maxi(0, room)


func _buy(id: String, n: int) -> void:
	_counts[id] = 1
	var name := CityItems.name_of({"id": id})
	await act("buy", {"id": id, "count": n, "to": "vault" if _to_vault else "pack"},
		"Bought %s%s into the %s." % [name.to_lower(), " x%d" % n if n > 1 else "", "vault" if _to_vault else "pack"])


func _weight() -> void:
	var grams := 0
	for slot: String in state().get("worn", {}):
		grams += CityItems.weight(thing((state()["worn"] as Dictionary)[slot]))
	for g: Dictionary in state().get("pack", []):
		grams += CityItems.weight(thing(g))
	var sheet: Dictionary = screen.view.get("sheet", {}) if screen.view.get("sheet") is Dictionary else {}
	var strength := int((sheet.get("stats", {}) as Dictionary).get("STR", 10))
	var l := GearAudit.load_state(grams, strength)
	var colour: Color = [UiKit.VENOM, UiKit.FLAME, UiKit.SIGNAL][int(l["state"])]
	text("LOAD %d OF %d KG (%d%%): %s. LADEN AT 61%%: SLOWER, A LONGER ROLL; OVERLOADED: NO ROLL, HALF SPEED." % [int(l["kg"]), int(l["capacity"]), int(l["pct"]), String(l["word"])], null, colour)
