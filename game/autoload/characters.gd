extends Node
## What the client's screens call for a character: exactly the Wallet surface of contract C10,
## plus latest_character() (the newest character, for the epitaph) and last_error (the words for
## a refusal). Live, every call goes to the Wallet autoload (chain lane) and the C5 routes.
##
## OFFLINE MOCK. The chain's character routes are not on the trunk yet (T-035: /api/wallets/*,
## /api/characters/* with the roll, reveal, class and train transactions, and record_descent),
## so while OFFLINE_MOCK is true this node answers from MockChain instead: a wallet and its
## characters kept in user://mock_chain.json, dealt, classed, trained and written the way C5 and
## C10 describe. Nothing it writes is on chain, and every screen showing its data says "mock".
## Set OFFLINE_MOCK to false once T-035 is merged. It is the only switch.
const OFFLINE_MOCK := false

signal connected(public_key: String)
signal disconnected()
signal character_changed(asset: String)

var public_key: String = ""
var session: String = ""
## Why the last call failed, in plain words for the screen ("" after a success).
var last_error: String = ""

var mock: MockChain = null


func _ready() -> void:
	if OFFLINE_MOCK:
		mock = MockChain.new()
		var args := OS.get_cmdline_user_args()
		var at := args.find("--fixture")
		if at >= 0 and at + 1 < args.size():
			mock.fixture(args[at + 1])
	else:
		Wallet.connected.connect(func(key: String) -> void:
			public_key = key
			connected.emit(key))
		Wallet.disconnected.connect(func() -> void:
			public_key = ""
			session = ""
			disconnected.emit())
		Wallet.character_changed.connect(func(asset: String) -> void: character_changed.emit(asset))


func is_mock() -> bool:
	return OFFLINE_MOCK


func is_available() -> bool:
	return true if OFFLINE_MOCK else Wallet.is_available()


func is_connected_to_wallet() -> bool:
	return not public_key.is_empty()


func connect_wallet() -> void:
	last_error = ""
	if OFFLINE_MOCK:
		public_key = mock.connect_wallet()
		connected.emit(public_key)
		return
	if not Wallet.is_available():
		last_error = "No wallet here: open the web build in a browser to roll on devnet."
		return
	await Wallet.connect_wallet()
	public_key = Wallet.public_key
	if public_key.is_empty():
		last_error = "The wallet did not connect. A guest wallet needs the server to fund it once."


func sign_in() -> bool:
	if OFFLINE_MOCK:
		session = Crypto.new().generate_random_bytes(32).hex_encode()
		return true
	var ok: bool = await Wallet.sign_in()
	session = Wallet.session
	if not ok:
		last_error = "The sign-in was not signed or the server refused it."
	return ok


func sign_message(text: String) -> String:
	if OFFLINE_MOCK:
		return mock.random_key(88)
	return await Wallet.sign_message(text)


func sign_and_send(transaction_base64: String) -> String:
	if OFFLINE_MOCK:
		return mock.random_key(88)
	return await Wallet.sign_and_send(transaction_base64)


func living_character() -> Dictionary:
	if OFFLINE_MOCK:
		await _latency(0.15)
		return mock.view(mock.living())
	return await Wallet.living_character()


func character(asset: String) -> Dictionary:
	if OFFLINE_MOCK:
		await _latency(0.15)
		return mock.view(mock.find(asset))
	return await Wallet.character(asset)


## The living character, or else the newest one (dead, for its epitaph), or {} if none.
func latest_character() -> Dictionary:
	if OFFLINE_MOCK:
		await _latency(0.15)
		var living := mock.living()
		return mock.view(living if not living.is_empty() else mock.latest())
	if public_key.is_empty():
		return {}
	var res: Dictionary = await Api.get_json("/api/wallets/" + public_key)
	if not bool(res.get("ok", false)) or not res.get("data") is Dictionary:
		return {}
	var data: Dictionary = res["data"]
	var asset: String = String(data["living"]) if data.get("living") is String else ""
	if asset.is_empty():
		var all: Array = data.get("characters", [])
		if all.is_empty():
			return {}
		asset = String(all[-1])
	return await Wallet.character(asset)


func roll_character() -> String:
	last_error = ""
	if OFFLINE_MOCK:
		await _latency(0.6)
		var out := mock.roll()
		if String(out[0]).is_empty():
			last_error = String(out[1])
			return ""
		var asset := String(out[0])
		character_changed.emit(asset)
		return asset
	var asset: String = await Wallet.roll_character()
	if asset.is_empty():
		last_error = "The roll was not sent: the wallet refused it, it cannot pay the rent, or it already has a living character."
	return asset


func await_deal(asset: String, timeout_s: int = 60) -> Dictionary:
	if OFFLINE_MOCK:
		# The server's crank reveals after slot commit + 2: a second or two on devnet.
		var reveal_at := Time.get_ticks_msec() + 2200
		var deadline := Time.get_ticks_msec() + timeout_s * 1000
		while Time.get_ticks_msec() < deadline:
			var c := mock.find(asset)
			if c.is_empty():
				return {}
			if String(c.get("state", "")) != "rolled":
				return mock.view(c)
			if Time.get_ticks_msec() >= reveal_at:
				mock.reveal(asset)
				character_changed.emit(asset)
			await get_tree().create_timer(0.25).timeout
		last_error = "The reveal did not come in %d seconds." % timeout_s
		return {}
	var view: Dictionary = await Wallet.await_deal(asset, timeout_s)
	if view.is_empty():
		last_error = "The reveal did not come in %d seconds. A roll not revealed within about 3 minutes is re-committed by the server." % timeout_s
	return view


func choose_class(asset: String, class_id: String, char_name: String, look: int) -> bool:
	last_error = ""
	if OFFLINE_MOCK:
		await _latency(1.2)
		var why := mock.choose_class(asset, class_id, char_name, look)
		if not why.is_empty():
			last_error = why
			return false
		character_changed.emit(asset)
		return true
	var ok: bool = await Wallet.choose_class(asset, class_id, char_name, look)
	if not ok:
		last_error = "The class was not written: the wallet refused to sign, or the program refused it."
	return ok


func train(asset: String, spend: Dictionary) -> bool:
	last_error = ""
	if OFFLINE_MOCK:
		await _latency(1.2)
		var why := mock.train(asset, spend)
		if not why.is_empty():
			last_error = why
			return false
		character_changed.emit(asset)
		return true
	var ok: bool = await Wallet.train(asset, spend)
	if not ok:
		last_error = "The training was not written: the wallet refused to sign, or the program refused it."
	return ok


# ---------------------------------------------------------------- mock-only: descents

## OFFLINE MOCK of begin_descent, for an offline run played with the mock character.
func mock_begin_descent(asset: String, run_id: String) -> void:
	if OFFLINE_MOCK:
		mock.begin_descent(asset, run_id)
		character_changed.emit(asset)


## OFFLINE MOCK of record_descent: writes a C11 delver result to the mock character and
## returns a mock signature ("" when nothing was written).
func mock_record_descent(asset: String, delver_result: Dictionary, input_hash: String, floor: int) -> String:
	if not OFFLINE_MOCK:
		return ""
	await _latency(1.5)
	var signature := mock.record_descent(asset, delver_result, input_hash, floor)
	character_changed.emit(asset)
	return signature


func _latency(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
