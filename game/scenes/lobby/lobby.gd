class_name OnlineLobby
extends Control
## The online lobby (contracts C4 and C5 amended on 2026-11-27, T-014). Wallet sign-in is the
## only way in: the room routes carry a Bearer session and a character asset, and the relay's
## lobby and start messages carry sheets, not kits. The scene never fabricates a character and
## never falls back to a name + kit: without a living character online play is refused.
##
## The scene talks to three sister branches:
##   - chain/T-019 (wallet.gd): sign_in(), living_character(), sign_and_send().
##   - net/T-038 (lockstep_client.gd): the `refused` signal and sheet-shaped lobby rows.
##   - chain T-018 / T-020 (pool scene): `res://scenes/pool/pool.tscn` is handed the room code
##     after a stake room is created, matching the layout of noonfall-alex-wallet.

signal run_began(client: LockstepClient)
signal exited()

enum Mode { HOST, JOIN }
enum Stake { PRACTICE, DESCENT, POOL }

## Where a desktop build keeps the room it is playing, so a closed window can rejoin its run.
const ROOM_FILE := "user://room.json"
## How long a saved room may be rejoined. A run lasts at most 30 minutes (the relay's
## MAX_TICKS); after that the relay has ended it and the token opens nothing.
const ROOM_KEEP_S := 35 * 60


var _mode: Mode = Mode.HOST
var _stake: Stake = Stake.PRACTICE
var _rifts: Array[Dictionary] = []
var _rift_index: int = 0
var _pools: Array[Dictionary] = []
var _pool_index: int = 0
var _character: Dictionary = {}
var _room_code: String = ""
var _client: LockstepClient = null
var _token: String = ""
## Reopening a saved room at boot (T-012): the relay re-sends start and catches the run up.
var _resuming: bool = false
var _host_slot: int = 0
var _refusal: String = ""
var _busy: bool = false

var _layer: CanvasLayer
var _version_label: Label
var _status_label: Label
var _wallet_label: Label
var _character_label: Label
var _code_label: Label
var _refusal_label: Label
var _cards_box: VBoxContainer
var _tether_row: HBoxContainer
var _tether_label: Label
var _tether_button: Button
var _tether_bought: bool = false
var _code_input: LineEdit
var _rift_button: Button
var _stake_button: Button
var _pool_button: Button
var _action_button: Button
var _ready_button: Button
var _start_button: Button
var _pool_view_button: Button
var _pool_view: Control
var _wallet_button: Button
var _bell_panel: BellPanel


func configure(mode: Mode) -> void:
	_mode = mode


## The room this player can still rejoin, {code, token}, or {}. A web tab keeps it in
## sessionStorage (survives a reload, not a closed tab: net's T-012 note); a desktop build keeps
## it in user://room.json from the moment its run starts, so a closed window or a crash can
## rejoin the same slot with the same token until the run ends (the relay holds a dropped slot).
static func saved_room() -> Dictionary:
	var raw: Variant = null
	if OS.has_feature("web"):
		raw = JavaScriptBridge.eval("sessionStorage.getItem('noonfall.room')", true)
	elif FileAccess.file_exists(ROOM_FILE):
		raw = FileAccess.get_file_as_string(ROOM_FILE)
	if not raw is String or (raw as String).is_empty():
		return {}
	var json := JSON.new()
	if json.parse(raw as String) != OK:
		forget_room()
		return {}
	var saved: Variant = json.data
	if not (saved is Dictionary and saved.get("code") is String and saved.get("token") is String):
		forget_room()
		return {}
	var at: Variant = (saved as Dictionary).get("at")
	if not OS.has_feature("web") and (not (at is float or at is int) or Time.get_unix_time_from_system() - float(at) > ROOM_KEEP_S):
		forget_room()
		return {}
	return saved


