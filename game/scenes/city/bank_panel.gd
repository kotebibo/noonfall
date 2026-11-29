extends CityPanel
## The bank (City Facilities rules 7 and 8, C19): the vault (every banked shard and 30 slots of
## goods, ten more at a time to 60), the heir, the heirloom seal and the purse; and the estates
## of the dead (a sealed vault to redeem, goods returned to the Guild) with the finder's Keep or
## Return for a piece taken from a party mate's remains.

const TABS: Array[String] = ["Vault", "Heir and seal", "Estates and finds"]

var _selected: int = -1


func build() -> void:
	var head := hbox()
	head.add_child(UiKit.icon("ui/city_facility_bank", 16))
	heading("The bank of the Scales", head)
	tabs(TABS, tab, func(i: int) -> void:
		tab = i
		_selected = -1
		refresh())
	match tab:
		0: _vault()
		1: _heir()
		2: _estates()


# ---------------------------------------------------------------- the vault

func _vault() -> void:
	var v: Dictionary = state().get("vault", {})
	var goods: Array = v.get("goods", [])
	var slots := int(v.get("slots", 30))
	var top := hbox(null, 6)
	top.add_child(UiKit.icon("ui/bank_vault_door", 48))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	top.add_child(col)
	var cash := hbox(col)
	cash.add_child(UiKit.icon("icons/noonshard", 12))
	cash.add_child(UiKit.label(CityItems.shards(balance()), UiKit.LANTERN))
	col.add_child(UiKit.label("BANKED SHARDS: SAFE FROM THE HOLLOW, WITHOUT LIMIT", UiKit.STEEL, true))
	col.add_child(UiKit.label("GOODS  %d OF %d SLOTS" % [goods.size(), slots], UiKit.ICE, true))
	var more := hbox(col)
	var price := service_price(CityMock.SERVICES["vault_slots"])
	var b := small_button("TEN MORE SLOTS", func() -> void: act("vault/slots", {}, "Ten more vault slots."), more, slots < CityMock.VAULT_MAX)
	b.tooltip_text = "To 60 at most"
	price_tag(more, price)
	# The slot grid: 10 a row, the slots it does not have yet shown locked to 60.
	var grid := GridContainer.new()
	grid.columns = 10
	grid.add_theme_constant_override("h_separation", 1)
	grid.add_theme_constant_override("v_separation", 1)
	add_child(grid)
	for i in mini(CityMock.VAULT_MAX, maxi(slots + 10, 40)):
		var cell := Button.new()
		cell.custom_minimum_size = Vector2(20, 20)
		cell.focus_mode = Control.FOCUS_NONE
		var key := "ui/city_slot_locked" if i >= slots else ("ui/city_slot_selected" if i == _selected else "ui/city_slot")
		for st: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			cell.add_theme_stylebox_override(st, UiKit.nine(key))
		cell.disabled = i >= slots
		if i < goods.size():
			var t := thing(goods[i])
			cell.icon = UiKit.tex(CityItems.icon_key(t))
			cell.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.tooltip_text = CityItems.name_of(t) + (" x%d" % int(t.get("count", 1)) if int(t.get("count", 1)) > 1 else "")
			var at := i
			cell.pressed.connect(func() -> void:
				_selected = at
				refresh())
			if int(t.get("count", 1)) > 1:
				var n := UiKit.hud_label(str(int(t["count"])), UiKit.WHITE)
				n.position = Vector2(11, 12)
				cell.add_child(n)
		grid.add_child(cell)
	if _selected >= 0 and _selected < goods.size():
		var g: Dictionary = goods[_selected]
		var t := thing(g)
		var row := item_row(self, t, _line(t), true)
		small_button("TO THE PACK", func() -> void: _to_pack(g), row)
	else:
		text("Pick a slot to move it to the pack. The pack and buttons page banks what the pack does not carry.", null, UiKit.STEEL)


func _line(t: Dictionary) -> String:
	if CityItems.is_piece(t):
		return "WEAR %d OF %d  /  %d REPAIRS  /  ASSAY %s" % [int(t.get("wear", 0)), CityItems.durability(t), int(t.get("repairs", 0)), CityItems.shards(CityItems.assay(t))]
	return "ASSAY %s EACH" % CityItems.shards(CityItems.assay(t))


func _to_pack(g: Dictionary) -> void:
	var l := loadout()
	var pack: Array = l["pack"]
	if g.has("ref"):
		pack.append({"ref": g["ref"]})
	else:
		var added := false
		for p: Dictionary in pack:
			if p.has("id") and not p.has("ref") and String(p["id"]) == String(g["id"]):
				p["count"] = int(p["count"]) + int(g["count"])
				added = true
		if not added:
			pack.append({"id": g["id"], "count": g["count"]})
	_selected = -1
	await put_loadout(l, "Moved to the pack.")


# ---------------------------------------------------------------- the heir, the heirloom, the purse

