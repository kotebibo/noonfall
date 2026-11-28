extends SceneTree
## Headless bot player (task T-041, contract C4 and C5): signs in with a real wallet, joins a
## room with its living character, runs the same LockstepClient as a browser and submits
## `Pilot.decide(sim, slot, patience, lead_ticks)` every tick. Used by the demo bot stock (T-021),
## the rival parties, and the soak.
##
##   godot --headless --path game -s res://net/bot_client.gd --
##       --url http://127.0.0.1:8787 --code ABCD --wallet path/to/key.json --patience 10
##       [--create <rift>|bell --party <n> [--solo true]] [--lookahead auto|<ticks>]
##
## --patience is an integer (0 = flawless dodge, higher = holds position longer) or "never" to
## ignore telegraphs. With `--create <rift>` instead of `--code`, the bot opens the room itself (a
## descent, not practice), prints {"room": "<code>"} as its first line, and starts the run once
## `--party <n>` players (default 1) are in it and ready: rooms of bots only, for the demo stock
## and the rival parties. A joiner may take --party too, so one that inherits the host's role
## still waits for the party. `--create bell` posts for the Bell whose gate is open, else the
## next (GET /api/bells/next, C5 as amended for M2; `--solo true` for a solo descent) and never
## sends `start`: the relay's gate starts a ready post (T-062). The wallet file is a Solana-style 64-byte JSON array; it never
## leaves this process. All ed25519 lives in the companion helper server/src/net/bot_sign.ts, run
## as a short-lived child so no secret ever reaches an argv or a log line.
##
## Input lead. Through the relay a record lands later than offline by however many ticks the row
## and the INPUT spend in flight (contract C4: the latest INPUT at each close wins; the announced
## `lead` is only a label). On one machine that is 0; with 120 ms of round trip it is about 4. The
## bot measures that lag from the relay's own echo (InputLag) and, with `--lookahead auto` (the
## default), passes it to the pilot as `lead_ticks`, so the pilot plans for the tick its input
## will land on. A number
## fixes the look-ahead instead (0 plays as offline). Pilots whose decide() has no `lead_ticks`
## parameter (before the T-029 pilot work lands) are called as before; the report says which.
##
## The bot prints one JSON report line and exits 0 only when the relay closed its run cleanly
## with no desync. A start the relay refuses (a character could not be locked, C4 `refused`) ends
## the bot at once with exit code 3: it leaves the room instead of waiting for its timeout, and
## never sends `start` again. Other errors exit 1. Errors are written to stderr with every
## session, token and signature redacted so a crash dump of a soak run gives nothing away.

const TIMEOUT_S: float = 32.0 * 60.0
const SIGN_HELPER := "res://../server/src/net/bot_sign.ts"
const PILOT_SCRIPT := "res://sim/pilot.gd"
## The pilot's look-ahead parameter: a record decided on the state after tick T lands at step
## T + 1 + lead_ticks (0 = offline).
const PILOT_LEAD_ARG := "lead_ticks"
const MAX_LOOKAHEAD := 30
const EXIT_ERROR := 1
const EXIT_REFUSED := 3

var _client: LockstepClient = null
var _opts: Dictionary = {}
var _patience: int = 0
var _wallet: String = ""
var _session: String = ""
var _result: Dictionary = {}
var _desync_tick := 0
var _done := false
## The party size to wait for before the bot, as host, starts.
var _party := 1
## The host's `start` went out; the relay either starts the run or refuses it, never twice.
var _start_sent := false
## True for a Bell post (--create bell): the gate starts it, so the bot never sends start.
var _bell_post := false
## -1 = measure (auto), else the fixed look-ahead in ticks.
var _lookahead_fixed := -1
var _lag := InputLag.new()
## The pilot script and whether its decide() takes the look-ahead (checked once).
var _pilot: Script = null
var _pilot_takes_lead := false


func _initialize() -> void:
	Engine.max_fps = 60
	var parsed := _parse_args(OS.get_cmdline_user_args())
	if parsed.has("error"):
		_finish_err(EXIT_ERROR, str(parsed["error"]))
		return
	_opts = parsed
	_patience = int(_opts["patience"])
	_party = int(_opts.get("party", 1))
	_lookahead_fixed = int(_opts.get("lookahead", -1))
	_pilot = load(PILOT_SCRIPT) as Script
	_pilot_takes_lead = pilot_takes_lead(_pilot)
	create_timer(TIMEOUT_S).timeout.connect(func() -> void: _finish_err(EXIT_ERROR, "timed out"))
	_run()