## Keeps the room's capability for a rejoin (see saved_room).
static func remember_room(code: String, token: String) -> void:
	var data := JSON.stringify({"code": code, "token": token, "at": int(Time.get_unix_time_from_system())})
	if OS.has_feature("web"):
		JavaScriptBridge.eval("sessionStorage.setItem('noonfall.room', " + JSON.stringify(data) + ")", true)
		return
	var f := FileAccess.open(ROOM_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(data)
		f.close()


static func forget_room() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("sessionStorage.removeItem('noonfall.room')", true)
	elif FileAccess.file_exists(ROOM_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ROOM_FILE))


func resume_room(saved: Dictionary) -> void:
	_resuming = true
	_open_client(String(saved["code"]), String(saved["token"]))
	_status_label.text = "Rejoining your run in room %s..." % String(saved["code"])


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if not Wallet.connected.is_connected(_on_wallet_connected):
		Wallet.connected.connect(_on_wallet_connected)
	if Wallet.has_signal("character_changed") and not Wallet.character_changed.is_connected(_on_character_changed):
		Wallet.character_changed.connect(_on_character_changed)
	_load_rifts()
	_show_entry()
	_refresh_wallet_label()
	_refresh_version_label()
	if _is_signed_in():
		await _refresh_character()


# ---------- UI construction -------------------------------------------------------------

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	var scroll := ScrollContainer.new()
	_layer.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.follow_focus = true
	var centre := CenterContainer.new()
	scroll.add_child(centre)
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var root := VBoxContainer.new()
	centre.add_child(root)
	root.custom_minimum_size = Vector2(360, 0)
	root.add_theme_constant_override("separation", 6)

	var title := Label.new()
	title.text = "ONLINE LOBBY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	root.add_child(title)

	_bell_panel = BellPanel.new()
	root.add_child(_bell_panel)

	_version_label = Label.new()
	_version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_version_label.add_theme_font_size_override("font_size", 9)
	_version_label.modulate = Color(0.7, 0.7, 0.7)
	root.add_child(_version_label)

	_wallet_label = Label.new()
	_wallet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wallet_label.add_theme_font_size_override("font_size", 10)
	root.add_child(_wallet_label)

	_character_label = Label.new()
	_character_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_character_label.add_theme_font_size_override("font_size", 11)
	root.add_child(_character_label)

	_wallet_button = Button.new()
	_wallet_button.text = "Sign in with wallet"
	_wallet_button.pressed.connect(_on_wallet_button_pressed)
	root.add_child(_wallet_button)

	_rift_button = Button.new()
	_rift_button.pressed.connect(_cycle_rift)
	root.add_child(_rift_button)

	_stake_button = Button.new()
	_stake_button.pressed.connect(_cycle_stake)
	root.add_child(_stake_button)

	_pool_button = Button.new()
	_pool_button.pressed.connect(_cycle_pool)
	root.add_child(_pool_button)

	_code_input = LineEdit.new()
	_code_input.placeholder_text = "ROOM CODE (4 letters)"
	_code_input.max_length = 4
	root.add_child(_code_input)

	_action_button = Button.new()
	_action_button.pressed.connect(_on_action_pressed)
	root.add_child(_action_button)

	_code_label = Label.new()
	_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_label.add_theme_font_size_override("font_size", 20)
	root.add_child(_code_label)

	_cards_box = VBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 3)
	root.add_child(_cards_box)

	# The Tether (C4 M3, C15, T-105): bought by the leader at the Guild desk, 1,500 for the party.
	_tether_row = HBoxContainer.new()
	_tether_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tether_row.add_theme_constant_override("separation", 6)
	root.add_child(_tether_row)
	_tether_label = Label.new()
	_tether_label.add_theme_font_size_override("font_size", 11)
	_tether_row.add_child(_tether_label)
	_tether_button = Button.new()
	_tether_button.text = "Buy the Tether (1,500)"
	_tether_button.pressed.connect(_buy_tether)
	_tether_row.add_child(_tether_button)

	_ready_button = Button.new()
	_ready_button.text = "Ready"
	_ready_button.toggle_mode = true
	_ready_button.toggled.connect(_on_ready_toggled)
	root.add_child(_ready_button)

	_start_button = Button.new()
	_start_button.text = "Start run (host)"
	_start_button.pressed.connect(func() -> void:
		if _client != null:
			_client.start_run())
	root.add_child(_start_button)

	_refusal_label = Label.new()
	_refusal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refusal_label.add_theme_font_size_override("font_size", 11)
	_refusal_label.modulate = Color(1.0, 0.55, 0.55)
	root.add_child(_refusal_label)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 10)
	root.add_child(_status_label)

	_pool_view_button = Button.new()
	_pool_view_button.text = "Pools and standings"
	_pool_view_button.pressed.connect(_open_pool_view.bind(""))
	root.add_child(_pool_view_button)
	var back := Button.new()
	back.text = "Back to menu"
	back.pressed.connect(_on_back_pressed)
	root.add_child(back)
	# Messages wrap inside the column instead of widening it past the screen.
	for l: Label in [_wallet_label, _character_label, _refusal_label, _status_label]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 360


