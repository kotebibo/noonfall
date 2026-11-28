class_name Feedback
extends Control
## What the body feels, drawn over the whole screen under the HUD's words (Controls and Feel):
## a red edge that flashes with each hit taken (stronger for a bigger hit), a slow red pulse at the
## edges while health is low, and the line above the hotbar that says why a press did nothing
## ("NO ROLL: WINDED", "SHIELD BASH READY IN 4 S", "NO ESSENCE ON Q YET"). Presentation only.

const LOW_PCT := 30              # health under this share pulses
const BANDS := 10                # the edge is drawn in bands, pixel-art fashion
const BAND_PX := 3.0
const SAY_S := 1.6

var _flash: float = 0.0          # 0..1, the hit flash
var _low: float = 0.0            # 0..1, how low health is under LOW_PCT
var _clock: float = 0.0
var _say: Label
var _said: String = ""
var _say_left: float = 0.0
var _last_error_ms: int = -10000


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_say = UiKit.hud_label("", UiKit.SIGNAL)
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_say.visible = false
	add_child(_say)


## A hit on the local delver: the edge flashes, more for a bigger share of its health.
func hurt(amount: int, max_hp: int) -> void:
	var share := float(amount) / float(maxi(1, max_hp))
	_flash = maxf(_flash, clampf(0.35 + share * 3.0, 0.35, 0.95))


## The local delver's health each tick: under LOW_PCT the edges pulse.
func health(hp: int, max_hp: int) -> void:
	var pct := float(hp) * 100.0 / float(maxi(1, max_hp))
	_low = clampf((float(LOW_PCT) - pct) / float(LOW_PCT), 0.0, 1.0) if hp > 0 else 0.0


## Why a press did nothing, over the hotbar for a moment, with the interface's error click.
func refuse(text: String) -> void:
	if text.is_empty():
		return
	_said = text
	_say.text = text
	_say.visible = true
	_say_left = SAY_S
	_say.modulate.a = 1.0
	_say.reset_size()
	_place_say()
	var now := Time.get_ticks_msec()
	if now - _last_error_ms > 400:
		_last_error_ms = now
		var d := SoundDirector.find()
		if d != null:
			d.ui("error", -10.0)


func last_refusal() -> String:
	return _said


func _place_say() -> void:
	_say.size = Vector2(size.x, 8)
	_say.position = Vector2(0, size.y - 84)


func _process(delta: float) -> void:
	_clock += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.2)
	if _say_left > 0.0:
		_say_left -= delta
		_say.modulate.a = clampf(_say_left / 0.4, 0.0, 1.0)
		if _say_left <= 0.0:
			_say.visible = false
	queue_redraw()


func _draw() -> void:
	var pulse := 0.0
	if _low > 0.0:
		# A heartbeat: two quick swells, then a rest, faster the lower health is.
		var beat := fmod(_clock * (1.0 + _low * 0.8), 1.0)
		pulse = (0.22 + 0.33 * _low) * maxf(_bump(beat, 0.0), 0.7 * _bump(beat, 0.22))
	var a := maxf(_flash * 0.75, pulse)
	if a <= 0.01:
		return
	var w := size.x
	var h := size.y
	for i in BANDS:
		var k := 1.0 - float(i) / float(BANDS)
		var c := Color(UiKit.SIGNAL, a * k * k)
		var o := float(i) * BAND_PX
		draw_rect(Rect2(o, o, w - 2.0 * o, BAND_PX), c)
		draw_rect(Rect2(o, h - o - BAND_PX, w - 2.0 * o, BAND_PX), c)
		draw_rect(Rect2(o, o + BAND_PX, BAND_PX, h - 2.0 * o - 2.0 * BAND_PX), c)
		draw_rect(Rect2(w - o - BAND_PX, o + BAND_PX, BAND_PX, h - 2.0 * o - 2.0 * BAND_PX), c)


static func _bump(t: float, at: float) -> float:
	var x := (t - at) / 0.12
	return maxf(0.0, 1.0 - x * x) if x >= -1.0 and x <= 1.0 else 0.0