func _run() -> void:
	# HTTPRequest needs the root in the tree.
	await process_frame
	var url: String = str(_opts["url"]).trim_suffix("/")
	var code: String = str(_opts.get("code", ""))
	var wallet_path: String = str(_opts["wallet"])

	# Sign-in text per C5. The nonce is 16 random bytes in hex. issued is unix seconds.
	var issued := int(Time.get_unix_time_from_system())
	var nonce := _random_hex(16)
	var signed := await _sign_in(wallet_path, issued, nonce)
	if signed.is_empty():
		_finish_err(EXIT_ERROR, "sign helper failed")
		return
	_wallet = str(signed["wallet"])

	var session_res := await _http_json(
		url + "/api/session",
		HTTPClient.METHOD_POST,
		{
			"wallet": _wallet,
			"message": "Noonfall sign-in\nwallet: %s\nissued: %d\nnonce: %s" % [_wallet, issued, nonce],
			"signature": signed["signature"],
		},
		""
	)
	if int(session_res.get("status", 0)) != 200:
		_finish_err(EXIT_ERROR, "sign-in refused (%d)" % int(session_res.get("status", 0)))
		return
	var body: Dictionary = session_res["body"]
	_session = str(body.get("session", ""))
	if _session.is_empty():
		_finish_err(EXIT_ERROR, "sign-in returned no session")
		return

	# The living character for this wallet.
	var wview := await _http_json(url + "/api/wallets/" + _wallet, HTTPClient.METHOD_GET, {}, _session)
	if int(wview.get("status", 0)) != 200:
		_finish_err(EXIT_ERROR, "wallet view refused (%d)" % int(wview.get("status", 0)))
		return
	var living_raw: Variant = (wview["body"] as Dictionary).get("living", null)
	if living_raw == null or str(living_raw).is_empty():
		_finish_err(EXIT_ERROR, "no living character for this wallet")
		return
	var asset: String = str(living_raw)

	var joined: Dictionary
	if _opts.has("create") and str(_opts["create"]) == "bell":
		var next := await _http_json(url + "/api/bells/next", HTTPClient.METHOD_GET, {}, _session)
		if int(next.get("status", 0)) != 200 or not (next.get("body", {}) as Dictionary).has("bell"):
			_finish_err(EXIT_ERROR, "the next Bell could not be read (%d)" % int(next.get("status", 0)))
			return
		_bell_post = true
		joined = await _http_json(url + "/api/rooms", HTTPClient.METHOD_POST,
				{"bell": int((next["body"] as Dictionary)["bell"]), "character": asset, "solo": str(_opts.get("solo", "false")) == "true"}, _session)
		if int(joined.get("status", 0)) == 201:
			code = str((joined["body"] as Dictionary).get("code", ""))
			joined["status"] = 200
			print(JSON.stringify({"room": code, "bell": int((next["body"] as Dictionary)["bell"])}))
	elif _opts.has("create"):
		joined = await _http_json(url + "/api/rooms", HTTPClient.METHOD_POST,
				{"rift": int(_opts["create"]), "character": asset, "practice": false}, _session)
		if int(joined.get("status", 0)) == 201:
			code = str((joined["body"] as Dictionary).get("code", ""))
			joined["status"] = 200
			print(JSON.stringify({"room": code}))
	else:
		joined = await _http_json(url + "/api/rooms/" + code + "/join", HTTPClient.METHOD_POST, {"character": asset}, _session)
	var status := int(joined.get("status", 0))
	if status != 200:
		_finish_err(EXIT_ERROR, "room join refused (%d): %s" % [status, str((joined.get("body", {}) as Dictionary).get("error", ""))])
		return
	var join_body: Dictionary = joined["body"]
	var slot := int(join_body.get("slot", -1))
	var token := str(join_body.get("token", ""))
	if slot < 0 or token.is_empty():
		_finish_err(EXIT_ERROR, "room join returned no slot or token")
		return

	_client = LockstepClient.new()
	root.add_child(_client)
	_client.started.connect(_on_started)
	_client.ticked.connect(_on_ticked)
	_client.ended.connect(func(result: Dictionary) -> void: _result = result)
	_client.lobby_changed.connect(_on_lobby)
	_client.refused.connect(_on_refused)
	_client.input_sent.connect(func(record: PackedByteArray) -> void: _lag.sent(_client.sim.tick, record))
	_client.desynced.connect(func(tick: int) -> void: _desync_tick = tick)
	_client.failed.connect(func(_reason: String) -> void: _finish_err(EXIT_ERROR, "relay connection failed"))
	_client.run_closed.connect(_on_closed)
	# https -> wss, http -> ws. The token stays inside the URL the socket opens; never logged.
	_client.open(code, token, "ws" + url.trim_prefix("http"))


