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
enum Kind { BELL, SOLO, RIFT }

const KIND_WORDS: Array[String] = ["Bell party", "Solo descent", "Rift room"]
const KIND_TIPS: Array[String] = [
	"A party post for the next Bell: up to five delvers, started together when the gate opens",
	"Descend the Bell alone: nobody joins and it is not on the board",
	"A room for one rift: practice, a sealed descent or a pool",
]
## What the writ route's refusals mean (C15 M4).
const WRIT_WORDS := {
	"not_awake": "That lord does not wake on this room's Bell.",
	"tether": "Buy the Tether first: an untethered party of two or more cannot file a writ.",
	"started": "The run has started: writs are filed before the gate.",
	"filed": "This room already holds that writ.",
	"not_owner": "Only the room's leader files a writ.",
	"unknown": "The Guild posts no such lord.",
}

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
var _code_row: HBoxContainer
var _copy_button: Button
var _code_hint: Label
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
var _face: TextureRect
var _kind_row: HBoxContainer
var _kind_buttons: Array[Button] = []
var _join_button: Button
var _board_box: VBoxContainer
var _room_line: Label
var _lords_box: VBoxContainer
## The way down this lobby makes rooms for: a party post for the Bell (C4 M2), a solo descent of
## the Bell, or a rift room (practice, a descent or a pool). A rift room by default (T-191): it
## starts when its leader says so, where a Bell post waits for the gate (up to half an hour), so a
## first party on the hosted server is not left wondering why nothing happens.
var _kind: Kind = Kind.RIFT
## GET /api/rooms/:code (C5): the room's Bell, its Tether and its writs (C4 M4), read again on
## every lobby frame, since the relay client keeps only the players.
var _room_view: Dictionary = {}
## GET /api/lords (C15 M4): the Guild's posted schedule.
var _lords: Array = []
var _board_bell: int = -1
var _filing: bool = false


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
	if _mode == Mode.JOIN:
		# "Join by room code" from the title: the cursor waits in the code box.
		_code_input.grab_focus()
	_refresh_wallet_label()
	_refresh_version_label()
	_load_lords()
	if _is_signed_in():
		await _refresh_character()
	elif Wallet.is_connected_to_wallet() and not Characters.is_mock():
		# A guest who connected on the character screen has no session yet: sign in here rather
		# than leave a first-time player to find the Sign in button (T-191). A guest signs with no
		# prompt; a browser wallet asks once, as the button would.
		await _on_wallet_button_pressed()