func _show_entry() -> void:
	_code_input.visible = _mode == Mode.JOIN
	_rift_button.visible = _mode == Mode.HOST
	_stake_button.visible = _mode == Mode.HOST
	_pool_button.visible = _mode == Mode.HOST and _stake == Stake.POOL
	_set_lobby_controls_visible(false)
	_code_label.text = ""
	_refusal_label.text = ""
	_refresh_rift_button()
	_refresh_stake_button()
	_refresh_pool_button()
	_refresh_action_button()


func _set_lobby_controls_visible(in_lobby: bool) -> void:
	_cards_box.visible = in_lobby
	_tether_row.visible = in_lobby
	_ready_button.visible = in_lobby
	_start_button.visible = in_lobby and _is_host()
	if in_lobby:
		_rift_button.visible = false
		_stake_button.visible = false
		_pool_button.visible = false
		_code_input.visible = false
		_action_button.visible = false
		_wallet_button.visible = false
	else:
		_action_button.visible = true
		_wallet_button.visible = true


# ---------- Wallet and character --------------------------------------------------------

func _on_wallet_button_pressed() -> void:
	if _busy:
		return
	_busy = true
	_status_label.text = "Opening the wallet..."
	if not Wallet.is_connected_to_wallet():
		Wallet.connect_wallet()
		# `connected` callback will be fired by the wallet autoload once the browser accepts.
		_busy = false
		return
	var ok: bool = await Wallet.sign_in()
	_busy = false
	if not ok:
		_status_label.text = "Sign-in refused by the wallet."
		return
	await _refresh_character()
	_status_label.text = "Signed in."


func _on_wallet_connected(_public_key: String) -> void:
	_refresh_wallet_label()
	# Chain the sign-in so the session is ready before the room call; the autoload keeps it.
	var ok: bool = await Wallet.sign_in()
	if ok:
		await _refresh_character()
	_refresh_action_button()


func _on_character_changed(_asset: String) -> void:
	await _refresh_character()


func _refresh_character() -> void:
	if not Wallet.is_connected_to_wallet():
		_character = {}
	else:
		_character = await Wallet.living_character()
	_refresh_character_label()
	_refresh_action_button()


func _refresh_character_label() -> void:
	if _character.is_empty():
		_character_label.text = "No living character: roll one on the character screen."
		_character_label.modulate = Color(1.0, 0.55, 0.55)
		return
	var race_s := str(_character.get("race", "?"))
	var class_s := str(_character.get("class", "?"))
	var level := int(_character.get("level", 1))
	var cname := str(_character.get("name", "Delver"))
	_character_label.text = "%s · %s %s · lvl %d" % [cname, race_s.capitalize(), class_s.capitalize(), level]
	_character_label.modulate = Color(0.85, 0.95, 0.85)


