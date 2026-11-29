extends "res://scenes/city/tests/city_live_checks.gd"
## The party board against net's real server (T-014, and the writs of T-136): the live server
## harness of the city's check, its clock run ahead so that the next Bell wakes Morrowgrim
## (live_server.mts --lord-bell), and the lobby scene itself, two of them in one process, each
## signed in as its own wallet with its own character:
##  - Brannoc hosts a practice rift room and Wynn joins it by its code; both cards show the
##    character's name, race, class and level; both ready; the leader starts; the two relay clients
##    play the same run and agree on the state hash at tick 90 (the run the relay ticks for both);
##  - a dead character (Ysolde) is refused at the door with the server's reason, and so is another
##    wallet's character;
##  - the party board lists the Bell's open post the harness made;
##  - Ysolde II posts a solo descent of the Bell, files Morrowgrim's writ (3,000 shards, sink
##    `writ`), sees it filed in the room's writs, and is refused a second one and Old Hollowmaw's
##    on a Bell it sleeps through, each in words.
## Run headless from tools/test-lobby-live.cmd (or .sh), or:
##   godot --headless --path game -s res://scenes/lobby/tests/lobby_live_checks.gd [-- --node <node>]
## With a window, `-- --shots <dir>` saves the lobby at each step.

const LOBBY_SCENE := "res://scenes/lobby/lobby.tscn"
const KIND_SOLO := 1
const KIND_RIFT := 2
const SYNC_TICK := 90

var _lobbies: Array[Node] = []
var _hashes: Dictionary = {}           # lobby name -> state hash at SYNC_TICK
var _clients: Array[Node] = []
var _client_notes: Array[String] = []  # what each relay client said once the run was started


func _init() -> void:
	super._init()
	suite = "LOBBY LIVE"
	harness_args = ["--lord-bell"]
	fixture_name = "lobby_live_fixture.json"


func _main() -> void:
	_cs = root.get_node("/root/CityService")
	_api = root.get_node("/root/Api")
	_wallet = root.get_node("/root/Wallet")
	_chars = root.get_node("/root/Characters")
	_CS = load("res://autoload/city_service.gd")
	if await _boot():
		await _two_play()
		await _refusals()
		await _board()
		await _writs()
	for c in _clients:
		if is_instance_valid(c):
			c.call("close")
	_finish()


# ---------------------------------------------------------------- helpers

## A lobby signed in as `who`'s wallet ("c2" is Ysolde II, wallet c's living character), its
## character read from the chain view, on the way down `kind` (0 Bell party, 1 solo, 2 rift room).
func _lobby(who: String, kind: int) -> Node:
	var key := who if who != "c2" else "c"
	_as(key)
	var lobby: Node = (load(LOBBY_SCENE) as PackedScene).instantiate()
	lobby.name = "Lobby_" + who
	root.add_child(lobby)
	_lobbies.append(lobby)
	# The scene reads the wallet's living character as it opens; let that land first.
	await create_timer(0.8).timeout
	var view: Dictionary = await _chars.call("character", _asset(who))
	lobby.set("_character", view)
	lobby.call("_refresh_character_label")
	lobby.call("_refresh_wallet_label")
	lobby.call("_set_kind", kind)
	return lobby


func _label(lobby: Node, field: String) -> String:
	var l: Variant = lobby.get(field)
	return (l as Label).text if l is Label else ""


func _until(cond: Callable, seconds: float) -> bool:
	var waited := 0.0
	while waited < seconds:
		if cond.call():
			return true
		await create_timer(0.2).timeout
		waited += 0.2
	return bool(cond.call())


func _shot(name: String) -> void:
	var dir := _arg("--shots")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await create_timer(0.8).timeout
	await process_frame
	var image := root.get_texture().get_image()
	if image != null:
		image.save_png(dir.path_join(name + ".png"))
		print("lobby live: saved ", name)


func _only(lobby: Node) -> void:
	for l in _lobbies:
		if is_instance_valid(l):
			var layer: Variant = l.get("_layer")
			if layer is CanvasLayer:
				(layer as CanvasLayer).visible = l == lobby


func _client(lobby: Node) -> Node:
	var c: Variant = lobby.get("_client")
	return c as Node if c is Node and is_instance_valid(c) else null


