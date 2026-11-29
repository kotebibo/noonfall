class_name CharacterScreen
extends Control
## The character screen (T-042 to T-045, Plan K3): one screen whose state follows the C5
## character view. No wallet: connect. No living character: ROLL. Rolled: "waiting for slot N"
## until the deal. Dealt: the reveal (race, then Body, Mind and Spirit filling, the slot), then
## the class, the name and the look, confirmed because it is for life. Alive: the sheet, with
## + buttons while training is unspent, each race ceiling shown, one transaction. In a descent:
## "in the Hollow" with no buttons. Dead: the epitaph, whose only button is ROLL AGAIN.
## It calls only the Characters autoload, which is the C10 Wallet surface (or its OFFLINE MOCK).

signal closed()
signal play_requested()
## The party board from the sheet (T-191): `join` opens it with the cursor in the code box.
signal online_requested(join: bool)

const COMPACT_ABOVE := 3          # more classes than this: compact cards, the picked one's text below
const GROUP_NAMES := {"body": "BODY", "mind": "MIND", "spirit": "SPIRIT"}
const ROW_H := 9

var _view: Dictionary = {}
var _busy: bool = false
var _left: VBoxContainer
var _right: VBoxContainer
var _footer: Label
var _wallet_text: Label
var _mock_tag: Label
var _back: Button
var _anims: Array[Dictionary] = []
var _debug_done: bool = false

# class, name and look
var _pick_class: String = "vanguard"
var _pick_look: int = 0
var _name_edit: LineEdit
var _big_portrait: TextureRect
var _class_cards: Dictionary = {}
var _look_buttons: Array[Button] = []
var _confirm: Button

# the sheet and training
var _spend: Dictionary = {}
var _rows: Dictionary = {}          # code -> {"value": Label, "bar": StatBar, "plus": Button}
var _derived: Label
var _train_line: Label
var _pending_line: Label
var _train_button: Button
var _clear_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_frame()
	Characters.character_changed.connect(func(_asset: String) -> void:
		if not _busy and is_inside_tree():
			_reload())
	_reload()


func _process(delta: float) -> void:
	for a in _anims:
		if not is_instance_valid(a["rect"]):
			continue
		a["time"] = float(a["time"]) + delta
		var n := UiKit.frame_count(String(a["key"]))
		var f := int(float(a["time"]) * 10.0)
		f = f % n if bool(a["loop"]) else mini(f, n - 1)
		if f != int(a["frame"]):
			a["frame"] = f
			(a["rect"] as TextureRect).texture = UiKit.frame(String(a["key"]), f)


# ---------------------------------------------------------------- frame

func _build_frame() -> void:
	var top := HBoxContainer.new()
	top.position = Vector2(12, 5)
	top.size = Vector2(616, 18)
	top.add_theme_constant_override("separation", 8)
	add_child(top)
	var title := UiKit.label("CHARACTER", UiKit.WHITE, false, 2)
	top.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_mock_tag = UiKit.label("OFFLINE MOCK", UiKit.LANTERN, true)
	_mock_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mock_tag.visible = Characters.is_mock() and not Characters.showcase
	_mock_tag.tooltip_text = Characters.mock_label() if Characters.is_mock() else ""
	_mock_tag.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(_mock_tag)
	var chip := PanelContainer.new()
	var chip_box := UiKit.nine("ui/lobby_wallet_chip")
	chip_box.content_margin_left = 15
	chip_box.content_margin_right = 6
	chip_box.content_margin_top = 4
	chip_box.content_margin_bottom = 3
	chip.add_theme_stylebox_override("panel", chip_box)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(chip)
	_wallet_text = UiKit.label("NO WALLET", UiKit.ICE, true)
	chip.add_child(_wallet_text)
	_back = Button.new()
	_back.text = "Back"
	_back.pressed.connect(func() -> void: closed.emit())
	top.add_child(_back)

	_left = _panel(Vector2(12, 27), Vector2(380, 312))
	_right = _panel(Vector2(398, 27), Vector2(230, 312))
	_footer = UiKit.label("", UiKit.ICE, true)
	_footer.position = Vector2(14, 344)
	_footer.size = Vector2(612, 10)
	add_child(_footer)


func _panel(at: Vector2, size_px: Vector2) -> VBoxContainer:
	var p := UiKit.panel("ui/lobby_panel", 8)
	p.position = at
	p.size = size_px
	p.custom_minimum_size = size_px
	add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	p.add_child(box)
	return box


func _clear() -> void:
	for box: VBoxContainer in [_left, _right]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_anims.clear()
	_rows.clear()
	_class_cards.clear()
	_look_buttons.clear()
	_say("")


func _say(text: String, colour: Color = UiKit.ICE) -> void:
	_footer.text = text
	_footer.add_theme_color_override("font_color", colour)


func _refuse(text: String) -> void:
	_say(text, UiKit.SIGNAL)
	Sound.ui("error")


func _text(parent: Control, text: String, colour: Color = UiKit.RIME, small: bool = true, width: float = 0.0) -> Label:
	var l := UiKit.label(text, colour, small)
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width, 0)
	parent.add_child(l)
	return l


func _heading(parent: Control, text: String) -> Label:
	return _text(parent, text, UiKit.STEEL, true)


func _gap(parent: Control, h: int) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _anim(parent: Control, key: String, loop: bool, scale_by: int = 1) -> TextureRect:
	var t := TextureRect.new()
	t.texture = UiKit.frame(key, 0)
	var size: Array = UiKit.entry(key).get("frame", [16, 16])
	t.custom_minimum_size = Vector2(int(size[0]) * scale_by, int(size[1]) * scale_by)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(t)
	_anims.append({"rect": t, "key": key, "frame": 0, "time": 0.0, "loop": loop})
	return t


func _picture(parent: Control, tex: Texture2D, scale_by: int = 1) -> TextureRect:
	var frame := PanelContainer.new()
	frame.theme_type_variation = "Frame"
	frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(frame)
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = Vector2(64, 64) * scale_by
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(t)
	return t


