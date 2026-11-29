extends Node
## What the client's screens call for a character: exactly the Wallet surface of contract C10,
## plus latest_character() (the newest character, for the epitaph) and last_error (the words for
## a refusal). Live, every call goes to the Wallet autoload (chain lane) and the C5 routes.
##
## OFFLINE MOCK, the fallback. The chain's character routes (T-035: /api/wallets/*,
## /api/characters/* with the roll, reveal, class and train transactions, and record_descent)
## are on the chain lane's branches, not yet on main. So at boot decide() asks the server once
## (GET /api/wallets/<a key>): when it answers and a wallet is here (the web build's bridge, or
## the chain lane's desktop wallet), every call is live; otherwise this node answers from
## MockChain: a wallet and its characters kept in user://mock_chain.json, dealt, classed,
## trained and written the way C5 and C10 describe. Nothing it writes is on chain, and every
## screen showing its data says "OFFLINE MOCK" with mock_reason. `-- --mock` forces the mock,
## `-- --live` forces the live routes, and a `--fixture` (screenshots) implies the mock.
##
## Local play against a server on this machine (the city's live check, its screenshots):
## `-- --wallet-key <base58> --session <token>` is live, as that wallet with a session the server
## opened for it (game/scenes/city/tests/live_server.mts prints both). Reads need no signature, so
## a desktop build sees that wallet's characters and city; anything to sign still needs a wallet.

signal connected(public_key: String)
signal disconnected()
signal character_changed(asset: String)
## decide() has settled offline_mock (once, at boot).
signal mode_decided(offline_mock: bool)

## A well-formed key no wallet signs for (the system program): the probe's wallet view.
const PROBE_KEY := "11111111111111111111111111111111"
const PROBE_TIMEOUT_S := 3.0

## True while the screens are served by MockChain. Read it through is_mock().
var offline_mock: bool = true
## Why the mock is in use, in a few words for the screens ("" when live).
var mock_reason: String = "checking the server"
var decided: bool = false

var public_key: String = ""
var session: String = ""
## Why the last call failed, in plain words for the screen ("" after a success).
var last_error: String = ""

var mock: MockChain = null
var _deciding: bool = false

## The judges' build (the hackathon showcase): fully offline on the mock, never asking a server,
## with the front door for a first visit and nothing developer-facing on screen. On when the
## export carries the "judge" feature (the judge's Web and Windows exports) or with `-- --judge`.
var showcase: bool = false


func _ready() -> void:
	showcase = OS.has_feature("judge") or OS.get_cmdline_user_args().has("--judge")
	# A `-s` script (the sim tests, the server's headless re-run) has no screens: never probe.
	var cmd := OS.get_cmdline_args()
	if cmd.has("-s") or cmd.has("--script"):
		return
	decide()


## Settles live or mock once. Screens await this (main does, before the first screen).
func decide() -> void:
	if decided:
		return
	if _deciding:
		await mode_decided
		return
	_deciding = true
	var args := OS.get_cmdline_user_args()
	var live := false
	if showcase:
		mock_reason = "kept on this device"
	elif args.has("--mock") or args.has("--fixture"):
		mock_reason = "asked for on the command line"
	elif args.has("--live") or args.has("--session"):
		live = true
	elif not Wallet.is_available():
		mock_reason = "no wallet on this build" if OS.has_feature("web") else "no wallet on a desktop build"
		# A desktop build is told where the server is; say so when it is not there either.
		if not OS.has_feature("web"):
			var answers: bool = await _server_answers()
			if not answers:
				mock_reason = "no server at " + Api.base_url
	else:
		live = await _routes_answer()
	_set_mode(not live, args)


## True when the server serves the chain's wallet view (any answer but "not here").
func _routes_answer() -> bool:
	var res: Dictionary = await Api.get_json("/api/wallets/" + PROBE_KEY, PROBE_TIMEOUT_S)
	var status := int(res.get("status", 0))
	if status == 0:
		mock_reason = "no server at " + (Api.base_url if not Api.base_url.is_empty() else "this address")
		return false
	if status == 404 or status >= 500:
		mock_reason = "the server has no character routes yet"
		return false
	return true


func _server_answers() -> bool:
	var res: Dictionary = await Api.get_json("/api/health", PROBE_TIMEOUT_S)
	return int(res.get("status", 0)) != 0


