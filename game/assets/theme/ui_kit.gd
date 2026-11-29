class_name UiKit
## The look shared by every screen: the Noonfall 24 palette, the pixel fonts, textures by
## manifest key (contract C8), 9-slice style boxes from the manifest's `nine` margins, the
## portraits with their look (0 to 3) recoloured on the CPU, and the project Theme itself.
## Presentation only: nothing here reads or writes the simulation.

# ---------------------------------------------------------------- palette (tools/art/style.py)
const INK := Color("12121c")
const DEEP := Color("1f2238")
const SLATE := Color("343b5c")
const STEEL := Color("566a8c")
const ICE := Color("8fb0c8")
const RIME := Color("d6eef2")
const WHITE := Color("ffffff")
const IRON := Color("8a8f9e")
const MAROON := Color("3a1c24")
const BRICK := Color("7a2e2b")
const EMBER := Color("c2512e")
const FLAME := Color("ee8a34")
const LANTERN := Color("f9d25c")    # safety and warmth
const BARK := Color("4a2f2a")
const LEATHER := Color("7d5238")
const TAN := Color("b98659")
const FAIR := Color("e9c39a")
const PINE := Color("1f3d33")
const GOBLIN := Color("3f7d45")
const VENOM := Color("9bcf5a")
const SIGNAL := Color("e02f4f")     # danger
const FROST := Color("2fd0e8")      # cold
const SOUL_DARK := Color("5b3a8c")
const SOUL_LIGHT := Color("a57be0")

## Party slot colours (Controls and Feel: each slot has a colour and a head marker).
const SLOT_COLOURS: Array[Color] = [Color("5fb0e8"), Color("ee8a34"), Color("9bcf5a"), Color("e07bd6"), Color("f9d25c")]

## Essence colours (C10 enumeration) as palette colours.
const ESSENCE_COLOURS := {
	"red": Color("c2512e"), "orange": Color("ee8a34"), "gold": Color("f9d25c"), "yellow": Color("f9d25c"),
	"green": Color("9bcf5a"), "blue": Color("8fb0c8"), "navy": Color("566a8c"), "violet": Color("a57be0"),
	"white": Color("d6eef2"), "grey": Color("8a8f9e"), "brown": Color("7d5238"), "black": Color("343b5c"),
	"rainbow": Color("ffffff"),
}

const FONT_PATH := "res://assets/fonts/noonfall.fnt"
const FONT_SMALL_PATH := "res://assets/fonts/noonfall_small.fnt"
const FONT_SIZE := 7                 # the big font's native size; 14 and 21 scale by whole numbers
const FONT_SMALL_SIZE := 5
const THEME_PATH := "res://assets/theme/noonfall.tres"
const MANIFEST_PATH := "res://assets/sprites/manifest.json"
const LOOKS_PATH := "res://assets/sprites/delver/looks.json"
const EXPLORER := "https://explorer.solana.com"

static var _textures: Dictionary = {}
static var _frames: Dictionary = {}
static var _portraits: Dictionary = {}
static var _manifest: Dictionary = {}
static var _looks: Array = []


# ---------------------------------------------------------------- fonts and textures

static func font() -> Font:
	return load(FONT_PATH) as Font


static func font_small() -> Font:
	return load(FONT_SMALL_PATH) as Font


## Gives both bitmap fonts the engine's own font as a fallback, so a character they do not carry
## (a name typed in another script; tools/art/font.py draws ASCII and its EXTRA marks) shows as
## a letter rather than a box. The fonts are shared resources, so the theme and every label see
## it. main calls this once at boot.
static func install_font_fallbacks() -> void:
	var engine_font := ThemeDB.get_default_theme().default_font
	if engine_font == null:
		return
	for path: String in [FONT_PATH, FONT_SMALL_PATH]:
		var f := load(path) as Font
		if f != null and f != engine_font and f.fallbacks.is_empty():
			var fallbacks: Array[Font] = [engine_font]
			f.fallbacks = fallbacks


## A number from JSON as the screens write it: a whole value without ".0" (JSON numbers arrive
## as floats: a band of 1 is 1.0), anything else as it is; "?" for a missing one.
static func num(v: Variant) -> String:
	if v == null:
		return "?"
	if v is float and is_finite(v) and float(v) == floorf(v) and absf(v) < 1e15:
		return str(int(v))
	return str(v)


## The manifest entry of a sheet ("ui/hud_bar_frame"), or {}.
static func entry(key: String) -> Dictionary:
	if _manifest.is_empty():
		var f := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_manifest = (parsed as Dictionary).get("sheets", {})
	return _manifest.get(key, {})


## The texture of a sheet by manifest key ("ui/lobby_panel", "icons/shield_bash"), or null.
static func tex(key: String) -> Texture2D:
	if not _textures.has(key):
		var path := "res://assets/sprites/%s.png" % key
		_textures[key] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[key]


