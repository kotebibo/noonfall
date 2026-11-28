class_name LockstepClient
extends RunDriver
## Plays a run through the relay (contract C4 in docs/CONTRACTS.md). The relay owns the clock:
## this driver sends its player's input, applies the TICK rows the relay broadcasts, strictly in
## order, and reports state hashes so a client that drifted is noticed. It never steps the Sim
## on its own, so every member of the party applies exactly the rows of the run's log.
##
## Use: join a room over HTTP (POST /api/rooms or /api/rooms/:code/join, contract C5), add this
## node to the tree, call open() with the code and token, then set_ready() and,
## for the host, start_run(). Everything is polled in _process; nothing blocks.

## `hello`: the relay accepted the socket. Sent again when an earlier slot leaves and ours moves down.
signal joined(room_code: String, slot: int)
## `lobby`: who is in the room, [{"slot", "character", "name", "race", "class", "level", "ready"}], and which slot may start.
signal lobby_changed(players: Array[Dictionary], host: int)
## `refused`: the host's `start` could not go ahead (a character could not be locked); the room stays a lobby.
signal refused(reason: String)
## Two clients reported different state hashes. Play continues, but the run will not verify.
signal desynced(tick: int)
## An INPUT went to the relay with exactly these 4 bytes (the newest record and every latched tap),
## decided on the state after `sim.tick`. The bot client measures from it when inputs land.
signal input_sent(record: PackedByteArray)
## `end`: the relay closed the run's log (`reason` is "over" or "abandoned").
signal run_closed(run_id: String, ticks: int, reason: String)

## The most rows applied in one frame. A client that fell behind (a stall, a hidden tab) catches
## up at 8 ticks a frame without freezing; at 60 frames a second that is 480 ticks a second.
const MAX_STEPS_PER_FRAME := 8
## Hard cap on queued rows to bound memory on a long hidden-tab stall. 54,000 is the 30-minute
## run length (MAX_TICKS on the relay): past that the relay itself has force-ended the run.
const MAX_QUEUED_ROWS := 60_000
## Automatic reconnect on a transient close during a run: how many tries and the first delay in
## seconds. The delay doubles after each failure, capped at RECONNECT_MAX_DELAY, so a dead relay
## is given up on instead of hammered (no tug-of-war with a replacement socket).
const RECONNECT_MAX_TRIES := 6
const RECONNECT_FIRST_DELAY := 0.5
const RECONNECT_MAX_DELAY := 8.0

enum Phase { IDLE, CONNECTING, LOBBY, RUNNING, ENDED, FAILED, RECONNECTING }

var phase: Phase = Phase.IDLE
var room_code: String = ""
var host_slot: int = 0
var lobby: Array[Dictionary] = []
## The Bell a party post is bound to (C4 `lobby` as amended for M2), or -1 in a rift room. It
## changes when a party that missed its gate is carried to the next Bell.
var room_bell: int = -1
## That Bell's gate, {"opens": unix s, "closes": unix s}, or {} in a rift room.
var gate: Dictionary = {}
## True once a Bell descent's `start` arrived (C4 as amended for M2); its keys are in `sim`.
var bell_descent: bool = false
## True when every TICK frame of the run carries its salt (C13).
var salted: bool = false
var run_id: String = ""
## The input lead the relay announced. Version 1 of the relay ignores it (latest input wins);
## it only labels each INPUT with the tick it aims at.
var lead: int = 0

var _socket: WebSocketPeer = null
var _players: int = 0
## The newest TICK received. Rows arrive numbered 1, 2, 3...; any other number is a broken stream.
var _received: int = 0
## Rows received and not yet applied, oldest first, with each row's substituted mask and its
## stamps for Sim.step (the salt record first, then the written ones, C13) beside it.
var _rows: Array[PackedByteArray] = []
var _masks: Array[int] = []
var _stamps: Array[PackedByteArray] = []
## The row of the tick applied last and its substituted mask (a set bit: the relay filled that
## slot's record in). Read them in `ticked`: an unset bit means the slot's own INPUT landed there.
var last_row: PackedByteArray = PackedByteArray()
var last_mask: int = 0
## A TICK arrived since the last INPUT was sent.
var _tick_arrived: bool = false
## Buttons seen since the last send, so a tap between two sends still goes out (contract C2).
var _latched_low: int = 0
var _latched_high: int = 0
## The URL and token kept so a transient close during a run can reopen the same slot.
var _url_server: String = ""
var _token: String = ""
## Reconnect state. _retries counts failed attempts; _retry_delay is the next pause in seconds.
## _retry_pause counts down while we wait between attempts.
var _retries: int = 0
var _retry_delay: float = 0.0
var _retry_pause: float = 0.0


## Opens the relay socket of a room. `server` is the WebSocket origin, such as
## "ws://localhost:8787"; when empty the Api autoload supplies the origin the game came from.
func open(code: String, token: String, server: String = "") -> void:
	room_code = code
	_token = token
	_url_server = server
	_retries = 0
	_retry_delay = RECONNECT_FIRST_DELAY
	_retry_pause = 0.0
	_open_socket()


