extends SceneTree
## Checks of the world view that need no window. Run headless:
##   godot --headless --path game -s res://scenes/world/tests/world_checks.gd
## Ends with ALL WORLD CHECKS PASSED, or exits with code 1.
##  - every race and class pair has its seven strips and its portrait (C8), and the look keys
##  - every monster in the content data has the strips the renderer asks for
##  - every sound the world view plays exists, and cues.json covers the game: a voice for every
##    monster the content or the art names, the sounds of every boss, music and ambience for every
##    floor and rift, both intensities of each fight theme on one bar grid, a row with a visual twin
##    for every event type the sim emits, and volume settings that persist
##  - the Bell's clock (T-072, C12): the next Bell and its gate from the clock, a Bell descent's
##    floor clock from the sim's views (the worked example: through the gate at 4:00, the HUD starts
##    at 8:00), amber and red, and exactly ten tolls in the last 300 ticks
##  - the dark and its lights (T-149): the pass's rule test agrees with Sim.is_lit on Floor 1's floor,
##    the walls it lights round a lit room hold no walkable floor outside the rooms, the wall torches
##    and braziers stand on wall faces of lit rooms only, the same each time from the floor's seed, and
##    their light and every effect's never counts for the rule; a body takes far less of the mood than
##    the ground, all of the rule's dark, and the Darkness setting never lightens the rule's dark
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
	_cues()
	_bell_clock()
	_effects()
	_gear()
	_packs()
	_hitboxes()
	_controls()
	_lighting()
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
			# A boss's attack strips are its moves' (checked with their effects below); every boss walks and staggers.
			_check(SpriteBank.has(prefix + "_walk") and SpriteBank.has(prefix + "_stagger"), kind + " walks and staggers")
	# T-074: every monster the art draws renders from the manifest alone (no per-monster code).
	var fam: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/families.json"))
	if fam is Dictionary:
		var families: Dictionary = (fam as Dictionary).get("families", {})
		for f: String in families:
			for id: String in families[f]:
				for anim: String in ["idle", "move", "attack", "death"]:
					_check(SpriteBank.has("monster/%s_%s" % [id, anim]), "%s (%s) has its %s strip" % [id, f, anim])
				var a := ActorSprite.new()
				a.setup_monster(100, id)
				_check(a.kind == ActorSprite.KIND_MONSTER, "%s draws as a monster from its sheet" % id)
				a.free()
		var groups: Dictionary = (fam as Dictionary).get("bosses", {})
		for g: String in groups:
			for id: String in groups[g]:
				_check(SpriteBank.has("boss/%s_idle" % id) and SpriteBank.has("boss/%s_death" % id), "boss %s has idle and death" % id)
	# A monster the art has not drawn yet is a labelled placeholder, not the training dummy (one warning is expected).
	var p := ActorSprite.new()
	p.setup_monster(101, "check_no_such_monster")
	_check(p.kind == ActorSprite.KIND_PLACEHOLDER, "a monster with no sheet draws as a labelled placeholder")
	p.free()
	var dummy := ActorSprite.new()
	dummy.setup_monster(102, "training_dummy")
	_check(dummy.kind == ActorSprite.KIND_DUMMY, "the training dummy is drawn by code")
	dummy.free()


func _sounds() -> void:
	for sound in SOUNDS:
		_check(SoundBoard.load_sound(sound) != null, "sound " + sound + " loads")
	# Looping is the import setting, as the audio manifest says (loops/ and music/ only).
	for looped: String in ["cave_ambience", "music_caves", "rimehollow_wind", "music_rimehollow"]:
		var ogg := SoundBoard.load_sound(looped) as AudioStreamOggVorbis
		_check(ogg != null and ogg.loop, "sound " + looped + " loops")
	var wav := SoundBoard.load_sound("hit_flesh") as AudioStreamWAV
	_check(wav != null and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, "sound hit_flesh plays once")