func _on_lobby(players: Array[Dictionary], host: int) -> void:
	# A human or a --create bot hosts; the others join. Ready once: answering every lobby message
	# with another ready made the room's sockets echo each other until the clients' queues
	# overflowed and dropped (code -1).
	var mine := players.filter(func(p: Dictionary) -> bool: return int(p.get("slot", -1)) == _client.local_slot)
	if mine.is_empty() or not bool((mine[0] as Dictionary).get("ready", false)):
		_client.set_ready(true)
	# A Bell post is started by the relay's gate (T-062), never by its host.
	if not _bell_post and not _start_sent and host == _client.local_slot and players.size() >= _party and _everyone_ready(players):
		# If the bot happens to be host, start once every slot is ready.
		_start_sent = true
		_client.start_run()


## The relay refused our `start` (C4): a character could not be locked, or the descent service is
## down. The room stays a lobby; a bot does not sit in it until its timeout or try again on its
## own. It leaves, so the others see the room change, and exits 3 with the relay's reason.
func _on_refused(reason: String) -> void:
	if _client != null:
		_client.close()
	_finish_err(EXIT_REFUSED, "start refused: " + reason)


func _on_started(sim: Sim) -> void:
	_lag.reset()
	_client.set_input(_pilot_input(sim, _client.local_slot))


func _on_ticked(sim: Sim) -> void:
	var slot := _client.local_slot
	var row := _client.last_row
	if row.size() >= (slot + 1) * SimInput.SIZE:
		_lag.applied(sim.tick, row.slice(slot * SimInput.SIZE, (slot + 1) * SimInput.SIZE), ((_client.last_mask >> slot) & 1) == 1)
	_client.set_input(_pilot_input(sim, slot))


## The ticks to look ahead: fixed by --lookahead, or the lag measured so far.
func lookahead() -> int:
	return clampi(_lookahead_fixed if _lookahead_fixed >= 0 else _lag.estimate(), 0, MAX_LOOKAHEAD)


func _pilot_input(sim: Sim, slot: int) -> PackedByteArray:
	if _pilot_takes_lead:
		return _pilot.call("decide", sim, slot, _patience, lookahead()) as PackedByteArray
	return Pilot.decide(sim, slot, _patience)


## True when `script`'s static decide() has the look-ahead parameter (PILOT_LEAD_ARG) as its
## fourth: the T-029 pilot work adds it with a default of 0, so offline play is unchanged.
static func pilot_takes_lead(script: Script) -> bool:
	if script == null:
		return false
	for method: Dictionary in script.get_script_method_list():
		if str(method.get("name", "")) != "decide":
			continue
		var args: Array = method.get("args", [])
		return args.size() >= 4 and str((args[3] as Dictionary).get("name", "")) == PILOT_LEAD_ARG
	return false


func _on_closed(_run_id: String, relay_ticks: int, reason: String) -> void:
	if _result.is_empty() or _client == null:
		_finish_err(EXIT_ERROR, "run ended before our simulation")
		return
	var sim := _client.sim
	# The report must not leak the session or the room token.
	var report := {
		"slot": _client.local_slot,
		"outcome": _result.get("outcome", ""),
		"ticks": _result.get("ticks", 0),
		"deaths": _result.get("deaths", 0),
		"bossHp": _result.get("bossHp", 0),
		"stateHash": sim.state_hash().hex_encode(),
		"relayTicks": relay_ticks,
		"reason": reason,
		"desyncTick": _desync_tick,
		# The input lead: what the pilot planned with at the end, whether it could, and the lag
		# the relay's echo showed (samples, the largest).
		"lookahead": lookahead(),
		"pilotLookahead": _pilot_takes_lead,
		"lagSamples": _lag.count,
		"lagPeak": _lag.peak,
	}
	if _done:
		return
	_done = true
	print(JSON.stringify(report))
	quit(0 if _desync_tick == 0 else 1)


func _finish_err(code: int, reason: String) -> void:
	if _done:
		return
	_done = true
	# Never serialise session, token, signature or the wallet file contents.
	printerr(JSON.stringify({"error": reason}))
	quit(code)


# -- helpers -----------------------------------------------------------------