# ---------- UI construction -------------------------------------------------------------

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = UiKit.INK
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var panel := UiKit.panel("ui/lobby_panel", 10)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 12
	panel.offset_top = 8
	panel.offset_right = -12
	panel.offset_bottom = -8
	_layer.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 5)
	panel.add_child(page)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	page.add_child(head)
	head.add_child(UiKit.label("THE PARTY BOARD", UiKit.LANTERN, false, 2))
	_version_label = UiKit.label("", UiKit.STEEL, true)
	_version_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_version_label.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(_version_label)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 4)
	scroll.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(236, 0)
	right.add_theme_constant_override("separation", 5)
	body.add_child(right)

	# ---- you: the character this wallet brings (C4 rows carry race, class and level)
	var me := PanelContainer.new()
	me.theme_type_variation = "Row"
	left.add_child(me)
	var me_row := HBoxContainer.new()
	me_row.add_theme_constant_override("separation", 6)
	me.add_child(me_row)
	_face = TextureRect.new()
	_face.custom_minimum_size = Vector2(22, 22)
	_face.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	me_row.add_child(_face)
	var me_col := VBoxContainer.new()
	me_col.add_theme_constant_override("separation", 1)
	me_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	me_row.add_child(me_col)
	_character_label = UiKit.label("", UiKit.WHITE)
	me_col.add_child(_character_label)
	_wallet_label = UiKit.label("", UiKit.ICE, true)
	me_col.add_child(_wallet_label)
	_wallet_button = Button.new()
	_wallet_button.text = "Sign in with wallet"
	_wallet_button.pressed.connect(_on_wallet_button_pressed)
	_wallet_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	me_row.add_child(_wallet_button)

	# ---- the way down: a party post for the Bell, a solo descent, or a rift room
	_kind_row = HBoxContainer.new()
	_kind_row.add_theme_constant_override("separation", 2)
	left.add_child(_kind_row)
	for k in KIND_WORDS.size():
		var b := Button.new()
		b.text = KIND_WORDS[k]
		b.toggle_mode = true
		b.tooltip_text = KIND_TIPS[k]
		b.pressed.connect(_set_kind.bind(k))
		_kind_row.add_child(b)
		_kind_buttons.append(b)
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 2)
	left.add_child(pick)
	_rift_button = Button.new()
	_rift_button.pressed.connect(_cycle_rift)
	pick.add_child(_rift_button)
	_stake_button = Button.new()
	_stake_button.pressed.connect(_cycle_stake)
	pick.add_child(_stake_button)
	_pool_button = Button.new()
	_pool_button.pressed.connect(_cycle_pool)
	pick.add_child(_pool_button)
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 4)
	left.add_child(act)
	_action_button = Button.new()
	_action_button.pressed.connect(func() -> void:
		_mode = Mode.HOST
		_on_action_pressed())
	act.add_child(_action_button)
	_code_input = LineEdit.new()
	_code_input.placeholder_text = "ROOM CODE"
	_code_input.max_length = 4
	_code_input.custom_minimum_size = Vector2(70, 0)
	# Typing the four letters and pressing Enter joins, as the button does.
	_code_input.text_submitted.connect(func(_text: String) -> void:
		if not _join_button.disabled:
			_mode = Mode.JOIN
			_on_action_pressed())
	act.add_child(_code_input)
	_join_button = Button.new()
	_join_button.text = "Join by room code"
	_join_button.pressed.connect(func() -> void:
		_mode = Mode.JOIN
		_on_action_pressed())
	act.add_child(_join_button)

	# ---- the open posts for the Bell (C5 GET /api/bells/:id/parties)
	_board_box = VBoxContainer.new()
	_board_box.add_theme_constant_override("separation", 2)
	left.add_child(_board_box)

	# ---- the room: its code, the members' cards, the Tether, ready and start
	# The code is read out across a table and typed on another machine (T-191): large, with a copy
	# button and a line that says what to do with it.
	_code_row = HBoxContainer.new()
	_code_row.add_theme_constant_override("separation", 8)
	left.add_child(_code_row)
	_code_label = UiKit.label("", UiKit.LANTERN, false, 3)
	_code_row.add_child(_code_label)
	_copy_button = Button.new()
	_copy_button.text = "Copy code"
	_copy_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_copy_button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_room_code)
		_status_label.text = "Room code %s copied." % _room_code)
	_code_row.add_child(_copy_button)
	_code_hint = UiKit.label("", UiKit.ICE, true)
	_code_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_code_hint)
	_room_line = UiKit.label("", UiKit.ICE, true)
	_room_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_room_line)
	_cards_box = VBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 2)
	left.add_child(_cards_box)
	# The Tether (C4 M3, C15, T-105): bought by the leader at the Guild desk, 1,500 for the party.
	_tether_row = HBoxContainer.new()
	_tether_row.add_theme_constant_override("separation", 6)
	left.add_child(_tether_row)
	_tether_row.add_child(UiKit.icon("icons/scroll_tether", 16))
	_tether_label = UiKit.label("", UiKit.RIME, true)
	_tether_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tether_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tether_row.add_child(_tether_label)
	_tether_button = Button.new()
	_tether_button.text = "Buy the Tether (1,500)"
	_tether_button.pressed.connect(_buy_tether)
	_tether_row.add_child(_tether_button)
	var go := HBoxContainer.new()
	go.add_theme_constant_override("separation", 4)
	left.add_child(go)
	_ready_button = Button.new()
	_ready_button.text = "Ready"
	_ready_button.toggle_mode = true
	_ready_button.toggled.connect(_on_ready_toggled)
	go.add_child(_ready_button)
	_start_button = Button.new()
	_start_button.text = "Start the run (leader)"
	_start_button.pressed.connect(func() -> void:
		if _client != null:
			_client.start_run())
	go.add_child(_start_button)

	# ---- the right: the Bell, the floor lords and their writs, what the server said
	_bell_panel = BellPanel.new()
	right.add_child(_bell_panel)
	var lords := PanelContainer.new()
	lords.theme_type_variation = "Inset"
	right.add_child(lords)
	_lords_box = VBoxContainer.new()
	_lords_box.add_theme_constant_override("separation", 2)
	lords.add_child(_lords_box)
	_refusal_label = UiKit.label("", UiKit.SIGNAL, true)
	right.add_child(_refusal_label)
	_status_label = UiKit.label("", UiKit.ICE, true)
	right.add_child(_status_label)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spacer)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 4)
	right.add_child(foot)
	_pool_view_button = Button.new()
	_pool_view_button.text = "Pools and standings"
	_pool_view_button.pressed.connect(_open_pool_view.bind(""))
	foot.add_child(_pool_view_button)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(_on_back_pressed)
	foot.add_child(back)
	# Messages wrap inside their column instead of widening it past the screen.
	for l: Label in [_wallet_label, _character_label, _refusal_label, _status_label]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l: Label in [_refusal_label, _status_label]:
		l.custom_minimum_size.x = 230


