class_name ActorSprite
extends Sprite2D
## One delver, monster or warden on screen. It shows a frame of a C8 strip chosen from the
## simulated state: rows by facing (down, side, up; side mirrored for left), the attack's
## first frame held through the telegraph, a white flash on a hit, and the death strip.
## Presentation only: it reads the Sim and never writes to it.

const KIND_DELVER := 0
const KIND_MONSTER := 1
const KIND_BOSS := 2
const KIND_DUMMY := 3
const FLASH_SECONDS := 2.0 / 30.0           # a two-frame flash at 30 ticks per second
const CORPSE_SECONDS := 3.0                 # a fallen monster lies this long, then fades
const CORPSE_FADE := 1.0
const LOCAL_OUTLINE := Color(1.0, 1.0, 1.0, 0.55)
const IMMUNE_OUTLINE := Color(1.0, 1.0, 1.0, 1.0)

var kind: int = KIND_DELVER
var prefix: String = ""                     # "delver/human_vanguard", "monster/goblin", "boss/hoarfang"
var entity: int = -1                        # delver slot or monster id
var look: int = 0
var tier: int = 1                           # the gear tier drawn over a delver (its weapon's tier)
var mat: ShaderMaterial = null
var phase: float = 0.0                      # desynchronises idle and walk cycles
var flash_until: float = -1.0
var one_shot: String = ""                   # a strip played once over the state's own (actives)
var one_shot_t0: float = 0.0
var attack_t0: float = -1.0                 # when a monster's active ticks began
var died_at: float = -1.0
var strip: String = ""                      # the strip shown now
var frame_shown: int = -1
var footstep: bool = false                  # set on the frame a walking foot lands
var fade: float = 1.0
var outline: Color = Color(1, 1, 1, 0)


func setup_delver(slot: int, race: String, class_id: String, look_index: int, gear_tier: int = 1) -> void:
	kind = KIND_DELVER
	entity = slot
	look = look_index
	tier = clampi(gear_tier, 1, 5)
	prefix = "delver/%s_%s" % [race, class_id]
	if not SpriteBank.has(prefix + "_idle"):
		prefix = "delver/human_%s" % class_id
	_common(SpriteBank.material(look))


func setup_monster(id: int, monster_kind: String) -> void:
	entity = id
	if SpriteBank.has("monster/%s_idle" % monster_kind):
		kind = KIND_MONSTER
		prefix = "monster/" + monster_kind
	elif SpriteBank.has("boss/%s_idle" % monster_kind):
		kind = KIND_BOSS
		prefix = "boss/" + monster_kind
	else:
		kind = KIND_DUMMY
		prefix = ""
	_common(SpriteBank.material(-1))


func _common(material_in: ShaderMaterial) -> void:
	mat = material_in
	material = mat
	centered = false
	region_enabled = true
	phase = float((entity * 7919) % 97) / 97.0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Shows one frame of a strip. Strips with one row (death, howl) are never mirrored.
func show_frame(key: String, row: int, frame_index: int, flip: bool) -> void:
	if not SpriteBank.has(key):
		return
	if key != strip or texture == null:
		texture = SpriteBank.texture(key)
		strip = key
		if kind == KIND_DELVER:
			SpriteBank.set_gear(mat, key, tier)
	elif kind == KIND_DELVER and tier > 1 and mat.get_shader_parameter("gear_overlay") == null:
		SpriteBank.set_gear(mat, key, tier)   # the gear pack came after the sheet
	var one_row := SpriteBank.rows(key) == 1
	var r := 0 if one_row else row
	var f := flip and not one_row
	region_rect = SpriteBank.region(key, r, frame_index)
	flip_h = f
	var size := SpriteBank.frame_size(key)
	var piv := SpriteBank.pivot(key)
	offset = Vector2(-(float(size.x) - piv.x) if f else -piv.x, -piv.y)
	footstep = frame_index != frame_shown and key.ends_with("_walk") and (frame_index == 1 or frame_index == 3)
	frame_shown = frame_index


## Changes the gear tier shown (the art preview turns through all five).
func set_tier(gear_tier: int) -> void:
	tier = clampi(gear_tier, 1, 5)
	if not strip.is_empty():
		SpriteBank.set_gear(mat, strip, tier)


