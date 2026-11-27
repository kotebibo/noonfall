extends Node
## Solana wallet access for the web build (contract C10, chain lane). Wraps either a
## browser Solana wallet (Phantom-like, `window.solana`) or a guest devnet keypair kept
## in `localStorage`. The JavaScript surface is embedded by `wallet_bridge.gd` and
## evaluated once through `JavaScriptBridge.eval`; coroutines poll `NFWallet.poll(id)`
## until the bridge reports the call done.
##
## On desktop (no web feature, no bridge) every method returns the empty value in its
## type, so screens can be opened and tested without a wallet.
##
## LOCAL PLAY ON A DESKTOP BUILD: `-- --wallet <keypair file>` (or NOONFALL_WALLET) makes a
## Solana keypair file on this machine the wallet, through server/src/chain/dev_wallet.ts (the
## secret never enters this process). Transactions go to `--rpc <url>` (or NOONFALL_RPC_URL), by
## default the server's in-memory chain at <Api.base_url>/api/dev/rpc (NOONFALL_CHAIN=fake). On
## connect it is funded once by POST /api/guest/fund and topped up from the local faucet.

const WalletBridge := preload("res://scenes/pool/wallet_bridge.gd")

const POLL_INTERVAL_S: float = 0.1
const DEV_HELPER := "res://../server/src/chain/dev_wallet.ts"
const DEV_AIRDROP_LAMPORTS := 2_000_000_000

signal connected(public_key: String)
signal disconnected()
signal character_changed(asset: String)

var public_key: String = ""
var session: String = ""

var _bridge_installed: bool = false
var _bridge_error: String = ""
## Desktop local play: the keypair file and the RPC its transactions go to ("" when off).
var _dev_file: String = ""
var _dev_rpc: String = ""


func _ready() -> void:
	if OS.has_feature("web"):
		if Api.base_url.is_empty():
			Api.base_url = str(JavaScriptBridge.eval("window.location.origin", true))
		_install_bridge()
		return
	var args := OS.get_cmdline_user_args()
	var at := args.find("--wallet")
	_dev_file = args[at + 1] if at >= 0 and at + 1 < args.size() else OS.get_environment("NOONFALL_WALLET")
	at = args.find("--rpc")
	_dev_rpc = args[at + 1] if at >= 0 and at + 1 < args.size() else OS.get_environment("NOONFALL_RPC_URL")


func is_available() -> bool:
	return (OS.has_feature("web") and _bridge_installed) or _is_dev()


func _is_dev() -> bool:
	return not OS.has_feature("web") and not _dev_file.is_empty()


func is_connected_to_wallet() -> bool:
	return not public_key.is_empty()


func connect_wallet() -> void:
	if not is_available():
		push_warning("Wallet.connect_wallet: no bridge (" + _bridge_error + ")")
		return
	if _is_dev():
		var key: String = String(_dev_call(["pubkey"]).get("wallet", ""))
		if key.is_empty():
			return
		# Funded once by the server (CR-001), then topped up from the local faucet for stakes.
		await Api.post_json("/api/guest/fund", {"wallet": key})
		await _dev_rpc_call("requestAirdrop", [key, DEV_AIRDROP_LAMPORTS])
		public_key = key
		connected.emit(public_key)
		return
	var pk: String = await _await_js("NFWallet.connect()")
	if pk.is_empty():
		return
	public_key = pk
	connected.emit(public_key)


func sign_and_send(transaction_base64: String) -> String:
	if not is_available() or public_key.is_empty():
		return ""
	if _is_dev():
		return await _dev_sign_and_send(transaction_base64)
	var escaped: String = _js_escape(transaction_base64)
	return await _await_js("NFWallet.signAndSend(\"" + escaped + "\")")


func sign_message(text: String) -> String:
	if not is_available() or public_key.is_empty():
		return ""
	if _is_dev():
		return String(_dev_call(["sign-message", text.to_utf8_buffer().hex_encode()]).get("signature", ""))
	var escaped: String = _js_escape(text)
	return await _await_js("NFWallet.signMessage(\"" + escaped + "\")")


## Signs the C5 sign-in text and asks the server for a session. The nonce is 32 hex
## characters (16 random bytes), per the C5 grammar. Fills `session` and returns true
## on success.
func sign_in() -> bool:
	if public_key.is_empty():
		return false
	var issued: int = int(Time.get_unix_time_from_system())
	var nonce: String = Crypto.new().generate_random_bytes(16).hex_encode()
	var text: String = "Noonfall sign-in\nwallet: %s\nissued: %d\nnonce: %s" % [public_key, issued, nonce]
	var signature: String = await sign_message(text)
	if signature.is_empty():
		return false
	var api: Node = get_node_or_null("/root/Api")
	if api == null:
		return false
	var res: Dictionary = await api.post_json("/api/session", {
		"wallet": public_key,
		"message": text,
		"signature": signature,
	})
	if not bool(res.get("ok", false)):
		return false
	var data: Variant = res.get("data")
	if typeof(data) != TYPE_DICTIONARY:
		return false
	session = String((data as Dictionary).get("session", ""))
	return not session.is_empty()