func _show_entry() -> void:
	_set_lobby_controls_visible(false)
	_code_label.text = ""
	_code_hint.text = ""
	_room_line.text = ""
	_refusal_label.text = ""
	_set_kind(_kind)


## The way down (Bell party, solo descent or rift room): its pickers and its action.
func _set_kind(k: int) -> void:
	_kind = k as Kind
	for i in _kind_buttons.size():
		_kind_buttons[i].set_pressed_no_signal(i == k)
	var in_room := _client != null
	_rift_button.visible = not in_room and _kind == Kind.RIFT
	_stake_button.visible = not in_room and _kind == Kind.RIFT
	_pool_button.visible = not in_room and _kind == Kind.RIFT and _stake == Stake.POOL
	_refresh_rift_button()
	_refresh_stake_button()
	_refresh_pool_button()
	_refresh_action_button()
	_load_board()


func _set_lobby_controls_visible(in_lobby: bool) -> void:
	_cards_box.visible = in_lobby
	_code_row.visible = in_lobby
	_code_hint.visible = in_lobby
	_tether_row.visible = in_lobby
	_ready_button.visible = in_lobby
	_start_button.visible = in_lobby and _is_host() and not _bell_room()
	_kind_row.visible = not in_lobby
	_action_button.visible = not in_lobby
	_code_input.visible = not in_lobby
	_join_button.visible = not in_lobby
	_board_box.visible = not in_lobby
	_wallet_button.visible = not in_lobby
	if in_lobby:
		_rift_button.visible = false
		_stake_button.visible = false
		_pool_button.visible = false


## True for a party post or a solo descent of a Bell (C4 `bell`), false for a rift room.
func _bell_room() -> bool:
	if _client != null and _client.room_bell >= 0:
		return true
	return _room_view.get("bell") is float or _room_view.get("bell") is int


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
	_refresh_wallet_label()
	_refresh_action_button()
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
		_character_label.text = "NO LIVING CHARACTER: ROLL ONE ON THE CHARACTER SCREEN."
		_character_label.add_theme_color_override("font_color", UiKit.SIGNAL)
		_face.texture = null
		return
	var race_s := str(_character.get("race", "?"))
	var class_s := str(_character.get("class", "?"))
	var level := int(_character.get("level", 1))
	var cname := str(_character.get("name", "Delver"))
	_character_label.text = "%s  /  %s %s  /  LV %d" % [cname.to_upper(), String(Content.race(race_s).get("name", race_s.capitalize())).to_upper(),
			String(Content.class_def(class_s).get("name", class_s.capitalize())).to_upper(), level]
	_character_label.add_theme_color_override("font_color", UiKit.WHITE)
	_face.texture = UiKit.face(race_s, class_s, int(_character.get("look", 0)))


