extends SceneTree
## Tests of the net lane's GDScript: NetProtocol against the byte strings that
## server/test/net/protocol.test.ts also checks, and LockstepClient's stepping rules, fed frames
## directly with no socket. Run headless (server/test/net/gdscript.test.ts does):
##   godot --headless --path game -s res://net/tests/net_tests.gd
## Prints one line per test and ends with ALL NET TESTS PASSED, or exits with code 1.

const INPUT_HEX := "010403020105c8810a"   # tick 0x01020304, record 05 c8 81 0a
const HASH_HEX := "021e00000079d2d2444ebb6da1"   # tick 30
const TICK_HEX := "03070000000102030410ffff0f02"   # tick 7, two players, slot 1 substituted
## The same tick salted and stamped (C4, C13): salt fff141ad, then absent(slot 1, 1) and
## warden_roll(rift 1, opening 0, 80 47 26). server/test/net/protocol.test.ts checks it too.
const STAMPED_TICK_HEX := "03070000000102030410ffff0fc2fff141ad02030201010206010000502f1a"
const SEED_HEX := "3b424950575e656c737a81888f969da4abb2b9c0c7ced5dce3eaf1f8ff060d14"

var _failures: Array[String] = []
var _checks := 0
var _current := ""


func _init() -> void:
	for test: String in [
		"input_frame", "hash_frame", "tick_frame", "control_messages", "start_config",
		"bell_lobby", "bell_start_config", "client_plays_a_bell_start", "bell_floors_rebuild_the_sim_floor",
		"stamped_tick_frame", "client_steps_stamps_and_sends_claims",
		"client_steps_rows_in_order", "client_catches_up_eight_a_frame", "client_ignores_rows_after_the_end",
		"client_fails_on_a_gap", "client_latches_taps", "client_reconnect_replays_from_start",
		"client_reports_sends_and_masks", "input_lag_from_the_echo", "input_lag_ignores_what_it_cannot_tell",
		"bot_pilot_lookahead_check",
	]:
		_current = test
		var before := _failures.size()
		call("_test_" + test)
		print("%s  %s" % ["ok  " if _failures.size() == before else "FAIL", test])
	if _failures.is_empty():
		print("ALL NET TESTS PASSED (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("  " + f)
		printerr("%d FAILURE(S)" % _failures.size())
		quit(1)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures.append("%s: %s" % [_current, what])


func _eq(got: Variant, want: Variant, what: String) -> void:
	_check(got == want, "%s: got %s, want %s" % [what, str(got), str(want)])


## A TICK frame as the relay builds it.
static func _tick(tick: int, row: PackedByteArray, mask: int = 0) -> PackedByteArray:
	var out := PackedByteArray([NetProtocol.FRAME_TICK, 0, 0, 0, 0])
	out.encode_u32(1, tick)
	out.append_array(row)
	out.append(mask)
	return out


## A client in a running solo or party run, as if the relay had sent `hello` and `start`.
static func _member(slot: int, class_id: String) -> Dictionary:
	var sheet := Content.baseline(class_id + "_b1")
	return {"slot": slot, "character": sheet["asset"], "sheet": sheet}


static func _running_client(classes: Array[String]) -> LockstepClient:
	var party: Array = []
	for slot in classes.size():
		party.append(_member(slot, classes[slot]))
	var start := {"t": "start", "runId": "00000000000000aa", "simVersion": Sim.SIM_VERSION, "seed": SEED_HEX,
			"rift": 0, "party": party, "lead": 3}
	var client := LockstepClient.new()
	client._receive('{"t":"hello","room":"ABCD","slot":0}'.to_utf8_buffer(), true)
	client._receive(JSON.stringify(start).to_utf8_buffer(), true)
	return client


func _test_input_frame() -> void:
	var frame := NetProtocol.encode_input(0x01020304, PackedByteArray([5, 200, 0x81, 0x0a]))
	_eq(frame.hex_encode(), INPUT_HEX, "INPUT bytes")
	_eq(frame.size(), NetProtocol.INPUT_FRAME_SIZE, "INPUT size")


func _test_hash_frame() -> void:
	var state_hash := "79d2d2444ebb6da1a6d6da62b3683a4a9fb73d5e136fd4ed57827e98175cbc3c".hex_decode()
	var frame := NetProtocol.encode_hash(30, state_hash)
	_eq(frame.hex_encode(), HASH_HEX, "HASH carries the first 8 bytes")
	_eq(frame.size(), NetProtocol.HASH_FRAME_SIZE, "HASH size")


func _test_tick_frame() -> void:
	var frame := NetProtocol.decode_tick(TICK_HEX.hex_decode(), 2)
	_eq(frame.get("tick"), 7, "tick")
	_eq((frame.get("row", PackedByteArray()) as PackedByteArray).hex_encode(), "0102030410ffff0f", "row")
	_eq(frame.get("mask"), 2, "mask")
	_eq(_tick(7, "0102030410ffff0f".hex_decode(), 2).hex_encode(), TICK_HEX, "the test's encoder matches")
	_check(NetProtocol.decode_tick(TICK_HEX.hex_decode(), 3).is_empty(), "wrong size for the party")
	_check(NetProtocol.decode_tick(INPUT_HEX.hex_decode(), 1).is_empty(), "wrong type")
	_check(NetProtocol.decode_tick("03070000001102030400".hex_decode(), 1).is_empty(), "move 17")
	_check(NetProtocol.decode_tick("03070000000102031000".hex_decode(), 1).is_empty(), "reserved bits")
	_check(NetProtocol.decode_tick("03070000000102030402".hex_decode(), 1).is_empty(), "mask names slot 1 of a solo run")


func _test_control_messages() -> void:
	_eq(NetProtocol.ready_message(true), '{"t":"ready","ready":true}', "ready")
	_eq(NetProtocol.start_message(), '{"t":"start"}', "start")
	_eq(NetProtocol.over_message(1234, "clear"), '{"t":"over","tick":1234,"outcome":"clear"}', "over has an integer tick")
	_check(NetProtocol.parse_message("not json").is_empty(), "not JSON")
	_check(NetProtocol.parse_message("[1]").is_empty(), "not an object")
	_check(NetProtocol.parse_message('{"tick":3}').is_empty(), "no type")
	var lobby := NetProtocol.lobby_players(NetProtocol.parse_message(
			'{"t":"lobby","players":[{"slot":1,"name":"Ben","character":"ranger_b1","race":"human","class":"ranger","level":2,"ready":true}],"host":0}'))
	_eq(lobby.size(), 1, "lobby players")
	_eq(typeof(lobby[0]["slot"]), TYPE_INT, "a lobby slot is an int, not the float JSON gives")
	_eq(lobby[0]["class"], "ranger", "lobby class")


func _test_start_config() -> void:
	var start := NetProtocol.parse_message(JSON.stringify({"t":"start","seed":SEED_HEX,"rift":0,"party":[_member(0, "vanguard"), _member(1, "ranger")]}))
	var config := NetProtocol.sim_config(start)
	_eq((config["seed"] as PackedByteArray).hex_encode(), SEED_HEX, "seed")
	_eq(typeof(config["rift"]), TYPE_INT, "rift is an int")
	_check(not config.has("class"), "C1 config has no class")
	var party: Array = config["party"]
	_eq(typeof((party[1] as Dictionary)["slot"]), TYPE_INT, "party slot is an int")
	_eq(party[1]["sheet"]["class"], "ranger", "sheet class")
	var bad := start.duplicate(true)
	bad["seed"] = "abcd"
	_check(NetProtocol.sim_config(bad).is_empty(), "a short seed")
	bad = start.duplicate(true)
	bad["party"] = [_member(1, "vanguard")]
	_check(NetProtocol.sim_config(bad).is_empty(), "slots not dense from 0")


## The Bell vector's floor and party seeds (docs/vectors/bell.json, Bell 987654).
const BELL_FLOOR1 := "f1488778c6dd180be2c021047c9141d60399d81cfc93becba2b3e4d1ed1caabf"
const BELL_FLOOR2 := "9bca595a5099788f0b46a48cfd1c0b9935686e2882ce40b387e7e50bbf703172"   # child(bell seed, "floor:2")
const BELL_PARTY := "34c3c816dadf7a6eb94a73f089b143348577fddc462e4f05db6f1e3eec4141f4"


static func _bell_start(members: Array) -> Dictionary:
	return {"t": "start", "runId": "00000000000000bb", "simVersion": Sim.SIM_VERSION, "seed": BELL_FLOOR1,
			"partySeed": BELL_PARTY, "nextSeeds": [BELL_FLOOR2], "floor": 1, "bell": 987654, "bellOffset": 7200, "tether": true,
			"riftCooldown": 0, "salted": false, "party": members, "lead": 3}


func _test_bell_lobby() -> void:
	var bell := NetProtocol.parse_message('{"t":"lobby","players":[],"host":0,"bell":987654,"gate":{"opens":1777777200,"closes":1777777500}}')
	_eq(NetProtocol.lobby_bell(bell), 987654, "lobby bell")
	_eq(typeof(NetProtocol.lobby_bell(bell)), TYPE_INT, "the bell is an int")
	_eq(NetProtocol.lobby_gate(bell), {"opens": 1777777200, "closes": 1777777500}, "lobby gate")
	var rift := NetProtocol.parse_message('{"t":"lobby","players":[],"host":0,"bell":null,"gate":null}')
	_eq(NetProtocol.lobby_bell(rift), -1, "a rift room has no Bell")
	_check(NetProtocol.lobby_gate(rift).is_empty(), "a rift room has no gate")
	var client := LockstepClient.new()
	client._receive('{"t":"hello","room":"ABCD","slot":0}'.to_utf8_buffer(), true)
	client._receive(JSON.stringify(bell).to_utf8_buffer(), true)
	_eq(client.room_bell, 987654, "the client keeps the room's Bell")
	_eq(int(client.gate.get("closes", 0)), 1777777500, "and its gate")
	client.free()


func _test_bell_start_config() -> void:
	var start := NetProtocol.parse_message(JSON.stringify(_bell_start([_member(0, "vanguard"), _member(1, "ranger")])))
	_check(NetProtocol.is_bell_start(start), "a start with a floor and no rift is a Bell start")
	var config := NetProtocol.sim_config(start)
	_eq(config.keys().size(), 9, "the Bell config holds seed, party and the seven Bell keys")
	_eq(config["next_seeds"].size(), 1, "floor 1 carries Floor 2's seed")
	_eq((config["next_seeds"][0] as PackedByteArray).hex_encode(), BELL_FLOOR2, "Floor 2's seed")
	_check(not config.has("rift"), "a Bell config has no rift")
	_eq((config["seed"] as PackedByteArray).hex_encode(), BELL_FLOOR1, "floor seed")
	_eq((config["party_seed"] as PackedByteArray).hex_encode(), BELL_PARTY, "party seed")
	_eq(typeof(config["bell"]), TYPE_INT, "bell is an int")
	_eq(config["bell_offset"], 7200, "bell offset")
	_eq(config["floor"], 1, "floor")
	_eq(config["tether"], true, "tether")
	_eq(config["rift_cooldown"], 0, "rift cooldown")
	_eq(Sim.config_error(config), "", "the sim accepts the Bell config")
	var bad := start.duplicate(true)
	bad["partySeed"] = "ab"
	_check(NetProtocol.sim_config(bad).is_empty(), "a short party seed")
	bad = start.duplicate(true)
	bad.erase("tether")
	_check(NetProtocol.sim_config(bad).is_empty(), "no tether")
	bad = start.duplicate(true)
	bad.erase("nextSeeds")
	_check(NetProtocol.sim_config(bad).is_empty(), "no next seeds")
	bad = start.duplicate(true)
	bad["nextSeeds"] = ["ab"]
	_check(NetProtocol.sim_config(bad).is_empty(), "a short next seed")
	bad = start.duplicate(true)
	bad["bellOffset"] = -1
	_check(NetProtocol.sim_config(bad).is_empty(), "a negative offset")


func _test_client_plays_a_bell_start() -> void:
	var client := LockstepClient.new()
	client._receive('{"t":"hello","room":"ABCD","slot":0}'.to_utf8_buffer(), true)
	client._receive(JSON.stringify(_bell_start([_member(0, "striker")])).to_utf8_buffer(), true)
	_eq(client.phase, LockstepClient.Phase.RUNNING, "the client runs a Bell start")
	_check(client.bell_descent, "the client knows it is a Bell descent")
	_eq(client.sim.bell, 987654, "the sim's Bell")
	_eq(client.sim.bell_offset, 7200, "the sim's offset")
	_eq(client.sim.close_tick - client.sim.bell_offset, 14400, "floor 1 closes 14,400 ticks later")
	client.free()


func _test_stamped_tick_frame() -> void:
	var frame := NetProtocol.decode_tick(STAMPED_TICK_HEX.hex_decode(), 2)
	_check(not frame.is_empty(), "a salted, stamped TICK decodes")
	_eq(frame.get("tick"), 7, "tick")
	_eq(frame.get("mask"), 2, "the mask keeps only the substituted slots")
	_eq((frame.get("salt", PackedByteArray()) as PackedByteArray).hex_encode(), "fff141ad", "salt")
	_eq((frame.get("stamps", PackedByteArray()) as PackedByteArray).hex_encode(), "030201010206010000502f1a", "stamps in order")
	var plain := NetProtocol.decode_tick(TICK_HEX.hex_decode(), 2)
	_eq((plain["salt"] as PackedByteArray).size(), 0, "an M1 frame has no salt")
	_eq((plain["stamps"] as PackedByteArray).size(), 0, "nor stamps")
	_eq(NetProtocol.step_stamps(frame["salt"], frame["stamps"]).hex_encode(), "0104fff141ad030201010206010000502f1a", "Sim.step gets the salt record first")
	_eq(NetProtocol.step_stamps(PackedByteArray(), plain["stamps"]).size(), 0, "no stamps, no records")
	var hexes: Array[String] = [
		"03070000000102030410ffff0fc2fff141ad02030201010206010000502f",   # cut short
		"03070000000102030410ffff0fc2fff141ad02030201010906010000502f1a", # unknown kind 9
		"03070000000102030410ffff0fc2fff141ad02030301010206010000502f1a", # absent of length 3
		"03070000000102030410ffff0fc2fff141ad02030201010206010000502f1a00", # a trailing byte
		"03070000000102030410ffff0f42fff1",                                 # salt cut short
		"03070000000102030410ffff0f8200",                                   # an empty stamp list
		"03070000000102030410ffff0f22",                                     # bit 5 set
		"03070000000102030410ffff0f820104fff141ad",                         # a salt record in the list
	]
	for h in hexes:
		_check(NetProtocol.decode_tick(h.hex_decode(), 2).is_empty(), "malformed: " + h)
	_eq(NetProtocol.claim_message("warden", 1, 0, 9031), '{"t":"claim","kind":"warden","rift":1,"opening":0,"tick":9031}', "claim")
	_eq(NetProtocol.chief_claim_message(2, 13020), '{"t":"claim","kind":"chief","floor":2,"tick":13020}', "chief claim (C4 M4)")
	# C13 M4: lord_wake(Morrowgrim, writ 1) then lord_wake(2, writ 0) on the first tick.
	var woken := NetProtocol.decode_tick("03010000000102030410ffff0f820205020101050202 00".replace(" ", "").hex_decode(), 2)
	_check(not woken.is_empty(), "a lord_wake stamp decodes")
	_eq((woken.get("stamps", PackedByteArray()) as PackedByteArray).hex_encode(), "0502010105020200", "the wakings in order")


func _test_client_steps_stamps_and_sends_claims() -> void:
	# A rift run: an absent stamp reaches the sim with its row; no salt is expected.
	var client := _running_client(["vanguard", "ranger"])
	var row := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	var absent := PackedByteArray([NetProtocol.FRAME_TICK, 1, 0, 0, 0])
	absent.append_array(row)
	absent.append_array(PackedByteArray([0x80 | 0x02, 1, 3, 2, 1, 1]))
	client._receive(absent, false)
	client._apply_rows()
	_eq(client.sim.tick, 1, "the stamped tick was stepped")
	_check(client.sim.delvers[1].absent, "the absent stamp reached the sim")
	_eq(client.sim.ignored_stamps, 0, "and was applied, not ignored")
	# A salted frame in a run that is not salted is a broken stream.
	var salted := PackedByteArray([NetProtocol.FRAME_TICK, 2, 0, 0, 0])
	salted.append_array(row)
	salted.append_array(PackedByteArray([0x40, 1, 2, 3, 4]))
	client._receive(salted, false)
	_eq(client.phase, LockstepClient.Phase.FAILED, "a salt in an unsalted run fails the client")
	client.free()
	# A salted Bell descent: a frame without its salt fails; with it the tick steps, and a
	# claim event becomes a claim message.
	var bell := LockstepClient.new()
	bell._receive('{"t":"hello","room":"ABCD","slot":0}'.to_utf8_buffer(), true)
	var start := _bell_start([_member(0, "striker")])
	start["salted"] = true
	bell._receive(JSON.stringify(start).to_utf8_buffer(), true)
	_check(bell.salted, "the client knows the run is salted")
	var with_salt := PackedByteArray([NetProtocol.FRAME_TICK, 1, 0, 0, 0, 0, 0, 0, 0, 0x40, 0xff, 0xf1, 0x41, 0xad])
	bell._receive(with_salt, false)
	bell._apply_rows()
	_eq(bell.sim.tick, 1, "a salted tick steps")
	_eq(bell.sim.ignored_stamps, 0, "the salt is not an ignored stamp in a Bell descent")
	var without := PackedByteArray([NetProtocol.FRAME_TICK, 2, 0, 0, 0, 0, 0, 0, 0, 0])
	bell._receive(without, false)
	_eq(bell.phase, LockstepClient.Phase.FAILED, "a salted run's frame without a salt fails the client")
	bell.free()


## The public re-build (bell_floors.gd, T-058): from the revealed seed of bell.json's Bell, the
## floor seed, the commitment and the layout hash of the floor every party of the Bell plays.
func _test_bell_floors_rebuild_the_sim_floor() -> void:
	var script: GDScript = load("res://net/bell_floors.gd")
	var bell_hex := "7dea55d21d293b97e57535c67f6776d33b6c6cf66584d0787e0db3d59de5bc45"
	var out: Dictionary = script.call("rebuild", bell_hex, "4d8893792cb2b658c04fbd69b3b775bf2dee5cef243bcacabf1e2d95310f877a", 0)
	_check(not out.has("error"), "rebuild: %s" % str(out.get("error", "")))
	_eq(out.get("commitmentOk"), true, "the seed matches its commitment")
	var floors: Array = out.get("floors", [])
	_eq(floors.size(), 2, "floors 1 and 2: the floors the sim builds since T-081")
	_eq((floors[1] as Dictionary)["floor"], 2, "Floor 2 second")
	_eq((floors[1] as Dictionary)["seed"], BELL_FLOOR2, "Floor 2's seed, as the start's nextSeeds carries it")
	var f1: Dictionary = floors[0]
	_eq(f1["seed"], BELL_FLOOR1, "floor 1's seed")
	_eq((f1["opening"] as Dictionary)["rift"], "rimehollow", "the vector's opening")
	_eq((f1["opening"] as Dictionary)["quakeTick"], 6366, "the vector's quake tick")
	var sim := Sim.create(NetProtocol.sim_config(NetProtocol.parse_message(JSON.stringify(_bell_start([_member(0, "vanguard")])))))
	_eq(f1["layoutHash"], script.call("layout_hash", sim._floor_built), "the layout hash is that of the floor the sim built")
	_eq((script.call("rebuild", "abcd") as Dictionary).has("error"), true, "a short seed is refused")


func _test_client_steps_rows_in_order() -> void:
	var client := _running_client(["striker"])
	var ticks: Array[int] = []
	client.ticked.connect(func(s: Sim) -> void: ticks.append(s.tick))
	_eq(client.phase, LockstepClient.Phase.RUNNING, "start makes the run")
	_eq(client.sim.tick, 0, "nothing is stepped before a TICK")
	client._process(0.0)
	_eq(client.sim.tick, 0, "no TICK, no step: the client never runs ahead of the relay")
	client._receive(_tick(1, SimInput.pack(1, 0, 0, 0)), false)
	client._receive(_tick(2, SimInput.pack(1, 0, 0, 0)), false)
	client._process(0.0)
	_eq(ticks, [1, 2] as Array[int], "each row applied once, in order")

	# The same rows stepped on a Sim of our own give the same state.
	var reference := Sim.create(NetProtocol.sim_config({"seed": SEED_HEX, "rift": 0, "party": [_member(0, "striker")]}))
	reference.step(SimInput.pack(1, 0, 0, 0))
	reference.step(SimInput.pack(1, 0, 0, 0))
	_eq(client.sim.state_hash(), reference.state_hash(), "the client's state is the rows' state")
	client.free()


func _test_client_catches_up_eight_a_frame() -> void:
	var client := _running_client(["vanguard", "ranger"])
	for t in range(1, 21):
		client._receive(_tick(t, SimInput.neutral_row(2), 0b11), false)
	client._process(0.0)
	_eq(client.sim.tick, 8, "first frame")
	client._process(0.0)
	_eq(client.sim.tick, 16, "second frame")
	client._process(0.0)
	_eq(client.sim.tick, 20, "third frame")
	client.free()


func _test_client_ignores_rows_after_the_end() -> void:
	var client := _running_client(["striker"])
	var results: Array[Dictionary] = []
	client.ended.connect(func(r: Dictionary) -> void: results.append(r))
	# A delver who stands still never clears the yard: the run ends by wipe or by time limit,
	# and the relay goes on closing ticks after that until everyone has reported `over`.
	for t in range(1, client.sim.time_limit + 40):
		client._receive(_tick(t, SimInput.neutral(), 1), false)
	while client._rows.size() > 0:
		client._process(0.0)
	_eq(results.size(), 1, "ended fires once")
	_check(not client.is_running(), "no longer running")
	_eq(client.sim.tick, int(results[0]["ticks"]), "no row after the end is applied")
	_check(String(results[0]["outcome"]) != "running", "a final outcome")
	client.free()


func _test_client_fails_on_a_gap() -> void:
	var client := _running_client(["striker"])
	var reasons: Array[String] = []
	client.failed.connect(func(r: String) -> void: reasons.append(r))
	client._receive(_tick(1, SimInput.neutral()), false)
	client._receive(_tick(3, SimInput.neutral()), false)
	_eq(client.phase, LockstepClient.Phase.FAILED, "a missing tick breaks the run")
	_eq(reasons.size(), 1, "failed fires")
	client._process(0.0)
	_eq(client.sim.tick, 0, "nothing after a broken stream is applied")
	client.free()

	client = _running_client(["striker"])
	client._receive(PackedByteArray([3, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]), false)
	_eq(client.phase, LockstepClient.Phase.FAILED, "a TICK sized for another party")
	client.free()


func _test_client_latches_taps() -> void:
	var client := _running_client(["striker"])
	client.set_input(SimInput.pack(3, 64, SimInput.DODGE, SimInput.PING))
	client.set_input(SimInput.pack(5, 70, 0, 0))
	# What _send_input would send now: the newest move and aim, and the tap that came and went.
	client.set_input(SimInput.pack(5, 70, SimInput.ATTACK, 0))
	_eq(client._record[0], 5, "newest move")
	_eq(client._latched_low, SimInput.DODGE | SimInput.ATTACK, "every low button since the last send")
	_eq(client._latched_high, SimInput.PING, "every high button since the last send")
	client._send_input()
	_eq(client._latched_low, 0, "the latch clears on send")
	client.free()


# T-012. On a reconnect the relay re-sends `start` and replays every closed TICK from 1. The
# client must throw away its old sim and build a new one from the same seed and party, then
# apply the replayed rows strictly in order. The final state hash must match the hash of the
# same rows applied on a reference Sim: no inputs or hashes are lost in the handover.
func _test_client_reconnect_replays_from_start() -> void:
	var client := _running_client(["vanguard"])
	# Live run: 10 ticks of moving right.
	var rows: Array[PackedByteArray] = []
	for t in range(1, 11):
		var row := SimInput.pack(1, 0, 0, 0)
		rows.append(row)
		client._receive(_tick(t, row), false)
	while client._rows.size() > 0:
		client._process(0.0)
	_eq(client.sim.tick, 10, "ten ticks applied before the reconnect")
	var live_hash := client.sim.state_hash()

	# The relay drops us and we reconnect: a new `start` arrives, then TICK 1..10 replay.
	# LockstepClient's _start() resets _received, _rows, sim; _receive feeds the replayed TICKs.
	var party := [_member(0, "vanguard")]
	var start := {"t": "start", "runId": "00000000000000aa", "simVersion": Sim.SIM_VERSION, "seed": SEED_HEX,
			"rift": 0, "party": party, "lead": 3}
	client._receive(JSON.stringify(start).to_utf8_buffer(), true)
	_eq(client.sim.tick, 0, "a fresh `start` resets the sim to tick 0")
	_eq(client._received, 0, "and the TICK counter")
	_check(client._rows.is_empty(), "and the row queue")
	for t in range(1, 11):
		client._receive(_tick(t, rows[t - 1]), false)
	while client._rows.size() > 0:
		client._process(0.0)
	_eq(client.sim.tick, 10, "ten ticks applied after the reconnect")
	_eq(client.sim.state_hash(), live_hash, "the reconnected client ends at the same state hash")

	# A transient close while the run is live queues a reconnect, not a fail.
	client._token = "some-token"
	client._retry_delay = LockstepClient.RECONNECT_FIRST_DELAY
	client._on_socket_closed(1006, "transient")
	_eq(client.phase, LockstepClient.Phase.RECONNECTING, "a transient close during RUNNING schedules a reconnect")
	# A protocol violation (1008) or a replaced socket (4001) is final.
	client.phase = LockstepClient.Phase.RUNNING
	client._on_socket_closed(1008, "bad frame")
	_eq(client.phase, LockstepClient.Phase.FAILED, "a protocol-violation close is final")
	client.free()

	# Bounded retries: a dead relay is given up on instead of hammered in a tug-of-war.
	var c2 := _running_client(["striker"])
	c2._token = "some-token"
	c2._retry_delay = LockstepClient.RECONNECT_FIRST_DELAY
	for _i in range(LockstepClient.RECONNECT_MAX_TRIES + 2):
		if c2.phase == LockstepClient.Phase.FAILED:
			break
		c2.phase = LockstepClient.Phase.RUNNING
		c2._on_socket_closed(1006, "still gone")
	_eq(c2.phase, LockstepClient.Phase.FAILED, "the reconnect budget is bounded")
	c2.free()


# T-041. The bot client measures its input lag from the relay's echo, so LockstepClient tells it
# what it sent and, for each applied row, whether its own record landed there.
func _test_client_reports_sends_and_masks() -> void:
	var client := _running_client(["striker", "ranger"])
	var sent: Array[PackedByteArray] = []
	var seen: Array[int] = []
	client.input_sent.connect(func(r: PackedByteArray) -> void: sent.append(r))
	client.ticked.connect(func(_s: Sim) -> void: seen.append(client.last_mask))
	client.set_input(SimInput.pack(3, 64, SimInput.DODGE, 0))
	client.set_input(SimInput.pack(5, 70, 0, 0))
	client._send_input()
	_eq(sent.size(), 1, "input_sent fires once per INPUT")
	_eq(sent[0], SimInput.pack(5, 70, SimInput.DODGE, 0), "with the bytes sent: newest move and aim, latched taps")
	var row := SimInput.pack(5, 70, SimInput.DODGE, 0)
	row.append_array(SimInput.neutral())
	client._receive(_tick(1, row, 0b10), false)
	client._receive(_tick(2, row, 0b11), false)
	client._process(0.0)
	_eq(seen, [0b10, 0b11] as Array[int], "last_mask is the mask of the row just applied")
	_eq(client.last_row, row, "last_row is that row")
	client.free()


func _test_input_lag_from_the_echo() -> void:
	var lag := InputLag.new()
	_eq(lag.estimate(), 0, "no samples: plan as offline")
	# Decided after tick t, each record lands 2 ticks later than offline (at t + 3).
	for t in range(1, 21):
		lag.sent(t, SimInput.pack(1 + t % 16, t, 0, 0))
		var landed := t - 2
		if landed >= 1:
			lag.applied(landed + 3, SimInput.pack(1 + landed % 16, landed, 0, 0), false)
	_eq(lag.estimate(), 2, "a steady lag of 2 is measured as 2")
	_eq(lag.peak, 2, "peak")
	_check(lag.count >= InputLag.MIN_SAMPLES, "samples were taken")
	# No lag at all: decided after t, applied at t + 1.
	var none := InputLag.new()
	for t in range(1, 20):
		none.sent(t, SimInput.pack(1 + t % 16, 0, 0, 0))
		none.applied(t + 1, SimInput.pack(1 + t % 16, 0, 0, 0), false)
	_eq(none.estimate(), 0, "an input that lands on the next tick has no lag")
	none.reset()
	_eq(none.count, 0, "reset forgets every sample")


func _test_input_lag_ignores_what_it_cannot_tell() -> void:
	var lag := InputLag.new()
	var a := SimInput.pack(1, 0, 0, 0)
	var b := SimInput.pack(2, 0, 0, 0)
	lag.sent(1, a)
	lag.applied(2, a, true)
	_eq(lag.count, 0, "a substituted record is the relay's, not our INPUT landing")
	lag.applied(3, a, false)
	_eq(lag.count, 1, "the first unsubstituted echo is a sample")
	lag.sent(3, a)
	lag.sent(4, a)
	lag.applied(5, a, false)
	_eq(lag.count, 1, "a record sent again unchanged makes no new sample")
	lag.sent(5, b)
	lag.applied(4, b, false)
	_eq(lag.count, 1, "an echo before its decision tick is not a lag")
	lag.sent(9, b)
	lag.applied(60, PackedByteArray([7, 7, 0, 0]), false)
	_eq(lag.count, 1, "a record we never sent is not a sample")
	var far := InputLag.new()
	far.sent(1, a)
	far.applied(500, a, false)
	_eq(far.peak, InputLag.MAX_LAG, "a client that fell far behind is clamped")


# The bot passes the look-ahead only to a pilot whose decide() has a lead_ticks parameter (the
# T-029 pilot work adds it with a default of 0); the current pilot is called as before.
func _test_bot_pilot_lookahead_check() -> void:
	var bot: Script = load("res://net/bot_client.gd")
	var current: bool = bot.call("pilot_takes_lead", load("res://sim/pilot.gd"))
	var decide_args: Array = []
	for m: Dictionary in (load("res://sim/pilot.gd") as Script).get_script_method_list():
		if str(m.get("name", "")) == "decide":
			decide_args = m.get("args", [])
	_eq(current, decide_args.size() >= 4 and str((decide_args[3] as Dictionary).get("name", "")) == "lead_ticks",
			"the check agrees with the pilot on this branch")
	var with_lead := GDScript.new()
	with_lead.source_code = "\n".join(PackedStringArray([
		"extends RefCounted",
		"static func decide(sim: Object, slot: int, patience: int, lead_ticks: int = 0) -> PackedByteArray:",
		"	return PackedByteArray([lead_ticks, 0, 0, 0])",
		""]))
	_eq(with_lead.reload(), OK, "the stand-in pilot compiles")
	_check(bot.call("pilot_takes_lead", with_lead), "a decide() with lead_ticks takes the look-ahead")
	_eq((with_lead.call("decide", null, 0, 0, 4) as PackedByteArray)[0], 4, "and a static call through the script passes it")
	var without := GDScript.new()
	without.source_code = "\n".join(PackedStringArray([
		"extends RefCounted",
		"static func decide(sim: Object, slot: int, patience: int) -> PackedByteArray:",
		"	return PackedByteArray()",
		""]))
	_eq(without.reload(), OK, "the old-shape stand-in compiles")
	_check(not bot.call("pilot_takes_lead", without), "a three-parameter decide() does not")
	_check(not bot.call("pilot_takes_lead", null), "no pilot script, no look-ahead")
