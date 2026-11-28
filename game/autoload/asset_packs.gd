class_name AssetPacks
extends RefCounted
## The web build's art and sound outside its first load (assets/packs.json, written by
## tools/art/web_packs.py). The first load carries the code, the data, the interface, the
## delvers and what the slice's rifts draw; each monster family, boss, tile atlas, class's gear
## tiers and the full-game effects and creature sounds are packs fetched the first time
## something asks for one of their files, and music and ambience stream as plain .ogg files.
## On a desktop build or in the editor every file is already in res://, so nothing is fetched.
##
## Asking is cheap and safe to repeat: SpriteBank.texture() and SoundBoard ask for the file
## they could not load and draw or play nothing until it arrives; `generation` counts the
## packs loaded so far, so a layer drawn once (the tiles) knows when to look again.

const INDEX := "res://assets/packs.json"
const CACHE := "user://packs"

## Packs loaded since start; anything that drew without a file looks again when it changes.
static var generation: int = 0
static var _pack_of: Dictionary = {}     # res path -> pack name
static var _streams: Dictionary = {}     # res path -> url relative to the page
static var _state: Dictionary = {}       # pack -> loading | loaded | failed
static var _stream_wait: Dictionary = {} # res path -> Array of Callables waiting for its AudioStream
static var _streamed: Dictionary = {}    # res path -> AudioStream already fetched
static var _base: String = ""
static var _node: Node = null
static var _read: bool = false


static func _load() -> void:
	if _read:
		return
	_read = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX)) if FileAccess.file_exists(INDEX) else null
	if not parsed is Dictionary:
		return
	var doc: Dictionary = parsed
	var packs: Dictionary = doc.get("packs", {})
	for pack: String in packs:
		for path: String in (packs[pack] as Dictionary).get("files", []):
			_pack_of[path] = pack
	_streams = doc.get("streams", {})
	if OS.has_feature("web"):
		var href: Variant = JavaScriptBridge.eval("window.location.href", true)
		_base = String(href).get_slice("?", 0).get_slice("#", 0).get_base_dir() + "/"


## True when a file can be loaded now; otherwise asks for the pack that holds it (if any).
static func ready(path: String) -> bool:
	if ResourceLoader.exists(path):
		return true
	_load()
	if _pack_of.has(path):
		want(String(_pack_of[path]))
	return false


## The pack a file is in, or "" when it is in the first load (or nowhere).
static func pack_of(path: String) -> String:
	_load()
	return String(_pack_of.get(path, ""))


static func is_loaded(pack: String) -> bool:
	return String(_state.get(pack, "")) == "loaded"


## Starts fetching a pack (once). Only a web build fetches: elsewhere every file is in res://.
static func want(pack: String) -> void:
	_load()
	if pack.is_empty() or _state.has(pack):
		return
	if not OS.has_feature("web") or _base.is_empty():
		_state[pack] = "failed"
		return
	_state[pack] = "loading"
	var req := HTTPRequest.new()
	_host().add_child(req)
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		_arrived(pack, result, code, body))
	var url := _base + "packs/%s.pck" % pack
	(func() -> void:
		if req.request(url) != OK:
			_state[pack] = "failed"
			req.queue_free()).call_deferred()


static func _arrived(pack: String, result: int, code: int, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.is_empty():
		_state[pack] = "failed"
		push_warning("AssetPacks: %s could not be fetched (result %d, HTTP %d)" % [pack, result, code])
		return
	DirAccess.make_dir_recursive_absolute(CACHE)
	var path := "%s/%s.pck" % [CACHE, pack]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_state[pack] = "failed"
		return
	f.store_buffer(body)
	f.close()
	if ProjectSettings.load_resource_pack(path, false):
		_state[pack] = "loaded"
		generation += 1
	else:
		_state[pack] = "failed"
		push_warning("AssetPacks: %s did not load" % pack)


## Fetches every pack a run will draw from at once: its monsters' and wardens' sheets, its
## atlas, and the gear tiers of its delvers' classes.
static func prefetch(kinds: Array, atlas: String, gear: Dictionary) -> void:
	for kind: String in kinds:
		for path: String in ["res://assets/sprites/monster/%s_idle.png" % kind, "res://assets/sprites/boss/%s_idle.png" % kind]:
			ready(path)
	ready("res://assets/sprites/tiles/%s_atlas.png" % atlas)
	for class_id: String in gear:
		if int(gear[class_id]) > 1:
			ready("res://assets/sprites/delver_gear/%s_t%d_idle.png" % [class_id, int(gear[class_id])])


## True when a sound streams from the server on the web instead of being in a pack.
static func streams(path: String) -> bool:
	_load()
	return _streams.has(path) and not ResourceLoader.exists(path)


## An AudioStream for a streamed file: `done` is called with it once fetched (at once when it
## already was), or with null when it cannot be had. Loops as the audio manifest says.
static func stream(path: String, loop: bool, done: Callable) -> void:
	_load()
	if _streamed.has(path):
		done.call(_streamed[path])
		return
	if _stream_wait.has(path):
		(_stream_wait[path] as Array).append(done)
		return
	if not OS.has_feature("web") or _base.is_empty() or not _streams.has(path):
		done.call(null)
		return
	_stream_wait[path] = [done]
	var req := HTTPRequest.new()
	_host().add_child(req)
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		var s: AudioStream = null
		if result == HTTPRequest.RESULT_SUCCESS and code == 200 and not body.is_empty():
			var ogg := AudioStreamOggVorbis.load_from_buffer(body)
			if ogg != null:
				ogg.loop = loop
				s = ogg
		if s != null:
			_streamed[path] = s
		var waiting: Array = _stream_wait.get(path, [])
		_stream_wait.erase(path)
		for cb: Callable in waiting:
			if cb.is_valid():
				cb.call(s))
	var url := _base + String(_streams[path])
	(func() -> void:
		if req.request(url) != OK:
			req.queue_free()
			var waiting: Array = _stream_wait.get(path, [])
			_stream_wait.erase(path)
			for cb: Callable in waiting:
				if cb.is_valid():
					cb.call(null)).call_deferred()


## Drops the fetched streams (the packs stay mounted), so nothing is held when the game quits.
static func release() -> void:
	_streamed.clear()
	_stream_wait.clear()


static func _host() -> Node:
	if _node == null or not is_instance_valid(_node):
		_node = Node.new()
		_node.name = "AssetPacks"
		var tree := Engine.get_main_loop() as SceneTree
		tree.root.add_child.call_deferred(_node)
	return _node