func _texts(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + " | "
	if n is Button:
		out += (n as Button).text + " | "
	for c in n.get_children():
		if not c.is_queued_for_deletion():
			out += _texts(c)
	return out


# ---------------------------------------------------------------- two players, one run

func _two_play() -> void:
	var host := await _lobby("a", KIND_RIFT)
	_as("a")
	# The Rimehollow (rift 1), practice: nothing is locked or written.
	var rifts: Array = host.get("_rifts")
	for i in rifts.size():
		if int((rifts[i] as Dictionary).get("number", 0)) == 1:
			host.set("_rift_index", i)
	host.call("_refresh_rift_button")
	await host.call("_create_room")
	var code := String(host.get("_room_code"))
	if not _ok(not code.is_empty(), "Brannoc's practice rift room is made (%s)" % _label(host, "_status_label")):
		return
	var guest := await _lobby("b", KIND_RIFT)
	_as("b")
	(guest.get("_code_input") as LineEdit).text = code
	await guest.call("_join_room")
	_ok(String(guest.get("_room_code")) == code, "Wynn joins room %s by its code (%s)" % [code, _label(guest, "_status_label")])
	var both := func() -> bool:
		var ca := _client(host)
		var cb := _client(guest)
		return ca != null and cb != null and (ca.get("lobby") as Array).size() == 2 and (cb.get("lobby") as Array).size() == 2
	if not _ok(await _until(both, 15.0), "both lobbies see two members"):
		return
	await create_timer(0.5).timeout
	var cards := _texts(host.get("_cards_box") as Node)
	_ok(cards.contains("BRANNOC") and cards.contains("WYNN"), "the cards name both characters: %s" % cards)
	_ok(cards.contains("HUMAN VANGUARD") or cards.contains("VANGUARD"), "Brannoc's card says what it is: %s" % cards)
	_ok(cards.contains("RANGER") and cards.contains("LV "), "Wynn's card says its class and level: %s" % cards)
	_ok(cards.contains("(YOU)") and cards.contains("LEADER"), "the host's own card and the leader are marked")
	_only(host)
	await _shot("lobby_party_two_members")
	for lobby: Node in [host, guest]:
		var ln := String(lobby.name)
		var c := _client(lobby)
		c.connect("ticked", func(sim: Sim) -> void:
			if sim.tick == SYNC_TICK and not _hashes.has(ln):
				_hashes[ln] = sim.state_hash().hex_encode())
		c.connect("failed", func(why: String) -> void: _client_notes.append("%s failed: %s" % [ln, why]))
		c.connect("started", func(_sim: Sim) -> void: _client_notes.append("%s started" % ln))
		lobby.connect("run_began", func(client: Node) -> void:
			_clients.append(client)
			root.add_child.call_deferred(client))
		(lobby.get("_ready_button") as Button).button_pressed = true
	var ready := func() -> bool:
		var ca := _client(host)
		if ca == null:
			return false
		for p: Dictionary in ca.get("lobby"):
			if p.get("ready") != true:
				return false
		return true
	_ok(await _until(ready, 10.0), "both members show READY")
	await create_timer(0.4).timeout
	_ok(_texts(host.get("_cards_box") as Node).count("READY") >= 2, "both cards read READY")
	_ok((host.get("_start_button") as Button).visible, "the leader of a rift room has the start button")
	_ok(not (guest.get("_start_button") as Button).visible, "a member has none")
	_only(host)
	await _shot("lobby_party_ready")
	(host.get("_start_button") as Button).pressed.emit()
	var played := func() -> bool: return _hashes.size() == 2
	var got_there := await _until(played, 30.0)
	var ticks: Array = []
	for c in _clients:
		var cs: Variant = c.get("sim")
		ticks.append((cs as Sim).tick if cs is Sim else -1)
	if _ok(got_there, "both clients reach tick %d of the same run (%d of 2; clients %d at ticks %s; %s; host says %s / %s)" % [SYNC_TICK, _hashes.size(), _clients.size(), str(ticks),
			", ".join(_client_notes), _label(host, "_status_label"), _label(host, "_refusal_label")]):
		_ok(String(_hashes["Lobby_a"]) == String(_hashes["Lobby_b"]), "the two clients agree on the state hash at tick %d" % SYNC_TICK)
	if not got_there:
		# Why the simulation refused the start: the two sheets the server holds, as the relay
		# sends them (C9 view `sheet`), on each Floor-1 place.
		var a_view: Dictionary = await _chars.call("character", _asset("a"))
		var b_view: Dictionary = await _chars.call("character", _asset("b"))
		var seed := PackedByteArray()
		seed.resize(32)
		for rift: int in [1, 2]:
			var config := {"seed": seed, "rift": rift, "party": [{"slot": 0, "sheet": a_view.get("sheet")}, {"slot": 1, "sheet": b_view.get("sheet")}]}
			var why := Sim.config_error(config)
			var made := Sim.create(config) if why.is_empty() else null
			print("lobby live: rift %d: config_error '%s', created %s" % [rift, why, made != null])
			for who: String in ["a", "b"]:
				var v: Dictionary = a_view if who == "a" else b_view
				if v.get("sheet") is Dictionary:
					print("lobby live: %s sheet keys %s audit %s" % [who, str((v["sheet"] as Dictionary).keys()),
							str(Budget.audit(v["sheet"], 1)) if (v["sheet"] as Dictionary).has("stats") else "?"])
	for c in _clients:
		var sim: Variant = c.get("sim")
		_ok(sim is Sim and (sim as Sim).delvers.size() == 2, "each client's run holds both characters")
		if sim is Sim:
			var names: Array = (sim as Sim).delvers.map(func(d: Delver) -> String: return d.name)
			_ok(names.has("Brannoc") and names.has("Wynn"), "the run's delvers are Brannoc and Wynn (%s)" % str(names))
	for c in _clients:
		c.call("close")
	for l: Node in [host, guest]:
		l.queue_free()
	_lobbies.clear()
	await create_timer(0.3).timeout


# ---------------------------------------------------------------- refusals at the door

func _refusals() -> void:
	var code := String((_fx["room"] as Dictionary)["code"])
	var door := await _lobby("c2", KIND_RIFT)
	# The dead Ysolde's asset, from her own wallet: refused with the reason.
	_as("c")
	var dead: Dictionary = await _chars.call("character", _asset("c"))
	_ok(String(dead.get("state", "")) == "dead", "Ysolde is dead on the chain (%s)" % dead.get("state"))
	door.set("_character", dead)
	(door.get("_code_input") as LineEdit).text = code
	await door.call("_join_room")
	var said := _label(door, "_status_label")
	_ok(said.begins_with("Refused:") and said.contains("fallen"), "a dead character is refused with the reason: %s" % said)
	_ok(String(door.get("_room_code")).is_empty(), "the dead character opens no room")
	_only(door)
	await _shot("lobby_refused_dead")
	# Another wallet's character.
	door.set("_character", {"asset": _asset("a")})
	await door.call("_join_room")
	said = _label(door, "_status_label")
	_ok(said.contains("does not own"), "another wallet's character is refused: %s" % said)
	door.queue_free()
	_lobbies.clear()


# ---------------------------------------------------------------- the party board

func _board() -> void:
	var board := await _lobby("b", 0)
	var room: Dictionary = _fx["room"]
	var bell := int(room["bell"])
	var listed := func() -> bool: return _texts(board.get("_board_box") as Node).contains(String(room["code"]))
	await create_timer(1.0).timeout
	board.call("_load_board")
	_ok(await _until(listed, 8.0), "the party board lists the Bell's open post %s: %s" % [room["code"], _texts(board.get("_board_box") as Node)])
	_ok(int(board.get("_board_bell")) == bell, "the board reads the post's Bell %d (%d)" % [bell, int(board.get("_board_bell"))])
	_ok(_texts(board.get("_board_box") as Node).contains("BRANNOC"), "the post names its leader")
	_only(board)
	await _shot("lobby_board")
	board.queue_free()
	_lobbies.clear()


# ---------------------------------------------------------------- the writ (C15 M4)

func _writs() -> void:
	var solo := await _lobby("c2", KIND_SOLO)
	_as("c")
	await create_timer(1.0).timeout
	var bell := int(solo.get("_bell_panel").call("next_bell"))
	_ok(bell % 12 == 0, "the harness's next Bell %d wakes Morrowgrim (shifted %d s)" % [bell, int(_fx.get("shiftS", 0))])
	var before := await _state(_asset("c2"))
	await solo.call("_create_room")
	var code := String(solo.get("_room_code"))
	if not _ok(not code.is_empty(), "Ysolde II's solo descent is posted (%s)" % _label(solo, "_status_label")):
		return
	var viewed := func() -> bool: return (solo.get("_room_view") as Dictionary).has("writs")
	_ok(await _until(viewed, 10.0), "the lobby reads the room's writs (C4 M4)")
	var lords := _texts(solo.get("_lords_box") as Node)
	_ok(lords.contains("MORROWGRIM") and lords.contains("WAKES ON THIS BELL"), "the lords panel says Morrowgrim wakes on the room's Bell: %s" % lords)
	_ok(lords.contains("OLD HOLLOWMAW") and lords.contains("SLEEPS"), "and that Old Hollowmaw sleeps: %s" % lords)
	_ok(lords.contains("File"), "the leader has a File button")
	_only(solo)
	await _shot("lobby_writ_before")
	await solo.call("_file_writ", "morrowgrim")
	var filed := func() -> bool: return ((solo.get("_room_view") as Dictionary).get("writs", []) as Array).has("morrowgrim")
	if _ok(await _until(filed, 8.0), "the room's writs hold Morrowgrim: %s / %s" % [_label(solo, "_status_label"), _label(solo, "_refusal_label")]):
		_ok(_texts(solo.get("_lords_box") as Node).contains("WRIT FILED"), "the panel says the writ is filed")
		var after := await _state(_asset("c2"))
		var price := 3000
		for r: Variant in solo.get("_lords"):
			if r is Dictionary and String((r as Dictionary).get("lord", "")) == "morrowgrim":
				price = int((r as Dictionary).get("writ", 3000))
		_ok(int(after.get("balance", 0)) == int(before.get("balance", 0)) - price, "the writ costs its price, %d (balance %s to %s)" % [price, before.get("balance"), after.get("balance")])
	_only(solo)
	await _shot("lobby_writ_filed")
	await solo.call("_file_writ", "morrowgrim")
	var again := _label(solo, "_refusal_label")
	_ok(again.contains("already holds"), "a second writ for the same lord is refused in words: %s" % again)
	await solo.call("_file_writ", "old_hollowmaw")
	var asleep := _label(solo, "_refusal_label")
	_ok(asleep.contains("sleeps") or asleep.contains("does not wake"), "Old Hollowmaw's writ on a Bell it sleeps through is refused in words: %s" % asleep)
	var c := _client(solo)
	if c != null:
		c.call("close")
	solo.queue_free()
	_lobbies.clear()
