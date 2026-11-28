extends Node
## All client-to-server HTTP goes through here (contract C5), so switching between a local
## server, staging and production touches one file.

## Empty means "same origin" on the web; on desktop it falls back to the local server.
var base_url: String = ""


func _ready() -> void:
	# `-- --server <url>`: another server than the local one (the city's live check runs its own).
	var args := OS.get_cmdline_user_args()
	var at := args.find("--server")
	if at >= 0 and at + 1 < args.size():
		base_url = args[at + 1].trim_suffix("/")
	if base_url.is_empty() and not OS.has_feature("web"):
		base_url = "http://localhost:8787"


## Sends a JSON request and returns {"ok": bool, "status": int, "data": Variant}. A timeout
## (seconds, 0 for none) answers status 0, as no server does.
func request_json(method: HTTPClient.Method, path: String, body: Dictionary = {}, timeout_s: float = 0.0) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout_s
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	# C5 sessions: a room route acts for a wallet, so send the session once signed in.
	var wallet := get_node_or_null("/root/Wallet")
	if wallet != null and wallet.get("session") is String and not String(wallet.get("session")).is_empty():
		headers.append("authorization: Bearer " + String(wallet.get("session")))
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var err := http.request(base_url + path, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "data": null}
	var res: Array = await http.request_completed
	http.queue_free()
	var status: int = res[1]
	var raw: PackedByteArray = res[3]
	return {"ok": status >= 200 and status < 300, "status": status, "data": parse_body(raw)}


## A response body as JSON, or null when it is empty or not JSON (no server, an HTML page),
## without logging a parse error for those.
static func parse_body(raw: PackedByteArray) -> Variant:
	var text := raw.get_string_from_utf8()
	if text.strip_edges().is_empty():
		return null
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null


func get_json(path: String, timeout_s: float = 0.0) -> Dictionary:
	return await request_json(HTTPClient.METHOD_GET, path, {}, timeout_s)


func post_json(path: String, body: Dictionary = {}) -> Dictionary:
	return await request_json(HTTPClient.METHOD_POST, path, body)


## The WebSocket URL for a path such as "/ws?room=ABCD&token=...".
func ws_url(path: String) -> String:
	if base_url.is_empty() and OS.has_feature("web"):
		var origin: String = str(JavaScriptBridge.eval("window.location.origin", true))
		return origin.replace("http", "ws") + path
	return base_url.replace("http", "ws") + path