func _explorer(parent: Control, text: String, kind: String, id: String) -> void:
	var b := Button.new()
	b.theme_type_variation = "Ghost"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = UiKit.tex("ui/pool_link_icon")
	if Characters.showcase:
		return   # the judges' build: no explorer links, nothing is on chain here
	if Characters.is_mock():
		b.text = text + "  (MOCK: NOT ON CHAIN)"
		b.disabled = true
	else:
		b.text = text
		b.pressed.connect(func() -> void: OS.shell_open(UiKit.explorer(kind, id)))
	parent.add_child(b)


func _wallet_line() -> void:
	_wallet_text.text = UiKit.short(Characters.public_key) if Characters.is_connected_to_wallet() else "NO WALLET"


# ---------------------------------------------------------------- state

## Reads the account and shows the screen its state calls for.
func _reload() -> void:
	if Characters.is_mock() and not Characters.is_connected_to_wallet():
		await Characters.connect_wallet()
	_wallet_line()
	if not Characters.is_connected_to_wallet():
		_show_connect()
		return
	var view: Dictionary = await Characters.latest_character()
	if not is_inside_tree():
		return
	_show(view)
	_debug_step()


## Screenshot harness: `--char-step class|class_mender|class_caster|confirm|choose|train|train_write|ceiling` drives the
## screen one step on from a fixture.
func _debug_step() -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--char-step")
	if at < 0 or at + 1 >= args.size():
		return
	if _debug_done:
		return
	_debug_done = true
	var step := args[at + 1]
	match step:
		"class", "confirm", "class_mender", "class_caster":
			_show_class()
			_pick("mender" if step == "class_mender" else ("caster" if step == "class_caster" else "striker"), 2)
			_name_edit.text = "Brannoc Ironhand"
			_refresh_confirm()
			if step == "confirm":
				_ask_confirm()
		"choose":
			_show_class()
			_pick("ranger", 3)
			_name_edit.text = "Isolde"
			_choose()
		"train", "train_write":
			for i in 3:
				_add_point("BON")
			if step == "train_write":
				_train()
		"ceiling":
			var race := String(_view.get("race", ""))
			var ceilings: Dictionary = Content.race(race).get("ceilings", {})
			for code: String in ceilings:
				var room := int(ceilings[code]) - int((_view.get("stats", {}) as Dictionary).get(code, 0))
				for i in room + 1:
					_add_point(code)
				break


func _show(view: Dictionary) -> void:
	_view = view
	_spend.clear()
	_back.disabled = false
	match String(view.get("state", "")):
		"":
			_show_roll()
		"rolled":
			_show_waiting()
		"dealt":
			_show_reveal()
		"alive":
			_show_sheet(true)
		"descent":
			_show_sheet(false)
		"dead":
			_show_epitaph()
		_:
			_show_roll()


