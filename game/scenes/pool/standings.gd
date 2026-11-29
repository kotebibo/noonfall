extends Control
## The standings view (contract C5, chain lane). Reads GET /api/pools/:id and shows
## one row per party in the order the server sorts them (ranked first, then the
## non-ranked parties by id). Fields match server/src/chain/pools.ts `poolDetail`:
## party.partyId, room, members, full, rank, ticks, deaths, attempts.
##
## The server does not yet mark bot parties; "BOT" is shown only when the server
## adds it, so no row is marked with evidence it has not given.

signal continue_to_payout()
signal view_closed()

const BandCheckClass := preload("res://scenes/pool/band_check.gd")

const REFRESH_INTERVAL_S: float = 5.0

@export var pool_id: String = ""
@export var your_room: String = ""
@export var your_wallet: String = ""

var _api: Node
var _list: VBoxContainer
var _title: Label
var _status: Label
var _continue_button: Button
var _back_button: Button
var _refresh_timer: float = 0.0
var _loading_in_flight: bool = false
var _loading_sequence: int = 0


func _ready() -> void:
	_api = get_node_or_null("/root/Api")
	_build_ui()
	PoolStyle.backdrop(self)
	PoolStyle.restyle(self)
	refresh()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_refresh_timer += delta
	if _refresh_timer >= REFRESH_INTERVAL_S:
		_refresh_timer = 0.0
		refresh()


func refresh() -> void:
	_loading_sequence += 1
	_run_refresh(_loading_sequence)


func _run_refresh(my_sequence: int) -> void:
	if _loading_in_flight or _api == null or pool_id.is_empty():
		if pool_id.is_empty():
			_status.text = "No pool selected."
		return
	_loading_in_flight = true
	var res: Dictionary = await _api.get_json("/api/pools/" + pool_id)
	_loading_in_flight = false
	if my_sequence != _loading_sequence:
		return
	if not bool(res.get("ok", false)):
		_status.text = "Could not load pool (%d)." % int(res.get("status", 0))
		return
	var data: Variant = res.get("data")
	if typeof(data) != TYPE_DICTIONARY:
		_status.text = "The server answered without a pool."
		return
	_render(data as Dictionary)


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
	_title.text = "Standings"
	_title.add_theme_font_size_override("font_size", 18)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_title)
	_back_button = Button.new()
	_back_button.text = "Back"
	_back_button.pressed.connect(func() -> void: view_closed.emit())
	header.add_child(_back_button)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 11)
	root.add_child(_status)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var buttons: HBoxContainer = HBoxContainer.new()
	root.add_child(buttons)
	_continue_button = Button.new()
	_continue_button.text = "See payouts"
	_continue_button.disabled = true
	_continue_button.pressed.connect(func() -> void: continue_to_payout.emit())
	buttons.add_child(_continue_button)


func _render(pool: Dictionary) -> void:
	_render_inner(pool)
	PoolStyle.restyle(self)


func _render_inner(pool: Dictionary) -> void:
	for child in _list.get_children():
		child.queue_free()
	var band: int = int(pool.get("band", 0))
	_title.text = "Standings  /  %s  /  pool %s" % [BandCheckClass.band_name(band), str(pool.get("id", pool_id))]
	var state_name: String = String(pool.get("state", ""))
	var parts_count: int = int(pool.get("parties", 0))
	_status.text = "state %s  /  %d parties  /  entry %s SOL" % [
		state_name,
		parts_count,
		_sol(int(pool.get("entryLamports", 0))),
	]
	var standings: Variant = pool.get("standings", [])
	if typeof(standings) != TYPE_ARRAY or (standings as Array).is_empty():
		_list.add_child(_label("No parties have entered yet."))
	else:
		for s_v in standings as Array:
			if typeof(s_v) != TYPE_DICTIONARY:
				continue
			_list.add_child(_party_card(s_v as Dictionary, int(pool.get("partySize", 0))))
	# The payouts button only fires once the pool has moved out of its open state;
	# before that the detail route may include provisional numbers but they are not
	# what the chain will pay.
	_continue_button.disabled = state_name == "open"


func _party_card(party: Dictionary, party_size: int) -> Control:
	var card: PanelContainer = PanelContainer.new()
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	card.add_child(row)

	var rank_v: Variant = party.get("rank")
	var rank_label: Label = Label.new()
	rank_label.text = str(int(rank_v)) + "." if rank_v != null and int(rank_v) > 0 else "—"
	rank_label.custom_minimum_size = Vector2(32, 0)
	row.add_child(rank_label)

	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(left)
	var room_text: String = str(party.get("room", ""))
	var is_mine: bool = (not your_room.is_empty() and room_text == your_room) or _contains_wallet(party)
	var is_bot: bool = bool(party.get("bot", false))
	var tag: String = ""
	if is_mine:
		tag = "  /  YOUR PARTY"
	elif is_bot:
		tag = "  /  BOT"
	var party_id: String = str(party.get("partyId", ""))
	var title: Label = Label.new()
	title.text = "Party %s  /  room %s%s" % [party_id, room_text, tag]
	title.add_theme_font_size_override("font_size", 13)
	if is_mine:
		title.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
	elif is_bot:
		title.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	left.add_child(title)

	var full: bool = bool(party.get("full", false))
	var attempts: int = int(party.get("attempts", 0))
	var ticks_v: Variant = party.get("ticks")
	var deaths_v: Variant = party.get("deaths")
	var members_v: Variant = party.get("members")
	var members_count: int = (members_v as Array).size() if typeof(members_v) == TYPE_ARRAY else 0
	var meta_parts: Array = []
	meta_parts.append("%d/%d seats" % [members_count, party_size])
	if not full:
		meta_parts.append("not filled")
	meta_parts.append("%d attempt%s" % [attempts, "" if attempts == 1 else "s"])
	if ticks_v != null:
		meta_parts.append("clear %d ticks  /  %d deaths" % [int(ticks_v), int(deaths_v)])
	else:
		meta_parts.append("no clear yet")
	var meta: Label = Label.new()
	meta.text = "  /  ".join(meta_parts)
	meta.add_theme_font_size_override("font_size", 11)
	left.add_child(meta)
	return card


func _contains_wallet(party: Dictionary) -> bool:
	if your_wallet.is_empty():
		return false
	var members: Variant = party.get("members")
	if typeof(members) != TYPE_ARRAY:
		return false
	for m in members as Array:
		# A member is its wallet, or {wallet, ...} where the route gives more.
		var w := str((m as Dictionary).get("wallet", "")) if m is Dictionary else str(m)
		if w == your_wallet:
			return true
	return false


func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	return label


func _sol(lamports: int) -> String:
	return "%.4f" % (float(lamports) / 1_000_000_000.0)