func _refresh_wallet_label() -> void:
	if Characters.is_mock():
		# The server has no character routes (or no wallet is here): rooms need an on-chain character.
		_wallet_label.text = "OFFLINE MOCK (%s): online rooms need the chain's character routes." % Characters.mock_reason
		_wallet_label.modulate = UiKit.LANTERN
		_wallet_button.disabled = true
		_wallet_button.text = "No character routes on this server"
		return
	if not Wallet.is_available():
		_wallet_label.text = "Online needs a browser wallet (web build only)."
		_wallet_button.disabled = true
		_wallet_button.text = "No wallet on this build"
		return
	if not Wallet.is_connected_to_wallet():
		_wallet_label.text = "Wallet not connected."
		_wallet_button.disabled = false
		_wallet_button.text = "Connect wallet"
		return
	var key := Wallet.public_key
	_wallet_label.text = "Wallet %s...%s%s" % [key.substr(0, 4), key.substr(key.length() - 4, 4),
		"  (signed in)" if _is_signed_in() else ""]
	_wallet_button.disabled = _is_signed_in()
	_wallet_button.text = "Signed in" if _is_signed_in() else "Sign in"


func _is_signed_in() -> bool:
	return Wallet.get("session") != null and str(Wallet.get("session")) != ""


func _refresh_version_label() -> void:
	var sha := str(ProjectSettings.get_setting("application/config/version", ""))
	# A short SHA is seven hex characters; show whatever the build wrote, or "dev" when empty.
	_version_label.text = "build %s" % (sha if not sha.is_empty() else "dev")


# ---------- Rift / stake / pool pickers -------------------------------------------------

func _load_rifts() -> void:
	_rifts.clear()
	var table := Content.table("rifts")
	var keys := table.keys()
	keys.sort()
	for key: String in keys:
		var r: Dictionary = table[key]
		_rifts.append({"id": key, "number": int(r.get("number", 0)), "name": str(r.get("name", key))})


func _refresh_rift_button() -> void:
	if _rifts.is_empty():
		_rift_button.text = "Rift: training"
		return
	var r: Dictionary = _rifts[_rift_index]
	_rift_button.text = "Rift: %s" % str(r.get("name", "?"))


func _cycle_rift() -> void:
	if _rifts.is_empty():
		return
	_rift_index = (_rift_index + 1) % _rifts.size()
	_refresh_rift_button()


func _refresh_stake_button() -> void:
	_stake_button.text = "Mode: Practice" if _stake == Stake.PRACTICE else ("Mode: Descent" if _stake == Stake.DESCENT else "Mode: Pool")


func _cycle_stake() -> void:
	_stake = ((_stake + 1) % Stake.size()) as Stake
	_refresh_stake_button()
	_pool_button.visible = _stake == Stake.POOL
	if _stake == Stake.POOL and _pools.is_empty():
		await _reload_pools()
	_refresh_pool_button()
	_refresh_action_button()


func _reload_pools() -> void:
	_pools.clear()
	_pool_index = 0
	var res: Dictionary = await Api.get_json("/api/pools")
	if not bool(res.get("ok", false)):
		return
	var data: Variant = res.get("data")
	if data is Array:
		for p: Variant in data:
			if p is Dictionary:
				_pools.append(p as Dictionary)


func _refresh_pool_button() -> void:
	if _pools.is_empty():
		_pool_button.text = "No pools open"
		_pool_button.disabled = true
		return
	var p: Dictionary = _pools[_pool_index]
	_pool_button.disabled = false
	_pool_button.text = "Pool %s · band %s · %s" % [UiKit.num(p.get("id")), band_numeral(p.get("band")), sol(p.get("entryLamports"))]


## A band as the canon writes it (band I to V), from the JSON number (1.0 arrives for 1).
static func band_numeral(band: Variant) -> String:
	var numerals: Array[String] = ["I", "II", "III", "IV", "V"]
	var n := int(band) if band is float or band is int else 0
	return numerals[n - 1] if n >= 1 and n <= numerals.size() else UiKit.num(band)