func _show_writing(what: String) -> void:
	_clear()
	_busy = true
	_back.disabled = true
	_gap(_left, 70)
	_anim(_left, "ui/char_roll_seal", true, 2)
	var l := _text(_left, "WRITING TO YOUR CHARACTER", UiKit.LANTERN, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s := _text(_left, what, UiKit.ICE, true, 360)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(_right, "THE ACCOUNT IS THE TRUTH", UiKit.STEEL)
	_text(_right, "Every number on this screen is read back from your character's account once the transaction lands.", UiKit.ICE, true, 212)


# ---------------------------------------------------------------- connect

func _show_connect() -> void:
	_clear()
	_gap(_left, 40)
	var t := _text(_left, "YOUR CHARACTER LIVES ON CHAIN", UiKit.WHITE, false)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gap(_left, 6)
	var p := _text(_left, "It is rolled from a slot hash, levelled by what it kills first, and if it falls it stays fallen. Connect a wallet to roll one.", UiKit.ICE, true, 360)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gap(_left, 10)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_left.add_child(row)
	var b := _button(row, "Play as a guest", func() -> void:
		_say("Connecting...")
		await Characters.connect_wallet(true)
		if not Characters.is_connected_to_wallet():
			_refuse(Characters.last_error)
			return
		_reload())
	b.grab_focus()
	_heading(_right, "THE GUEST WALLET")
	_text(_right, "A devnet keypair is made in this browser and funded once by the server: enough for one roll. Each player needs a browser of their own (or a private window).", UiKit.ICE, true, 212)


# ---------------------------------------------------------------- roll (T-042)

func _show_roll() -> void:
	_clear()
	_gap(_left, 24)
	var seal := TextureRect.new()
	seal.texture = UiKit.frame("ui/char_roll_seal", UiKit.frame_count("ui/char_roll_seal") - 1)
	seal.custom_minimum_size = Vector2(48, 48)
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	seal.modulate = Color(1, 1, 1, 0.5)
	_left.add_child(seal)
	var t := _text(_left, "NO LIVING CHARACTER", UiKit.WHITE, false)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gap(_left, 4)
	for line: String in [
		"A delver is dealt, not designed. Its race, the 900 bp of its roll, its marks and its gate are drawn on chain from the hash of a slot nobody could see when you rolled.",
		"One living character per wallet. Rolling costs the rent and the fee, about 0.005 SOL, and nothing else. The only reroll is death." if not Characters.showcase
			else "One living character at a time, and the only reroll is death. In this offline showcase it is kept on this device; in the full game it is an asset in your wallet.",
	]:
		var p := _text(_left, line, UiKit.ICE, true, 360)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gap(_left, 10)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_left.add_child(row)
	var b := _button(row, "ROLL", _roll)
	b.custom_minimum_size = Vector2(96, 0)
	b.grab_focus()
	_roll_notes()


func _roll_notes() -> void:
	_heading(_right, "DEALT ON CHAIN")
	for line: String in ["Race: one of six", "900 bp across Body, Mind and Spirit", "An attuned element and a warded one", "A gate of the Lantern Caves, for life"]:
		_text(_right, "- " + line, UiKit.RIME, true, 212)
	_gap(_right, 6)
	_heading(_right, "CHOSEN BY YOU, AFTER THE REVEAL")
	for line: String in ["The class: once, for life", "The name", "The look"]:
		_text(_right, "- " + line, UiKit.RIME, true, 212)
	_gap(_right, 6)
	_heading(_right, "EVERYONE STARTS WITH")
	_text(_right, "The class weapon, plain clothes, a torch and two rations, bound to the character. Level 1, one essence slot.", UiKit.ICE, true, 212)


func _roll() -> void:
	if _busy:
		return
	_busy = true
	_say("Sign the roll in your wallet...")
	var asset: String = await Characters.roll_character()
	_busy = false
	if asset.is_empty():
		_refuse(Characters.last_error if not Characters.last_error.is_empty() else "The roll was not sent.")
		return
	var view: Dictionary = await Characters.character(asset)
	_show(view if not view.is_empty() else {"asset": asset, "state": "rolled", "roll": {}})


# ---------------------------------------------------------------- waiting for the deal (T-042)

func _show_waiting() -> void:
	_clear()
	var asset := String(_view.get("asset", ""))
	var roll: Dictionary = _view.get("roll", {}) if _view.get("roll") is Dictionary else {}
	var target := int(roll.get("commitSlot", 0)) + 2
	_gap(_left, 50)
	_anim(_left, "ui/char_roll_seal", false, 2)
	Sound.moment("roll_seal")
	var t := _text(_left, "ROLL SEALED ON CHAIN", UiKit.WHITE, false)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var w := _text(_left, "WAITING FOR SLOT %d" % target if target > 2 else "WAITING FOR THE REVEAL", UiKit.LANTERN)
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var timer := _text(_left, "", UiKit.STEEL)
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var p := _text(_left, "Its hash seeds the deal. Nobody could see it when you committed, so nobody, the server included, could choose what you get.", UiKit.ICE, true, 360)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading(_right, "THE ROLL")
	_text(_right, "CHARACTER  " + UiKit.short(asset, 6), UiKit.RIME)
	if target > 2:
		_text(_right, "COMMITTED AT SLOT %d" % (target - 2), UiKit.RIME)
	if int(roll.get("recommits", 0)) > 0:
		_text(_right, "RE-COMMITTED %d TIMES BY THE SERVER" % int(roll.get("recommits", 0)), UiKit.LANTERN)
	_explorer(_right, "The account on Explorer", "address", asset)
	_busy = true
	var started := Time.get_ticks_msec()
	var ticker := func() -> void:
		while is_instance_valid(timer) and timer.is_inside_tree():
			timer.text = "%d S" % ((Time.get_ticks_msec() - started) / 1000)
			await get_tree().create_timer(0.25).timeout
	ticker.call()
	var view: Dictionary = await Characters.await_deal(asset, 60)
	_busy = false
	if not is_inside_tree():
		return
	if view.is_empty():
		_refuse(Characters.last_error)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_left.add_child(row)
		_button(row, "Check again", _reload).grab_focus()
		return
	_show(view)


# ---------------------------------------------------------------- the reveal (T-042)

func _show_reveal() -> void:
	_clear()
	var race := String(_view.get("race", ""))
	var stats: Dictionary = _view.get("stats", {})
	var rdef := Content.race(race)
	_heading(_left, "THE DEAL")
	Sound.moment("reveal")
	Sound.stinger("rolled")
	var race_label := UiKit.label(String(rdef.get("name", race)).to_upper(), UiKit.WHITE, false, 3)
	race_label.modulate.a = 0.0
	_left.add_child(race_label)
	var leaning := _text(_left, _race_line(race), UiKit.ICE, true, 360)
	leaning.modulate.a = 0.0
	_gap(_left, 4)
	var bars: Array[Array] = []
	for g in CharacterRules.GROUPS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_left.add_child(row)
		var name_l := UiKit.label(GROUP_NAMES[g], UiKit.RIME, false)
		name_l.custom_minimum_size = Vector2(48, 0)
		row.add_child(name_l)
		var bar := HudBar.make("ui/hud_fill_xp", 220, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		bar.set_value(0, 1)
		var bp := UiKit.label("0 BP", UiKit.LANTERN, false)
		row.add_child(bp)
		bars.append([bar, bp, CharacterRules.group_bp(stats, g)])
	_gap(_left, 4)
	var marks := _text(_left, _marks_line(_view), UiKit.RIME, true, 360)
	marks.modulate.a = 0.0
	var roll: Dictionary = _view.get("roll", {}) if _view.get("roll") is Dictionary else {}
	var slot := _text(_left, "DEALT FROM THE HASH OF SLOT %d" % int(roll.get("hashSlot", 0)), UiKit.STEEL)
	slot.modulate.a = 0.0
	var link_row := VBoxContainer.new()
	link_row.modulate.a = 0.0
	_left.add_child(link_row)
	_explorer(link_row, "The slot on Explorer", "block", str(int(roll.get("hashSlot", 0))))
	# C5 M4 `gift`: born holding a Barbarian's Last Gift, in its one slot (C20).
	var gift: Dictionary = _view.get("gift", {}) if _view.get("gift") is Dictionary else {}
	if not gift.is_empty():
		var g := HBoxContainer.new()
		g.add_theme_constant_override("separation", 4)
		link_row.add_child(g)
		g.add_child(UiKit.icon("icons/last_gift", 16))
		var ess := String(Content.essence(String(gift.get("id", ""))).get("name", "an essence"))
		g.add_child(UiKit.label("BORN HOLDING A LAST GIFT: %s (%s), FROM %s" % [ess.to_upper(), String(gift.get("colour", "")).to_upper(),
				UiKit.short(String(gift.get("giver", "")))], UiKit.LANTERN, true))
	_heading(_right, "SUB-STATS DEALT")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 0)
	grid.modulate.a = 0.0
	_right.add_child(grid)
	for code in Content.stat_order():
		if int(stats.get(code, 0)) > 0:
			var cell := HBoxContainer.new()
			cell.custom_minimum_size = Vector2(100, 0)
			grid.add_child(cell)
			var c := UiKit.label(CharacterRules.short_code(code), UiKit.ICE, true)
			c.custom_minimum_size = Vector2(46, 0)
			cell.add_child(c)
			cell.add_child(UiKit.label(str(int(stats[code])), UiKit.WHITE, true))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right.add_child(spacer)
	var next := _button(_right, "Choose a class", _show_class)
	next.disabled = true
	# the reveal: the race, then each group filling, then the marks and the slot. The tween is
	# bound to the race label so it dies with this view.
	var tw := race_label.create_tween()
	tw.tween_property(race_label, "modulate:a", 1.0, 0.5)
	tw.tween_property(leaning, "modulate:a", 1.0, 0.3)
	for b: Array in bars:
		var bar: HudBar = b[0]
		var label: Label = b[1]
		var total: int = b[2]
		tw.tween_method(func(v: float) -> void:
			bar.set_value(int(v), 600)
			label.text = "%d BP" % int(v), 0.0, float(total), 0.55)
	tw.tween_property(marks, "modulate:a", 1.0, 0.3)
	tw.tween_property(slot, "modulate:a", 1.0, 0.2)
	tw.tween_property(link_row, "modulate:a", 1.0, 0.2)
	tw.tween_property(grid, "modulate:a", 1.0, 0.3)
	tw.tween_callback(func() -> void:
		next.disabled = false
		next.grab_focus())


func _race_line(race: String) -> String:
	var r := Content.race(race)
	var fav: PackedStringArray = []
	for f: Variant in r.get("favoured", []):
		fav.append(String(f))
	var ceil: PackedStringArray = []
	var c: Dictionary = r.get("ceilings", {})
	for code: String in c:
		ceil.append("%s %d" % [code, int(c[code])])
	var out := "Favours %s." % " and ".join(fav)
	if not ceil.is_empty():
		out += " Ceilings: %s." % ", ".join(ceil)
	return out


func _marks_line(view: Dictionary) -> String:
	return "ATTUNED TO %s  /  WARDED AGAINST %s  /  THE %s GATE" % [
		String(view.get("attuned", "?")).to_upper(), String(view.get("warded", "?")).to_upper(), String(view.get("zone", "?")).to_upper()]


# ---------------------------------------------------------------- class, name and look (T-043)

static func playable_classes() -> Array[String]:
	var table := Content.table("classes")
	var ids: Array[String] = []
	for id: String in table:
		if int((table[id] as Dictionary).get("playable", (table[id] as Dictionary).get("slice", 0))) == 1:
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(Content.class_def(a).get("number", 0)) < int(Content.class_def(b).get("number", 0)))
	return ids


