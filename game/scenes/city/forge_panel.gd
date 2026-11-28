extends CityPanel
## A Gateward smithy and its forge (Equipment Tiers rule 10, Wear and Repair rules 7 and 8, C15):
## tier-1 and tier-2 pieces ready-made at list (units x the tier's unit price; city-made pieces are
## goods, never assets), repairs at missing x list / (2 x maximum) rounded up, at most three a
## piece, and salvage for materials. A relic is mended at the Assay House on assay instead.

const TABS: Array[String] = ["Repair and salvage", "Buy ready-made"]
const FAMILIES: Array[String] = ["weapon", "offhand", "body", "head", "hands", "feet", "trinket"]

var _family: String = "body"


func build() -> void:
	var head := hbox()
	head.add_child(UiKit.icon("icons/eq_hammer_t1", 16))
	heading("The smithy of the First Gateward", head)
	tabs(TABS, tab, func(i: int) -> void:
		tab = i
		refresh())
	if tab == 0:
		_repairs()
	else:
		_shop()


func _repairs() -> void:
	text("A repair restores full durability; a piece takes three at most, then its next break is final. Salvage gives one material of its tier's grade per two units.", null, UiKit.STEEL)
	var list := scroll_list(null, 220)
	var any := false
	for g in _owned():
		var t := thing(g)
		if not CityItems.is_piece(t) and String(t.get("kind", "")) != "relic":
			continue
		any = true
		var maximum := CityItems.durability(t)
		var wear := int(t.get("wear", maximum))
		var repairs := int(t.get("repairs", 0))
		var relic := String(t.get("kind", "")) == "relic"
		var price := CityItems.repair_price(t, CityItems.modifier(String(screen.view.get("race", "")), "service"))
		var row := item_row(list, t, "%s  /  %d OF 3 REPAIRS%s" % [String(g.get("where", "")), repairs, "  /  FADED %d%%" % CityItems.fade_pct(wear, maximum) if CityItems.fade_pct(wear, maximum) < 100 else ""])
		wear_bar(row, wear, maximum, 40)
		if price > 0 and repairs < 3:
			price_tag(row, price, UiKit.LANTERN if price <= balance() else UiKit.SIGNAL)
		var body: Dictionary = {"ref": g["ref"]} if g.has("ref") else {"asset": g["asset"]}
		small_button("MEND" if relic else "REPAIR", func() -> void: act("repair", body, "Mended at the Assay House." if relic else "Repaired to full."),
			row, price > 0 and repairs < 3)
		if not relic and not String(g.get("where", "")).begins_with("WORN"):
			small_button("SALVAGE", func() -> void: act("salvage", body, "Salvaged into materials."), row)
	if not any:
		list.add_child(UiKit.label("NOTHING TO REPAIR: THE BOUND KIT NEVER WEARS.", UiKit.STEEL, true))


func _owned() -> Array:
	var out: Array = []
	for slot: String in state().get("worn", {}):
		var w: Dictionary = (state()["worn"] as Dictionary)[slot]
		if w.has("ref") or w.has("asset"):
			var g := w.duplicate()
			g["where"] = "WORN: " + String(CityItems.SLOT_WORDS[slot]).to_upper()
			out.append(g)
	for pair: Array in [["PACK", state().get("pack", [])], ["VAULT", (state().get("vault", {}) as Dictionary).get("goods", [])]]:
		for g: Dictionary in pair[1]:
			if g.has("ref"):
				out.append({"ref": g["ref"], "where": pair[0]})
	for a: String in screen.assets:
		if not out.any(func(x: Dictionary) -> bool: return String(x.get("asset", "")) == a):
			out.append({"asset": a, "where": "WALLET"})
	return out


func _shop() -> void:
	var picks := hbox(null, 1)
	for fam in FAMILIES:
		var f := fam
		var b := small_button(String(CityItems.SLOT_WORDS.get(fam, "Trinket")).to_upper(), func() -> void:
			_family = f
			refresh(), picks)
		b.disabled = fam == _family
	text("Ready-made pieces are goods: worn, sold to the Assay House or banked, never minted or listed. Tiers 3 to 5 come only from materials carried out of the Hollow.", null, UiKit.STEEL)
	var list := scroll_list(null, 200)
	var ids: Array[String] = []
	if _family == "weapon":
		for id: Variant in Content.class_def(String(screen.view.get("class", ""))).get("families", []):
			ids.append(String(id))
	else:
		ids.append(_family)
	for id in ids:
		for pattern: String in CityItems.patterns(id):
			for tier in [1, 2]:
				var t := {"id": id, "pattern": pattern, "tier": tier, "kind": "equipment", "wear": CityItems.gear("durability", tier)}
				var parts: PackedStringArray = []
				var line := CityItems.line(id, pattern)
				for stat: String in line:
					parts.append("%s %s%d" % [stat, "+" if int(line[stat]) > 0 else "", int(line[stat]) * tier])
				var grams := CityItems.weight(t) if _family != "weapon" else int(Content.item(id).get("weight", 0))
				var row := item_row(list, t, "%s  /  %s G  /  %d POINTS" % [", ".join(parts), CityItems.shards(grams), CityItems.gear("durability", tier)])
				var price := CityItems.list_price(t)
				price_tag(row, price, UiKit.LANTERN if price <= balance() else UiKit.SIGNAL)
				small_button("BUY", func() -> void: act("buy", {"id": id, "pattern": pattern, "tier": tier, "count": 1, "to": "pack"},
					"%s is in the pack." % CityItems.piece_name(id, pattern, tier)), row)
