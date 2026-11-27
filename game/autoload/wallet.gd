extends Node
## Solana wallet access for the web build (contract C10, chain lane). Wraps either a
## browser Solana wallet (Phantom-like, `window.solana`) or a guest devnet keypair kept
## in `localStorage`. The JavaScript surface is embedded by `wallet_bridge.gd` and
## evaluated once through `JavaScriptBridge.eval`; coroutines poll `NFWallet.poll(id)`
## until the bridge reports the call done.
##
## On desktop (no web feature, no bridge) every method returns the empty value in its
## type, so screens can be opened and tested without a wallet.

const WalletBridge := preload("res://scenes/pool/wallet_bridge.gd")

const POLL_INTERVAL_S: float = 0.1
const SESSION_TTL_S: float = 12.0 * 3600.0

signal connected(public_key: String)
signal disconnected()
signal character_changed(asset: String)

var public_key: String = ""
var session: String = ""

var _bridge_installed: bool = false
var _bridge_error: String = ""


func _ready() -> void:
	randomize()
	if OS.has_feature("web"):
		_install_bridge()


func is_available() -> bool:
	return OS.has_feature("web") and _bridge_installed


func is_connected_to_wallet() -> bool:
	return not public_key.is_empty()


func connect_wallet() -> void:
	if not is_available():
		push_warning("Wallet.connect_wallet: no bridge (" + _bridge_error + ")")
		return
	var pk: String = await _await_js("NFWallet.connect()")
	if pk.is_empty():
		return
	public_key = pk
	connected.emit(public_key)


func sign_and_send(transaction_base64: String) -> String:
	if not is_available() or public_key.is_empty():
		return ""
	var escaped: String = _js_escape(transaction_base64)
	return await _await_js("NFWallet.signAndSend(\"" + escaped + "\")")


func sign_message(text: String) -> String:
	if not is_available() or public_key.is_empty():
		return ""
	var escaped: String = _js_escape(text)
	return await _await_js("NFWallet.signMessage(\"" + escaped + "\")")


## Signs the C5 sign-in text and asks the server for a session. The nonce is 32 hex
## characters (16 random bytes), per the C5 grammar. Fills `session` and returns true
## on success.
func sign_in() -> bool:
	if public_key.is_empty():
		return false
	var issued: int = int(Time.get_unix_time_from_system())
	var nonce: String = _random_hex(16)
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


func _random_hex(bytes: int) -> String:
	var out: String = ""
	for _i in bytes:
		out += "%02x" % (randi() & 0xff)
	return out