func _show_class() -> void:
	_clear()
	var race := String(_view.get("race", ""))
	_heading(_left, "CHOOSE A CLASS. IT IS FOR LIFE")
	var classes := playable_classes()
	for cls in classes:
		_left.add_child(_class_card(race, cls, classes.size() > COMPACT_ABOVE))
	# right: the portrait in its look, the name, the four looks, confirm
	_heading(_right, "%s, LOOK %d" % [String(Content.race(race).get("name", race)).to_upper(), _pick_look])
	_big_portrait = _picture(_right, UiKit.portrait(race, _pick_class, _pick_look), 2)
	(_big_portrait.get_parent() as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_heading(_right, "NAME")
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Up to 24 letters"
	_name_edit.max_length = 24
	_name_edit.text_changed.connect(func(_t: String) -> void: _refresh_confirm())
	_right.add_child(_name_edit)
	_heading(_right, "LOOK")
	var looks := HBoxContainer.new()
	looks.add_theme_constant_override("separation", 3)
	_right.add_child(looks)
	var names := UiKit.look_names()
	for i in 4:
		var b := Button.new()
		b.theme_type_variation = "Slot"
		b.toggle_mode = true
		b.button_pressed = i == _pick_look
		b.custom_minimum_size = Vector2(28, 28)
		b.icon = UiKit.face(race, _pick_class, i)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = names[i] if i < names.size() else ""
		b.pressed.connect(func() -> void: _pick(_pick_class, i))
		looks.add_child(b)
		_look_buttons.append(b)
	var look_name := _text(_right, names[_pick_look].to_upper() if _pick_look < names.size() else "", UiKit.ICE)
	look_name.name = "LookName"
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right.add_child(spacer)
	_confirm = _button(_right, "Confirm", _ask_confirm)
	_refresh_confirm()
	_name_edit.grab_focus()
	_say("The class is chosen once and never changes. The name and the look are written with it.")


func _class_card(race: String, cls: String, compact: bool = false) -> Control:
	var def := Content.class_def(cls)
	var text: Array = CharacterRules.CLASS_TEXT.get(cls, ["", "", String((def.get("active", {}) as Dictionary).get("id", "")).to_upper(), ""])
	var card := Button.new()
	card.toggle_mode = true
	card.button_pressed = cls == _pick_class
	card.custom_minimum_size = Vector2(364, 56 if compact else 90)
	card.pressed.connect(func() -> void: _pick(cls, _pick_look))
	# The chosen card is lit and ringed in Lantern; the others are dimmed.
	card.add_theme_stylebox_override("pressed", UiKit.nine("ui/lobby_button_normal"))
	card.add_theme_stylebox_override("hover_pressed", UiKit.nine("ui/lobby_button_normal"))
	var ring := Panel.new()
	ring.name = "Ring"
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override("panel", UiKit.flat(Color(0, 0, 0, 0), UiKit.LANTERN, 1))
	ring.visible = cls == _pick_class
	card.add_child(ring)
	card.modulate = Color(1, 1, 1) if cls == _pick_class else Color(0.72, 0.74, 0.8)
	_class_cards[cls] = card
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_top = 6
	h.offset_right = -6
	h.offset_bottom = -6
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(h)
	var pic := TextureRect.new()
	pic.texture = UiKit.portrait(race, cls, _pick_look)
	pic.custom_minimum_size = Vector2(44, 44) if compact else Vector2(64, 64)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.name = "Portrait"
	h.add_child(pic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	head.add_child(UiKit.icon("icons/" + cls, 16))
	head.add_child(UiKit.label(String(def.get("name", cls)).to_upper(), UiKit.WHITE, false))
	var weapon := String(Content.item(String(def.get("weapon", ""))).get("name", ""))
	var wl := UiKit.label(weapon.to_upper(), UiKit.STEEL, true)
	wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(wl)
	var passive := UiKit.label("%s  %s" % [text[0], text[1]], UiKit.ICE, true)
	if compact:
		passive.clip_text = true
		passive.custom_minimum_size = Vector2(290, 0)
	else:
		passive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		passive.custom_minimum_size = Vector2(272, 0)
	v.add_child(passive)
	var act: Dictionary = def.get("active", {})
	var arow := HBoxContainer.new()
	arow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(arow)
	arow.add_child(UiKit.icon("icons/" + String(act.get("id", "")), 16))
	var resource := "SOUL" if String(act.get("resource", "stamina")) == "soul" else "STAMINA"
	var ad := UiKit.label("R  %s  %d %s  %d S" % [text[2], int(act.get("cost", 0)), resource, int(act.get("cooldown", 0)) / 30], UiKit.LANTERN, true)
	ad.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arow.add_child(ad)
	if not compact:
		var adesc := UiKit.label(text[3], UiKit.ICE, true)
		adesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		adesc.custom_minimum_size = Vector2(272, 0)
		v.add_child(adesc)
	return card


func _pick(cls: String, look: int) -> void:
	_pick_class = cls
	_pick_look = look
	var race := String(_view.get("race", ""))
	for c: String in _class_cards:
		var card: Button = _class_cards[c]
		card.set_pressed_no_signal(c == cls)
		(card.get_node("Ring") as Control).visible = c == cls
		card.modulate = Color(1, 1, 1) if c == cls else Color(0.72, 0.74, 0.8)
		var pic := card.find_child("Portrait", true, false) as TextureRect
		if pic != null:
			pic.texture = UiKit.portrait(race, c, look)
	for i in _look_buttons.size():
		_look_buttons[i].set_pressed_no_signal(i == look)
		_look_buttons[i].icon = UiKit.face(race, cls, i)
	if _big_portrait != null:
		_big_portrait.texture = UiKit.portrait(race, cls, look)
	var names := UiKit.look_names()
	var ln := _right.find_child("LookName", true, false) as Label
	if ln != null and look < names.size():
		ln.text = names[look].to_upper()
	var head := _right.get_child(0) as Label
	if head != null:
		head.text = "%s %s, LOOK %d" % [String(Content.race(race).get("name", race)).to_upper(),
				String(Content.class_def(cls).get("name", cls)).to_upper(), look]
	if _class_cards.size() > COMPACT_ABOVE and CharacterRules.CLASS_TEXT.has(cls):
		# Compact cards: the picked class's whole text in the footer.
		var text: Array = CharacterRules.CLASS_TEXT[cls]
		_say("%s: %s" % [String(text[2]), String(text[3])])


func _refresh_confirm() -> void:
	if _confirm == null or _name_edit == null:
		return
	var why := CharacterRules.name_error(_name_edit.text)
	_confirm.disabled = not why.is_empty()
	_confirm.tooltip_text = why


func _ask_confirm() -> void:
	var why := CharacterRules.name_error(_name_edit.text)
	if not why.is_empty():
		_refuse(why)
		return
	var cls_name := String(Content.class_def(_pick_class).get("name", _pick_class))
	var veil := ColorRect.new()
	veil.color = Color(UiKit.INK, 0.8)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var box := UiKit.panel("ui/lobby_panel", 12)
	box.position = Vector2(170, 110)
	box.custom_minimum_size = Vector2(300, 0)
	veil.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)
	var t := UiKit.label("%s, A %s FOR LIFE" % [_name_edit.text.strip_edges().to_upper(), cls_name.to_upper()], UiKit.WHITE, false)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(276, 0)
	v.add_child(t)
	var p := UiKit.label("A class is chosen once and never changes: no respec, no second class. Your wallet signs it with the name and the look.", UiKit.ICE, true)
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.custom_minimum_size = Vector2(276, 0)
	v.add_child(p)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_button(row, "Go back", func() -> void: veil.queue_free())
	var yes := _button(row, "Confirm for life", func() -> void:
		veil.queue_free()
		_choose())
	yes.grab_focus()


func _choose() -> void:
	var asset := String(_view.get("asset", ""))
	var char_name := _name_edit.text.strip_edges()
	var cls := _pick_class
	var look := _pick_look
	_show_writing("Choosing the %s class for %s." % [String(Content.class_def(cls).get("name", cls)), char_name])
	var ok: bool = await Characters.choose_class(asset, cls, char_name, look)
	_busy = false
	if not ok:
		var why := Characters.last_error
		await _reload_view(asset)
		_refuse(why)
		return
	await _reload_view(asset)
	Sound.moment("class_confirm")
	_say("Written. %s is a %s for life." % [char_name, String(Content.class_def(cls).get("name", cls))], UiKit.VENOM)


func _reload_view(asset: String) -> void:
	var view: Dictionary = await Characters.character(asset)
	if not is_inside_tree():
		return
	_busy = false
	_back.disabled = false
	if view.is_empty():
		_reload()
	else:
		_show(view)


# ---------------------------------------------------------------- the sheet and training (T-044)

## The character's Noonshards (C5 GET /api/characters/:asset/shards, T-077), when the server has
## the route; nothing to spend until the city (M3).
func _show_balance(parent: Control, asset: String) -> void:
	var got: Dictionary = await Characters.shards(asset)
	if got.is_empty() or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	parent.add_child(row)
	row.add_child(UiKit.icon("icons/noonshard", 8))
	row.add_child(UiKit.label("%s NOONSHARDS" % UiKit.num(int(got.get("balance", 0))), UiKit.LANTERN, true))

func _show_sheet(can_train: bool) -> void:
	_clear()
	var v := _view
	var race := String(v.get("race", ""))
	var cls := String(v.get("class", ""))
	var stats: Dictionary = v.get("stats", {})
	var level := int(v.get("level", 1))
	# header: portrait, name, race and class, level, XP, derived, marks
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	_left.add_child(head)
	_picture(head, UiKit.portrait(race, cls, int(v.get("look", 0))))
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", 2)
	head.add_child(who)
	who.add_child(UiKit.label(String(v.get("name", "")), UiKit.WHITE, false))
	who.add_child(UiKit.label("%s %s" % [String(Content.race(race).get("name", race)).to_upper(), String(Content.class_def(cls).get("name", cls)).to_upper()], UiKit.ICE, true))
	var span := CharacterRules.xp_span(level)
	var xp := int(v.get("xp", 0))
	var lrow := HBoxContainer.new()
	who.add_child(lrow)
	lrow.add_child(UiKit.label("LEVEL %d" % level, UiKit.LANTERN, true))
	var xbar := HudBar.make("ui/hud_fill_xp", 100, 8)
	lrow.add_child(xbar)
	if span[1] > 0:
		xbar.set_value(xp - span[0], span[1] - span[0])
		lrow.add_child(UiKit.label("%d/%d XP TO LEVEL %d" % [xp, span[1], level + 1], UiKit.ICE, true))
	else:
		xbar.set_value(1, 1)
		lrow.add_child(UiKit.label("%d XP" % xp, UiKit.ICE, true))
	_derived = UiKit.label("", UiKit.RIME, true)
	who.add_child(_derived)
	who.add_child(UiKit.label(_marks_line(v), UiKit.STEEL, true))
	_show_balance(who, String(v.get("asset", "")))
	# the grid: Body, Mind and Spirit
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 6)
	_left.add_child(cols)
	for g in CharacterRules.GROUPS:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.custom_minimum_size = Vector2(116, 0)
		cols.add_child(col)
		var gh := UiKit.label("%s  %d BP" % [GROUP_NAMES[g], CharacterRules.group_bp(stats, g)], UiKit.STEEL, true)
		gh.name = "Group_" + g
		col.add_child(gh)
		for code in CharacterRules.group_codes(g):
			col.add_child(_stat_row(code, race, int(stats.get(code, 0)), can_train))
	_refresh_derived()
	_show_sheet_right(can_train)


