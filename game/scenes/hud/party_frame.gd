class_name PartyFrame
extends Control
## One party member at the top left: the frame (hud_party_frame), the portrait's face in its
## look, the character's name and class, a health bar, and the slot colour. A fallen member is
## greyed with the word FALLEN. Curse stacks show as a number in soul violet (Withered from 15
## with its icon, T-073), and a heal flashes the frame green with the amount (T-075).
## Presentation only: filled from Delver views by the HUD.

const W := 96
const H := 28

var slot: int = 0
var is_local: bool = false

var _frame: StyleBoxTexture
var _face: Texture2D
var _name: String = ""
var _sub: String = ""
var _hp_bar: HudBar
var _alive: bool = true
var _class_icon: Texture2D
var _curses: int = 0
var _healed: int = 0
var _healed_at: float = -10.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H)
	size = custom_minimum_size
	_frame = UiKit.nine("ui/hud_party_frame")
	_hp_bar = HudBar.make("ui/hud_fill_health", W - 34, 8)
	_hp_bar.position = Vector2(30, 16)
	add_child(_hp_bar)


func setup(d: Delver, local: bool) -> void:
	slot = d.slot
	is_local = local
	_name = fit(shown_name(d, local).to_upper(), W - 34)
	_sub = "LV %d %s" % [d.level, String(Content.class_def(d.class_id).get("name", d.class_id)).to_upper()]
	var look := int(d.sheet.get("look", 0))
	_face = UiKit.face(d.race_id, d.class_id, look)
	_class_icon = UiKit.tex("icons/" + d.class_id)
	queue_redraw()


## The judges' build names a Baseline party's delvers as people, not sheets ("You", "Isolde");
## elsewhere the sheet's own name.
const SHOWCASE_NAMES := {"vanguard": "Brannoc", "striker": "Isolde", "ranger": "Wren", "mender": "Maud", "caster": "Orrin"}


static func shown_name(d: Delver, local: bool) -> String:
	if Characters.showcase and d.name.ends_with("Baseline"):
		return "You" if local else String(SHOWCASE_NAMES.get(d.class_id, d.class_id.capitalize()))
	return d.name if not d.name.is_empty() else "Slot %d" % (d.slot + 1)


## The text cut to fit `width` in the small font, ending in ".." when cut ("VANGUARD BASEL..").
static func fit(text: String, width: float) -> String:
	var f := UiKit.font_small()
	if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.FONT_SMALL_SIZE).x <= width:
		return text
	var cut := text
	while cut.length() > 1 and f.get_string_size(cut + "..", HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.FONT_SMALL_SIZE).x > width:
		cut = cut.substr(0, cut.length() - 1)
	return cut.strip_edges() + ".."


func refresh(d: Delver) -> void:
	_hp_bar.set_value(d.hp, d.max_hp)
	var sub := "LV %d %s" % [d.level, String(Content.class_def(d.class_id).get("name", d.class_id)).to_upper()]
	if d.curses != _curses:
		_curses = d.curses
		queue_redraw()
	if Time.get_ticks_msec() / 1000.0 - _healed_at < 1.2:
		queue_redraw()
	if d.alive() != _alive or sub != _sub:
		_alive = d.alive()
		_sub = sub
		if not _alive:
			_face = UiKit.face(d.race_id, d.class_id, int(d.sheet.get("look", 0)), true)
			_hp_bar.modulate = Color(1, 1, 1, 0.35)
		queue_redraw()


func _draw() -> void:
	draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	if _face != null:
		draw_texture(_face, Vector2(3, 3))
	var colour: Color = UiKit.SLOT_COLOURS[slot % UiKit.SLOT_COLOURS.size()]
	draw_rect(Rect2(3, 25, 22, 1), colour if _alive else UiKit.STEEL)
	var f := UiKit.font_small()
	var name_colour := UiKit.WHITE if is_local else UiKit.RIME
	if not _alive:
		name_colour = UiKit.STEEL
	draw_string(f, Vector2(31, 8), _name, HORIZONTAL_ALIGNMENT_LEFT, W - 34, UiKit.FONT_SMALL_SIZE, UiKit.INK)
	draw_string(f, Vector2(30, 7), _name, HORIZONTAL_ALIGNMENT_LEFT, W - 34, UiKit.FONT_SMALL_SIZE, name_colour)
	var sub := _sub if _alive else "FALLEN"
	draw_string(f, Vector2(30, 14), sub, HORIZONTAL_ALIGNMENT_LEFT, W - 34, UiKit.FONT_SMALL_SIZE, UiKit.STEEL if _alive else UiKit.SIGNAL)
	if is_local:
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1, 1)), Color(UiKit.RIME, 0.5), false, 1.0)
	if _curses > 0 and _alive:
		var withered := _curses >= 15
		var icon := UiKit.tex("icons/status_withered" if withered else "icons/status_curse")
		if icon != null:
			draw_texture_rect(icon, Rect2(W - 13, 1, 10, 10), false)
		draw_string(f, Vector2(W - 24, 9), str(_curses), HORIZONTAL_ALIGNMENT_RIGHT, 10, UiKit.FONT_SMALL_SIZE,
				UiKit.SIGNAL if withered else UiKit.SOUL_LIGHT)
	var since := Time.get_ticks_msec() / 1000.0 - _healed_at
	if since < 1.2:
		var a := 1.0 - since / 1.2
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1, 1)), Color(UiKit.VENOM, a), false, 1.0)
		draw_string(f, Vector2(W - 30, 25), "+%d" % _healed, HORIZONTAL_ALIGNMENT_RIGHT, 26, UiKit.FONT_SMALL_SIZE, Color(UiKit.VENOM, a))


## A heal landed on this member (the heal event): the frame flashes green with the amount.
func healed(amount: int) -> void:
	_healed = amount
	_healed_at = Time.get_ticks_msec() / 1000.0
	queue_redraw()
