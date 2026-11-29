class_name TitleScreen
extends Control
## The title: the logo, the wallet's character (or the word that there is none), the ways in,
## the controls card and the build stamp. Emits `chosen` with what the player picked.
## The first way in is Floor 1 offline: a practice Bell descent of the Lantern Caves (nothing is
## locked or written), alone or with a party of Baseline bots, as the class chosen beside it.
## With the playtest log on (--playtest) it says so and has the focus.

signal chosen(what: String)   ## floor1, floor1_bots, floor2, character, training, training_bots, city, bestiary, host, join

## The class a Floor 1 practice descent plays (a Baseline sheet of it), kept between title visits.
static var floor_class: String = "vanguard"

var _chip_face: TextureRect
var _chip_name: Label
var _chip_line: Label
var _training: Button
var _training_bots: Button
var _roll: Button = null   ## the showcase's "Roll a character", renamed once there is one


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.offset_bottom = -14
	add_child(centre)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	centre.add_child(page)
	var logo := UiKit.icon("ui/lobby_logo", 52)
	logo.custom_minimum_size = Vector2(199, 52)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.add_child(logo)
	var tag := UiKit.label("A HARDCORE CO-OP LABYRINTH. EVERY RUN IS RE-RUN AND CHECKED.", UiKit.ICE, true)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(tag)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	page.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	page.add_child(row)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(200, 0)
	col.add_theme_constant_override("separation", 5)
	row.add_child(col)
	if Characters.showcase:
		_showcase_menu(col)
		row.add_child(controls_card())
		return

	var chip := Button.new()
	chip.custom_minimum_size = Vector2(200, 30)
	chip.pressed.connect(func() -> void: chosen.emit("character"))
	col.add_child(chip)
	var chip_row := HBoxContainer.new()
	chip_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chip_row.offset_left = 4
	chip_row.offset_top = 3
	chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(chip_row)
	_chip_face = TextureRect.new()
	_chip_face.custom_minimum_size = Vector2(22, 22)
	_chip_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_row.add_child(_chip_face)
	var chip_text := VBoxContainer.new()
	chip_text.add_theme_constant_override("separation", 1)
	chip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_row.add_child(chip_text)
	_chip_name = UiKit.label("Your character", UiKit.WHITE)
	chip_text.add_child(_chip_name)
	_chip_line = UiKit.label("READING THE WALLET...", UiKit.ICE, true)
	chip_text.add_child(_chip_line)

	var floor_row := HBoxContainer.new()
	floor_row.add_theme_constant_override("separation", 4)
	col.add_child(floor_row)
	var floor1 := Button.new()
	floor1.text = "Floor 1: the Lantern Caves"
	floor1.tooltip_text = "A practice Bell descent, offline: find the portal before Noonfall. Nothing is written."
	floor1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor1.pressed.connect(func() -> void: chosen.emit("floor1"))
	floor_row.add_child(floor1)
	var cls := Button.new()
	cls.custom_minimum_size = Vector2(62, 0)
	cls.tooltip_text = "The class you play on Floor 1 (click for the next)"
	cls.text = _class_word(floor_class)
	cls.pressed.connect(func() -> void:
		var classes := CharacterScreen.playable_classes()
		var at := classes.find(floor_class)
		floor_class = classes[(at + 1) % classes.size()] if not classes.is_empty() else "vanguard"
		cls.text = _class_word(floor_class))
	floor_row.add_child(cls)
	_button(col, "Floor 1 with a party of bots", "floor1_bots")
	_training = _button(col, "Training yard", "training")
	_training_bots = _button(col, "Training yard, party of three", "training_bots")
	_button(col, "Dunmarrow, between Bells", "city")
	_button(col, "Host online room", "host")
	_button(col, "Join by room code", "join")
	var options := Button.new()
	options.text = "Sound, screen and controls"
	options.pressed.connect(func() -> void: OptionsPanel.open(self))
	col.add_child(options)
	floor1.grab_focus()

	row.add_child(controls_card())

	if PlaytestLog.is_on():
		var play := UiKit.label("PLAYTEST: THE LOG IS ON.  START WITH FLOOR 1.", UiKit.VENOM, true)
		play.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play.offset_top = -24
		play.offset_bottom = -16
		play.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(play)

	if Characters.is_mock():
		# The offline mock in plain sight: what is in use and why, at the top of the screen.
		var tag_box := VBoxContainer.new()
		tag_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		tag_box.offset_top = 4
		tag_box.add_theme_constant_override("separation", 0)
		tag_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tag_box)
		var mock_head := UiKit.label("OFFLINE MOCK", UiKit.LANTERN)
		mock_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_box.add_child(mock_head)
		var mock_line := UiKit.label(Characters.mock_reason.to_upper() + ": CHARACTERS ARE KEPT ON THIS MACHINE, NOT ON CHAIN", UiKit.LANTERN, true)
		mock_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_box.add_child(mock_line)

	var foot := UiKit.label(_footer(), UiKit.STEEL, true)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -14
	foot.offset_bottom = -6
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(foot)


