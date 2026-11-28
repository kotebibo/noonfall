class_name HotbarSlot
extends Control
## One hotbar slot (Controls and Feel): the slot frame, the active's icon, its key above, its
## cost below, and a cooldown sweep that empties clockwise. A slot the level has not opened
## yet is drawn shut; an open slot with no essence is drawn empty. Presentation only.

const SIZE := 20

var key_text: String = ""
var icon_key: String = ""
var cost_text: String = ""
var locked: bool = false
var cooldown_left: int = 0
var cooldown_total: int = 0
var unusable: bool = false       # winded, or not enough stamina or soul
var tint: Color = Color(0, 0, 0, 0)   # the essence colour, as a corner pip

var _frame: StyleBoxTexture
var _flash: float = 0.0
var _deny: float = 0.0           # a press it refused: a red rim for a moment


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIZE, SIZE + 16)
	size = custom_minimum_size
	_frame = UiKit.nine("ui/hud_hotbar_slot")


## Called by the HUD every tick with what the slot shows.
func show_state(icon: String, cost: String, left: int, total: int, is_locked: bool, cannot: bool, colour: Color) -> void:
	if left == 0 and cooldown_left > 0:
		_flash = 0.25
	icon_key = icon
	cost_text = cost
	cooldown_left = left
	cooldown_total = total
	locked = is_locked
	unusable = cannot
	tint = colour
	queue_redraw()


## A press this slot could not answer (cooling down, short of soul, nothing bound): a red rim.
func deny() -> void:
	_deny = 0.45
	queue_redraw()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		queue_redraw()
	if _deny > 0.0:
		_deny -= delta
		queue_redraw()


func _draw() -> void:
	var f := UiKit.font_small()
	var top := 8.0
	var box := Rect2(0, top, SIZE, SIZE)
	if not key_text.is_empty():
		var kw := f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.FONT_SMALL_SIZE).x
		draw_string(f, Vector2((SIZE - kw) / 2.0 + 1, 7), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.FONT_SMALL_SIZE, UiKit.INK)
		draw_string(f, Vector2((SIZE - kw) / 2.0, 6), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.FONT_SMALL_SIZE, UiKit.ICE if not locked else UiKit.STEEL)
	draw_style_box(_frame, box)
	if _deny > 0.0:
		draw_rect(box.grow(-1), Color(UiKit.SIGNAL, clampf(_deny * 3.0, 0.0, 1.0)), false, 2.0)
	if locked:
		draw_rect(box.grow(-3), Color(UiKit.INK, 0.7))
		# a shut slot: two bars across
		draw_rect(Rect2(6, top + 9, 8, 2), UiKit.SLATE)
		return
	var tex := UiKit.tex(icon_key) if not icon_key.is_empty() else null
	if tex != null:
		var mod := Color(1, 1, 1) if not unusable else Color(0.55, 0.45, 0.5)
		draw_texture(tex, Vector2(2, top + 2), mod)
	if tint.a > 0.0:
		draw_rect(Rect2(SIZE - 5, top + 2, 3, 3), tint)
	if cooldown_left > 0 and cooldown_total > 0:
		_sweep(Vector2(SIZE / 2.0, top + SIZE / 2.0), 8.0, float(cooldown_left) / float(cooldown_total))
		var secs := str(ceili(cooldown_left / 30.0))
		var sw := f.get_string_size(secs, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.FONT_SMALL_SIZE).x
		draw_string(f, Vector2((SIZE - sw) / 2.0 + 1, top + 14), secs, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.FONT_SMALL_SIZE, UiKit.INK)
		draw_string(f, Vector2((SIZE - sw) / 2.0, top + 13), secs, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.FONT_SMALL_SIZE, UiKit.WHITE)
	if _flash > 0.0:
		draw_rect(box.grow(-2), Color(UiKit.RIME, _flash * 2.0), false, 1.0)
	if not cost_text.is_empty():
		var cw := f.get_string_size(cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.FONT_SMALL_SIZE).x
		draw_string(f, Vector2((SIZE - cw) / 2.0, top + SIZE + 7), cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.FONT_SMALL_SIZE,
				UiKit.SIGNAL if unusable else UiKit.STEEL)


## The remaining part of the cooldown as a dark pie, from twelve o'clock clockwise.
func _sweep(centre: Vector2, radius: float, remaining: float) -> void:
	var points := PackedVector2Array([centre])
	var steps := 24
	var start := -PI / 2.0 + TAU * (1.0 - remaining)
	for i in steps + 1:
		var a := start + TAU * remaining * float(i) / float(steps)
		var p := centre + Vector2(cos(a), sin(a)) * radius * 1.5
		p.x = clampf(p.x, centre.x - radius, centre.x + radius)
		p.y = clampf(p.y, centre.y - radius, centre.y + radius)
		points.append(p)
	if points.size() >= 3:
		draw_colored_polygon(points, Color(UiKit.INK, 0.72))
