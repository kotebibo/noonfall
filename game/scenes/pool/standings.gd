extends Control
## The standings screen (contract C5, chain lane). Reads `GET /api/pools/:id`, which
## returns the pool, its standings and its payouts. One row per party; this party's row
## is highlighted, and BOT rows (bot-only parties, filled from the demo stock) are
## marked so a player can tell themselves from the backdrop.

signal continue_to_payout(pool_id: String)
signal standings_closed()

@export var pool_id: String = ""
@export var your_party_id: String = ""

const REFRESH_INTERVAL_S: float = 5.0

var _api: Node
var _list: VBoxContainer
var _title: Label
var _status: Label
var _refresh_timer: float = 0.0
var _continue_button: Button


func _ready() -> void:
	_api = get_node_or_null("/root/Api")
	_build_ui()
	await _refresh()


func _process(delta: float) -> void:
	_refresh_timer += delta
	if _refresh_timer >= REFRESH_INTERVAL_S:
		_refresh_timer = 0.0
		_refresh()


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
	_title.text = "Standings"
	_title.add_theme_font_size_override("font_size", 28)
	root.add_child(_title)
	_status = Label.new()
	_status.text = "Loading..."
	root.add_child(_status)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var buttons: HBoxContainer = HBoxContainer.new()
	root.add_child(buttons)
	_continue_button = Button.new()
	_continue_button.text = "See payouts"
	_continue_button.disabled = true
	_continue_button.pressed.connect(func() -> void: continue_to_payout.emit(pool_id))
	buttons.add_child(_continue_button)
	var back: Button = Button.new()
	back.text = "Back"
	back.pressed.connect(func() -> void: standings_closed.emit())
	buttons.add_child(back)


func _refresh() -> void:
	if _api == null or pool_id.is_empty():
		_status.text = "No pool to show."
		return
	var res: Dictionary = await _api.get_json("/api/pools/" + pool_id)
	if not bool(res.get("ok", false)):
		_status.text = "Could not load pool (%d)." % int(res.get("status", 0))
		return
	var data: Variant = res.get("data")
	if typeof(data) != TYPE_DICTIONARY:
		_status.text = "The server answered without a pool."
		return
	_render(data as Dictionary)


func _render(pool: Dictionary) -> void:
	for child in _list.get_children():
		child.queue_free()
	var state_name: String = String(pool.get("state", ""))
	_status.text = "Pool %s · %s · %d parties" % [
		String(pool.get("id", pool_id)),
		state_name,
		int(pool.get("parties", 0)),
	]
	var standings: Variant = pool.get("standings", [])
	if typeof(standings) != TYPE_ARRAY or (standings as Array).is_empty():
		_list.add_child(_label("No parties have cleared yet."))
	else:
		var rank: int = 0
		for s_v in standings as Array:
			if typeof(s_v) != TYPE_DICTIONARY:
				continue
			rank += 1
			_list.add_child(_standing_row(rank, s_v as Dictionary))
	_continue_button.disabled = state_name != "closed" and state_name != "paying" and state_name != "paid"


func _standing_row(rank: int, standing: Dictionary) -> Control:
	var card: PanelContainer = PanelContainer.new()
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	card.add_child(row)
	var place: Label = Label.new()
	place.text = "%d." % rank
	place.custom_minimum_size = Vector2(48, 0)
	row.add_child(place)
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(left)
	var pid: String = String(standing.get("party", ""))
	var is_bot: bool = bool(standing.get("bot", false))
	var mine: bool = not your_party_id.is_empty() and pid == your_party_id
	var tag: String = ""
	if mine:
		tag = " · YOUR PARTY"
	elif is_bot:
		tag = " · BOT"
	var title: Label = Label.new()
	title.text = "Party %s%s" % [pid, tag]
	title.add_theme_font_size_override("font_size", 16)
	if mine:
		title.add_theme_color_override("font_color", Color(0.4, 1, 0.6))
	elif is_bot:
		title.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	left.add_child(title)
	var meta: Label = Label.new()
	meta.text = "clear tick %d · deaths %d · attempt %d" % [
		int(standing.get("ticks", 0)),
		int(standing.get("deaths", 0)),
		int(standing.get("attempt", 0)),
	]
	left.add_child(meta)
	return card


func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	return label