## The C5 character view for the wallet's living character, or {} when none.
func living_character() -> Dictionary:
	if public_key.is_empty():
		return {}
	var api: Node = get_node_or_null("/root/Api")
	if api == null:
		return {}
	var res: Dictionary = await api.get_json("/api/wallets/" + public_key)
	if not bool(res.get("ok", false)):
		return {}
	var data: Variant = res.get("data")
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var living: String = String((data as Dictionary).get("living", ""))
	if living.is_empty():
		return {}
	return await character(living)


func character(asset: String) -> Dictionary:
	if asset.is_empty():
		return {}
	var api: Node = get_node_or_null("/root/Api")
	if api == null:
		return {}
	var res: Dictionary = await api.get_json("/api/characters/" + asset)
	if not bool(res.get("ok", false)):
		return {}
	var data: Variant = res.get("data")
	return (data as Dictionary) if typeof(data) == TYPE_DICTIONARY else {}


## Rolls a new character: asks the server for a roll transaction, signs and sends it,
## then nudges the reveal crank. Returns the asset or "".
func roll_character() -> String:
	if public_key.is_empty():
		return ""
	var api: Node = get_node_or_null("/root/Api")
	if api == null:
		return ""
	var res: Dictionary = await api.post_json("/api/characters/roll", {"wallet": public_key})
	if not bool(res.get("ok", false)):
		return ""
	var data: Variant = res.get("data")
	if typeof(data) != TYPE_DICTIONARY:
		return ""
	var body: Dictionary = data as Dictionary
	var tx: String = String(body.get("transaction", ""))
	var asset: String = String(body.get("asset", ""))
	if tx.is_empty() or asset.is_empty():
		return ""
	var signature: String = await sign_and_send(tx)
	if signature.is_empty():
		return ""
	await api.post_json("/api/characters/" + asset + "/reveal", {})
	character_changed.emit(asset)
	return asset


## Polls the server until the reveal is dealt, or the timeout passes.
func await_deal(asset: String, timeout_s: int = 60) -> Dictionary:
	if asset.is_empty():
		return {}
	var deadline: float = Time.get_unix_time_from_system() + float(timeout_s)
	while Time.get_unix_time_from_system() < deadline:
		var view: Dictionary = await character(asset)
		var state_name: String = String(view.get("state", ""))
		if state_name == "dealt" or state_name == "alive" or state_name == "descent" or state_name == "dead":
			return view
		await get_tree().create_timer(1.0).timeout
	return {}


func choose_class(asset: String, class_id: String, name: String, look: int) -> bool:
	if public_key.is_empty() or asset.is_empty():
		return false
	var api: Node = get_node_or_null("/root/Api")
	if api == null:
		return false
	var res: Dictionary = await api.post_json(
		"/api/characters/" + asset + "/class",
		{"class": class_id, "name": name, "look": look},
	)
	if not bool(res.get("ok", false)):
		return false
	var data: Variant = res.get("data")
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var tx: String = String((data as Dictionary).get("transaction", ""))
	if tx.is_empty():
		return false
	var signature: String = await sign_and_send(tx)
	if signature.is_empty():
		return false
	character_changed.emit(asset)
	return true


func train(asset: String, spend: Dictionary) -> bool:
	if public_key.is_empty() or asset.is_empty() or spend.is_empty():
		return false
	var api: Node = get_node_or_null("/root/Api")
	if api == null:
		return false
	var res: Dictionary = await api.post_json(
		"/api/characters/" + asset + "/train",
		{"spend": spend},
	)
	if not bool(res.get("ok", false)):
		return false
	var data: Variant = res.get("data")
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var tx: String = String((data as Dictionary).get("transaction", ""))
	if tx.is_empty():
		return false
	var signature: String = await sign_and_send(tx)
	if signature.is_empty():
		return false
	character_changed.emit(asset)
	return true


# --- desktop local play: the keypair-file wallet -----------------------------------------

