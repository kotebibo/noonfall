extends SceneTree
## A headless bot player for the end-to-end check (server/src/net/e2e.ts): it joins a room
## through the relay, readies, starts the run if it is the host, plays every tick with
## Pilot.record and prints one JSON line with what its own simulation ended with.
##
##   godot --headless --path game -s res://net/tests/e2e_bot.gd -- --url http://127.0.0.1:8787
##       (--room ABCD --token <token> | --create) [--kit striker] [--name Bot] [--players 3]
##
## As host it starts once at least --players are in the room (default 1) and all are ready.
## Exits 0 when the relay closed the run after our simulation finished, 1 otherwise.

const TIMEOUT_S := 180.0

var _client: LockstepClient = null
var _opts: Dictionary = {}
var _start_sent := false
var _desync_tick := 0
var _result: Dictionary = {}
var _done := false


func _initialize() -> void:
	# Headless Godot would otherwise spin a core per bot; the relay only needs 30 polls a second.
	Engine.max_fps = 60
	_opts = _parse_args(OS.get_cmdline_user_args())
	create_timer(TIMEOUT_S).timeout.connect(func() -> void: _finish(1, {"error": "timed out"}))
	_run()


func _run() -> void:
	# During _initialize the root is not in the tree yet, and HTTPRequest works only inside it.
	await process_frame
	var url := str(_opts.get("url", "http://127.0.0.1:8787")).trim_suffix("/")
	var room := str(_opts.get("room", ""))
	var token := str(_opts.get("token", ""))
	if _opts.has("create"):
		var made := await _post(url + "/api/rooms", {"name": _opts.get("name", "Bot")})
		if not made.has("code"):
			_finish(1, {"error": "cannot create a room", "response": made})
			return
		room = str(made["code"])
		token = str(made["token"])
	if room.is_empty() or token.is_empty():
		_finish(1, {"error": "pass --room and --token, or --create"})
		return

	_client = LockstepClient.new()
	root.add_child(_client)
	_client.joined.connect(_on_joined, CONNECT_ONE_SHOT)
	_client.lobby_changed.connect(_on_lobby)
	_client.started.connect(func(sim: Sim) -> void: _client.set_input(Pilot.record(sim, _client.local_slot)))
	_client.ticked.connect(func(sim: Sim) -> void: _client.set_input(Pilot.record(sim, _client.local_slot)))
	_client.ended.connect(func(result: Dictionary) -> void: _result = result)
	_client.desynced.connect(func(tick: int) -> void: _desync_tick = tick)
	_client.failed.connect(func(reason: String) -> void: _finish(1, {"error": reason}))
	_client.run_closed.connect(_on_closed)
	# https -> wss and http -> ws
	_client.open(room, token, "ws" + url.trim_prefix("http"))


func _on_joined(_room: String, _slot: int) -> void:
	if _opts.has("kit"):
		_client.choose_kit(str(_opts["kit"]))
	_client.set_ready(true)


func _on_lobby(players: Array[Dictionary], host: int) -> void:
	if _start_sent or host != _client.local_slot or players.size() < int(_opts.get("players", 1)):
		return
	for p in players:
		if not p["ready"]:
			return
	_start_sent = true
	_client.start_run()


func _on_closed(run_id: String, relay_ticks: int, reason: String) -> void:
	if _result.is_empty():
		return  # `failed` reports a run that ended before our simulation did
	var sim := _client.sim
	_finish(0, {
		"slot": _client.local_slot, "room": _client.room_code, "runId": run_id, "kit": sim.delvers[_client.local_slot].kit_id,
		"outcome": _result["outcome"], "ticks": _result["ticks"], "deaths": _result["deaths"], "bossHp": _result["bossHp"],
		"stateHash": sim.state_hash().hex_encode(), "relayTicks": relay_ticks, "reason": reason, "desyncTick": _desync_tick,
	})


func _finish(code: int, report: Dictionary) -> void:
	if _done:
		return
	_done = true
	print(JSON.stringify(report))
	quit(code)


func _post(url: String, body: Dictionary) -> Dictionary:
	var http := HTTPRequest.new()
	root.add_child(http)
	var err := http.request(url, PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		http.queue_free()
		return {}
	var res: Array = await http.request_completed
	http.queue_free()
	var parsed: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	return parsed if parsed is Dictionary else {}


## `--name value` pairs; a flag with no value (`--create`) maps to true.
static func _parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	var i := 0
	while i < args.size():
		var key := args[i].trim_prefix("--")
		if i + 1 < args.size() and not args[i + 1].begins_with("--"):
			out[key] = args[i + 1]
			i += 2
		else:
			out[key] = true
			i += 1
	return out