## Lamports as SOL with no trailing zeros ("0.05 SOL"), or "?" when missing.
static func sol(lamports: Variant) -> String:
	if not (lamports is float or lamports is int):
		return "? SOL"
	var text := "%.9f" % (float(lamports) / 1_000_000_000.0)
	text = text.rstrip("0").rstrip(".")
	return text + " SOL"


func _cycle_pool() -> void:
	if _pools.is_empty():
		return
	_pool_index = (_pool_index + 1) % _pools.size()
	_refresh_pool_button()


func _refresh_action_button() -> void:
	var enabled := not Characters.is_mock() and Wallet.is_available() and Wallet.is_connected_to_wallet() and _is_signed_in() and not _character.is_empty() and not _busy
	if _mode == Mode.HOST:
		_action_button.text = "Create and stake" if _stake == Stake.POOL else "Create room"
		enabled = enabled and not _rifts.is_empty() and (_stake != Stake.POOL or not _pools.is_empty())
	else:
		_action_button.text = "Join room"
	_action_button.disabled = not enabled


# ---------- Room create / join ----------------------------------------------------------

func _on_action_pressed() -> void:
	if _busy:
		return
	_busy = true
	_refusal_label.text = ""
	_status_label.text = "Contacting server..."
	_refresh_action_button()
	if _mode == Mode.HOST:
		await _create_room()
	else:
		await _join_room()
	_busy = false
	_refresh_action_button()


func _create_room() -> void:
	var rift_number: int = int(_rifts[_rift_index].get("number", 0)) if not _rifts.is_empty() else 0
	var practice := _stake == Stake.PRACTICE
	if _stake == Stake.POOL:
		rift_number = int(_pools[_pool_index]["rift"])
	var body: Dictionary = {
		"rift": rift_number,
		"character": str(_character.get("asset", "")),
		"practice": practice,
	}
	var res := await _bearer_post("/api/rooms", body)
	if not _handle_response_or_refusal(res):
		return
	var data: Dictionary = res.get("data", {}) as Dictionary
	var code := str(data.get("code", ""))
	var token := str(data.get("token", ""))
	if code.is_empty() or token.is_empty():
		_status_label.text = "Server did not return a room."
		return
	_open_client(code, token)
	if _stake == Stake.POOL:
		_open_pool_view(str(_pools[_pool_index]["id"]))


func _open_pool_view(pool_id: String) -> void:
	if is_instance_valid(_pool_view):
		return
	var path: String = "res://scenes/pool/pool.tscn"
	if not ResourceLoader.exists(path):
		_status_label.text = "Pool service unavailable in this build."
		return
	var scene: PackedScene = load(path) as PackedScene
	_pool_view = scene.instantiate() as Control
	var code: String = _room_code if _client != null else ""
	_pool_view.set("room_code", code)
	_pool_view.set("entry_pool_id", pool_id)
	_pool_view.set("your_wallet", Wallet.public_key)
	_pool_view.connect("closed", _close_pool_view)
	_pool_view.connect("pool_entered", _on_pool_entered)
	_layer.hide()
	add_child(_pool_view)
	_pool_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _on_pool_entered(_pool_id: String, _signature: String) -> void:
	_close_pool_view()
	_status_label.text = "Stake confirmed."


func _close_pool_view() -> void:
	if is_instance_valid(_pool_view):
		_pool_view.queue_free()
		_pool_view = null
	_layer.show()


func _join_room() -> void:
	var code := _code_input.text.strip_edges().to_upper()
	if code.length() != 4:
		_status_label.text = "Room codes are four letters."
		return
	var res := await _bearer_post("/api/rooms/%s/join" % code, {
		"character": str(_character.get("asset", "")),
	})
	if not _handle_response_or_refusal(res):
		return
	var data: Dictionary = res.get("data", {}) as Dictionary
	var token := str(data.get("token", ""))
	if token.is_empty():
		_status_label.text = "Server did not return a token."
		return
	_open_client(code, token)