func _set_mode(use_mock: bool, args: PackedStringArray) -> void:
	offline_mock = use_mock
	if use_mock:
		mock = MockChain.new()
		var at := args.find("--fixture")
		if at >= 0 and at + 1 < args.size():
			mock.fixture(args[at + 1])
	else:
		mock_reason = ""
		_local_session(args)
		Wallet.connected.connect(func(key: String) -> void:
			public_key = key
			connected.emit(key))
		Wallet.disconnected.connect(func() -> void:
			public_key = ""
			session = ""
			disconnected.emit())
		Wallet.character_changed.connect(func(asset: String) -> void: character_changed.emit(asset))
	decided = true
	_deciding = false
	print("Characters: ", "OFFLINE MOCK (%s)" % mock_reason if use_mock else "live character routes")
	mode_decided.emit(use_mock)


## `--wallet-key <base58> --session <token>`: this wallet, signed in by a session the local server
## opened for it. The Wallet autoload carries the session on every request (Api), so its fields are
## set too.
func _local_session(args: PackedStringArray) -> void:
	var at := args.find("--session")
	var key_at := args.find("--wallet-key")
	if at < 0 or at + 1 >= args.size() or key_at < 0 or key_at + 1 >= args.size():
		return
	public_key = args[key_at + 1]
	session = args[at + 1]
	Wallet.public_key = public_key
	Wallet.session = session


## The words every screen shows while the mock is in use.
func mock_label() -> String:
	return "OFFLINE MOCK: " + mock_reason.to_upper() + ". CHARACTERS ARE KEPT ON THIS MACHINE"


func is_mock() -> bool:
	return offline_mock


func is_available() -> bool:
	return true if offline_mock else Wallet.is_available()


func is_connected_to_wallet() -> bool:
	return not public_key.is_empty()


## `as_guest` ("Play as a guest"): the guest keypair even when a browser wallet is installed.
func connect_wallet(as_guest: bool = false) -> void:
	last_error = ""
	if offline_mock:
		public_key = mock.connect_wallet()
		connected.emit(public_key)
		return
	if not Wallet.is_available():
		last_error = "No wallet here: open the web build in a browser to roll on devnet."
		return
	await Wallet.connect_wallet(as_guest)
	public_key = Wallet.public_key
	if public_key.is_empty():
		last_error = "The wallet did not connect. A guest wallet needs the server to fund it once."


func sign_in() -> bool:
	if offline_mock:
		session = Crypto.new().generate_random_bytes(32).hex_encode()
		return true
	var ok: bool = await Wallet.sign_in()
	session = Wallet.session
	if not ok:
		last_error = "The sign-in was not signed or the server refused it."
	return ok


func sign_message(text: String) -> String:
	if offline_mock:
		return mock.random_key(88)
	return await Wallet.sign_message(text)


func sign_and_send(transaction_base64: String) -> String:
	if offline_mock:
		return mock.random_key(88)
	return await Wallet.sign_and_send(transaction_base64)


func living_character() -> Dictionary:
	if offline_mock:
		await _latency(0.15)
		return mock.view(mock.living())
	return await Wallet.living_character()


func character(asset: String) -> Dictionary:
	if offline_mock:
		await _latency(0.15)
		return mock.view(mock.find(asset))
	return await Wallet.character(asset)


## The living character, or else the newest one (dead, for its epitaph), or {} if none.
func latest_character() -> Dictionary:
	if offline_mock:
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
	if offline_mock:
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
	if offline_mock:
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
	if offline_mock:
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
	if offline_mock:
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
## A character's credited Noonshard balance (C5 GET /api/characters/:asset/shards, T-063):
## {balance, entries}, or {} when the route does not answer (no server, the offline mock, or
## before the shard credits exist). Nothing to spend until M3.
func shards(asset: String) -> Dictionary:
	if asset.is_empty() or is_mock():
		return {}
	var res: Dictionary = await Api.get_json("/api/characters/%s/shards" % asset.uri_encode(), 4.0)
	if not bool(res.get("ok", false)) or not res.get("data") is Dictionary:
		return {}
	var data: Dictionary = res["data"]
	return data if data.has("balance") else {}


func mock_begin_descent(asset: String, run_id: String) -> void:
	if offline_mock:
		mock.begin_descent(asset, run_id)
		character_changed.emit(asset)


## OFFLINE MOCK of record_descent: writes a C11 delver result to the mock character and
## returns a mock signature ("" when nothing was written).
func mock_record_descent(asset: String, delver_result: Dictionary, input_hash: String, floor: int) -> String:
	if not offline_mock:
		return ""
	await _latency(1.5)
	var signature := mock.record_descent(asset, delver_result, input_hash, floor)
	character_changed.emit(asset)
	return signature


func _latency(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