## Frame `index` of a horizontal strip, sized by its manifest entry.
static func frame(key: String, index: int) -> Texture2D:
	var id := "%s#%d" % [key, index]
	if not _frames.has(id):
		var base := tex(key)
		if base == null:
			return null
		var size: Array = entry(key).get("frame", [base.get_width(), base.get_height()])
		var at := AtlasTexture.new()
		at.atlas = base
		at.region = Rect2(int(size[0]) * index, 0, int(size[0]), int(size[1]))
		_frames[id] = at
	return _frames[id]


static func frame_count(key: String) -> int:
	return int(entry(key).get("frames", 1))


## A 9-slice style box from the manifest's `nine` margins [left, top, right, bottom].
## `pad` is the content margin added inside the border on every side (-1 keeps the border).
static func nine(key: String, pad: int = -1) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex(key)
	var m: Array = entry(key).get("nine", [0, 0, 0, 0])
	sb.texture_margin_left = int(m[0])
	sb.texture_margin_top = int(m[1])
	sb.texture_margin_right = int(m[2])
	sb.texture_margin_bottom = int(m[3])
	if pad >= 0:
		sb.content_margin_left = pad
		sb.content_margin_top = pad
		sb.content_margin_right = pad
		sb.content_margin_bottom = pad
	return sb