func _open_socket() -> void:
	var path := "/ws?room=%s&token=%s" % [room_code.uri_encode(), _token.uri_encode()]
	var url := _url_server + path
	if _url_server.is_empty():
		# Looked up by path, not by name, so this script also runs without autoloads (`-s` bots).
		var api := get_node_or_null(^"/root/Api")
		if api == null:
			_fail("no server address: pass one, or run with the Api autoload")
			return
		url = str(api.call("ws_url", path))
	_socket = WebSocketPeer.new()
	var err := _socket.connect_to_url(url)
	if err != OK:
		_socket = null
		_fail("cannot open the relay socket (error %d)" % err)
		return
	# A reconnect keeps the same phase (RECONNECTING) until the relay re-sends `start`.
	if phase != Phase.RECONNECTING:
		phase = Phase.CONNECTING


## Leaves the room. In a run the relay substitutes this slot's inputs until the run ends.
func close() -> void:
	if _socket != null:
		_socket.close(1000, "left")
	phase = Phase.IDLE


func is_host() -> bool:
	return phase == Phase.LOBBY and host_slot == local_slot


func set_ready(value: bool) -> void:
	_send_text(NetProtocol.ready_message(value))


## Asks the relay to start the run. It does so only for the host, once everyone is ready.
func start_run() -> void:
	_send_text(NetProtocol.start_message())


## Keeps the newest move and aim, and every button pressed since the last send.
func set_input(record: PackedByteArray) -> void:
	if record.size() != SimInput.SIZE:
		return
	_record = record
	_latched_low |= record[2]
	_latched_high |= record[3]


func _process(delta: float) -> void:
	if phase == Phase.RECONNECTING and _socket == null:
		_retry_pause -= delta
		if _retry_pause <= 0.0:
			_open_socket()
	if _socket != null:
		_socket.poll()
		while _socket != null and _socket.get_available_packet_count() > 0:
			var packet := _socket.get_packet()
			_receive(packet, _socket.was_string_packet())
	_apply_rows()
	# One INPUT for each frame in which the relay closed at least one tick: never more than one
	# per tick period, and sent just after a close, as far from the next one as possible.
	if _tick_arrived and is_running():
		_tick_arrived = false
		_send_input()
	if _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		var code := _socket.get_close_code()
		var why := _socket.get_close_reason()
		_socket = null
		_on_socket_closed(code, why)


## The relay closed the socket. If the run is live and the close is transient, queue a
## reconnect with backoff. The relay keeps the slot reserved for 300 silent ticks.
func _on_socket_closed(code: int, why: String) -> void:
	# A clean close by us (CLOSE_NORMAL) during ENDED or IDLE ends the client; nothing to do.
	if phase == Phase.ENDED or phase == Phase.IDLE or phase == Phase.FAILED:
		return
	# A replacement socket won (code 4001) or we were refused for cause (1008): stop retrying.
	# Anything else during a live run is worth retrying: a dropped TCP, a background tab the
	# browser paused past the 300-tick line, a short relay restart.
	var fatal := code == 1008 or code == 4001
	var retriable := (phase == Phase.RUNNING or phase == Phase.RECONNECTING) and not fatal and _token != "" and _retries < RECONNECT_MAX_TRIES
	if not retriable:
		_fail("connection lost (%d %s)" % [code, why])
		return
	_retries += 1
	_retry_pause = _retry_delay
	_retry_delay = minf(_retry_delay * 2.0, RECONNECT_MAX_DELAY)
	phase = Phase.RECONNECTING


## Handles one frame from the relay: text is a control message, binary a TICK.
func _receive(packet: PackedByteArray, is_text: bool) -> void:
	if is_text:
		_on_message(NetProtocol.parse_message(packet.get_string_from_utf8()))
		return
	if phase != Phase.RUNNING:
		return
	var frame := NetProtocol.decode_tick(packet, _players)
	if frame.is_empty() or int(frame["tick"]) != _received + 1:
		_fail("the relay sent a malformed or out-of-order TICK after tick %d" % _received)
		return
	# A salted run's every frame carries its tick's salt (C12); without it this copy would roll
	# other dice than the re-run.
	if salted != ((frame["salt"] as PackedByteArray).size() == 4):
		_fail("the relay sent TICK %d %s a salt" % [int(frame["tick"]), "without" if salted else "with"])
		return
	_received += 1
	# A long hidden-tab stall can queue a lot of rows before _apply_rows gets a chance to drain
	# them. The relay caps a run at MAX_TICKS (54,000); past that something is very wrong.
	if _rows.size() >= MAX_QUEUED_ROWS:
		_fail("too many rows queued (%d); the client cannot keep up" % _rows.size())
		return
	_rows.append(frame["row"])
	_masks.append(int(frame["mask"]))
	_stamps.append(NetProtocol.step_stamps(frame["salt"], frame["stamps"]))
	_tick_arrived = true