## Runs the helper with the wallet file and `args`; its one JSON line, or {} on failure.
func _dev_call(args: Array) -> Dictionary:
	var node_bin := OS.get_environment("NODE_BIN")
	var argv: PackedStringArray = [ProjectSettings.globalize_path(DEV_HELPER), _dev_file]
	for a: Variant in args:
		argv.append(String(a))
	var out: Array = []
	var code := OS.execute(node_bin if not node_bin.is_empty() else "node", argv, out, true)
	var text: String = String(out[0]) if not out.is_empty() else ""
	for line: String in text.split("\n"):
		var s := line.strip_edges()
		if not s.begins_with("{"):
			continue
		var parsed: Variant = JSON.parse_string(s)
		if parsed is Dictionary:
			if (parsed as Dictionary).has("error"):
				push_warning("Wallet (local): " + String((parsed as Dictionary)["error"]))
				return {}
			return parsed as Dictionary
	push_warning("Wallet (local): the helper failed (exit %d)" % code)
	return {}


func _dev_rpc_url() -> String:
	return _dev_rpc if not _dev_rpc.is_empty() else Api.base_url + "/api/dev/rpc"


## One JSON-RPC call to the local chain: {"result": ...} or {"error": ...}.
func _dev_rpc_call(method: String, params: Array) -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)
	var body := JSON.stringify({"jsonrpc": "2.0", "id": 1, "method": method, "params": params})
	if http.request(_dev_rpc_url(), PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body) != OK:
		http.queue_free()
		return {"error": "no connection to " + _dev_rpc_url()}
	var res: Array = await http.request_completed
	http.queue_free()
	var parsed: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if parsed is Dictionary:
		return parsed as Dictionary
	return {"error": "status %d" % int(res[1])}


## Signs with the keypair file, sends, and waits until the chain has it. The signature or "".
func _dev_sign_and_send(transaction_base64: String) -> String:
	var signed: String = String(_dev_call(["sign-tx", transaction_base64]).get("transaction", ""))
	if signed.is_empty():
		return ""
	var sent: Dictionary = await _dev_rpc_call("sendTransaction", [signed, {"encoding": "base64"}])
	if sent.has("error") or not sent.has("result"):
		push_warning("Wallet (local): the transaction was refused: " + JSON.stringify(sent.get("error", "")))
		return ""
	var signature := String(sent["result"])
	var deadline := Time.get_ticks_msec() + 30_000
	while Time.get_ticks_msec() < deadline:
		var status: Dictionary = await _dev_rpc_call("getSignatureStatuses", [[signature]])
		var result: Variant = status.get("result")
		var value: Variant = (result as Dictionary).get("value", []) if result is Dictionary else []
		if value is Array and not (value as Array).is_empty() and (value as Array)[0] is Dictionary:
			var s: Dictionary = (value as Array)[0]
			if s.get("err") != null:
				push_warning("Wallet (local): the transaction failed: " + JSON.stringify(s["err"]))
				return ""
			return signature
		await get_tree().create_timer(0.4).timeout
	push_warning("Wallet (local): the transaction was not confirmed in 30 s")
	return ""


# --- JavaScript bridge plumbing ---------------------------------------------------------

func _install_bridge() -> void:
	var _r: Variant = JavaScriptBridge.eval(WalletBridge.SOURCE, true)
	var ok: Variant = JavaScriptBridge.eval("!!(window.NFWallet && window.NFWallet.__noonfall)", true)
	if typeof(ok) == TYPE_BOOL and ok:
		_bridge_installed = true
	else:
		_bridge_error = "NFWallet failed to install"
		push_warning("Wallet: " + _bridge_error)


## Spawns a bridge call (which returns a numeric id), then polls `NFWallet.poll(id)`
## until the bridge reports `done`. Returns the value as a String, or "" on error.
func _await_js(call_expression: String) -> String:
	var id_value: Variant = JavaScriptBridge.eval(call_expression, true)
	if typeof(id_value) != TYPE_FLOAT and typeof(id_value) != TYPE_INT:
		return ""
	var id: int = int(id_value)
	while true:
		await get_tree().create_timer(POLL_INTERVAL_S).timeout
		var raw: Variant = JavaScriptBridge.eval("NFWallet.poll(" + str(id) + ")", true)
		if typeof(raw) != TYPE_STRING:
			continue
		var parsed: Variant = JSON.parse_string(raw)
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var status: Dictionary = parsed as Dictionary
		if not bool(status.get("done", false)):
			continue
		var err: Variant = status.get("error")
		if err != null and String(err).length() > 0:
			push_warning("Wallet bridge error: " + String(err))
			return ""
		var value: Variant = status.get("value")
		return "" if value == null else String(value)
	return ""


func _js_escape(s: String) -> String:
	var out: String = s.replace("\\", "\\\\")
	out = out.replace("\"", "\\\"")
	out = out.replace("\n", "\\n")
	out = out.replace("\r", "\\r")
	return out