func _stat_row(code: String, race: String, value: int, can_train: bool) -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(116, ROW_H)
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.mouse_entered.connect(func() -> void: _describe(code))
	var c := UiKit.label(CharacterRules.short_code(code), UiKit.ICE if value > 0 else UiKit.STEEL, true)
	c.custom_minimum_size = Vector2(36, 0)
	row.add_child(c)
	var val := UiKit.label(str(value), UiKit.WHITE if value > 0 else UiKit.STEEL, true)
	val.custom_minimum_size = Vector2(24, 0)
	row.add_child(val)
	var bar := StatBar.new()
	var row_def := CharacterRules.stat_row(code)
	bar.cap = maxi(int(row_def.get("cap", 10)), value)
	bar.ceiling = CharacterRules.ceiling(race, code)
	bar.value = value
	bar.custom_minimum_size = Vector2(36, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var plus := Button.new()
	plus.theme_type_variation = "Slot"
	plus.text = "+"
	plus.custom_minimum_size = Vector2(10, ROW_H)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := (plus.get_theme_stylebox(state).duplicate() as StyleBox)
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		plus.add_theme_stylebox_override(state, sb)
	plus.focus_mode = Control.FOCUS_NONE
	plus.visible = can_train and int(_view.get("trainingUnspent", 0)) > 0
	plus.pressed.connect(func() -> void: _add_point(code))
	plus.tooltip_text = "+1 %s for %d bp" % [code, CharacterRules.stat_bp(code)]
	row.add_child(plus)
	_rows[code] = {"value": val, "bar": bar, "plus": plus, "base": value}
	return row


func _describe(code: String) -> void:
	var r := CharacterRules.stat_row(code)
	var race := String(_view.get("race", ""))
	var cap := CharacterRules.ceiling(race, code)
	var words := "%s  /  %s  /  %d BP A POINT" % [code, String(r.get("name", "")).to_upper(), int(r.get("bp", 0))]
	words += "  /  %s CEILING %d" % [String(Content.race(race).get("name", race)).to_upper(), cap] if cap >= 0 else "  /  NO RACE CEILING"
	_say(words)


func _show_sheet_right(can_train: bool) -> void:
	var v := _view
	if not can_train:
		_text(_right, "IN THE HOLLOW", UiKit.LANTERN, false)
		var d: Dictionary = v.get("descent", {}) if v.get("descent") is Dictionary else {}
		var since := int(d.get("since", 0))
		var mins := maxi(0, int(Time.get_unix_time_from_system()) - since) / 60 if since > 0 else 0
		_text(_right, "Locked by descent %s for %d min. Nothing on the sheet can change until the descent is written." % [UiKit.short(String(d.get("id", "")), 4), mins], UiKit.ICE, true, 212)
		_gap(_right, 4)
	else:
		_heading(_right, "TRAINING")
		var unspent := int(v.get("trainingUnspent", 0))
		_train_line = _text(_right, "", UiKit.LANTERN, false)
		_pending_line = _text(_right, "", UiKit.RIME, true, 212)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_right.add_child(row)
		_clear_button = _button(row, "Clear", func() -> void:
			_spend.clear()
			_refresh_training())
		_train_button = _button(row, "Train", _train)
		if unspent == 0:
			row.visible = false
		_refresh_training()
		_gap(_right, 2)
	# essences, by slot; the level opens the slots
	_heading(_right, "ESSENCES  %d OF %d SLOTS" % [(v.get("essences", []) as Array).size(), int(v.get("level", 1))])
	var held := {}
	for e: Dictionary in v.get("essences", []):
		held[int(e["slot"])] = e
	for i in int(v.get("level", 1)):
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 4)
		_right.add_child(r)
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(6, 6)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(pip)
		if held.has(i):
			var e: Dictionary = held[i]
			pip.color = UiKit.ESSENCE_COLOURS.get(String(e["colour"]), UiKit.WHITE)
			var nm := String(Content.essence(String(e["id"])).get("name", e["id"]))
			r.add_child(UiKit.label("%s  %s  G%d" % [nm.to_upper(), String(e["colour"]).to_upper(), int(e.get("rated", e["grade"]))], UiKit.RIME, true))
		else:
			pip.color = UiKit.SLATE
			r.add_child(UiKit.label("EMPTY SLOT", UiKit.STEEL, true))
	_gap(_right, 2)
	_heading(_right, "FIRST KILLS")
	var kills := HBoxContainer.new()
	kills.add_theme_constant_override("separation", 2)
	_right.add_child(kills)
	var any := false
	for id: Variant in v.get("firstKills", []):
		var ic := UiKit.icon("icons/" + String(id), 16)
		ic.tooltip_text = String(Content.monster(String(id)).get("name", id))
		ic.mouse_filter = Control.MOUSE_FILTER_PASS
		kills.add_child(ic)
		any = true
	if not any:
		kills.add_child(UiKit.label("NONE YET. EACH TYPE PAYS ITS XP ONCE", UiKit.STEEL, true))
	_gap(_right, 2)
	_text(_right, "BELLS %d  /  DESCENTS %d  /  DEEPEST FLOOR %d" % [int(v.get("bellsEntered", 0)), int(v.get("descents", 0)), int(v.get("deepestFloor", 0))], UiKit.STEEL)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right.add_child(spacer)
	if can_train:
		var play := _button(_right, "Into the training yard", func() -> void: play_requested.emit())
		play.grab_focus()
	# Online play straight from the sheet (T-191): a first-time player who has just been dealt and
	# classed is one click from a room, instead of looking for it on the title.
	if not Characters.is_mock() and not Characters.showcase and str(v.get("state", "")) == "alive":
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_right.add_child(row)
		var host := _button(row, "Host online room", func() -> void: online_requested.emit(false))
		host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var join := _button(row, "Join by room code", func() -> void: online_requested.emit(true))
		join.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _add_point(code: String) -> void:
	var trial := _spend.duplicate()
	var step := 1
	trial[code] = int(trial.get(code, 0)) + step
	var why := CharacterRules.spend_error(_view, trial)
	if not why.is_empty():
		_refuse(why)
		return
	_spend = trial
	Sound.moment("training_point")
	_refresh_training()


