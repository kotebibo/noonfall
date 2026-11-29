extends Control
## The stake view (contract C5, chain lane). Lists the open pools from GET /api/pools
## and shows each pool against the member's character and the room's party. On stake
## it POSTs /api/pools/:id/enter and hands the returned transaction to the Wallet
## autoload. Band entry mirrors C6 through BandCheck: the server does not yet send
## entryLevel / levelCap / bestGrade, so when they are absent the view derives them
## from the band constants.

signal pool_entered(pool_id: String, signature: String)
signal view_closed()
signal view_standings(pool_id: String)

const BandCheckClass := preload("res://scenes/pool/band_check.gd")

const PANEL_WIDTH: int = 608         # fits inside a 640x360 viewport with margins
const ROW_HEIGHT: float = 34.0     # a city row: the title, its line and a hint

@export var entry_pool_id: String = ""
@export var room_code: String = ""

var _wallet: Node
var _api: Node
var _list: VBoxContainer
var _title: Label
var _status: Label
var _back_button: Button

# One in-flight refresh at a time; a second ready() or press cancels nothing but is
# dropped. The counters stop a stale result from overwriting a fresh one.
var _character_view: Dictionary = {}
var _pool_views: Array = []
var _room_view: Dictionary = {}
var _loading_sequence: int = 0
var _loading_in_flight: bool = false
var _staking_pool_id: String = ""


func _ready() -> void:
	_wallet = get_node_or_null("/root/Wallet")
	_api = get_node_or_null("/root/Api")
	_build_ui()
	PoolStyle.backdrop(self)
	PoolStyle.restyle(self)
	refresh()


## The controller re-enters the view by calling this; it replaces whatever is being
## loaded with a fresh pass.
func refresh() -> void:
	_loading_sequence += 1
	var my_sequence: int = _loading_sequence
	_run_refresh(my_sequence)


func _run_refresh(my_sequence: int) -> void:
	if _loading_in_flight:
		return
	_loading_in_flight = true
	_status.text = "Loading pools and your character..."
	var character: Dictionary = {}
	if _wallet != null and not String(_wallet.public_key).is_empty():
		character = await _wallet.living_character()
	if my_sequence != _loading_sequence:
		_loading_in_flight = false
		return
	_character_view = character
	var room: Dictionary = {}
	if not room_code.is_empty() and _api != null:
		var room_res: Dictionary = await _api.get_json("/api/rooms/" + room_code)
		if bool(room_res.get("ok", false)) and typeof(room_res.get("data")) == TYPE_DICTIONARY:
			room = room_res.get("data") as Dictionary
	if my_sequence != _loading_sequence:
		_loading_in_flight = false
		return
	_room_view = room
	var pools: Array = []
	if _api != null:
		var res: Dictionary = await _api.get_json("/api/pools")
		if bool(res.get("ok", false)) and typeof(res.get("data")) == TYPE_ARRAY:
			pools = res.get("data") as Array
	if my_sequence != _loading_sequence:
		_loading_in_flight = false
		return
	_pool_views = pools
	_loading_in_flight = false
	_render()


func _build_ui() -> void:
	custom_minimum_size = Vector2(640, 360)
	var root: VBoxContainer = VBoxContainer.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.offset_left = 18.0
	root.offset_top = 14.0
	root.offset_right = -18.0
	root.offset_bottom = -14.0
	add_child(root)

	var header: HBoxContainer = HBoxContainer.new()
	root.add_child(header)
	_title = Label.new()
	_title.text = "Stake a pass"
	_title.add_theme_font_size_override("font_size", 18)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_title)
	_back_button = Button.new()
	_back_button.text = "Back"
	_back_button.pressed.connect(func() -> void: view_closed.emit())
	header.add_child(_back_button)

	_status = Label.new()
	_status.text = ""
	root.add_child(_status)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_list)


func _render() -> void:
	_render_inner()
	PoolStyle.restyle(self)


func _render_inner() -> void:
	for child in _list.get_children():
		child.queue_free()
	_status.text = _status_line()
	if _pool_views.is_empty():
		_list.add_child(_label("No pools are open."))
		return
	for pool_v in _pool_views:
		if typeof(pool_v) != TYPE_DICTIONARY:
			continue
		if entry_pool_id.is_empty() or str(pool_v.get("id", "")) == entry_pool_id:
			_list.add_child(_pool_card(pool_v as Dictionary))


func _status_line() -> String:
	var parts: Array = []
	if _character_view.is_empty():
		parts.append("No living character; connect wallet or roll")
	else:
		parts.append("%s  /  lvl %d  /  %s" % [
			String(_character_view.get("name", "")),
			int(_character_view.get("level", 0)),
			String(_character_view.get("state", "")),
		])
	if not room_code.is_empty():
		parts.append("room %s" % room_code)
		if typeof(_room_view.get("players")) == TYPE_ARRAY:
			parts.append("%d in party" % (_room_view.get("players") as Array).size())
	else:
		parts.append("no room")
	return "  /  ".join(parts)


