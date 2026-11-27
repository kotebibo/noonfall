extends Control
## The payout screen (contract C5, chain lane). Reads the pool's `payouts` array from
## `GET /api/pools/:id`, one row per paid member with the lamports and the signature of
## its `pay_out` transaction. Each signature becomes an explorer link on devnet.

signal payout_closed()

@export var pool_id: String = ""
@export var your_wallet: String = ""

const EXPLORER_BASE: String = "https://explorer.solana.com/tx/%s?cluster=devnet"

var _api: Node
var _list: VBoxContainer
var _title: Label
var _status: Label


func _ready() -> void:
	_api = get_node_or_null("/root/Api")
	_build_ui()
	await _refresh()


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
	_title.text = "Payouts"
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
	var back: Button = Button.new()
	back.text = "Done"
	back.pressed.connect(func() -> void: payout_closed.emit())
	root.add_child(back)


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
	_status.text = "Pool %s · %s" % [String(pool.get("id", pool_id)), String(pool.get("state", ""))]
	var payouts: Variant = pool.get("payouts", [])
	if typeof(payouts) != TYPE_ARRAY or (payouts as Array).is_empty():
		_list.add_child(_label("No payouts yet. The authority pays once entries close."))
		return
	var rake_shown: bool = false
	for p_v in payouts as Array:
		if typeof(p_v) != TYPE_DICTIONARY:
			continue
		_list.add_child(_payout_row(p_v as Dictionary))
	if not rake_shown and pool.has("rakeLamports"):
		_list.add_child(_label("Rake taken: %s SOL" % _sol(int(pool.get("rakeLamports", 0)))))


func _payout_row(payout: Dictionary) -> Control:
	var card: PanelContainer = PanelContainer.new()
	var row: VBoxContainer = VBoxContainer.new()
	card.add_child(row)
	var wallet: String = String(payout.get("wallet", ""))
	var mine: bool = not your_wallet.is_empty() and wallet == your_wallet
	var header: Label = Label.new()
	var place: int = int(payout.get("place", 0))
	var tag: String = " · YOUR WALLET" if mine else ""
	header.text = "%s · place %d%s" % [_short_key(wallet), place, tag]
	header.add_theme_font_size_override("font_size", 16)
	if mine:
		header.add_theme_color_override("font_color", Color(0.4, 1, 0.6))
	row.add_child(header)
	var meta: Label = Label.new()
	meta.text = "%s SOL · party %s" % [_sol(int(payout.get("lamports", 0))), String(payout.get("party", ""))]
	row.add_child(meta)
	var signature: String = String(payout.get("signature", ""))
	if signature.is_empty():
		var waiting: Label = Label.new()
		waiting.text = "Signature pending"
		row.add_child(waiting)
	else:
		var link: LinkButton = LinkButton.new()
		link.text = "View on Solana Explorer"
		var url: String = EXPLORER_BASE % signature
		link.pressed.connect(func() -> void: OS.shell_open(url))
		row.add_child(link)
		var sig_label: Label = Label.new()
		sig_label.text = signature
		sig_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
		row.add_child(sig_label)
	return card


func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	return label


func _sol(lamports: int) -> String:
	return "%.4f" % (float(lamports) / 1_000_000_000.0)


func _short_key(key: String) -> String:
	if key.length() <= 12:
		return key
	return key.substr(0, 4) + "…" + key.substr(key.length() - 4, 4)