func _refresh_training() -> void:
	var unspent := int(_view.get("trainingUnspent", 0))
	var cost := CharacterRules.spend_cost(_spend)
	if _train_line != null:
		_train_line.text = "%d BP UNSPENT" % (unspent - cost) if unspent > 0 else "NO TRAINING TO SPEND"
		_train_line.add_theme_color_override("font_color", UiKit.LANTERN if unspent > 0 else UiKit.STEEL)
	if _pending_line != null:
		var parts: PackedStringArray = []
		for code: String in _spend:
			parts.append("%s +%d" % [code, int(_spend[code])])
		if parts.is_empty():
			var level := int(_view.get("level", 1))
			var spent := int(_view.get("trainingSpent", 0))
			if unspent > 0:
				_pending_line.text = "30 bp come with each level. Spend them in whole points at each sub-stat's price; spent training is for ever."
			elif level <= 1:
				_pending_line.text = "A level brings 30 bp. Clear the Lantern Caves to reach level 2."
			else:
				_pending_line.text = "%d bp trained so far. Level %d brings 30 bp more." % [spent, level + 1]
			_pending_line.add_theme_color_override("font_color", UiKit.ICE)
		else:
			_pending_line.text = "PENDING  " + ", ".join(parts) + "  (%d BP)" % cost
			_pending_line.add_theme_color_override("font_color", UiKit.RIME)
	if _train_button != null:
		_train_button.disabled = _spend.is_empty()
		_clear_button.disabled = _spend.is_empty()
	var stats: Dictionary = _view.get("stats", {})
	var left := unspent - cost
	for code: String in _rows:
		var r: Dictionary = _rows[code]
		var add := int(_spend.get(code, 0))
		var val: Label = r["value"]
		val.text = str(int(r["base"])) + ("+%d" % add if add > 0 else "")
		val.add_theme_color_override("font_color", UiKit.LANTERN if add > 0 else (UiKit.WHITE if int(r["base"]) > 0 else UiKit.STEEL))
		var bar: StatBar = r["bar"]
		bar.pending = add
		bar.queue_redraw()
		var plus: Button = r["plus"]
		var cap := CharacterRules.ceiling(String(_view.get("race", "")), code)
		var at_ceiling := cap >= 0 and int(stats.get(code, 0)) + add >= cap
		plus.modulate = Color(1, 1, 1, 0.35) if at_ceiling or CharacterRules.stat_bp(code) > left else Color(1, 1, 1)
	_refresh_derived()


