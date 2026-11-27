extends SceneTree
## Checks of the world view that need no window. Run headless:
##   godot --headless --path game -s res://scenes/world/tests/world_checks.gd
## Ends with ALL WORLD CHECKS PASSED, or exits with code 1.
##  - every race and class pair has its seven strips and its portrait (C8), and the look keys
##  - every monster in the content data has the strips the renderer asks for
##  - every sound the world view plays exists
##  - the marker is the hitbox: each telegraph outline agrees with the sim's own shape test
##    (Ai.in_shape) at every whole pixel more than EDGE_PX from the drawn edge. The sim floors
##    to whole pixels, so a line reaches up to 1 px past its listed width and length.

const RACES: Array[String] = ["human", "barbarian", "dwarf", "beastfolk", "elf", "dragonkin"]
const CLASSES: Array[String] = ["vanguard", "striker", "ranger"]
const ANIMS: Array[String] = ["idle", "walk", "attack", "heavy", "roll", "cast", "death"]
const SOUNDS: Array[String] = [
	"dodge_roll", "guard_block", "bow_draw", "bow_release", "axe_swing", "twinblade_swing", "hit_flesh",
	"hit_armour", "arrow_hit", "death_sting", "shield_bash", "sidestep", "pinning_shot", "lunge",
	"glacier_charge", "frost_slam", "winter_howl", "soft_step", "snare_trap_arm", "snare_trap_snap",
	"telegraph_heavy", "telegraph_crushing", "telegraph_lethal", "sling_stone", "first_kill", "level_up",
	"essence_orb_appear", "essence_absorb", "spoils_open", "rift_clear", "wipe", "enrage", "ui_click",
	"hoarfang_roar", "hoarfang_stagger", "hoarfang_cleave", "hoarfang_charge", "hoarfang_icefall",
	"hoarfang_winter_howl", "footstep_stone_1", "footstep_stone_2", "footstep_stone_3", "footstep_snow_1",
	"footstep_snow_2", "footstep_snow_3", "cave_ambience", "music_caves", "rimehollow_wind", "music_rimehollow",
]

const EDGE_PX := 1.5

var _failures: Array[String] = []
var _checks: int = 0


func _init() -> void:
	_sheets()
	_monsters()
	_sounds()
	_hitboxes()
	if _failures.is_empty():
		print("ALL WORLD CHECKS PASSED (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("  " + f)
		printerr("%d FAILURE(S)" % _failures.size())
		quit(1)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


func _sheets() -> void:
	for race in RACES:
		for class_id in CLASSES:
			for anim in ANIMS:
				var key := "delver/%s_%s_%s" % [race, class_id, anim]
				_check(SpriteBank.has(key), key + " is in the manifest")
				_check(SpriteBank.texture(key) != null, key + " loads")
				_check(SpriteBank.rows(key) == (1 if anim == "death" else 3), key + " has its rows")
			_check(ResourceLoader.exists("res://assets/sprites/ui/portrait_%s_%s.png" % [race, class_id]),
					"portrait_%s_%s exists" % [race, class_id])
	_check(SpriteBank.look_count() == 4, "looks.json has four looks")
	var mat := SpriteBank.material(2)
	_check(mat.shader != null, "the sprite shader loads")
	_check(bool(mat.get_shader_parameter("use_look")), "a look turns the swap on")


func _monsters() -> void:
	var table := Content.table("monsters")
	for kind: String in table:
		if kind == "training_dummy":
			continue                      # drawn by code
		var prefix := "monster/" + kind if SpriteBank.has("monster/%s_idle" % kind) else "boss/" + kind
		_check(SpriteBank.has(prefix + "_idle"), kind + " has an idle strip")
		_check(SpriteBank.has(prefix + "_death"), kind + " has a death strip")
		if prefix.begins_with("monster/"):
			_check(SpriteBank.has(prefix + "_move") and SpriteBank.has(prefix + "_attack"), kind + " moves and attacks")
		else:
			_check(SpriteBank.has(prefix + "_walk") and SpriteBank.has(prefix + "_cleave"), kind + " walks and cleaves")


func _sounds() -> void:
	var board := SoundBoard.new()
	for sound in SOUNDS:
		_check(board.stream(sound) != null, "sound " + sound + " loads")
	# Looping is the import setting, as the audio manifest says (loops/ and music/ only).
	for looped: String in ["cave_ambience", "music_caves", "rimehollow_wind", "music_rimehollow"]:
		var ogg := board.stream(looped) as AudioStreamOggVorbis
		_check(ogg != null and ogg.loop, "sound " + looped + " loops")
	var wav := board.stream("hit_flesh") as AudioStreamWAV
	_check(wav != null and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, "sound hit_flesh plays once")
	board.free()


## Every attack shape in the content, at every 8th aim: the drawn outline and Ai.in_shape agree.
func _hitboxes() -> void:
	var table := Content.table("monsters")
	for kind: String in table:
		var def: Dictionary = table[kind]
		var attacks: Array = def.get("attacks", [])
		if def.has("cuff"):
			attacks = attacks + [def["cuff"]]
		for atk: Dictionary in attacks:
			var shape := String(atk.get("shape", ""))
			if not shape in ["cone", "line", "circle"]:
				continue
			for aim in range(0, 256, 8):
				_agree(kind, atk, shape, aim)


func _agree(kind: String, atk: Dictionary, shape: String, aim: int) -> void:
	var m := Monster.spawn(16, kind, 200, 200, 1, "normal")
	m.lock_x = m.x
	m.lock_y = m.y
	m.aim = aim
	var outline := TelegraphPainter._outline(shape, Vector2(200, 200), aim, GroundLayer._dims({}, atk))
	var bad := 0
	for dy in range(-110, 111):
		for dx in range(-110, 111):
			var p := Vector2(200 + dx, 200 + dy)
			var drawn := _inside_convex(p, outline)
			var hit := Ai.in_shape(m, atk, (200 + dx) << 16, (200 + dy) << 16)
			if drawn != hit and _edge_distance(p, outline) > EDGE_PX:
				bad += 1
	_check(bad == 0, "%s %s at aim %d: drawn and simulated shapes differ at %d px" % [kind, String(atk.get("id", "")), aim, bad])


## Inside a convex polygon: on the same side of every edge. (Every shape tested is convex; the
## engine's ray-cast test gives a rare false positive when its ray meets a vertex.)
static func _inside_convex(p: Vector2, poly: PackedVector2Array) -> bool:
	var side := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var c := (b - a).cross(p - a)
		if absf(c) < 0.000001:
			continue
		if side == 0.0:
			side = signf(c)
		elif signf(c) != side:
			return false
	return true


static func _edge_distance(p: Vector2, poly: PackedVector2Array) -> float:
	var best := INF
	for i in poly.size():
		var q := Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])
		best = minf(best, p.distance_to(q))
	return best