# ---------- LockstepClient hook-up ------------------------------------------------------

func _open_client(code: String, token: String) -> void:
	_room_code = code
	_token = token
	# A tab keeps the room from the lobby on (a reload re-enters it); a desktop build only once
	# its run starts, since closing a lobby's socket leaves the room (the relay drops the slot).
	if OS.has_feature("web"):
		remember_room(code, token)
	_client = LockstepClient.new()
	add_child(_client)
	_client.joined.connect(_on_joined)
	_client.lobby_changed.connect(_on_lobby_changed)
	_client.started.connect(_on_started, CONNECT_ONE_SHOT)
	_client.failed.connect(_on_failed)
	_client.run_closed.connect(_on_run_closed)
	# The `refused` signal arrives with net/T-038; connect only when the sister branch has
	# landed so the lobby works through the rollout.
	if _client.has_signal("refused"):
		_client.connect("refused", Callable(self, "_on_refused"))
	_client.open(code, token)
	_code_label.text = "Room " + code
	_status_label.text = "Opening relay..."
	_set_lobby_controls_visible(true)


func _on_joined(room_code: String, slot: int) -> void:
	_code_label.text = "Room %s · slot %d" % [room_code, slot]
	_status_label.text = "In lobby."


func _on_lobby_changed(players: Array[Dictionary], host: int) -> void:
	_host_slot = host
	_refusal_label.text = ""
	_redraw_cards(players)
	_start_button.visible = _is_host()
	_show_tether(players.size())


## The room's Tether: the relay's lobby frame carries `tether` (C4 M3), read from the client
## once it keeps it (net); until then the purchase this screen made is what it shows.
func _show_tether(members: int) -> void:
	var tethered := _tether_bought
	if _client != null and _client.get("tether") is bool:
		tethered = bool(_client.get("tether"))
	if members <= 1:
		_tether_label.text = "Solo: no Tether needed"
		_tether_button.visible = false
		return
	var share := 1500 / members
	_tether_label.text = "Tethered: the party starts together" if tethered else "Untethered: %s each to start together" % CityItems.shards(share)
	_tether_label.modulate = Color(0.61, 0.81, 0.35) if tethered else Color(1, 1, 1)
	_tether_button.visible = not tethered and _is_host()


func _buy_tether() -> void:
	_tether_button.disabled = true
	var res: Dictionary = await CityService.act("POST", "/api/rooms/%s/tether" % _room_code)
	if not is_inside_tree():
		return
	_tether_button.disabled = false
	if bool(res["ok"]):
		_tether_bought = true
		_refusal_label.text = ""
	else:
		var r: Dictionary = res["refusal"]
		_refusal_label.text = "Member %d is short by %s shards." % [int(r["slot"]) + 1, CityItems.shards(int(r.get("need", 0)))] 			if String(res["error"]) == "short" and r.has("slot") else CityService.words(res)
	if _client != null:
		_show_tether(_client.lobby.size())


func _redraw_cards(players: Array[Dictionary]) -> void:
	for child in _cards_box.get_children():
		child.queue_free()
	for p in players:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var slot_num := int(p.get("slot", -1))
		var is_me := _client != null and slot_num == _client.local_slot
		var is_host := slot_num == _host_slot
		var crown := "★" if is_host else "·"
		var head := Label.new()
		head.text = "%s %d" % [crown, slot_num]
		head.custom_minimum_size = Vector2(32, 0)
		row.add_child(head)
		var name_label := Label.new()
		var tag := " (me)" if is_me else ""
		name_label.text = "%s%s" % [str(p.get("name", "")), tag]
		name_label.custom_minimum_size = Vector2(110, 0)
		row.add_child(name_label)
		var detail := Label.new()
		detail.text = _character_text(p)
		detail.custom_minimum_size = Vector2(140, 0)
		row.add_child(detail)
		var ready_mark := Label.new()
		ready_mark.text = "READY" if p.get("ready") == true else "..."
		row.add_child(ready_mark)
		_cards_box.add_child(row)