func _refresh_derived() -> void:
	if _derived == null:
		return
	var stats: Dictionary = (_view.get("stats", {}) as Dictionary).duplicate()
	var level := int(_view.get("level", 1))
	var now := CharacterRules.derived(stats, level)
	for code: String in _spend:
		stats[code] = int(stats.get(code, 0)) + int(_spend[code])
	var then := CharacterRules.derived(stats, level)
	var parts: PackedStringArray = []
	for key: String in ["hp", "stamina", "soul", "speed"]:
		var label: String = {"hp": "HP", "stamina": "STAMINA", "soul": "SOUL", "speed": "SPEED"}[key]
		if int(then[key]) != int(now[key]):
			parts.append("%s %d>%d" % [label, int(now[key]), int(then[key])])
		else:
			parts.append("%s %d" % [label, int(now[key])])
	_derived.text = "  ".join(parts)
	_derived.add_theme_color_override("font_color", UiKit.LANTERN if not _spend.is_empty() else UiKit.RIME)


func _train() -> void:
	var why := CharacterRules.spend_error(_view, _spend)
	if not why.is_empty():
		_refuse(why)
		return
	var asset := String(_view.get("asset", ""))
	var spend := _spend.duplicate()
	var parts: PackedStringArray = []
	for code: String in spend:
		parts.append("%s +%d" % [code, int(spend[code])])
	_show_writing("Training %s for %d bp. It cannot be undone." % [", ".join(parts), CharacterRules.spend_cost(spend)])
	var ok: bool = await Characters.train(asset, spend)
	_busy = false
	if not ok:
		var why_not := Characters.last_error
		await _reload_view(asset)
		_refuse(why_not)
		return
	await _reload_view(asset)
	Sound.moment("written")
	_say("Written: %s." % ", ".join(parts), UiKit.VENOM)


# ---------------------------------------------------------------- the epitaph (T-045)