func _refresh_wallet_label() -> void:
	if Characters.is_mock():
		# The server has no character routes (or no wallet is here): rooms need an on-chain character.
		_wallet_label.text = "OFFLINE MOCK (%s): online rooms need the chain's character routes." % Characters.mock_reason
		_wallet_label.add_theme_color_override("font_color", UiKit.LANTERN)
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
	# In rift-number order (the id breaks a tie), so the first offered is the Training Yard (0),
	# not whichever id sorts first by its letters (T-191).
	_rifts.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return int(x["number"]) < int(y["number"]) or (int(x["number"]) == int(y["number"]) and String(x["id"]) < String(y["id"])))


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
	var enabled := not Characters.is_mock() and Wallet.is_connected_to_wallet() and _is_signed_in() and not _character.is_empty() and not _busy
	match _kind:
		Kind.BELL:
			_action_button.text = "Post a party for the Bell"
		Kind.SOLO:
			_action_button.text = "Descend alone at the Bell"
		_:
			_action_button.text = "Create and stake" if _stake == Stake.POOL else "Create the room"
			enabled = enabled and not _rifts.is_empty() and (_stake != Stake.POOL or not _pools.is_empty())
	_action_button.disabled = not enabled
	_join_button.disabled = not (not Characters.is_mock() and Wallet.is_connected_to_wallet() and _is_signed_in() and not _character.is_empty() and not _busy)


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
	if _kind != Kind.RIFT:
		# C4 M2: a party post for the open Bell or the next; solo descends alone (C5 M2).
		body = {"bell": _bell_panel.next_bell(), "character": str(_character.get("asset", "")), "solo": _kind == Kind.SOLO}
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
	if _kind == Kind.RIFT and _stake == Stake.POOL:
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


func _join_room(given: String = "") -> void:
	var code := given if not given.is_empty() else _code_input.text.strip_edges().to_upper()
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
	_code_label.text = "ROOM " + code
	_refresh_code_hint()
	_status_label.text = "Opening the relay..."
	_set_lobby_controls_visible(true)
	_set_kind(_kind)


## One line under the code: what the leader does with it, or what a member waits for (T-191).
func _refresh_code_hint() -> void:
	if _client == null:
		_code_hint.text = ""
	elif _bell_room():
		_code_hint.text = "Your party joins with this code: they choose Join by room code and type it."
	elif _is_host():
		_code_hint.text = "Read this code to your party: they choose Join by room code and type it."
	else:
		_code_hint.text = "You are in. Press Ready; the leader (★) starts the run."


func _on_joined(room_code: String, slot: int) -> void:
	_code_label.text = "ROOM %s" % room_code
	_status_label.text = "In the room as member %d." % (slot + 1)


func _on_lobby_changed(players: Array[Dictionary], host: int) -> void:
	_host_slot = host
	_refusal_label.text = ""
	_redraw_cards(players)
	_start_button.visible = _is_host() and not _bell_room()
	_refresh_code_hint()
	_show_tether(players.size())
	_load_room_view()


## The room's Tether: the relay's lobby frame carries `tether` (C4 M3), read from the client
## once it keeps it (net); until then the purchase this screen made is what it shows.
func _show_tether(members: int) -> void:
	var tethered := _tether_bought or CityService.truthy(_room_view.get("tether"))
	if _client != null and _client.get("tether") is bool:
		tethered = tethered or bool(_client.get("tether"))
	if members <= 1:
		_tether_label.text = "SOLO: ALWAYS TETHERED, NO TETHER TO BUY"
		_tether_label.add_theme_color_override("font_color", UiKit.ICE)
		_tether_button.visible = false
		return
	var share := 1500 / members
	_tether_label.text = "TETHERED: THE PARTY STARTS TOGETHER" if tethered else "UNTETHERED: %s EACH TO START TOGETHER" % CityItems.shards(share)
	_tether_label.add_theme_color_override("font_color", UiKit.VENOM if tethered else UiKit.RIME)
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
		_cards_box.add_child(member_card(p, _client != null and int(p.get("slot", -1)) == _client.local_slot, int(p.get("slot", -1)) == _host_slot))
	var waiting := players.filter(func(p: Dictionary) -> bool: return p.get("ready") != true).size()
	if _bell_room():
		_room_line.text = "THE GATE STARTS THIS PARTY WHEN IT OPENS, IF EVERY MEMBER IS CONNECTED AND READY." + ("  %d NOT READY." % waiting if waiting > 0 else "  ALL READY.")
	else:
		_room_line.text = ("EVERYONE PRESSES READY, THEN THE LEADER (★) PRESSES START." + ("  %d NOT READY." % waiting if waiting > 0 else "  ALL READY."))
	# The relay ignores a start while anyone connected is not ready (C4), so the button says so
	# rather than doing nothing when pressed (T-191).
	_start_button.disabled = waiting > 0
	_start_button.text = "Start the run" if waiting == 0 else "Start (waiting for %d to be ready)" % waiting


