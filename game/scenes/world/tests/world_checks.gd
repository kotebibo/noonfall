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
const CLASSES: Array[String] = ["vanguard", "striker", "ranger", "mender", "caster"]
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
	_effects()
	_gear()
	_packs()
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


## The effect maps: every strip an entry names is in the manifest, and everything the sim can
## name has an entry (statuses, cold stages, actives, weapon families, monster and warden attacks).
func _effects() -> void:
	for key in FxBook.keys():
		var e := FxBook.entry(String(key), "fire")
		for part: String in FxBook.PARTS:
			if e.has(part):
				_check(SpriteBank.has(String(e[part])), "%s: its %s %s is in the manifest" % [key, part, e[part]])
	for status: String in ["numb", "chill", "poison", "root", "stun"]:
		_check(not FxBook.status_key(status).is_empty(), "status %s has an overlay" % status)
	for stage: String in ["shivering", "stiff", "frostbitten", "frozen"]:
		_check(FxBook.has(FxBook.cold_key(stage)), "cold stage %s has an overlay" % stage)
	for class_id: String in Content.table("classes"):
		var active: Dictionary = Content.class_def(class_id).get("active", {})
		_check(not FxBook.skill_key(String(active.get("id", ""))).is_empty(), "%s's active has an effect" % class_id)
		var weapon := Content.item(String(Content.class_def(class_id).get("weapon", "")))
		_check(FxBook.has(FxBook.weapon_key(weapon, false)), "%s's weapon has a trail" % class_id)
		_check(FxBook.tier_swap(FxBook.entry(FxBook.weapon_key(weapon, false)), 3).size() == 2, "%s's trail recolours by tier" % class_id)
	for essence: String in Content.table("essences"):
		var actives: Dictionary = Content.essence(essence).get("actives", {})
		for colour: String in actives:
			for act: Dictionary in actives[colour]:
				_check(not FxBook.skill_key(String(act.get("id", ""))).is_empty(), "active %s has an effect" % act.get("id", ""))
	var table := Content.table("monsters")
	for kind: String in table:
		var def: Dictionary = table[kind]
		for atk: Dictionary in def.get("attacks", []):
			_check(not FxBook.monster_attack_key(kind, atk, def).is_empty(), "%s's %s has an effect" % [kind, atk.get("id", "")])
		for move: String in (def.get("moves", {}) as Dictionary):
			if move in ["stalk", "leap"]:
				continue
			_check(not FxBook.boss_key(kind, move).is_empty(), "%s's %s has an effect" % [kind, move])
			_check(SpriteBank.has("boss/%s_%s" % [kind, move]), "%s's %s has a strip" % [kind, move])
	for item: String in ["impact:cut", "impact:blunt", "impact:pierce", "impact:cold", "impact:weak", "impact:resist",
			"world:item_drop_sparkle"]:
		_check(FxBook.has(item), item + " is in the maps")


## Equipment tiers: every class and animation has its overlay at tiers 2 to 5, with the
## base sheets' layout, and the overlay rule's palette has its 24 colours.
func _gear() -> void:
	for class_id: String in Content.table("classes"):
		for tier in range(2, 6):
			for anim in ANIMS:
				var base := "delver/human_%s_%s" % [class_id, anim]
				var key := SpriteBank.gear_key(base, tier)
				_check(not key.is_empty(), "%s has a tier %d overlay" % [base, tier])
				if key.is_empty():
					continue
				_check(SpriteBank.frame_size(key) == SpriteBank.frame_size(base) and SpriteBank.rows(key) == SpriteBank.rows(base)
						and SpriteBank.frames(key) == SpriteBank.frames(base), key + " has its base's layout")
	_check(SpriteBank.gear_key("delver/elf_mender_walk", 1).is_empty(), "tier 1 draws no overlay")
	var pal := SpriteBank.overlay_palette()
	_check(pal.size() == 24 and pal[0].is_equal_approx(Vector3(18, 18, 28) / 255.0), "the overlay palette starts with Ink")


## The web build's split (assets/packs.json, tools/art/web_packs.py): every file a pack or a
## stream names exists; nothing the content's own rifts draw or play waits for a pack; music
## and ambience stream.
func _packs() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AssetPacks.INDEX))
	_check(parsed is Dictionary, "packs.json reads")
	if not parsed is Dictionary:
		return
	var doc: Dictionary = parsed
	var packs: Dictionary = doc.get("packs", {})
	for pack: String in packs:
		for path: String in (packs[pack] as Dictionary).get("files", []):
			_check(ResourceLoader.exists(path), "%s's %s exists" % [pack, path])
	for path: String in (doc.get("streams", {}) as Dictionary):
		_check(FileAccess.file_exists(path), "stream %s exists" % path)
		_check(path.contains("/music/") or path.contains("/loops/"), "only music and ambience stream: " + path)
	for kind: String in Content.table("monsters"):
		for prefix: String in ["monster", "boss"]:
			var path := "res://assets/sprites/%s/%s_idle.png" % [prefix, kind]
			if ResourceLoader.exists(path):
				_check(AssetPacks.pack_of(path).is_empty(), "%s is in the first load" % path)
	for race in RACES:
		for class_id in CLASSES:
			_check(AssetPacks.pack_of("res://assets/sprites/delver/%s_%s_idle.png" % [race, class_id]).is_empty(),
					"%s %s is in the first load" % [race, class_id])
	for sound in SOUNDS:
		for path: String in ["res://assets/audio/sfx/%s.wav" % sound, "res://assets/audio/sfx/%s.ogg" % sound]:
			if FileAccess.file_exists(path):
				_check(AssetPacks.pack_of(path).is_empty(), "sound %s is in the first load" % sound)
	for looped: String in ["res://assets/audio/music/music_caves.ogg", "res://assets/audio/loops/cave_ambience.ogg"]:
		_check((doc.get("streams", {}) as Dictionary).has(looped), looped + " streams")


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