func _heir() -> void:
	var heir := String(state().get("heir", ""))
	var own := heir.is_empty() or heir == _wallet_key()
	var box := hbox(null, 6)
	box.add_child(UiKit.icon("ui/wall_heir_seal", 20))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	box.add_child(col)
	col.add_child(UiKit.label("HEIR  " + ("THIS WALLET (THE DEFAULT)" if own else UiKit.short(heir, 6)), UiKit.WHITE, true))
	col.add_child(UiKit.label("THE HEIR'S NEXT CHARACTER TAKES THE VAULT AT 30% DUTY", UiKit.STEEL, true))
	var row := hbox()
	var field := LineEdit.new()
	field.placeholder_text = "an heir's wallet (base58)"
	field.custom_minimum_size = Vector2(196, 0)
	field.add_theme_font_override("font", UiKit.font_small())
	field.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
	row.add_child(field)
	small_button("NAME HEIR", func() -> void: _name_heir(field.text.strip_edges()), row)
	small_button("MINE", func() -> void: _name_heir(_wallet_key()), row)
	text("A change counts from the next Bell: naming is refused during a descent. Another player's wallet waits for the owner's decision (HEIRS_ANY_WALLET is off), so the route refuses it for now.", null, UiKit.STEEL)
	gap(2)
	heading("The heirloom seal")
	var sealed := heirloom_key()
	var seal_row := hbox(null, 6)
	var slot := PanelContainer.new()
	slot.add_theme_stylebox_override("panel", UiKit.nine("ui/bank_heirloom_slot", 2))
	seal_row.add_child(slot)
	if not sealed.is_empty():
		var t := thing(CityItems.held_of(sealed))
		slot.add_child(UiKit.icon(CityItems.icon_key(t), 16))
		var words := VBoxContainer.new()
		seal_row.add_child(words)
		words.add_child(UiKit.label(CityItems.name_of(t), UiKit.WHITE, true))
		words.add_child(UiKit.label("SEALED: NEVER LISTED OR SOLD; A FINDER CAN ONLY RETURN IT", UiKit.LANTERN, true))
		small_button("UNSEAL", func() -> void: act("heirloom", {}, "Unsealed."), seal_row)
	else:
		slot.add_child(UiKit.icon("ui/bank_heirloom_seal", 16))
		seal_row.add_child(UiKit.label("NOTHING SEALED. ONE PIECE OR ASSET, %s TO SEAL" % CityItems.shards(service_price(CityMock.SERVICES["heirloom_seal"])), UiKit.ICE, true))
	var list := scroll_list(null, 60)
	for g in _candidates():
		var t := thing(g)
		if not sealed.is_empty() and CityItems.key_of(g) == sealed:
			continue
		var r := item_row(list, t, "ASSET" if g.has("asset") else "GOOD PIECE")
		small_button("SEAL", func() -> void: act("heirloom", g, "Sealed as the heirloom."), r)
	gap(2)
	_purse()


func _candidates() -> Array:
	var out: Array = []
	for slot: String in state().get("worn", {}):
		var w: Dictionary = (state()["worn"] as Dictionary)[slot]
		if w.has("ref") or w.has("asset"):
			out.append(w)
	for list: Array in [state().get("pack", []), (state().get("vault", {}) as Dictionary).get("goods", [])]:
		for g: Dictionary in list:
			if g.has("ref"):
				out.append({"ref": g["ref"]})
	for a: String in screen.assets:
		if not out.any(func(x: Dictionary) -> bool: return String(x.get("asset", "")) == a):
			out.append({"asset": a})
	return out


func _name_heir(key: String) -> void:
	if key.length() < 32:
		say("That is not a wallet address.", UiKit.SIGNAL)
		return
	say("...", UiKit.STEEL)
	var res: Dictionary = await CityService.act("POST", CityService.character_path(asset(), "heir"), {"heir": key})
	if not is_inside_tree():
		return
	if not bool(res["ok"]):
		say(("Naming an heir comes with the on-chain version." if Characters.showcase else "Naming an heir is not yet available: it waits on the chain's name_heir route (T-099).") if CityService.is_unavailable(res) else CityService.words(res), UiKit.SIGNAL if not CityService.is_unavailable(res) else UiKit.LANTERN)
		return
	say("Sign name_heir in the wallet...", UiKit.LANTERN)
	var ok: bool = await CityService.sign(String((res["data"] as Dictionary).get("transaction", "")), asset())
	if not is_inside_tree():
		return
	await screen.reload()
	say("Heir named." if ok else "Not signed: the heir is as it was.", UiKit.VENOM if ok else UiKit.SIGNAL)


func _purse() -> void:
	var purse: Dictionary = screen.wallet.get("purse", {}) if screen.wallet.get("purse") is Dictionary else {}
	heading("The purse")
	if purse.is_empty():
		unavailable("The wallet's purse, which pays the rent of each find minted to it (C16):", "it waits on the chain's purse in the wallet view (T-095, T-100).")
		return
	var row := hbox()
	row.add_child(UiKit.label("%.4f SOL  /  PAYS %d MINT%s" % [float(purse.get("lamports", 0)) / 1e9, int(purse.get("mints", 0)),
		"" if int(purse.get("mints", 0)) == 1 else "S"], UiKit.ICE, true))
	spacer(row)
	small_button("ADD 0.05 SOL", _fund, row)
	var owed: Array = screen.wallet.get("owed", [])
	if not owed.is_empty():
		text("%d find%s owed: minted by this wallet's next record once the purse can pay." % [owed.size(), "" if owed.size() == 1 else "s"], null, UiKit.FLAME)