## One member's card (C4 lobby rows: slot, name, race, class, level, look, ready): the face, the
## name with its slot colour, what it is, and whether it is ready.
static func member_card(p: Dictionary, is_me: bool, is_leader: bool) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = "Row"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var slot := int(p.get("slot", 0))
	var swatch := ColorRect.new()
	swatch.color = UiKit.SLOT_COLOURS[posmod(slot, UiKit.SLOT_COLOURS.size())]
	swatch.custom_minimum_size = Vector2(3, 20)
	row.add_child(swatch)
	var face := TextureRect.new()
	face.texture = UiKit.face(String(p.get("race", "human")), String(p.get("class", "vanguard")), int(p.get("look", 0)))
	face.custom_minimum_size = Vector2(20, 20)
	face.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(face)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var who := str(p.get("name", "")) if not str(p.get("name", "")).is_empty() else "Member %d" % (slot + 1)
	col.add_child(UiKit.label(who.to_upper() + ("  (YOU)" if is_me else "") + ("  ★ LEADER" if is_leader else ""), UiKit.WHITE if is_me else UiKit.RIME))
	var what := "AWAITING THE CHARACTER"
	if p.has("race") and p.has("class"):
		what = "%s %s  /  LV %d" % [String(Content.race(String(p["race"])).get("name", String(p["race"]))).to_upper(),
				String(Content.class_def(String(p["class"])).get("name", String(p["class"]))).to_upper(), int(p.get("level", 1))]
	col.add_child(UiKit.label(what, UiKit.STEEL, true))
	var ready: bool = p.get("ready") == true
	var mark := UiKit.label("READY" if ready else "WAITING", UiKit.VENOM if ready else UiKit.STEEL, true)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	return card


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
	var words := _http_error(response)
	_status_label.text = words
	if int(response.get("status", 0)) in [403, 409]:
		# A refusal at the door (C5: another wallet's, dead, locked, out of band, the Tithe) in red.
		_refusal_label.text = words
		Sound.ui("error")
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
		409: return "Refused: %s" % String(ROOM_WORDS.get(message, message))
		_: return "Server said %d: %s" % [status, message]


## The room routes' 409 codes that are not already words (C5).
const ROOM_WORDS := {
	"tithe": "an unpaid Tithe bars this character from rooms until it is paid at the Tithe office",
	"gate": "that Bell cannot be posted for: only the open Bell or the next",
}


func _is_host() -> bool:
	return _client != null and _client.is_host()


# ---------- The party board (C5 M2 GET /api/bells/:id/parties) ----------------------------

## The open posts for the Bell this lobby posts for, oldest first, each with its Join.
func _load_board() -> void:
	if _board_box == null:
		return
	for c in _board_box.get_children():
		c.queue_free()
	if _kind != Kind.BELL or _client != null:
		return
	var bell := _bell_panel.next_bell() if _bell_panel != null else 0
	_board_bell = bell
	_board_box.add_child(UiKit.label("OPEN PARTIES FOR THE BELL OF %s" % BellClock.utc_hm(float(bell * BellClock.PERIOD_S)), UiKit.STEEL, true))
	var res: Dictionary = await Api.get_json("/api/bells/%d/parties" % bell, 3.0)
	if not is_inside_tree() or _board_bell != bell or _kind != Kind.BELL or _client != null:
		return
	var rows: Array = res.get("data", []) if bool(res.get("ok", false)) and res.get("data") is Array else []
	if not bool(res.get("ok", false)):
		_board_box.add_child(UiKit.label("THE BOARD CANNOT BE READ: NO SERVER.", UiKit.STEEL, true))
		return
	if rows.is_empty():
		_board_box.add_child(UiKit.label("NONE YET: POST ONE, OR JOIN A FRIEND'S ROOM BY ITS CODE.", UiKit.ICE, true))
	for r: Variant in rows:
		if r is Dictionary:
			_board_box.add_child(_post_row(r as Dictionary))


