extends Control
## The payout view (contract C5, chain lane). Reads GET /api/pools/:id and shows the
## `payouts` block the server computes. Field names match server/src/chain/pools.ts:
## `refund`, `totalLamports`, `rakeLamports`, `potLamports`, `paidPlaces`, `members[]`
## (partyId, memberIndex, wallet, lamports). An entry with `lamports` 0 is a
## non-paying slot — either a member of a party that did not finish in the paid
## places, or a member of a party that never filled and is therefore refunded
## through its party, not through this list.
##
## Signature + Explorer links are shown only when the server reports a real
## signature per member; nothing is invented. On-chain signatures land with T-018
## (`pay_out`) and CR-001 (chain-side guest funding).

signal view_closed()
signal view_standings()

@export var pool_id: String = ""
@export var your_wallet: String = ""

const BandCheckClass := preload("res://scenes/pool/band_check.gd")
const EXPLORER_TX: String = "https://explorer.solana.com/tx/%s?cluster=devnet"
const EXPLORER_ADDRESS: String = "https://explorer.solana.com/address/%s?cluster=devnet"

var _api: Node
var _list: VBoxContainer
var _title: Label
var _status: Label
var _loading_in_flight: bool = false
var _loading_sequence: int = 0


func _ready() -> void:
	_api = get_node_or_null("/root/Api")
	_build_ui()
	PoolStyle.backdrop(self)
	PoolStyle.restyle(self)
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
	_title.text = "Payouts"
	_title.add_theme_font_size_override("font_size", 18)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_title)
	var standings_button: Button = Button.new()
	standings_button.text = "Standings"
	standings_button.pressed.connect(func() -> void: view_standings.emit())
	header.add_child(standings_button)
	var back_button: Button = Button.new()
	back_button.text = "Back"
	back_button.pressed.connect(func() -> void: view_closed.emit())
	header.add_child(back_button)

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


func _render(pool: Dictionary) -> void:
	_render_inner(pool)
	PoolStyle.restyle(self)


func _render_inner(pool: Dictionary) -> void:
	for child in _list.get_children():
		child.queue_free()
	var band: int = int(pool.get("band", 0))
	_title.text = "Payouts  /  %s  /  pool %s" % [BandCheckClass.band_name(band), String(pool.get("id", pool_id))]
	var payouts: Variant = pool.get("payouts")
	if typeof(payouts) != TYPE_DICTIONARY:
		_status.text = "The server has no payouts yet."
		_list.add_child(_label("The authority will post pay_out once entries close."))
		return
	var payouts_dict: Dictionary = payouts as Dictionary
	var refund: bool = bool(payouts_dict.get("refund", false))
	var total: int = int(payouts_dict.get("totalLamports", 0))
	var rake: int = int(payouts_dict.get("rakeLamports", 0))
	var pot: int = int(payouts_dict.get("potLamports", 0))
	var paid_places: int = int(payouts_dict.get("paidPlaces", 0))
	_status.text = "state %s  /  total %s SOL  /  rake %s SOL  /  pot %s SOL  /  %s" % [
		String(pool.get("state", "")),
		_sol(total),
		_sol(rake),
		_sol(pot),
		("refunded" if refund else "%d paid place%s" % [paid_places, "" if paid_places == 1 else "s"]),
	]
	var members: Variant = payouts_dict.get("members", [])
	if typeof(members) != TYPE_ARRAY or (members as Array).is_empty():
		_list.add_child(_label("No members in this pool yet."))
		return
	# Sort: paid members first (by lamports desc), then unpaid, then refunded/lost.
	var ordered: Array = (members as Array).duplicate()
	ordered.sort_custom(func(a: Variant, b: Variant) -> bool:
		if typeof(a) != TYPE_DICTIONARY or typeof(b) != TYPE_DICTIONARY:
			return false
		var la: int = int((a as Dictionary).get("lamports", 0))
		var lb: int = int((b as Dictionary).get("lamports", 0))
		return la > lb)
	for m_v in ordered:
		if typeof(m_v) != TYPE_DICTIONARY:
			continue
		_list.add_child(_member_row(m_v as Dictionary, refund))


func _member_row(member: Dictionary, pool_refunded: bool) -> Control:
	var card: PanelContainer = PanelContainer.new()
	var row: VBoxContainer = VBoxContainer.new()
	card.add_child(row)
	var wallet: String = String(member.get("wallet", ""))
	var lamports_v: int = int(member.get("lamports", 0))
	var mine: bool = not your_wallet.is_empty() and wallet == your_wallet
	var tag: String = ""
	var colour: Color = Color(0.9, 0.9, 0.9)
	if lamports_v > 0:
		tag = "  /  paid"
		colour = Color(0.4, 1.0, 0.6) if mine else Color(0.9, 0.9, 0.9)
	elif pool_refunded:
		tag = "  /  refunded"
	else:
		tag = "  /  no prize"
	var header: Label = Label.new()
	header.text = "%s%s  /  party %s  /  slot %d" % [
		_short_key(wallet),
		("  /  YOUR WALLET" if mine else "") + tag,
		String(member.get("partyId", "")),
		int(member.get("memberIndex", 0)),
	]
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override("font_color", colour)
	row.add_child(header)
	var meta: Label = Label.new()
	meta.text = "%s SOL" % _sol(lamports_v)
	meta.add_theme_font_size_override("font_size", 12)
	row.add_child(meta)
	var signature: String = String(member.get("signature", ""))
	if not signature.is_empty():
		var link: LinkButton = LinkButton.new()
		link.text = "View transaction on Solana Explorer"
		link.add_theme_font_size_override("font_size", 11)
		var url: String = EXPLORER_TX % signature
		link.pressed.connect(func() -> void: OS.shell_open(url))
		row.add_child(link)
	elif not wallet.is_empty():
		var address_link: LinkButton = LinkButton.new()
		address_link.text = "View wallet on Solana Explorer"
		address_link.add_theme_font_size_override("font_size", 11)
		var url2: String = EXPLORER_ADDRESS % wallet
		address_link.pressed.connect(func() -> void: OS.shell_open(url2))
		row.add_child(address_link)
	return card


func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	return label


func _sol(lamports: int) -> String:
	return "%.4f" % (float(lamports) / 1_000_000_000.0)


func _short_key(key: String) -> String:
	if key.length() <= 12:
		return key
	return key.substr(0, 4) + "…" + key.substr(key.length() - 4, 4)