func hit(clock: float) -> void:
	flash_until = clock + FLASH_SECONDS


## Plays a strip once on top of what the state would show (Shield Bash, Pinning Shot's draw,
## essence casts); a roll, a dash or a fall replaces it.
func play_once(animation: String, clock: float) -> void:
	if SpriteBank.has("%s_%s" % [prefix, animation]):
		one_shot = "%s_%s" % [prefix, animation]
		one_shot_t0 = clock


func apply_material(clock: float) -> void:
	mat.set_shader_parameter("flash", 1.0 if clock < flash_until else 0.0)
	mat.set_shader_parameter("outline_color", outline)
	mat.set_shader_parameter("fade", fade)


# ------------------------------------------------------------------ delvers

func animate_delver(d: Delver, moving: bool, clock: float, alpha: float, local: bool) -> void:
	var face := SpriteBank.facing(d.aim)
	var t := clock + phase
	outline = IMMUNE_OUTLINE if d.immune() else (LOCAL_OUTLINE if local else Color(1, 1, 1, 0))
	fade = 0.4 if d.unseen_ticks > 0 else 1.0
	if not d.alive():
		if died_at < 0.0:
			died_at = clock
			one_shot = ""
		var death := prefix + "_death"
		show_frame(death, 0, SpriteBank.once_frame(death, clock - died_at), false)
		outline = Color(1, 1, 1, 0)
		apply_material(clock)
		return
	died_at = -1.0
	var attack := prefix + "_attack"
	var roll := prefix + "_roll"
	match d.state:
		Delver.ST_DODGE:
			one_shot = ""
			var f := SpriteBank.facing(d.dodge_dir)
			show_frame(roll, f.x, _progress(roll, d.state_ticks, alpha, Delver.DODGE_TICKS), f.y == 1)
		Delver.ST_SIDESTEP:
			one_shot = ""
			var f := SpriteBank.facing(d.move_dir)
			show_frame(roll, f.x, _progress(roll, d.state_ticks, alpha, int(d.active.get("ticks", 12))), f.y == 1)
		Delver.ST_LUNGE, Delver.ST_CHARGE:
			one_shot = ""
			var f := SpriteBank.facing(d.dash_dir)
			show_frame(attack, f.x, 2, f.y == 1)
		Delver.ST_WINDUP:
			one_shot = ""
			show_frame(attack, face.x, 0, face.y == 1)
		Delver.ST_ACTIVE:
			show_frame(attack, face.x, 1, face.y == 1)
		Delver.ST_RECOVER:
			show_frame(attack, face.x, 2 if d.state_ticks * 2 < maxi(1, d.recovery) else 3, face.y == 1)
		_:
			_idle_delver(d, moving, clock, t, face)
	apply_material(clock)


func _idle_delver(d: Delver, moving: bool, clock: float, t: float, face: Vector2i) -> void:
	if not one_shot.is_empty() and clock - one_shot_t0 < SpriteBank.length(one_shot):
		show_frame(one_shot, face.x, SpriteBank.once_frame(one_shot, clock - one_shot_t0), face.y == 1)
		return
	one_shot = ""
	var heavy := prefix + "_heavy"
	if d.guarding or d.guard_held > 0:
		# The Vanguard's heavy strip is Guard: raised over the first frames, then held.
		show_frame(heavy, face.x, clampi(d.guard_held - 1, 0, SpriteBank.frames(heavy) - 1), face.y == 1)
	elif d.guard_lower > 0:
		show_frame(heavy, face.x, clampi(d.guard_lower - 1, 0, SpriteBank.frames(heavy) - 1), face.y == 1)
	elif moving:
		var walk := prefix + "_walk"
		show_frame(walk, face.x, SpriteBank.loop_frame(walk, t), face.y == 1)
	else:
		var idle := prefix + "_idle"
		show_frame(idle, face.x, SpriteBank.loop_frame(idle, t), face.y == 1)


## The frame of a strip spread evenly over `total` ticks, `ticks` of them done (the displayed
## moment lies between the previous tick and this one).
static func _progress(key: String, ticks: int, alpha: float, total: int) -> int:
	var p := (float(ticks) - 1.0 + alpha) / float(maxi(1, total))
	return clampi(int(floor(p * float(SpriteBank.frames(key)))), 0, SpriteBank.frames(key) - 1)


