extends Control
## Pool controller (chain lane, contract C5). One Control the lobby instantiates for
## the rift-pass flow; swaps between stake, standings and payout. Properties:
##
##   room_code: String         — the room the party plays from, passed to stake
##   selected_pool_id: String  — the pool to show standings and payouts for; empty
##                               before a stake lands
##
## Signals:
##   pool_entered(pool_id: String, signature: String)
##                               — a stake landed; the lobby can update its view and
##                                 keep this controller open on the standings
##   closed()                    — the player pressed Back from the stake view with no
##                                 selected pool; the lobby should return to itself
##
## The controller fits a 640x360 viewport: 8 px margins and 11–18 px label sizes.

signal pool_entered(pool_id: String, signature: String)
signal closed()

const StakeScene := preload("res://scenes/pool/stake.gd")
const StandingsScene := preload("res://scenes/pool/standings.gd")
const PayoutScene := preload("res://scenes/pool/payout.gd")

enum View { STAKE, STANDINGS, PAYOUT }

@export var room_code: String = ""
@export var entry_pool_id: String = ""
@export var selected_pool_id: String = ""
## The lobby may set this when it knows the member's wallet, so highlights and
## "YOUR PARTY" / "YOUR WALLET" rows work without round-tripping the Wallet
## autoload from every sub-view.
@export var your_wallet: String = ""

var _container: Control
var _current_view: int = View.STAKE
var _current_child: Control


func _ready() -> void:
	custom_minimum_size = Vector2(640, 360)
	_container = Control.new()
	_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_container)
	# After a stake-and-run flow the lobby may open the controller straight on the
	# standings; otherwise we start at the stake list.
	if selected_pool_id.is_empty():
		_show(View.STAKE)
	else:
		_show(View.STANDINGS)


## Navigates back into the controller from the lobby — for instance after a run has
## ended and the lobby wants to show the payout. `pool_id` becomes the controller's
## selected pool.
func open_standings(pool_id: String) -> void:
	selected_pool_id = pool_id
	_show(View.STANDINGS)


func open_payout(pool_id: String) -> void:
	selected_pool_id = pool_id
	_show(View.PAYOUT)


func _show(view: int) -> void:
	_current_view = view
	if _current_child != null and is_instance_valid(_current_child):
		_current_child.queue_free()
		_current_child = null
	var child: Control
	match view:
		View.STAKE:
			var stake: Control = StakeScene.new()
			stake.set("room_code", room_code)
			stake.set("entry_pool_id", entry_pool_id)
			stake.connect("view_standings", open_standings)
			stake.connect("pool_entered", Callable(self, "_on_pool_entered"))
			stake.connect("view_closed", Callable(self, "_on_back_from_stake"))
			child = stake
		View.STANDINGS:
			var standings: Control = StandingsScene.new()
			standings.set("pool_id", selected_pool_id)
			standings.set("your_room", room_code)
			standings.set("your_wallet", your_wallet)
			standings.connect("continue_to_payout", Callable(self, "_on_continue_to_payout"))
			standings.connect("view_closed", Callable(self, "_on_back_from_standings"))
			child = standings
		View.PAYOUT:
			var payout: Control = PayoutScene.new()
			payout.set("pool_id", selected_pool_id)
			payout.set("your_wallet", your_wallet)
			payout.connect("view_closed", Callable(self, "_on_back_from_payout"))
			payout.connect("view_standings", Callable(self, "_on_payout_back_to_standings"))
			child = payout
		_:
			return
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_container.add_child(child)
	_current_child = child


func _on_pool_entered(pool_id: String, signature: String) -> void:
	selected_pool_id = pool_id
	pool_entered.emit(pool_id, signature)
	_show(View.STANDINGS)


func _on_back_from_stake() -> void:
	closed.emit()


func _on_back_from_standings() -> void:
	# From the standings the only sensible place to go back is the stake list, so
	# the member can pick a different pool or watch the same one later.
	_show(View.STAKE)


func _on_continue_to_payout() -> void:
	_show(View.PAYOUT)


func _on_back_from_payout() -> void:
	_show(View.STANDINGS)


func _on_payout_back_to_standings() -> void:
	_show(View.STANDINGS)
