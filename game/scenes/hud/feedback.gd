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
## The words for a status that stops an action, where its id is not the word a player reads.
const STOP_WORDS := {"root": "rooted", "heavy_poison": "heavy poison", "paralysis": "paralysed", "stun": "stunned",
		"pin": "pinned", "fallen": "fallen in"}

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


# ---------------------------------------------------------------- why a press did nothing

## Why a press of `action` did nothing for this delver now, in words, or "" when nothing explains it.
static func why_nothing(sim: Sim, d: Delver, action: String, page: bool) -> String:
	if not d.alive():
		return ""
	if d.st.stops("input") or d.hitstun_ticks > 0:
		return "REELING: NO ACTION UNTIL IT PASSES" if d.hitstun_ticks > 0 else "HELD FAST: NO ACTION"
	var busy := d.state in [Delver.ST_WINDUP, Delver.ST_ACTIVE, Delver.ST_RECOVER]
	match action:
		"dodge":
			if d.winded:
				return "NO ROLL: WINDED.  LET THE GREEN BAR REFILL"
			if d.stamina() < sim.dodge_cost(d):
				return "NO ROLL: A ROLL COSTS %d STAMINA" % sim.dodge_cost(d)
			if d.st.stops("roll"):
				return "NO ROLL: %s" % _stopping(d, "roll")
			if busy:
				return "NO ROLL MID-SWING: ROLL BEFORE OR AFTER THE SWING"
			if d.state == Delver.ST_DODGE or sim.tick < d.roll_ready:
				return "TOO SOON FOR ANOTHER ROLL"
			return ""
		"skill_3":
			var a := d.active
			var aname := String(a.get("name", String(a.get("id", "")).replace("_", " "))).to_upper()
			if d.active_cd > 0:
				return "%s READY IN %d S" % [aname, ceili(d.active_cd / 30.0)]
			if d.winded:
				return "%s: WINDED" % aname
			var cost := int(a.get("cost", 0))
			var soul := String(a.get("resource", "stamina")) == "soul"
			if (d.soul if soul else d.stamina()) < cost:
				return "%s COSTS %d %s" % [aname, cost, "SOUL" if soul else "STAMINA"]
			if d.st.stops("skill"):
				return "%s: %s" % [aname, _stopping(d, "skill")]
			if busy:
				return "%s: MID-SWING" % aname
			if String(a.get("kind", "")) == "heal":
				return "%s: NO ALLY IN REACH TO MEND" % aname
			return ""
		"skill_1", "skill_2", "skill_4":
			var i := Hints.ESSENCE_ACTIONS.find(action)
			var place := i + (Delver.BAR_KEYS.size() if page else 0)
			var key := InputCapture.key_name(action)
			if place >= d.level:
				return "THIS SLOT OPENS AT LEVEL %d" % (place + 1)
			if place >= d.bar.size():
				return "NO ESSENCE ON %s YET: ABSORB AN ORB TO FILL IT" % key
			var bound: Dictionary = d.bar[place]
			var act: Dictionary = bound.get("active", {})
			var aname := String(act.get("name", String(act.get("id", "")).replace("_", " "))).to_upper()
			var left := d.bar_cd[place] if place < d.bar_cd.size() else 0
			if left > 0:
				return "%s READY IN %d S" % [aname, ceili(left / 30.0)]
			if d.soul < int(act.get("cost", 0)):
				return "%s COSTS %d SOUL (YOU HAVE %d)" % [aname, int(act.get("cost", 0)), d.soul]
			if d.st.stops("skill"):
				return "%s: %s" % [aname, _stopping(d, "skill")]
			if busy:
				return "%s: MID-SWING" % aname
			return ""
		"heavy_guard":
			if int(d.weapon.get("guard", 0)) == 1:
				return "NO GUARD: WINDED" if d.winded else ""
			if d.winded:
				return "NO HEAVY: WINDED"
			return ""
	return ""


## The status that stops `what` (roll, skill), in words.
static func _stopping(d: Delver, what: String) -> String:
	for r: Dictionary in Status.rows():
		var id := String(r["id"])
		if d.st.has(id) and (r.get("stops", []) as Array).has(what):
			return String(STOP_WORDS.get(id, id.replace("_", " "))).to_upper()
	return "NOT NOW"