func _post_row(r: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = "Row"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var words := UiKit.label("%s  /  LV %d  /  %d OF 5%s" % [String(r.get("leader", "?")).to_upper(), int(r.get("level", 1)), int(r.get("players", 1)),
			"  /  READY" if CityService.truthy(r.get("ready")) else ""], UiKit.RIME, true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var code := String(r.get("code", ""))
	row.add_child(UiKit.label(code, UiKit.LANTERN, true))
	var join := Button.new()
	join.text = "Join"
	join.disabled = _character.is_empty() or int(r.get("players", 1)) >= 5
	join.pressed.connect(func() -> void:
		if _busy:
			return
		_busy = true
		_mode = Mode.JOIN
		_refusal_label.text = ""
		_status_label.text = "Joining %s..." % code
		await _join_room(code)
		_busy = false
		_refresh_action_button())
	row.add_child(join)
	return card


# ---------- The room's view: its Tether and its writs (C5, C4 M4) ------------------------

func _load_room_view() -> void:
	if _room_code.is_empty():
		return
	var res: Dictionary = await Api.get_json("/api/rooms/" + _room_code, 3.0)
	if not is_inside_tree():
		return
	if bool(res.get("ok", false)) and res.get("data") is Dictionary:
		_room_view = res["data"]
		if _client != null:
			_show_tether(_client.lobby.size())
			_start_button.visible = _is_host() and not _bell_room()
		_show_lords()


# ---------- The floor lords and their writs (C15 M4, T-136) -------------------------------

## GET /api/lords: the Guild's posted schedule, then drawn.
func _load_lords() -> void:
	var res: Dictionary = await Api.get_json("/api/lords", 3.0)
	if not is_inside_tree():
		return
	if bool(res.get("ok", false)) and res.get("data") is Array:
		_lords = res["data"]
	else:
		_lords = schedule_from_content(CityItems.bell_now())
	_show_lords()


## The schedule as lords.json gives it (no server): awake in Bell b when b mod interval = phase.
static func schedule_from_content(bell: int) -> Array:
	var out: Array = []
	var table := Content.table("lords")
	for id: String in table:
		var l: Variant = table[id]
		if not l is Dictionary:
			continue
		var d: Dictionary = l
		var interval := maxi(1, int(d.get("interval", 1)))
		var next: Array = []
		var b := bell
		while next.size() < 3:
			if posmod(b, interval) == int(d.get("phase", 0)):
				next.append(b)
			b += 1
		out.append({"lord": id, "name": String(d.get("name", id)), "floor": int(d.get("floor", 1)), "grade": int(d.get("grade", 9)),
			"interval": interval, "phase": int(d.get("phase", 0)), "awake": posmod(bell, interval) == int(d.get("phase", 0)),
			"asleep": false, "next": next, "writ": int(d.get("writ", 0)), "source": "content"})
	return out


## True when the lord wakes on Bell b (C15 M4).
static func wakes(row: Dictionary, bell: int) -> bool:
	return posmod(bell, maxi(1, int(row.get("interval", 1)))) == int(row.get("phase", 0))


func _show_lords() -> void:
	if _lords_box == null:
		return
	for c in _lords_box.get_children():
		c.queue_free()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	_lords_box.add_child(head)
	head.add_child(UiKit.icon("icons/writ", 16))
	head.add_child(UiKit.label("THE FLOOR LORDS AND THEIR WRITS", UiKit.WHITE, true))
	var room_bell := -1
	if _room_view.get("bell") is float or _room_view.get("bell") is int:
		room_bell = int(_room_view["bell"])
	elif _client != null and _client.room_bell >= 0:
		room_bell = _client.room_bell
	var bell := room_bell if room_bell >= 0 else (_bell_panel.next_bell() if _bell_panel != null else CityItems.bell_now())
	var filed: Array = _room_view.get("writs", []) if _room_view.get("writs") is Array else []
	var members := maxi(1, _client.lobby.size() if _client != null else 1)
	if _lords.is_empty():
		_lords_box.add_child(UiKit.label("THE GUILD POSTS NO LORD YET.", UiKit.STEEL, true))
	for r: Variant in _lords:
		if r is Dictionary:
			_lords_box.add_child(_lord_row(r as Dictionary, bell, room_bell >= 0, filed.has(String((r as Dictionary).get("lord", ""))), members))
	var why := "A WRIT LETS A TETHERED PARTY KEEP WHAT A LORD DROPS; WITHOUT ONE THE GUILD SEIZES IT AT THE GATE."
	if room_bell < 0 and _client != null:
		why = "A RIFT ROOM MEETS NO LORD: WRITS ARE FOR BELL PARTIES."
	var l := UiKit.label(why, UiKit.STEEL, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 220
	_lords_box.add_child(l)


func _lord_row(r: Dictionary, bell: int, in_bell_room: bool, filed: bool, members: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var id := String(r.get("lord", ""))
	row.add_child(UiKit.icon("icons/" + id, 16))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var price := int(r.get("writ", 0))
	col.add_child(UiKit.label("%s  /  FLOOR %d  /  WRIT %s" % [String(r.get("name", id)).to_upper(), int(r.get("floor", 1)), CityItems.shards(price)], UiKit.RIME, true))
	var awake := wakes(r, bell) and not (bool(r.get("asleep", false)) and bell == CityItems.bell_now())
	if awake:
		if filed:
			col.add_child(UiKit.label("WRIT FILED: THIS PARTY KEEPS ITS TROPHIES", UiKit.VENOM, true))
		else:
			var share := price / members
			var when := "WAKES ON THIS BELL" if in_bell_room else "WAKES AT THE BELL OF %s" % BellClock.utc_hm(float(bell * BellClock.PERIOD_S))
			col.add_child(UiKit.label(when + ("  /  %s EACH" % CityItems.shards(share) if in_bell_room and members > 1 else ""), UiKit.LANTERN, true))
			if in_bell_room and _is_host():
				var file := Button.new()
				file.text = "File"
				file.tooltip_text = "File the writ for this room's Bell: %s, split between the members, never refunded" % CityItems.shards(price)
				file.disabled = _filing
				file.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				file.pressed.connect(_file_writ.bind(id))
				row.add_child(file)
			elif in_bell_room:
				col.add_child(UiKit.label("THE LEADER FILES THE WRIT", UiKit.STEEL, true))
	else:
		var next: Array = r.get("next", [])
		var at := -1
		for b: Variant in next:
			if int(b) > bell or (int(b) == bell and not awake):
				at = int(b)
				break
		col.add_child(UiKit.label("SLEEPS. WAKES AT THE BELL OF %s" % BellClock.utc_hm(float(at * BellClock.PERIOD_S)) if at > 0 else "SLEEPS", UiKit.STEEL, true))
	return row


## POST /api/rooms/:code/writ {lord}, the leader's session (C15 M4).
func _file_writ(lord: String) -> void:
	if _filing or _room_code.is_empty():
		return
	_filing = true
	_show_lords()
	_refusal_label.text = ""
	_status_label.text = "Filing the writ..."
	var res: Dictionary = await CityService.act("POST", "/api/rooms/%s/writ" % _room_code, {"lord": lord})
	_filing = false
	if not is_inside_tree():
		return
	if bool(res.get("ok", false)):
		_status_label.text = "Writ filed: the party keeps what %s drops." % String((Content.table("lords").get(lord, {}) as Dictionary).get("name", lord))
		Sound.ui("confirm")
	else:
		_refusal_label.text = writ_words(res)
		_status_label.text = ""
		Sound.ui("error")
	await _load_room_view()


static func writ_words(res: Dictionary) -> String:
	var code := String(res.get("error", ""))
	var r: Dictionary = res.get("refusal", {}) if res.get("refusal") is Dictionary else {}
	if code == "short" and r.has("slot"):
		return "Member %d is short by %s shards for the writ." % [int(r["slot"]) + 1, CityItems.shards(CityService.shortfall(r))]
	if code == "not_awake" and r.get("next") is Array and not (r["next"] as Array).is_empty():
		return "That lord sleeps on this Bell. It wakes at the Bell of %s." % BellClock.utc_hm(float(int((r["next"] as Array)[0]) * BellClock.PERIOD_S))
	return String(WRIT_WORDS.get(code, CityService.words(res)))