## cues.json against the content, the art and the sim (T-078).
func _cues() -> void:
	var doc := Cues.doc()
	for sec: String in ["voices", "families", "bosses", "places", "fights", "stingers", "ui", "moments", "events", "clock", "buses"]:
		_check(doc.has(sec), "cues.json has " + sec)
	# Every monster speaks: the content's and every id the art draws.
	var kinds: Dictionary = {}
	for kind: String in Content.table("monsters"):
		if kind != "training_dummy":
			kinds[kind] = String(Content.monster(kind).get("family", ""))
	var fam: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/families.json"))
	var bosses: Array = []
	if fam is Dictionary:
		var families: Dictionary = (fam as Dictionary).get("families", {})
		for f: String in families:
			for id: String in families[f]:
				kinds[id] = f
		var groups: Dictionary = (fam as Dictionary).get("bosses", {})
		for group: String in groups:
			bosses.append_array(groups[group])
	for kind: String in kinds:
		if Cues.is_boss(kind) or bosses.has(kind):
			continue
		_check(Cues.section("voices").has(kind), "%s has a voice row" % kind)
		for move in Cues.MOVES:
			var v := Cues.voice(kind, move, String(kinds[kind]), 5)
			_check(SoundBoard.load_sound(String(v.get("sound", ""))) != null, "%s's %s (%s) loads" % [kind, move, v.get("sound", "")])
			var pitch := float(v.get("pitch", 0.0))
			_check(pitch > 0.5 and pitch < 1.5, "%s plays at a sane pitch" % kind)
	for kind: String in Content.table("monsters"):
		if Content.monster(kind).get("behaviour", "") == "warden":
			bosses.append(kind)
	for boss: String in bosses:
		_check(Cues.is_boss(boss), "boss %s has a row" % boss)
		for move: String in ["roar", "death"]:
			_check(SoundBoard.load_sound(Cues.boss_sound(boss, move)) != null, "boss %s's %s loads" % [boss, move])
		_check(Cues.fight_kind(boss) in ["warden", "lord"], "boss %s has a fight theme" % boss)
	for move: String in (Content.monster("hoarfang").get("moves", {}) as Dictionary):
		if move in ["stalk", "leap"]:
			continue
		_check(SoundBoard.load_sound(SoundBoard.voice("hoarfang", move)) != null, "Hoarfang's %s has a sound" % move)
	# Every floor and rift has its music and ambience, looping.
	var floors: Array = []
	for f: String in Content.table("floors"):
		floors.append(int((Content.table("floors")[f] as Dictionary).get("number", 0)))
	for n in range(1, 12):
		if not floors.has(n):
			floors.append(n)
	for n: int in floors:
		_place_loops("floor %d" % n, Cues.floor_place(n))
	for r: String in Content.table("rifts"):
		_place_loops("rift " + r, Cues.rift_place(r))
	for r: String in ["bastion_of_echoes", "burning_court", "gilded_ruin", "iron_barrow", "pale_sanctum",
			"sanguine_bastion", "verdigris_shaft", "winter_court"]:
		_place_loops("rift " + r, Cues.rift_place(r))
	for screen: String in ["title", "character", "lobby", "city_day", "city_eve"]:
		_check(SoundBoard.load_sound(Cues.screen_music(screen)) != null, "screen %s has music" % screen)
	# Each fight theme: two intensities of one length (one bar grid), and a tempo for the crossfade.
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(SoundBoard.MANIFEST))
	var fights := Cues.section("fights")
	for theme_name: String in fights:
		var theme: Dictionary = fights[theme_name]
		var tracks: Array = theme.get("tracks", [])
		_check(tracks.size() == 2 and int(theme.get("bpm", 0)) > 0, "fight %s has two intensities and a tempo" % theme_name)
		if tracks.size() == 2 and manifest is Dictionary:
			var secs: Array[float] = []
			for t: String in tracks:
				secs.append(float(((manifest as Dictionary).get("music/%s.ogg" % t, {}) as Dictionary).get("seconds", -1.0)))
			_check(secs[0] > 0.0 and absf(secs[0] - secs[1]) < 0.05, "fight %s's two tracks are one length" % theme_name)
	for st: String in Cues.section("stingers"):
		_check(SoundBoard.load_sound(Cues.stinger(st)) != null, "stinger %s loads" % st)
	for u: String in Cues.section("ui"):
		_check(SoundBoard.load_sound(Cues.ui(u)) != null, "interface sound %s loads" % u)
	for mo: String in Cues.section("moments"):
		_check(SoundBoard.load_sound(Cues.moment(mo)) != null, "moment %s loads" % mo)
	_check(SoundBoard.load_sound(String(Cues.clock().get("toll_sound", ""))) != null, "the floor clock's toll loads")
	# Every event type the sim emits (and every one C1 names for M2) has a row: a sound that loads,
	# or none with the reason, and a visual twin for every sound.
	var types: Dictionary = {}
	var pattern := RegEx.create_from_string("\"type\": \"([a-z_]+)\"")
	for file: String in DirAccess.get_files_at("res://sim"):
		if file.ends_with(".gd"):
			for m: RegExMatch in pattern.search_all(FileAccess.get_file_as_string("res://sim/" + file)):
				types[m.get_string(1)] = true
	for t: String in ["noonfall", "quake", "mouth", "rift_enter", "rift_leave", "collapse", "channel_refused", "claim",
			"warden_roll", "stamp_ignored"]:
		types[t] = true
	for t: String in types:
		var row := Cues.event(t)
		_check(not row.is_empty(), "event %s has a row in cues.json" % t)
		if row.is_empty():
			continue
		var snd: Variant = row.get("sound")
		if snd == null:
			_check(not String(row.get("why", "")).is_empty(), "silent event %s says why" % t)
			continue
		_check(row.get("twin") != null and not String(row.get("twin", "")).is_empty(), "event %s's sound has a visual twin" % t)
		var sound_name := String(snd)
		if not sound_name.contains(":") and not sound_name in ["swing", "skill", "telegraph", "outcome"]:
			_check(SoundBoard.load_sound(sound_name) != null, "event %s's sound %s loads" % [t, sound_name])
	# Every class's weapon swings with a sound, every class and essence active has one (T-075, T-053).
	for cid: String in Content.table("classes"):
		var cdef := Content.class_def(cid)
		var wfam := String(Content.item(String(cdef.get("weapon", ""))).get("family", ""))
		_check(Cues.section("weapons").has(wfam) and SoundBoard.load_sound(Cues.weapon_sound(wfam)) != null, "%s's %s swings with a sound" % [cid, wfam])
		var act := String((cdef.get("active", {}) as Dictionary).get("id", ""))
		_check(SoundBoard.load_sound(Cues.active_sound(act)) != null, "%s's active %s has a sound" % [cid, act])
		if int(cdef.get("playable", 0)) == 1:
			_check(CharacterRules.CLASS_TEXT.has(cid), "class %s has its card text" % cid)
	for essence: String in Content.table("essences"):
		var acts: Dictionary = Content.essence(essence).get("actives", {})
		for colour: String in acts:
			for a: Dictionary in acts[colour]:
				_check(SoundBoard.load_sound(Cues.active_sound(String(a.get("id", "")))) != null, "essence active %s has a sound" % a.get("id", ""))
	# Every trap has its icon (T-073), and the warden's rolls theirs (T-076).
	for trap: String in Content.table("traps"):
		_check(SpriteBank.has("icons/trap_" + trap), "trap %s has its icon" % trap)
	for icon: String in ["icons/roll_essence", "icons/relic_unknown", "icons/riftkey", "icons/status_curse", "icons/status_withered", "icons/status_fallen"]:
		_check(SpriteBank.has(icon), icon + " is drawn")
	# Volume settings persist.
	var path := "user://settings_check.cfg"
	var a := SoundDirector.new()
	a.settings_path = path
	a.volumes["music"] = 0.4
	a.volumes["voices"] = 0.0
	a.muted = true
	a.shake = false
	a.darkness = 0.35
	a.save_settings()
	var b := SoundDirector.new()
	b.settings_path = path
	b.load_settings()
	_check(is_equal_approx(float(b.volumes["music"]), 0.4) and float(b.volumes["voices"]) == 0.0 and b.muted and not b.shake,
			"volume settings persist")
	_check(is_equal_approx(b.darkness, 0.35) and is_equal_approx(DarkLayer.darkness_setting, 0.35), "the Darkness setting persists")
	a.free()
	b.free()
	WorldView.shake_enabled = true
	DarkLayer.darkness_setting = 1.0
	AudioServer.set_bus_mute(0, false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _bell_clock() -> void:
	# Bell 987,654 rings at 987,654 x 1,800 s; its gate is open for 300 s, then the next is due.
	var ring := 987654.0 * 1800.0
	var at_ring := BellClock.schedule(ring + 10.0)
	_check(int(at_ring["bell"]) == 987654 and bool(BellClock.gate_state(at_ring, ring + 10.0)["open"]), "the gate is open 10 s after the ring")
	var late := BellClock.schedule(ring + 400.0)
	_check(int(late["bell"]) == 987655 and not bool(BellClock.gate_state(late, ring + 400.0)["open"]), "after the gate the next Bell is due")
	_check(is_equal_approx(float(BellClock.gate_state(late, ring + 400.0)["seconds"]), 1400.0), "the next gate opens 1,400 s later")
	var floors: Array = at_ring["floors"]
	_check(not floors.is_empty() and int((floors[0] as Dictionary)["closesTs"]) == int(ring) + 720, "Floor 1 closes 12 minutes after the ring")
	var api := BellClock.from_api({"bell": 5, "ts": 9000, "gate": {"opens": 9000, "closes": 9300}, "commitment": "00", "floors": []})
	_check(String(api.get("source", "")) == "server", "GET /api/bells/next's answer is read")
	_check(BellClock.from_api({"error": "x"}).is_empty(), "an answer without a gate is not")
	# The worked example of C12: through the gate at 4:00 (offset 7,200), the HUD starts at 8:00.
	var seed := PackedByteArray()
	seed.resize(32)
	var s := Sim.create(SheetDriver.bell_config(seed, [{"slot": 0, "sheet": Content.baseline("vanguard_b1")}], 7200))
	_check(s != null and s.bell_descent(), "an offline Bell descent is a valid config")
	if s == null:
		return
	_check(BellClock.ticks_left(s) == 14400 and UiKit.clock(BellClock.ticks_left(s)) == "08:00", "the floor clock starts at 8:00")
	_check(BellClock.stage(3601) == "plain" and BellClock.stage(3600) == "amber" and BellClock.stage(1800) == "red", "amber at 3,600, red at 1,800")
	var tolls := 0
	for left in range(0, 3601):
		if BellClock.tolls(left):
			tolls += 1
	_check(tolls == 10, "ten tolls in the last 300 ticks")


func _place_loops(what: String, place: Dictionary) -> void:
	_check(not place.is_empty(), what + " has a place in cues.json")
	for layer: String in ["music", "ambience"]:
		var sound_name := String(place.get(layer, ""))
		if sound_name.is_empty():
			_check(layer == "music" and place.has("fight"), "%s has its %s" % [what, layer])
			continue
		var ogg := SoundBoard.load_sound(sound_name) as AudioStreamOggVorbis
		_check(ogg != null and ogg.loop, "%s's %s %s loads and loops" % [what, layer, sound_name])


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
	var first: Array = SOUNDS.duplicate()
	for kind: String in Content.table("monsters"):
		for move in Cues.MOVES:
			first.append(String(Cues.voice(kind, move, String(Content.monster(kind).get("family", ""))).get("sound", "")))
	for ev: String in Cues.section("events"):
		var snd: Variant = Cues.event(ev).get("sound")
		if snd is String and not String(snd).contains(":"):
			first.append(String(snd))
	first.append(String(Cues.clock().get("toll_sound", "")))
	for sound: String in first:
		for path: String in ["res://assets/audio/sfx/%s.wav" % sound, "res://assets/audio/sfx/%s.ogg" % sound]:
			if FileAccess.file_exists(path):
				_check(AssetPacks.pack_of(path).is_empty(), "sound %s is in the first load" % sound)
	for looped: String in ["res://assets/audio/music/music_caves.ogg", "res://assets/audio/loops/cave_ambience.ogg"]:
		_check((doc.get("streams", {}) as Dictionary).has(looped), looped + " streams")


## Every attack shape in the content, at every 8th aim: the drawn outline and Ai.in_shape agree.
## T-138: the bindings in play, a rebind kept and read back, the hints kept between sessions, and
## the words for a press that did nothing.
func _controls() -> void:
	InputCapture.controls_path = "user://check_controls.cfg"
	DirAccess.remove_absolute(InputCapture.controls_path)
	InputCapture.ensure_actions()
	for action: String in InputCapture.BINDINGS:
		_check(InputMap.has_action(action), "the action %s is registered" % action)
	_check(InputCapture.key_name("dodge") == "SPACE", "the roll starts on Space (got %s)" % InputCapture.key_name("dodge"))
	_check(InputCapture.key_name("attack") == "LEFT CLICK", "the attack starts on the left click")
	var v := InputEventKey.new()
	v.physical_keycode = KEY_V
	InputCapture.rebind("dodge", v)
	_check(InputCapture.key_name("dodge") == "V", "the roll rebinds to V")
	InputCapture.rebind("attack", v)
	_check(InputCapture.key_name("attack") == "V" and InputCapture.key_name("dodge") == "UNBOUND",
			"a key taken by another action leaves the first")
	for action: String in InputCapture.BINDINGS:
		InputMap.erase_action(action)
	InputCapture.ensure_actions()
	_check(InputCapture.key_name("attack") == "V", "a rebind is read back from the file")
	_check(not InputCapture.desk_events("attack").is_empty() and InputMap.action_get_events("attack").size() >= 2,
			"a rebind keeps the pad's button")
	InputCapture.reset_bindings()
	_check(InputCapture.key_name("dodge") == "SPACE" and InputCapture.key_name("attack") == "LEFT CLICK", "the defaults come back")
	DirAccess.remove_absolute(InputCapture.controls_path)
	Hints.path = "user://check_hints.cfg"
	DirAccess.remove_absolute(Hints.path)
	Hints.loaded = false
	_check(Hints.enabled() and not Hints.was_shown("roll"), "a new machine has every hint to show")
	var h := Hints.new()
	h._ready()
	h.offer("roll", ["dodge"], "ROLL", "dodge")
	h._show(h._queue.pop_front())
	h.free()
	Hints.set_enabled(false)
	Hints.loaded = false
	_check(Hints.was_shown("roll") and not Hints.enabled(), "shown hints and the switch are kept between sessions")
	Hints.reset()
	Hints.set_enabled(true)
	_check(not Hints.was_shown("roll"), "every hint can be shown again")
	DirAccess.remove_absolute(Hints.path)
	var seed := PackedByteArray()
	seed.resize(32)
	var sim := Sim.create(SheetDriver.bell_config(seed, [{"slot": 0, "sheet": Content.baseline("vanguard_b1")}], 0))
	var d := sim.delvers[0]
	d.active_cd = 100
	_check(Feedback.why_nothing(sim, d, "skill_3", false) == "SHIELD BASH READY IN 4 S", "a class skill cooling down says when it is ready")
	d.active_cd = 0
	d.winded = true
	_check(Feedback.why_nothing(sim, d, "dodge", false).begins_with("NO ROLL: WINDED"), "a winded roll says why")
	d.winded = false
	_check(Feedback.why_nothing(sim, d, "skill_4", false) == "THIS SLOT OPENS AT LEVEL 3", "a shut essence place says when it opens")
	_check(Feedback.why_nothing(sim, d, "dodge", false).is_empty(), "a roll that should go says nothing")


## T-149: the dark is presentation, and never lighter than the rule.
func _lighting() -> void:
	var seed := PackedByteArray()
	for k in 32:
		seed.append((k * 37 + 11 + 3 * 7) & 0xFF)
	var s := Sim.create(SheetDriver.bell_config(seed, [{"slot": 0, "sheet": Content.baseline("vanguard_b1")}], 0))
	_check(is_equal_approx(DarkLayer.mood_of(s), 0.8) and DarkLayer.dark_here(s), "Floor 1 is 80% dark by its mood")
	var rift := Sim.create({"seed": seed, "rift": 1, "party": [{"slot": 0, "sheet": Content.baseline("vanguard_b1")}]})
	_check(DarkLayer.mood_of(rift) == 0.0 and not DarkLayer.dark_here(rift), "a rift keeps its own look")
	# The rule's test against the sim's, at every 24th pixel of the floor's open ground.
	var lights := PackedVector3Array()
	for l in s.lights():
		lights.append(Vector3(float(int(l["x"])), float(int(l["y"])), float(int(l["radius"]))))
	var agree := 0
	var wrong: Array[String] = []
	for y in range(8, s.arena_h, 24):
		for x in range(8, s.arena_w, 24):
			if s.grid.blocked(x / Grid.TILE, y / Grid.TILE):
				continue
			var p := Vector2(x, y)
			var rooms: Array[Rect2] = []
			rooms.assign(DarkLayer.regions(s, Rect2(p - Vector2(8, 8), Vector2(16, 16)))["rooms"])
			var seen := DarkLayer.rule_seen(p, rooms, lights)
			var lit := s.is_lit(x << 16, y << 16)
			var edge := 99.0
			for l in lights:
				edge = minf(edge, absf(Vector2(l.x, l.y).distance_to(p + Vector2(0.5, 0.5)) - l.z))
			if lit and seen < 1.0 or not lit and seen >= 1.0 and edge > 2.0:
				wrong.append("%d,%d" % [x, y])
			else:
				agree += 1
	_check(wrong.is_empty() and agree > 1000, "the pass's rule agrees with Sim.is_lit at %d points (wrong at %s)" % [agree, ", ".join(wrong.slice(0, 5))])
	# The walls round a lit room hold no walkable floor that is not a lit room, a corridor or an unlit room.
	var leaks: Array[String] = []
	for r: Dictionary in s.layout.get("rooms", []):
		if not bool(r.get("lit", false)):
			continue
		var view := Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"])).grow(64.0)
		var reg := DarkLayer.regions(s, view)
		for sh: Rect2 in reg["shells"]:
			for ty in range(int(sh.position.y) / Grid.TILE, int(sh.end.y) / Grid.TILE):
				for tx in range(int(sh.position.x) / Grid.TILE, int(sh.end.x) / Grid.TILE):
					if s.grid.blocked(tx, ty):
						continue
					var c := Vector2(tx * Grid.TILE + 8, ty * Grid.TILE + 8)
					if not view.has_point(c):
						continue            # the pass is given the regions of what it draws only
					var covered := false
					for rect: Rect2 in reg["rooms"] + reg["floors"]:
						if rect.has_point(c):
							covered = true
					if not covered:
						leaks.append("%d,%d" % [tx, ty])
	_check(leaks.is_empty(), "the walls lit round a lit room hold no unlit floor (%s)" % ", ".join(leaks.slice(0, 5)))
	# The wall torches and braziers: on wall faces of lit rooms only, from the seed, the same each time.
	var tiles := TileLayer.new()
	tiles.configure(s.arena_w, s.arena_h, WorldView.wall_tiles(s), WorldView.atlas_of(s))
	var walls := WallLights.new()
	walls.build(s, tiles)
	var first := walls.pieces.duplicate(true)
	walls.build(s, tiles)
	_check(first == walls.pieces, "the wall lights are placed the same each time from the floor's seed")
	_check(walls.pieces.size() >= 30, "Floor 1's lit rooms have their wall lights (%d)" % walls.pieces.size())
	var bad: Array[String] = []
	var spots := {}
	var braziers := 0
	for p: Dictionary in walls.pieces:
		var foot: Vector2 = p["foot"]
		var tx := int(foot.x) / Grid.TILE
		var fy := int(foot.y) / Grid.TILE
		if not (s.grid.blocked(tx, fy) and s.grid.blocked(tx, fy - 1) and not s.grid.blocked(tx, fy + 1)) or spots.has(Vector2i(tx, fy)):
			bad.append("%d,%d" % [tx, fy])
		spots[Vector2i(tx, fy)] = true
		if not s.is_lit(int(foot.x) << 16, (int(foot.y) + 8) << 16):
			bad.append("unlit %d,%d" % [tx, fy])
		if String(p["key"]) == WallLights.BRAZIER:
			braziers += 1
	_check(bad.is_empty(), "every wall light hangs on a lit room's wall face, never on floor (%s)" % ", ".join(bad.slice(0, 5)))
	_check(braziers > 0 and braziers < walls.pieces.size(), "rooms take both torches and braziers (%d braziers)" % braziers)
	var eye := walls.lights(0.0, Rect2(0, 0, s.arena_w, s.arena_h))
	_check(eye.size() == walls.pieces.size() and eye.all(func(l: Dictionary) -> bool: return float(l["rule"]) == 0.0),
			"a wall light lifts the mood only, never the rule")
	for key: String in [WallLights.TORCH, WallLights.BRAZIER]:
		_check(SpriteBank.has(key) and SpriteBank.info(key).has("light") and SpriteBank.frames(key) >= 4, key + " is drawn, animated, with its light")
	var map := FxLayer.light_map()
	var missing := map.keys().filter(func(k: String) -> bool: return not SpriteBank.has(k))
	_check(map.size() > 50 and missing.is_empty(), "every effect light names a strip (%d lights; missing %s)" % [map.size(), str(missing.slice(0, 3))])
	for k: String in ["fx/frost_burst", "fx/status_burning", "fx/brazier_flame"]:
		_check(map.has(k), k + " gives light")
	_check(String((map.get("fx/frost_burst", {}) as Dictionary).get("colour", "")) == "frost", "frost gives a cold light")
	walls.free()
	tiles.free()
	# A body in the mood's dark keeps far more light than the ground; the rule's dark is all or nothing
	# for it, and the Darkness setting lightens the mood only.
	var layer := DarkLayer.new()
	layer._active = true
	layer._rule = true
	layer._mood = 0.8
	var room := Rect2(0, 0, 200, 200)
	layer._rooms.assign([room])
	var ground := layer.ground_shade(Vector2(100, 100))
	var body := layer.body_shade(Vector2(100, 100))
	_check(is_equal_approx(ground.a, 0.8) and body.a < 0.35, "a body in the mood's dark keeps its light (ground %.2f, body %.2f)" % [ground.a, body.a])
	_check(layer.rim_at(Vector2(100, 100), body).a > 0.2, "a body in the mood's dark has its cold rim")
	var outside := layer.body_shade(Vector2(400, 400))
	_check(is_equal_approx(outside.a, DarkLayer.RULE_ALPHA) and layer.rim_at(Vector2(400, 400), outside).a == 0.0,
			"a body the rule hides is as dark as the ground, with no rim")
	layer._mood = 0.0
	_check(is_equal_approx(layer.body_shade(Vector2(400, 400)).a, DarkLayer.RULE_ALPHA) and layer.body_shade(Vector2(100, 100)).a == 0.0,
			"the Darkness setting lightens the mood, never the rule's dark")
	layer.mask.free()
	layer.free()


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