static func flat(fill: Color, border: Color = Color(0, 0, 0, 0), width: int = 0, pad: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb


# ---------------------------------------------------------------- portraits and looks

## The look names of looks.json, look 0 first.
static func look_names() -> PackedStringArray:
	var out: PackedStringArray = []
	for l: Dictionary in _looks_table():
		out.append(String(l.get("name", "")))
	return out


static func _looks_table() -> Array:
	if _looks.is_empty():
		var f := FileAccess.open(LOOKS_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_looks = (parsed as Dictionary).get("looks", [])
	return _looks


## The 64 x 64 portrait of a race and class (C8) in a look. The portraits are baked opaque at
## look 0, so the look is a colour swap by region: hair colours above the jaw line, cloth colours
## on the torso, never the race's own skin inside the face. `grey` draws it as an epitaph.
static func portrait(race: String, cls: String, look: int = 0, grey: bool = false) -> Texture2D:
	var id := "%s_%s_%d_%s" % [race, cls, look, grey]
	if _portraits.has(id):
		return _portraits[id]
	var base := tex("ui/portrait_%s_%s" % [race, cls])
	if base == null:
		return null
	var looks := _looks_table()
	if (look <= 0 or look >= looks.size()) and not grey:
		_portraits[id] = base
		return base
	var img := base.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if look > 0 and look < looks.size():
		_recolour(img, looks[look], _skin(race))
	if grey:
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				var v := c.get_luminance() * 0.8
				img.set_pixel(x, y, Color(v * 0.92, v * 0.97, v * 1.08, c.a))
	var out := ImageTexture.create_from_image(img)
	_portraits[id] = out
	return out


## The skin ramp of each race (tools/art/style.py RACE_SKIN): kept out of the hair swap.
static func _skin(race: String) -> Array[Color]:
	match race:
		"human": return [LEATHER, TAN, FAIR]
		"barbarian": return [BARK, LEATHER, TAN]
		"dwarf": return [BRICK, TAN, FAIR]
		"beastfolk": return [SLATE, STEEL, IRON]
		"elf": return [IRON, ICE, RIME]
		"dragonkin": return [DEEP, SOUL_DARK, SOUL_LIGHT]
	return []


static func _recolour(img: Image, look: Dictionary, skin: Array[Color]) -> void:
	var hair := _pairs(look.get("hair", []))
	var cloth := _pairs(look.get("cloth", []))
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var key := Color(c.r, c.g, c.b).to_html(false)
			if x >= 16 and x <= 48 and y < 42:
				var in_face := x >= 21 and x <= 43 and y >= 28
				if in_face and _has_colour(skin, key):
					continue
				if hair.has(key):
					img.set_pixel(x, y, hair[key])
			elif x >= 16 and x <= 44 and y >= 50 and cloth.has(key):
				img.set_pixel(x, y, cloth[key])


static func _pairs(list: Array) -> Dictionary:
	var out := {}
	for p: Dictionary in list:
		var f: Array = p.get("from", [0, 0, 0])
		var t: Array = p.get("to", [0, 0, 0])
		var from := Color8(int(f[0]), int(f[1]), int(f[2])).to_html(false)
		if not out.has(from):
			out[from] = Color8(int(t[0]), int(t[1]), int(t[2]))
	return out


static func _has_colour(list: Array[Color], html: String) -> bool:
	for c in list:
		if c.to_html(false) == html:
			return true
	return false


## The 22 x 22 face of a portrait, for party frames and small chips.
static func face(race: String, cls: String, look: int = 0, grey: bool = false) -> Texture2D:
	var p := portrait(race, cls, look, grey)
	if p == null:
		return null
	var at := AtlasTexture.new()
	at.atlas = p
	at.region = Rect2(21, 20, 22, 22)
	return at


# ---------------------------------------------------------------- small builders

## A label in the pixel font. `small` uses the 5 px font; `scale` 2 or 3 makes headings.
static func label(text: String, colour: Color = RIME, small: bool = false, scale: int = 1) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_small() if small else font())
	l.add_theme_font_size_override("font_size", (FONT_SMALL_SIZE if small else FONT_SIZE) * scale)
	l.add_theme_color_override("font_color", colour)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## The same label with a one-pixel Ink shadow, readable over the world.
static func hud_label(text: String, colour: Color = RIME, small: bool = true, scale: int = 1) -> Label:
	var l := label(text, colour, small, scale)
	l.add_theme_color_override("font_shadow_color", INK)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


static func icon(key: String, size: int = 16) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(key)
	t.custom_minimum_size = Vector2(size, size)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func panel(key: String = "ui/lobby_panel", pad: int = 8) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", nine(key, pad))
	return p


## "7xKp..3fQa": the start and end of a base58 key or a hex hash.
static func short(key: String, keep: int = 4) -> String:
	if key.length() <= keep * 2 + 2:
		return key
	return key.substr(0, keep) + ".." + key.substr(key.length() - keep)


## An Explorer link on devnet: kind is "tx", "address" or "block".
static func explorer(kind: String, id: String) -> String:
	return "%s/%s/%s?cluster=devnet" % [EXPLORER, kind, id]


## mm:ss from ticks (30 a second).
static func clock(ticks: int) -> String:
	var s := maxi(0, ticks) / 30
	return "%02d:%02d" % [s / 60, s % 60]


# ---------------------------------------------------------------- the project theme

## The Theme every screen shares (project setting gui/theme/custom points at its saved copy,
## written by build_theme.gd). Type variations: Small, Caption, Title, Warm, Danger, Cold,
## Stone, Card, Slot, Row, Ghost.
static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = FONT_SIZE

	# Labels and rich text
	t.set_color("font_color", "Label", RIME)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	t.set_color("default_color", "RichTextLabel", RIME)
	_label_variation(t, "Small", font_small(), FONT_SMALL_SIZE, ICE)
	_label_variation(t, "Caption", font_small(), FONT_SMALL_SIZE, STEEL)
	_label_variation(t, "Title", font(), FONT_SIZE * 2, WHITE)
	_label_variation(t, "Warm", font_small(), FONT_SMALL_SIZE, LANTERN)
	_label_variation(t, "Danger", font_small(), FONT_SMALL_SIZE, SIGNAL)
	_label_variation(t, "Cold", font_small(), FONT_SMALL_SIZE, FROST)

	# Buttons: the four lobby button states, centred text, a light focus ring
	var pad := [7, 3, 7, 4]
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := nine("ui/lobby_button_" + state)
		sb.content_margin_left = pad[0]
		sb.content_margin_top = pad[1] + (1 if state == "pressed" else 0)
		sb.content_margin_right = pad[2]
		sb.content_margin_bottom = pad[3] - (1 if state == "pressed" else 0)
		t.set_stylebox(state, "Button", sb)
	var hover_pressed := nine("ui/lobby_button_pressed")
	hover_pressed.content_margin_left = pad[0]
	hover_pressed.content_margin_top = pad[1] + 1
	hover_pressed.content_margin_right = pad[2]
	hover_pressed.content_margin_bottom = pad[3] - 1
	t.set_stylebox("hover_pressed", "Button", hover_pressed)
	var focus := flat(Color(0, 0, 0, 0), ICE, 1)
	focus.expand_margin_left = 1
	focus.expand_margin_right = 1
	focus.expand_margin_top = 1
	focus.expand_margin_bottom = 1
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", RIME)
	t.set_color("font_hover_color", "Button", WHITE)
	t.set_color("font_pressed_color", "Button", WHITE)
	t.set_color("font_hover_pressed_color", "Button", WHITE)
	t.set_color("font_focus_color", "Button", WHITE)
	t.set_color("font_disabled_color", "Button", STEEL)
	t.set_constant("h_separation", "Button", 4)
	# Ghost: a text button with no frame (links, small actions)
	t.set_type_variation("Ghost", "Button")
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		t.set_stylebox(state, "Ghost", flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 1))
	t.set_color("font_color", "Ghost", ICE)
	t.set_color("font_hover_color", "Ghost", WHITE)
	t.set_color("font_pressed_color", "Ghost", LANTERN)
	t.set_color("font_disabled_color", "Ghost", STEEL)
	t.set_font("font", "Ghost", font_small())
	t.set_font_size("font_size", "Ghost", FONT_SMALL_SIZE)
	# Slot: a square toggle (looks, stat +, hotbar picks) on the hotbar slot frame
	t.set_type_variation("Slot", "Button")
	var slot := nine("ui/hud_hotbar_slot", 2)
	t.set_stylebox("normal", "Slot", slot)
	var slot_hover := nine("ui/hud_hotbar_slot", 2)
	slot_hover.modulate_color = Color(1.25, 1.25, 1.35)
	t.set_stylebox("hover", "Slot", slot_hover)
	var slot_on := nine("ui/lobby_button_hover", 2)
	t.set_stylebox("pressed", "Slot", slot_on)
	t.set_stylebox("hover_pressed", "Slot", slot_on)
	var slot_off := nine("ui/hud_hotbar_slot", 2)
	slot_off.modulate_color = Color(0.6, 0.6, 0.6)
	t.set_stylebox("disabled", "Slot", slot_off)
	t.set_font("font", "Slot", font_small())
	t.set_font_size("font_size", "Slot", FONT_SMALL_SIZE)

	# Panels
	t.set_stylebox("panel", "Panel", nine("ui/lobby_panel", 8))
	t.set_stylebox("panel", "PanelContainer", nine("ui/lobby_panel", 8))
	t.set_stylebox("panel", "PopupPanel", nine("ui/lobby_panel", 8))
	t.set_stylebox("panel", "TooltipPanel", nine("ui/lobby_panel", 4))
	t.set_color("font_color", "TooltipLabel", RIME)
	t.set_font("font", "TooltipLabel", font_small())
	t.set_font_size("font_size", "TooltipLabel", FONT_SMALL_SIZE)
	_panel_variation(t, "Stone", "ui/char_epitaph_stone", 10)
	_panel_variation(t, "Card", "ui/pool_card", 6)
	_panel_variation(t, "Row", "ui/pool_stake_row", 4)
	_panel_variation(t, "Frame", "ui/hud_hotbar_slot", 3)
	t.set_type_variation("Inset", "PanelContainer")
	t.set_stylebox("panel", "Inset", flat(Color(INK, 0.55), SLATE, 1, 6))

	# Text fields
	var field := nine("ui/lobby_code_field")
	field.content_margin_left = 6
	field.content_margin_right = 6
	field.content_margin_top = 3
	field.content_margin_bottom = 3
	t.set_stylebox("normal", "LineEdit", field)
	var field_focus := field.duplicate() as StyleBoxTexture
	field_focus.modulate_color = Color(1.2, 1.25, 1.35)
	t.set_stylebox("focus", "LineEdit", field_focus)
	var field_off := field.duplicate() as StyleBoxTexture
	field_off.modulate_color = Color(0.6, 0.6, 0.6)
	t.set_stylebox("read_only", "LineEdit", field_off)
	t.set_color("font_color", "LineEdit", RIME)
	t.set_color("font_placeholder_color", "LineEdit", STEEL)
	t.set_color("caret_color", "LineEdit", LANTERN)
	t.set_color("selection_color", "LineEdit", Color(STEEL, 0.8))

	# Bars (ProgressBar), scroll bars, separators
	var bar_bg := nine("ui/hud_bar_frame")
	t.set_stylebox("background", "ProgressBar", bar_bg)
	var bar_fill := StyleBoxTexture.new()
	bar_fill.texture = tex("ui/hud_fill_xp")
	bar_fill.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	bar_fill.expand_margin_left = -2
	bar_fill.expand_margin_right = -2
	bar_fill.expand_margin_top = -2
	bar_fill.expand_margin_bottom = -2
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_font("font", "ProgressBar", font_small())
	t.set_font_size("font_size", "ProgressBar", FONT_SMALL_SIZE)
	for bar: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, flat(Color(INK, 0.6), Color(0, 0, 0, 0), 0, 1))
		t.set_stylebox("grabber", bar, flat(SLATE))
		t.set_stylebox("grabber_highlight", bar, flat(STEEL))
		t.set_stylebox("grabber_pressed", bar, flat(ICE))
	var line := flat(Color(0, 0, 0, 0))
	line.border_color = SLATE
	line.border_width_top = 1
	line.content_margin_top = 1
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 6)
	t.set_constant("separation", "VBoxContainer", 3)
	t.set_constant("separation", "HBoxContainer", 4)
	return t


static func _label_variation(t: Theme, name: String, f: Font, size: int, colour: Color) -> void:
	t.set_type_variation(name, "Label")
	t.set_font("font", name, f)
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, colour)


static func _panel_variation(t: Theme, name: String, key: String, pad: int) -> void:
	t.set_type_variation(name, "PanelContainer")
	t.set_stylebox("panel", name, nine(key, pad))