# ------------------------------------------------------------------ monsters

func animate_monster(m: Monster, moving: bool, clock: float, _alpha: float) -> void:
	var face := SpriteBank.facing(m.aim)
	var t := clock + phase
	outline = Color(1, 1, 1, 0)
	offset_wobble(0.0)
	if kind == KIND_DUMMY:
		fade = _corpse_fade(m, clock)
		queue_redraw()
		apply_material(clock)
		return
	if not m.alive():
		if died_at < 0.0:
			died_at = clock
		var death := prefix + "_death"
		show_frame(death, 0, SpriteBank.once_frame(death, clock - died_at), false)
		fade = _corpse_fade(m, clock)
		apply_material(clock)
		return
	fade = 1.0
	if m.state != Monster.ST_ACTIVE and m.state != Monster.ST_RECOVER:
		attack_t0 = -1.0
	match m.state:
		Monster.ST_WINDUP:
			# The wind-up pose: the attack strip's first frame, held through the telegraph.
			var key := _attack_key(m)
			show_frame(key, face.x, 0, face.y == 1)
		Monster.ST_ACTIVE, Monster.ST_RECOVER:
			if attack_t0 < 0.0:
				attack_t0 = clock
			var key := _attack_key(m)
			var f := mini(1 + int(floor((clock - attack_t0) * SpriteBank.fps(key))), SpriteBank.frames(key) - 1)
			show_frame(key, face.x, f, face.y == 1)
		Monster.ST_STAGGER:
			if kind == KIND_BOSS and SpriteBank.has(prefix + "_stagger"):
				show_frame(prefix + "_stagger", 0, SpriteBank.loop_frame(prefix + "_stagger", t), false)
			else:
				show_frame(prefix + "_idle", face.x, 0, face.y == 1)
				offset_wobble(1.0 if int(clock * 20.0) % 2 == 0 else -1.0)
		_:
			var move := prefix + ("_walk" if kind == KIND_BOSS else "_move")
			if moving:
				show_frame(move, face.x, SpriteBank.loop_frame(move, t), face.y == 1)
			else:
				show_frame(prefix + "_idle", face.x, SpriteBank.loop_frame(prefix + "_idle", t), face.y == 1)
	apply_material(clock)


## A staggered monster without a stagger strip rocks on its feet.
func offset_wobble(dx: float) -> void:
	skew = dx * 0.08


func _corpse_fade(m: Monster, clock: float) -> float:
	if m.alive():
		died_at = -1.0
		return 1.0
	if died_at < 0.0:
		died_at = clock
	var gone := clock - died_at - CORPSE_SECONDS
	return clampf(1.0 - gone / CORPSE_FADE, 0.0, 1.0)


## The strip of the attack under way. A monster has "attack" and may have "attack2" for its
## second kind of attack; a warden or lord has one strip per move ("boss/hoarfang_icefall").
func _attack_key(m: Monster) -> String:
	if kind != KIND_BOSS:
		var fx_key := FxBook.monster_attack_key(m.kind, m.attack(), m.def)
		if fx_key.ends_with(":attack2") and SpriteBank.has(prefix + "_attack2"):
			return prefix + "_attack2"
		return prefix + "_attack"
	var id := String(WorldView.attack_of(m).get("id", ""))
	if SpriteBank.has("%s_%s" % [prefix, id]):
		return "%s_%s" % [prefix, id]
	return prefix + "_idle"


# ------------------------------------------------------------------ the training dummy

## The training dummy has no sheet: a post, a crossbar and a straw target, in the palette.
func _draw() -> void:
	if kind != KIND_DUMMY:
		return
	draw_rect(Rect2(-1, -18, 3, 18), Pal.LEATHER)
	draw_rect(Rect2(-1, -18, 1, 18), Pal.TAN)
	draw_rect(Rect2(-8, -15, 17, 3), Pal.BARK)
	draw_rect(Rect2(-8, -15, 17, 1), Pal.LEATHER)
	draw_circle(Vector2(0.5, -21), 7.0, Pal.INK)
	draw_circle(Vector2(0.5, -21), 6.0, Pal.TAN)
	draw_circle(Vector2(0.5, -21), 4.0, Pal.FAIR)
	draw_circle(Vector2(0.5, -21), 2.0, Pal.BRICK)