func _sign_in(wallet_path: String, issued: int, nonce: String) -> Dictionary:
	var message := "Noonfall sign-in\nwallet: %s\nissued: %d\nnonce: %s"
	# A two-step call: the helper first tells us our public key, then signs the message that
	# includes it. We never pass anything but the wallet path and the final message as argv.
	var node_bin := _node_bin()
	var helper := ProjectSettings.globalize_path(SIGN_HELPER)
	var pub_out: Array = []
	var pub_err := OS.execute(node_bin, [helper, wallet_path], pub_out, true)
	if pub_err != 0 or pub_out.is_empty():
		return {}
	var pub_line := _first_json_line(str(pub_out[0]))
	var pub_parsed: Variant = JSON.parse_string(pub_line)
	if not pub_parsed is Dictionary or not (pub_parsed as Dictionary).has("wallet"):
		return {}
	var wallet := str((pub_parsed as Dictionary)["wallet"])

	var text := message % [wallet, issued, nonce]
	var sign_out: Array = []
	var sign_err := OS.execute(node_bin, [helper, wallet_path, text], sign_out, true)
	if sign_err != 0 or sign_out.is_empty():
		return {}
	var sign_line := _first_json_line(str(sign_out[0]))
	var signed: Variant = JSON.parse_string(sign_line)
	if not signed is Dictionary:
		return {}
	var sd := signed as Dictionary
	if not sd.has("signature") or str(sd.get("wallet", "")) != wallet:
		return {}
	return {"wallet": wallet, "signature": str(sd["signature"])}


func _node_bin() -> String:
	var n := OS.get_environment("NODE_BIN")
	return n if not n.is_empty() else "node"


func _first_json_line(text: String) -> String:
	for line in text.split("\n"):
		var s := line.strip_edges()
		if s.begins_with("{"):
			return s
	return ""


func _http_json(url: String, method: int, body: Dictionary, session: String) -> Dictionary:
	var http := HTTPRequest.new()
	root.add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if not session.is_empty():
		headers.append("Authorization: Bearer " + session)
	var payload := JSON.stringify(body) if method == HTTPClient.METHOD_POST else ""
	var err := http.request(url, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"status": 0, "body": {}}
	var res: Array = await http.request_completed
	http.queue_free()
	var status := int(res[1])
	var parsed: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	var out_body: Dictionary = parsed if parsed is Dictionary else {}
	return {"status": status, "body": out_body}


func _everyone_ready(players: Array[Dictionary]) -> bool:
	for p in players:
		if not bool(p.get("ready", false)):
			return false
	return true


func _random_hex(bytes: int) -> String:
	var rng := Crypto.new().generate_random_bytes(bytes)
	var out := ""
	for b in rng:
		out += "%02x" % b
	return out


## Parses --key value pairs. Required: --url, --wallet, --patience, and --code or --create.
## --patience is an integer (>= 0) or the literal string "never" (-1, Pilot.NEVER_DODGES).
## --create <rift> and --party <1..5> are integers; --lookahead is "auto" (-1) or 0..30.
static func _parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	var i := 0
	while i < args.size():
		var key := args[i]
		if not key.begins_with("--"):
			return {"error": "unexpected argument"}
		key = key.trim_prefix("--")
		if i + 1 >= args.size() or args[i + 1].begins_with("--"):
			return {"error": "missing value for --" + key}
		out[key] = args[i + 1]
		i += 2
	for req in ["url", "wallet", "patience"]:
		if not out.has(req):
			return {"error": "missing --" + req}
	if out.has("create") == out.has("code"):
		return {"error": "pass --code to join a room or --create <rift> to open one"}
	var u := str(out["url"])
	if not (u.begins_with("http://") or u.begins_with("https://")):
		return {"error": "--url must be http(s)"}
	if out.has("code"):
		var code := str(out["code"])
		if code.length() < 3 or code.length() > 16:
			return {"error": "--code is a short room code"}
	elif str(out["create"]) != "bell" and (not str(out["create"]).is_valid_int() or int(str(out["create"])) < 0):
		return {"error": "--create is a rift number or bell"}
	if out.has("solo") and not (str(out["solo"]) == "true" or str(out["solo"]) == "false"):
		return {"error": "--solo is true or false"}
	if out.has("party"):
		var party_str := str(out["party"])
		if not party_str.is_valid_int() or int(party_str) < 1 or int(party_str) > 5:
			return {"error": "--party is 1 to 5"}
		out["party"] = int(party_str)
	var lookahead_str := str(out.get("lookahead", "auto"))
	if lookahead_str == "auto":
		out["lookahead"] = -1
	elif lookahead_str.is_valid_int() and int(lookahead_str) >= 0 and int(lookahead_str) <= MAX_LOOKAHEAD:
		out["lookahead"] = int(lookahead_str)
	else:
		return {"error": "--lookahead is 'auto' or 0 to %d" % MAX_LOOKAHEAD}
	var patience_str := str(out["patience"])
	var patience := -1
	if patience_str == "never":
		patience = -1
	elif patience_str.is_valid_int():
		patience = int(patience_str)
		if patience < 0:
			return {"error": "--patience is 'never' or a non-negative integer"}
	else:
		return {"error": "--patience is 'never' or a non-negative integer"}
	out["patience"] = patience
	return out