func _pool_card(pool: Dictionary) -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	card.add_child(row)

	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(left)
	var band: int = int(pool.get("band", 0))
	var title: Label = Label.new()
	title.text = "%s  /  pool %s" % [BandCheckClass.band_name(band), str(pool.get("id", "?"))]
	title.add_theme_font_size_override("font_size", 14)
	left.add_child(title)
	var entry_level: int = int(pool.get("entryLevel", BandCheckClass.BAND_ENTRY_LEVEL[band] if band >= 1 and band < BandCheckClass.BAND_ENTRY_LEVEL.size() else 0))
	var level_cap: int = int(pool.get("levelCap", BandCheckClass.BAND_LEVEL_CAP[band] if band >= 1 and band < BandCheckClass.BAND_LEVEL_CAP.size() else 0))
	var best_grade: int = int(pool.get("bestGrade", BandCheckClass.BAND_BEST_GRADE[band] if band >= 1 and band < BandCheckClass.BAND_BEST_GRADE.size() else 9))
	var meta: Label = Label.new()
	meta.text = "Party %d  /  entry %s SOL  /  levels %d–%d  /  best grade %d  /  %d parties  /  %s" % [
		int(pool.get("partySize", 0)),
		_sol(int(pool.get("entryLamports", 0))),
		entry_level,
		level_cap,
		best_grade,
		int(pool.get("parties", 0)),
		String(pool.get("state", "?")),
	]
	meta.add_theme_font_size_override("font_size", 11)
	left.add_child(meta)
	var refusal: String = _refusal_for(pool)
	if not refusal.is_empty():
		var hint: Label = Label.new()
		hint.text = refusal
		hint.add_theme_color_override("font_color", Color(1, 0.6, 0.4))
		hint.add_theme_font_size_override("font_size", 11)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(hint)

	var stake_button: Button = Button.new()
	stake_button.text = "Stake"
	stake_button.custom_minimum_size = Vector2(72, 0)
	stake_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pool_id: String = str(pool.get("id", ""))
	var busy: bool = not _staking_pool_id.is_empty()
	stake_button.disabled = not refusal.is_empty() or busy or pool_id.is_empty()
	if busy and _staking_pool_id == pool_id:
		stake_button.text = "Staking…"
	stake_button.pressed.connect(func() -> void: _stake(pool_id, stake_button))
	row.add_child(stake_button)
	var standings: Button = Button.new()
	standings.text = "Standings"
	standings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	standings.pressed.connect(func() -> void: view_standings.emit(pool_id))
	row.add_child(standings)
	return card


func _refusal_for(pool: Dictionary) -> String:
	if _room_view.has("rift") and pool.has("rift") and int(_room_view["rift"]) != int(pool["rift"]):
		return "Choose a pool for this room?s rift."
	if _wallet == null or String(_wallet.public_key).is_empty():
		return "Connect your wallet."
	if room_code.is_empty():
		return "Open or join a room first."
	if _room_view.is_empty():
		return "The room is not reachable."
	var state_name: String = String(_room_view.get("state", ""))
	if state_name != "" and state_name != "lobby":
		return "This room has already started."
	return BandCheckClass.refusal(_character_view, pool)


func _stake(pool_id: String, button: Button) -> void:
	if pool_id.is_empty() or _api == null or _wallet == null:
		return
	if not _staking_pool_id.is_empty():
		return
	_staking_pool_id = pool_id
	button.text = "Building…"
	button.disabled = true
	var character_asset: String = String(_character_view.get("asset", ""))
	var res: Dictionary = await _api.post_json(
		"/api/pools/" + pool_id + "/enter",
		{"room": room_code, "wallet": String(_wallet.public_key), "character": character_asset},
	)
	if not bool(res.get("ok", false)):
		_staking_pool_id = ""
		var status_code: int = int(res.get("status", 0))
		var reason: String = "Refused (%d)" % status_code
		var data: Variant = res.get("data")
		if typeof(data) == TYPE_DICTIONARY and (data as Dictionary).has("error"):
			reason = String((data as Dictionary).get("error"))
		button.text = "Refused"
		_status.text = reason
		button.disabled = false
		return
	var body: Variant = res.get("data")
	var tx: String = ""
	if typeof(body) == TYPE_DICTIONARY:
		tx = String((body as Dictionary).get("transaction", ""))
	if tx.is_empty():
		_staking_pool_id = ""
		button.text = "No transaction"
		_status.text = "The server did not return a transaction (T-018 pending)."
		button.disabled = false
		return
	button.text = "Signing…"
	var signature: String = await _wallet.sign_and_send(tx)
	if signature.is_empty():
		_staking_pool_id = ""
		button.text = "Wallet refused"
		button.disabled = false
		return
	_staking_pool_id = ""
	button.text = "Staked"
	pool_entered.emit(pool_id, signature)


func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	return label


func _sol(lamports: int) -> String:
	return "%.4f" % (float(lamports) / 1_000_000_000.0)