func _fund() -> void:
	say("...", UiKit.STEEL)
	var res: Dictionary = await CityService.act("POST", "/api/wallets/%s/purse" % _wallet_key(), {"lamports": 50_000_000})
	if not is_inside_tree():
		return
	if not bool(res["ok"]):
		say(CityService.words(res), UiKit.SIGNAL)
		return
	var ok: bool = await CityService.sign(String((res["data"] as Dictionary).get("transaction", "")), asset())
	if not is_inside_tree():
		return
	await screen.reload()
	say("0.05 SOL in the purse." if ok else "Not signed.", UiKit.VENOM if ok else UiKit.SIGNAL)


func _wallet_key() -> String:
	return CityService.mock.wallet if CityService.is_mock() else Characters.public_key


# ---------------------------------------------------------------- estates and finds

func _estates() -> void:
	var list := scroll_list(null, 200)
	var estates: Array = state().get("inheritance", [])
	heading("Estates for your heir's character", list)
	if estates.is_empty():
		text("None. When a character of a wallet that named you dies, its vault waits here (C19).", list, UiKit.STEEL)
	for e: Dictionary in estates:
		var sealed := String(e.get("state", "")) == "sealed"
		var head := hbox(list, 4)
		head.add_child(UiKit.icon("ui/bank_duty" if sealed else "ui/bank_key", 16))
		head.add_child(UiKit.label("%s  /  %s" % [String(e.get("name", "")).to_upper(), "SEALED" if sealed else "OPEN"], UiKit.WHITE, true))
		if sealed:
			spacer(head)
			price_tag(head, int(e.get("owed", 0)), UiKit.SIGNAL)
			var from := String(e.get("from", ""))
			small_button("REDEEM", func() -> void: act("inheritance/redeem", {"from": from}, "The vault opens: its goods are in yours."), head)
			text("The duty was not covered by its shards. Pay the rest to open it; still sealed at your first Tithe (Bell 12), it is forfeited.", list, UiKit.STEEL)
		for g: Dictionary in e.get("goods", []):
			item_row(list, thing(g), "IN THE SEALED VAULT" if sealed else "PASSES TO YOUR VAULT")
		for r: Dictionary in e.get("returned", []):
			# C19: a returned piece is {"id", "item": its key, "fee"}, redeemed by its id.
			var it := CityItems.held_of(CityItems.key_of(r.get("item")))
			var rid: Variant = int(r["id"]) if r.get("id") is float or r.get("id") is int else CityItems.key_of(r.get("item"))
			var row := item_row(list, thing(it), "RETURNED BY A FINDER: REDEEM FOR %s" % CityItems.shards(int(r.get("fee", 0))))
			small_button("REDEEM", func() -> void: act("inheritance/redeem", {"item": rid}, "Redeemed into your vault."), row)
	gap(4, list)
	heading("Finds held at the Guild", list)
	var finds: Array = state().get("finds", [])
	if finds.is_empty():
		text("None. What you carry out of a party mate's remains waits here for your choice.", list, UiKit.STEEL)
	for f: Dictionary in finds:
		# C19: {"id", "item": its key, "from": the dead one's asset, "name" (T-141), "assay", "keep"
		# (the duty), "bounty", "heirloom"}; the piece's row is in the city state's `pieces`.
		var t := thing(CityItems.held_of(CityItems.key_of(f.get("item"))))
		var value := int(f.get("assay", CityItems.assay(t)))
		var duty := int(f.get("keep", maxi(1, value / 10)))
		var bounty := int(f.get("bounty", maxi(1, value * 2 / 100)))
		# T-141: the dead one's name (C19 `name`); an address only for a death the city never saw.
		var from := String(f.get("name", "")) if f.get("name") is String else ""
		if from.is_empty():
			from = UiKit.short(String(f.get("from", "")))
		var row := item_row(list, t, "FROM %s'S REMAINS  /  ASSAY %s" % [from.to_upper(), CityItems.shards(value)])
		var id := CityItems.id_text(f.get("id"))
		var keep := small_button("KEEP -%s" % CityItems.shards(duty), func() -> void: act("finds/" + id, {"keep": true}, "Kept: it is yours."), row, not bool(f.get("heirloom", false)))
		keep.tooltip_text = "Pay 10% of assay (salvage duty) and keep it"
		var ret := small_button("RETURN +%s" % CityItems.shards(bounty), func() -> void: act("finds/" + id, {"keep": false}, "Returned to the Guild for the heir."), row)
		ret.tooltip_text = "Earn 2% (the bounty); it waits at the Guild for the dead one's heir"
	text("A find not chosen before your next lock is Returned. A sealed heirloom can only be Returned.", list, UiKit.STEEL)