## The judges' front door (Characters.showcase): every way in plays offline, in this order, with
## the class played beside the first; no online rooms, no build stamps.
func _showcase_menu(col: VBoxContainer) -> void:
	col.custom_minimum_size = Vector2(230, 0)
	var floor_row := HBoxContainer.new()
	floor_row.add_theme_constant_override("separation", 4)
	col.add_child(floor_row)
	var party := Button.new()
	party.text = "Play the Lantern Caves (with a party)"
	party.tooltip_text = "Floor 1 with a party of bot delvers: find the portal before Noonfall"
	party.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party.pressed.connect(func() -> void: chosen.emit("floor1_bots"))
	floor_row.add_child(party)
	var cls := Button.new()
	cls.custom_minimum_size = Vector2(62, 0)
	cls.tooltip_text = "The class you play (click for the next)"
	cls.text = _class_word(floor_class)
	cls.pressed.connect(func() -> void:
		var classes := CharacterScreen.playable_classes()
		var at := classes.find(floor_class)
		floor_class = classes[(at + 1) % classes.size()] if not classes.is_empty() else "vanguard"
		cls.text = _class_word(floor_class))
	floor_row.add_child(cls)
	_button(col, "Play solo", "floor1").tooltip_text = "Floor 1 alone, as the class beside the first way in"
	_roll = _button(col, "Roll a character", "character")
	_roll.tooltip_text = "Race and stats are rolled; you choose the class. One life: death is for ever"
	_button(col, "The False Sky (Floor 2)", "floor2").tooltip_text = "Floor 2 with a party of bot delvers"
	_button(col, "Dunmarrow, the city", "city").tooltip_text = "The city between Bells: stalls, the Assay House, the bank, the temple and the Guild"
	_button(col, "Bestiary", "bestiary").tooltip_text = "Every monster, boss and effect, animated"
	var options := Button.new()
	options.text = "Controls and sound"
	options.pressed.connect(func() -> void: OptionsPanel.open(self))
	col.add_child(options)
	var chain := UiKit.label("CHARACTERS, DEATHS AND VERIFIED RUNS LIVE ON SOLANA", UiKit.STEEL, true)
	chain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chain.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	chain.offset_top = -14
	chain.offset_bottom = -6
	add_child(chain)
	party.grab_focus()


## The controls card, written from InputCapture's bindings so it always shows the keys that
## play; the baked ui/end_controls_card (tools/art/ui.py) lists the same rows.
static func controls_card() -> Control:
	var card := UiKit.panel("ui/lobby_panel", 6)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	card.add_child(col)
	var head := UiKit.label("CONTROLS", UiKit.WHITE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	col.add_child(grid)
	for row in InputCapture.card_rows():
		grid.add_child(UiKit.label(row[0], UiKit.ICE, true))
		var keys := UiKit.label(row[1], UiKit.WHITE, true)
		keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(keys)
	return card


static func _class_word(id: String) -> String:
	return String(Content.class_def(id).get("name", id.capitalize()))


func _footer() -> String:
	var parts: PackedStringArray = []
	var version := String(ProjectSettings.get_setting("application/config/version", ""))
	if not version.is_empty():
		parts.append("BUILD " + version.substr(0, 10))
	parts.append("SIM V%d" % Sim.SIM_VERSION)
	parts.append("OFFLINE MOCK CHAIN" if Characters.is_mock() else "LIVE CHARACTER ROUTES")
	return "  /  ".join(parts)


func _button(parent: Control, text: String, what: String) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func() -> void: chosen.emit(what))
	parent.add_child(b)
	return b


## Reads the wallet's newest character for the chip and the training yard's labels.
func refresh() -> void:
	if _roll != null:
		_refresh_roll()
		return
	if not Characters.is_connected_to_wallet() and not Characters.is_mock():
		_chip_name.text = "Your character"
		_chip_line.text = "CONNECT A WALLET TO ROLL ONE"
		_training.text = "Training yard (Baseline Vanguard)"
		_training_bots.text = "Training yard, three Baselines"
		return
	var view: Dictionary = await Characters.latest_character()
	if not is_inside_tree():
		return
	var state := String(view.get("state", ""))
	if view.is_empty():
		_chip_name.text = "No character"
		_chip_line.text = "ROLL ONE ON THE CHARACTER SCREEN"
		_chip_face.texture = null
	elif state == "rolled" or state == "dealt":
		_chip_name.text = "Unrevealed delver" if state == "rolled" else String(Content.race(String(view["race"])).get("name", "")) + ", no class yet"
		_chip_line.text = "WAITING FOR THE REVEAL" if state == "rolled" else "CHOOSE ITS CLASS"
	else:
		var race := String(view.get("race", ""))
		var cls := String(view.get("class", ""))
		_chip_face.texture = UiKit.face(race, cls, int(view.get("look", 0)), state == "dead")
		_chip_name.text = String(view.get("name", ""))
		var words := "%s %s  /  LEVEL %d" % [String(Content.race(race).get("name", race)).to_upper(),
				String(Content.class_def(cls).get("name", cls)).to_upper(), int(view.get("level", 1))]
		match state:
			"dead": words = "FALLEN  /  READ THE EPITAPH"
			"descent": words += "  /  IN THE HOLLOW"
		_chip_line.text = words
		_chip_line.add_theme_color_override("font_color", UiKit.SIGNAL if state == "dead" else UiKit.ICE)
	var own := state == "alive" and view.get("sheet") is Dictionary
	_training.text = "Training yard with %s" % String(view.get("name", "")) if own else "Training yard (Baseline Vanguard)"
	_training_bots.text = "Training yard with bots" if own else "Training yard, three Baselines"


## The showcase's character way in: "Roll a character" until there is one, then its name.
func _refresh_roll() -> void:
	var view: Dictionary = await Characters.latest_character()
	if not is_inside_tree():
		return
	var state := String(view.get("state", ""))
	var who := String(view.get("name", ""))
	if view.is_empty() or who.is_empty():
		_roll.text = "Roll a character" if state != "rolled" and state != "dealt" else "Your character: choose its class"
	elif state == "dead":
		_roll.text = "%s has fallen: the epitaph" % who
	else:
		_roll.text = "Your character: %s" % who