func _show_epitaph() -> void:
	_clear()
	Sound.stinger("epitaph")
	var v := _view
	var race := String(v.get("race", ""))
	var cls := String(v.get("class", ""))
	var death: Dictionary = v.get("death", {}) if v.get("death") is Dictionary else {}
	var cause := str(death.get("cause", ""))
	var cause_name := String(Content.monster(cause).get("name", cause))
	# A death in the city (C10 M3 causes): condemned for the Tithe (65,281) or surrendered (65,282).
	var city_death := ""
	if cause in ["tithe", "65281"]:
		city_death = "tithe"
	elif cause in ["surrender", "65282"]:
		city_death = "surrender"
	elif cause in ["last_gift", "gift", "65283"]:
		city_death = "gift"            # C10 M4: the Barbarian's Last Gift, a death chosen for the next
	var stone := PanelContainer.new()
	stone.theme_type_variation = "Stone"
	stone.custom_minimum_size = Vector2(210, 292)
	stone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_left.add_child(stone)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	stone.add_child(col)
	_gap(col, 10)
	var pic := TextureRect.new()
	pic.texture = UiKit.portrait(race, cls, int(v.get("look", 0)), true)
	pic.custom_minimum_size = Vector2(64, 64)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(pic)
	_gap(col, 4)
	var lines: Array = [
		["HERE FELL", UiKit.ICE, true],
		[String(v.get("name", "")).to_upper(), UiKit.WHITE, false],
		["%s %s" % [String(Content.race(race).get("name", race)).to_upper(), String(Content.class_def(cls).get("name", cls)).to_upper()], UiKit.ICE, true],
		["LEVEL %d" % int(v.get("level", 1)), UiKit.ICE, true],
		["", UiKit.ICE, true],
		[_death_line(city_death, cause, cause_name), UiKit.RIME, true],
		["AT THE NOON SCAFFOLD" if city_death == "tithe" else ("IN DUNMARROW" if city_death in ["surrender", "gift"] else "AT TICK %d" % int(death.get("tick", 0))), UiKit.ICE, true],
		["", UiKit.ICE, true],
		[_count(int(v.get("descents", 0)), "DESCENT") + "  /  " + _count((v.get("firstKills", []) as Array).size(), "FIRST KILL"), UiKit.STEEL, true],
	]
	for l: Array in lines:
		var label := UiKit.label(String(l[0]), l[1], bool(l[2]))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(label)
	_text(_right, "DEAD FOR EVER", UiKit.WHITE, false)
	if city_death == "tithe":
		_text(_right, "Condemned for the Tithe: condemn_character wrote the death on chain once both grace Bells were spent, with no run. Its estate paid the debt first; the rest went to the heir under the duty.", UiKit.ICE, true, 212)
	elif city_death == "surrender":
		_text(_right, "Given up by its owner: condemn_character wrote the death on chain with surrender as its cause. Its estate was settled as a condemned character's is.", UiKit.ICE, true, 212)
	elif city_death == "gift":
		var gift: Dictionary = v.get("gave", {}) if v.get("gave") is Dictionary else {}
		var ess := String(Content.essence(String(gift.get("id", ""))).get("name", "an essence"))
		_text(_right, "The Last Gift: a death chosen in the Mark House. last_gift wrote it on chain and kept %s for this wallet's next character, who is born holding it." % ess, UiKit.LANTERN, true, 212)
	else:
		_text(_right, "In the full game the verified re-run writes the death on chain, and the frozen asset stays in the wallet as the epitaph." if Characters.showcase
			else "The verified re-run wrote the death on chain. The account is never closed: its frozen asset stays in this wallet as the epitaph.", UiKit.ICE, true, 212)
	_gap(_right, 4)
	_heading(_right, "THE RECORD")
	_text(_right, "SLOT %d" % int(death.get("slot", 0)), UiKit.RIME)
	_text(_right, "INPUT HASH  " + UiKit.short(String(death.get("inputHash", "")), 8) if city_death.is_empty() else "NO RUN, SO NO INPUT HASH", UiKit.RIME)
	_text(_right, "TICK %d  /  %s" % [int(death.get("tick", 0)), cause_name.to_upper()] if city_death.is_empty() else "CAUSE %s" % ({"tithe": "65,281: THE TITHE", "surrender": "65,282: SURRENDER", "gift": "65,283: THE LAST GIFT"}[city_death]), UiKit.RIME)
	_explorer(_right, "The epitaph on Explorer", "address", String(v.get("asset", "")))
	_gap(_right, 4)
	_text(_right, "What you learned is yours. This wallet holds no living character, so it may roll again.", UiKit.ICE, true, 212)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right.add_child(spacer)
	var again := _button(_right, "ROLL AGAIN", _roll)
	again.grab_focus()


static func _death_line(city_death: String, cause: String, cause_name: String) -> String:
	match city_death:
		"tithe": return "CONDEMNED FOR THE TITHE"
		"surrender": return "GIVEN UP BY ITS OWNER"
		"gift": return "GAVE THE LAST GIFT"
	return "TO %s" % (_article(cause_name).to_upper() if not cause.is_empty() else "THE HOLLOW")


static func _count(n: int, word: String) -> String:
	return "%d %s%s" % [n, word, "" if n == 1 else "S"]


static func _article(word: String) -> String:
	if word.is_empty():
		return word
	return ("an " if "AEIOUaeiou".contains(word[0]) else "a ") + word


## A sub-stat bar on the char_stat_bar_frame 9-slice: the points against the creation cap,
## pending training in Lantern, the race ceiling as a red tick.
class StatBar:
	extends Control
	var value: int = 0
	var pending: int = 0
	var cap: int = 10
	var ceiling: int = -1
	var _frame: StyleBoxTexture = UiKit.nine("ui/char_stat_bar_frame")
	var _fill: Texture2D = UiKit.tex("ui/hud_fill_xp")

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(_frame, r)
		var inner := r.grow(-2)
		var scale_px := inner.size.x / float(maxi(1, cap))
		var w := floorf(scale_px * value)
		if w > 0.0:
			draw_texture_rect(_fill, Rect2(inner.position, Vector2(w, inner.size.y)), true)
		if pending > 0:
			var pw := floorf(scale_px * (value + pending)) - w
			draw_rect(Rect2(inner.position + Vector2(w, 0), Vector2(maxf(1.0, pw), inner.size.y)), UiKit.LANTERN)
		if ceiling >= 0 and ceiling < cap:
			var x := inner.position.x + floorf(scale_px * ceiling)
			draw_rect(Rect2(x, 0, 1, r.size.y), UiKit.SIGNAL)