func _character_text(p: Dictionary) -> String:
	# C4 (amended) gives race, class and level. The current foundation lobby row has only
	# `kit`, which is not a playable character: show it as a placeholder so the party sees
	# the slot, but it will never pass the start check without net/T-038 landed.
	if p.has("race") and p.has("class"):
		var level := int(p.get("level", 1))
		return "%s %s · lvl %d" % [str(p.get("race", "?")).capitalize(), str(p.get("class", "?")).capitalize(), level]
	return "[awaiting sheets]"


func _on_ready_toggled(pressed: bool) -> void:
	if _client != null:
		_client.set_ready(pressed)


func _on_started(_sim: Sim) -> void:
	_status_label.text = "Run started."
	remember_room(_room_code, _token)
	_resuming = false
	var driver := _client
	_client = null
	driver.get_parent().remove_child(driver)
	run_began.emit(driver)


func _on_failed(reason: String) -> void:
	forget_room()
	if _resuming:
		_resuming = false
		_status_label.text = "Room %s cannot be rejoined: its run is over, or its lobby was left." % _room_code
	else:
		_status_label.text = "Connection lost: " + reason
	_set_lobby_controls_visible(false)
	if _client != null:
		_client.queue_free()
		_client = null


func _on_refused(reason: String) -> void:
	_refusal = reason
	_refusal_label.text = "Refused: " + reason
	if reason == "gate":
		# C4 as amended: a Bell room starts only while its gate is open; the room stays a lobby.
		_refusal_label.text = "The gate is shut. This party descends at the next Bell, when its gate opens."
		Sound.ui("error")
	# The relay keeps the room a lobby on a refusal; let the player try again or leave.
	if _ready_button.button_pressed:
		_ready_button.set_pressed_no_signal(false)
		if _client != null:
			_client.set_ready(false)


func _on_run_closed(_run_id: String, _ticks: int, reason: String) -> void:
	_status_label.text = "Run closed: " + reason


func _on_back_pressed() -> void:
	forget_room()
	if _client != null:
		_client.close()
		_client = null
	exited.emit()


# ---------- HTTP with Bearer ------------------------------------------------------------

## Api.post_json does not take headers; the C5 room routes need `authorization: Bearer <session>`.
## This helper runs one request with the header attached, keeping the autoload untouched.
func _bearer_post(path: String, body: Dictionary) -> Dictionary:
	return await _bearer_request(HTTPClient.METHOD_POST, path, body)


func _bearer_request(method: HTTPClient.Method, path: String, body: Dictionary) -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var session := str(Wallet.get("session") if Wallet.get("session") != null else "")
	if not session.is_empty():
		headers.append("Authorization: Bearer " + session)
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var origin: String = Api.base_url
	if origin.is_empty() and OS.has_feature("web"):
		origin = str(JavaScriptBridge.eval("window.location.origin", true))
	var url: String = origin + path
	var err := http.request(url, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "data": null}
	var result: Array = await http.request_completed
	http.queue_free()
	var status: int = result[1]
	var raw: PackedByteArray = result[3]
	return {"ok": status >= 200 and status < 300, "status": status, "data": JSON.parse_string(raw.get_string_from_utf8())}


func _handle_response_or_refusal(response: Dictionary) -> bool:
	if bool(response.get("ok", false)):
		return true
	_status_label.text = _http_error(response)
	return false


func _http_error(response: Dictionary) -> String:
	var status := int(response.get("status", 0))
	var data: Variant = response.get("data")
	var message := ""
	if data is Dictionary:
		message = str((data as Dictionary).get("error", ""))
	match status:
		0: return "No connection to the server."
		401: return "Sign in with a wallet before opening a room."
		403: return "Wallet does not own that character: %s" % message
		404: return "That room does not exist."
		409: return "Refused: %s" % message
		_: return "Server said %d: %s" % [status, message]


func _is_host() -> bool:
	return _client != null and _client.is_host()
