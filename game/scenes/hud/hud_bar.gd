class_name HudBar
extends Control
## A HUD bar on the hud_bar_frame 9-slice with a tiled fill strip (ui/hud_fill_*), a trail that
## shows the last loss for a moment, and optional text beside it. Presentation only.

var fill_key: String = "ui/hud_fill_health"
var frame_key: String = "ui/hud_bar_frame"
var inset: int = 2
## Where the fill sits inside the frame, as left, top, right, bottom margins; (-1) uses `inset`.
var fill_margins: Vector4i = Vector4i(-1, -1, -1, -1)
var trail_colour: Color = UiKit.RIME

var _frame: StyleBoxTexture
var _fill: Texture2D
var _fraction: float = 1.0
var _trail: float = 1.0
var _trail_hold: float = 0.0
var _marks: Array[float] = []


static func make(fill: String, width: int, height: int = 8) -> HudBar:
	var b := HudBar.new()
	b.fill_key = fill
	b.custom_minimum_size = Vector2(width, height)
	b.size = Vector2(width, height)
	return b


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = UiKit.nine(frame_key)
	_fill = UiKit.tex(fill_key)


func set_fill(key: String) -> void:
	fill_key = key
	_fill = UiKit.tex(key)
	queue_redraw()


## Vertical marks at these fractions (boss phase thresholds).
func set_marks(marks: Array[float]) -> void:
	_marks = marks
	queue_redraw()


func set_value(value: int, maximum: int) -> void:
	var f := clampf(float(value) / float(maxi(1, maximum)), 0.0, 1.0)
	if f < _fraction:
		if _trail_hold <= 0.0:
			_trail = maxf(_trail, _fraction)
		_trail_hold = 0.45
	elif f > _trail:
		_trail = f
	if not is_equal_approx(f, _fraction):
		_fraction = f
		queue_redraw()


func _process(delta: float) -> void:
	if _trail > _fraction:
		if _trail_hold > 0.0:
			_trail_hold -= delta
		else:
			_trail = maxf(_fraction, _trail - delta * 0.8)
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if _frame != null:
		draw_style_box(_frame, r)
	var inner := r.grow(-inset)
	if fill_margins.x >= 0:
		inner = Rect2(fill_margins.x, fill_margins.y, r.size.x - fill_margins.x - fill_margins.z, r.size.y - fill_margins.y - fill_margins.w)
	var w := floorf(inner.size.x * _fraction)
	var tw := floorf(inner.size.x * _trail)
	if tw > w:
		draw_rect(Rect2(inner.position + Vector2(w, 0), Vector2(tw - w, inner.size.y)), Color(trail_colour, 0.75))
	if w > 0.0 and _fill != null:
		draw_texture_rect(_fill, Rect2(inner.position, Vector2(w, inner.size.y)), true)
	for m in _marks:
		var x := inner.position.x + floorf(inner.size.x * m)
		draw_rect(Rect2(x, r.position.y + 1, 1, r.size.y - 2), UiKit.RIME)
