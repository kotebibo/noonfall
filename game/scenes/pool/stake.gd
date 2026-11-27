extends Control
## The stake screen (contract C5, chain lane). Lists the open pools from `GET /api/pools`,
## shows each member's character card against the band, and lets the party stake through
## `POST /api/pools/:id/enter` (the server returns a transaction; the Wallet autoload
## signs and sends it). The server speaks the truth on band entry; this screen just
## tells the player why the program would refuse so they are not surprised.

signal pool_entered(pool_id: String, signature: String)
signal stake_cancelled()

const BAND_NAMES: Array[String] = ["", "Band I: Lantern Caves", "Band II: Rimehollow", "Band III", "Band IV", "Band V"]

@export var room_code: String = ""

var _wallet: Node
var _api: Node
var _list: VBoxContainer
var _title: Label
var _status: Label
var _character_asset: String = ""
var _character_view: Dictionary = {}


func _ready() -> void:
	_wallet = get_node_or_null("/root/Wallet")
	_api = get_node_or_null("/root/Api")
	_build_ui()
	await _refresh_character()
	await _refresh_pools()


func _build_ui() -> void:
	var root: VBoxContainer = VBoxContainer.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.offset_left = 24.0
	root.offset_top = 24.0
	root.offset_right = -24.0
	root.offset_bottom = -24.0
	add_child(root)
	_title = Label.new()
	_title.text = "Stake a pass"
	_title.add_theme_font_size_override("font_size", 28)
	root.add_child(_title)
	_status = Label.new()
	_status.text = "Loading your character..."
	root.add_child(_status)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var cancel: Button = Button.new()
	cancel.text = "Back"
	cancel.pressed.connect(func() -> void: stake_cancelled.emit())
	root.add_child(cancel)


func _refresh_character() -> void:
	if _wallet == null or String(_wallet.public_key).is_empty():
		_status.text = "Connect your wallet to see pools you can enter."
		return
	var view: Dictionary = await _wallet.living_character()
	if view.is_empty():
		_status.text = "No living character. Roll one first."
		return
	_character_asset = String(view.get("asset", ""))
	_character_view = view
	var level: int = int(view.get("level", 1))
	var state_name: String = String(view.get("state", ""))
	_status.text = "%s · Level %d · %s" % [view.get("name", ""), level, state_name]


func _refresh_pools() -> void:
	for child in _list.get_children():
		child.queue_free()
	if _api == null:
		_list.add_child(_label("The server is not reachable."))
		return
	var res: Dictionary = await _api.get_json("/api/pools")
	if not bool(res.get("ok", false)):
		_list.add_child(_label("Could not load pools (%d)." % int(res.get("status", 0))))
		return
	var pools: Variant = res.get("data")
	if typeof(pools) != TYPE_ARRAY:
		_list.add_child(_label("The server answered no pools."))
		return
	if (pools as Array).is_empty():
		_list.add_child(_label("No pools are open. Check back in a moment."))
		return
	for pool_v in pools as Array:
		if typeof(pool_v) != TYPE_DICTIONARY:
			continue
		_list.add_child(_pool_row(pool_v as Dictionary))


func _pool_row(pool: Dictionary) -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 112)
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	card.add_child(row)

	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(left)
	var band: int = int(pool.get("band", 1))
	var band_name: String = BAND_NAMES[band] if band > 0 and band < BAND_NAMES.size() else "Band %d" % band
	var title: Label = Label.new()
	title.text = "%s · pool %s" % [band_name, String(pool.get("id", "?"))]
	title.add_theme_font_size_override("font_size", 18)
	left.add_child(title)
	var meta: Label = Label.new()
	meta.text = "Party size %d · entry %s SOL · levels %d–%d · best grade %d · %d parties staked" % [
		int(pool.get("partySize", 0)),
		_sol(int(pool.get("entryLamports", 0))),
		int(pool.get("entryLevel", 0)),
		int(pool.get("levelCap", 0)),
		int(pool.get("bestGrade", 0)),
		int(pool.get("parties", 0)),
	]
	left.add_child(meta)
	var refusal: String = _band_refusal(pool)
	if not refusal.is_empty():
		var hint: Label = Label.new()
		hint.text = refusal
		hint.add_theme_color_override("font_color", Color(1, 0.6, 0.4))
		left.add_child(hint)

	var stake_button: Button = Button.new()
	stake_button.text = "Stake"
	stake_button.disabled = not refusal.is_empty() or _character_asset.is_empty() or room_code.is_empty()
	stake_button.pressed.connect(func() -> void: _stake(String(pool.get("id", "")), stake_button))
	row.add_child(stake_button)
	return card


func _band_refusal(pool: Dictionary) -> String:
	if _character_view.is_empty():
		return "Connect a wallet and roll a character to enter."
	var state_name: String = String(_character_view.get("state", ""))
	if state_name == "dead":
		return "This character has fallen; its pass cannot be staked."
	if state_name == "descent":
		return "This character is in a descent; wait for the record."
	if state_name != "alive":
		return "This character has not chosen a class."
	var level: int = int(_character_view.get("level", 1))
	var entry_level: int = int(pool.get("entryLevel", 0))
	var level_cap: int = int(pool.get("levelCap", 0))
	if level < entry_level:
		return "Below the band: level %d < %d (the Lantern Caves open the Rimehollow)." % [level, entry_level]
	if level > level_cap:
		return "Above the band: level %d > %d." % [level, level_cap]
	var best_grade: int = int(pool.get("bestGrade", 9))
	var essences: Variant = _character_view.get("essences")
	if typeof(essences) == TYPE_ARRAY:
		for e_v in essences as Array:
			if typeof(e_v) != TYPE_DICTIONARY:
				continue
			var rated: int = int((e_v as Dictionary).get("rated", 0))
			if rated == 0:
				continue
			if rated > best_grade:
				return "An essence rated %d is weaker than the band's best grade %d." % [rated, best_grade]
	if room_code.is_empty():
		return "Open a room before you stake."
	return ""


func _stake(pool_id: String, button: Button) -> void:
	if pool_id.is_empty() or _api == null or _wallet == null:
		return
	button.disabled = true
	button.text = "Building..."
	var res: Dictionary = await _api.post_json(
		"/api/pools/" + pool_id + "/enter",
		{"room": room_code, "wallet": String(_wallet.public_key), "character": _character_asset},
	)
	if not bool(res.get("ok", false)):
		button.text = "Refused (%d)" % int(res.get("status", 0))
		return
	var data: Variant = res.get("data")
	if typeof(data) != TYPE_DICTIONARY:
		button.text = "Server gave no transaction"
		return
	var tx: String = String((data as Dictionary).get("transaction", ""))
	if tx.is_empty():
		button.text = "Server gave no transaction"
		return
	button.text = "Signing..."
	var signature: String = await _wallet.sign_and_send(tx)
	if signature.is_empty():
		button.text = "Wallet refused"
		button.disabled = false
		return
	button.text = "Staked"
	pool_entered.emit(pool_id, signature)


func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	return label


func _sol(lamports: int) -> String:
	return "%.4f" % (float(lamports) / 1_000_000_000.0)
