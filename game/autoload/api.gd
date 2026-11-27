extends Node
## All client-to-server HTTP goes through here (contract C5), so switching between a local
## server, staging and production touches one file.

## Empty means "same origin" on the web; on desktop it falls back to the local server.
var base_url: String = ""


func _ready() -> void:
	if base_url.is_empty() and not OS.has_feature("web"):
		base_url = "http://localhost:8787"


## Sends a JSON request and returns {"ok": bool, "status": int, "data": Variant}.
func request_json(method: HTTPClient.Method, path: String, body: Dictionary = {}) -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var err := http.request(base_url + path, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "data": null}
	var res: Array = await http.request_completed
	http.queue_free()
	var status: int = res[1]
	var raw: PackedByteArray = res[3]
	return {"ok": status >= 200 and status < 300, "status": status, "data": JSON.parse_string(raw.get_string_from_utf8())}


func get_json(path: String) -> Dictionary:
	return await request_json(HTTPClient.METHOD_GET, path)


func post_json(path: String, body: Dictionary = {}) -> Dictionary:
	return await request_json(HTTPClient.METHOD_POST, path, body)


## The WebSocket URL for a path such as "/ws?room=ABCD&token=...".
func ws_url(path: String) -> String:
	if base_url.is_empty() and OS.has_feature("web"):
		var origin: String = str(JavaScriptBridge.eval("window.location.origin", true))
		return origin.replace("http", "ws") + path
	return base_url.replace("http", "ws") + path