func _on_message(message: Dictionary) -> void:
	match str(message.get("t", "")):
		"hello":
			room_code = str(message.get("room", ""))
			local_slot = int(message.get("slot", 0))
			if phase == Phase.CONNECTING:
				phase = Phase.LOBBY
			joined.emit(room_code, local_slot)
		"lobby":
			lobby = NetProtocol.lobby_players(message)
			host_slot = int(message.get("host", 0))
			room_bell = NetProtocol.lobby_bell(message)
			gate = NetProtocol.lobby_gate(message)
			lobby_changed.emit(lobby, host_slot)
		"start":
			_start(message)
		"refused":
			refused.emit(str(message.get("reason", "Start refused")))
		"desync":
			desynced.emit(int(message.get("tick", 0)))
		"end":
			phase = Phase.ENDED
			# We close first: the relay holds the socket open until we have read `end`.
			if _socket != null:
				_socket.close(1000, "run over")
			var reason := str(message.get("reason", ""))
			run_closed.emit(str(message.get("runId", "")), int(message.get("ticks", 0)), reason)
			if sim != null and not sim.is_over():
				failed.emit("the relay ended the run before it was over (%s)" % reason)


func _start(message: Dictionary) -> void:
	var version := int(message.get("simVersion", -1))
	if version != Sim.SIM_VERSION:
		_fail("the server runs sim version %d, this build runs %d" % [version, Sim.SIM_VERSION])
		return
	var config := NetProtocol.sim_config(message)
	if config.is_empty() or local_slot >= (config["party"] as Array).size():
		_fail("the relay sent a malformed start")
		return
	run_id = str(message.get("runId", ""))
	lead = int(message.get("lead", 0))
	bell_descent = NetProtocol.is_bell_start(message)
	salted = bell_descent and message.get("salted") == true
	_players = (config["party"] as Array).size()
	_received = 0
	_rows.clear()
	_masks.clear()
	_stamps.clear()
	_tick_arrived = false
	_latched_low = 0
	_latched_high = 0
	# A fresh `start` succeeded: the backoff resets so a later disconnect gets its own budget.
	_retries = 0
	_retry_delay = RECONNECT_FIRST_DELAY
	sim = Sim.create(config)
	if sim == null:
		_fail("invalid starting sheet or rift")
		return
	phase = Phase.RUNNING
	started.emit(sim)


func _apply_rows() -> void:
	var steps := mini(_rows.size(), MAX_STEPS_PER_FRAME)
	for _k in steps:
		var row: PackedByteArray = _rows.pop_front()
		var mask: int = _masks.pop_front()
		var stamps: PackedByteArray = _stamps.pop_front()
		# The relay keeps closing ticks until every client has reported `over`; past our own
		# end those rows change nothing, exactly as in the server's re-run.
		if sim.is_over():
			continue
		sim.step(row, stamps)
		last_row = row
		last_mask = mask
		_send_claims()
		ticked.emit(sim)
		if sim.tick % NetProtocol.HASH_EVERY == 0 or sim.is_over():
			_send_binary(NetProtocol.encode_hash(sim.tick, sim.state_hash()))
		if sim.is_over():
			var result := sim.result()
			_send_text(NetProtocol.over_message(sim.tick, str(result["outcome"])))
			ended.emit(result)


## C1 `claim` events of the tick just stepped become C4 `claim` messages: the relay stamps the
## warden's rolls on its next tick. A practice room or a pool attempt ignores them (C4). A
## hidden boss's claim (kind `chief`, C4 M4) names its floor instead of a rift.
func _send_claims() -> void:
	for event: Dictionary in sim.events:
		if str(event.get("type", "")) != "claim":
			continue
		var kind := str(event.get("kind", "warden"))
		if kind == "chief":
			_send_text(NetProtocol.chief_claim_message(int(event.get("floor", 0)), sim.tick))
		else:
			_send_text(NetProtocol.claim_message(kind, int(event.get("rift", 0)), int(event.get("opening", 0)), sim.tick))


func _send_input() -> void:
	# A record the relay would refuse would cost us the socket: keep it inside contract C2.
	var move := _record[0] if _record[0] <= 16 else 0
	var record := SimInput.pack(move, _record[1], _record[2] | _latched_low, _record[3] | _latched_high)
	_latched_low = 0
	_latched_high = 0
	_send_binary(NetProtocol.encode_input(_received + lead, record))
	input_sent.emit(record)


func _send_text(text: String) -> void:
	if _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send_text(text)


func _send_binary(data: PackedByteArray) -> void:
	if _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send(data, WebSocketPeer.WRITE_MODE_BINARY)


func _fail(reason: String) -> void:
	if _socket != null:
		_socket.close(1000, "client error")
		_socket = null
	_rows.clear()
	_masks.clear()
	_stamps.clear()
	phase = Phase.FAILED
	failed.emit(reason)
