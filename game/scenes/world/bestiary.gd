extends Node2D
## The bestiary: every monster family, every boss and every effect in the engine, with the
## attack effects played from the art's maps exactly as a run plays them (FxLayer, FxBook).
## Pages: each monster family (idle turning, move, attack and its effect, second attack and
## its effect, death), each warden and lord (every move in turn with its effect, against a
## target), Hoarfang's hall (the Winter Howl's warning with the pillars' lee, Icefall), then
## the impacts, the status overlays, the weapon trails by tier, the essence skills and the
## world effects. Everything is looked up by id from the manifest and the maps, so new art
## shows up here with no code.
##   godot --path game res://scenes/world/bestiary.tscn               (Left / Right: page)
##   ... -- --page boss:hoarfang                                       (open a page by name or number)
##   ... -- --all-shots ../build/shots/bestiary                        (one PNG per page, then quit)

## Esc: the player is done with the book (main shows the title again).
signal closed()

const FAMILIES := "res://assets/sprites/families.json"
const PER_PAGE := 6
const COL_W := 104.0
const CYCLE := 1.8                 # seconds between a monster's swings
const MOVE_GAP := 0.9              # seconds after a boss move's strip before the next move
const SHOT_WAIT := 2.2
const TARGET_ID := 9000
const TARGET_DX := 120.0

var _pages: Array[Dictionary] = []   # {name, kind: family|boss|hall|grid, ...}
var _page: int = 0
var _clock: float = 0.0
var _root: Node2D = null
var _fx: FxLayer = null
var _marks: Node2D = null
var _tiles: TileLayer = null
var _slots: Array[Dictionary] = []   # what animates on the page
var _labels: Array[Dictionary] = []
var _hall: Dictionary = {}           # the hall page: rect, pillars, origin
var _next_id: int = 100
var _shot_mode: bool = false         # --all-shots: every slot in step, each page shot mid-effect


func _ready() -> void:
	_tiles = TileLayer.new()
	_tiles.margin = Vector3i(0, 0, 0)
	add_child(_tiles)
	_root = Node2D.new()
	_root.y_sort_enabled = true
	add_child(_root)
	_fx = FxLayer.new()
	add_child(_fx)
	_marks = Node2D.new()
	add_child(_marks)
	_marks.draw.connect(_draw_marks)
	_make_pages()
	var args := OS.get_cmdline_user_args()
	var at := args.find("--page")
	if at >= 0 and at + 1 < args.size():
		_page = _find_page(args[at + 1])
	_open(_page)
	var shots := args.find("--all-shots")
	if shots >= 0 and shots + 1 < args.size():
		_shot_mode = true
		_shoot_all(args[shots + 1])


func _exit_tree() -> void:
	WorldView.release_caches()


# ------------------------------------------------------------------ the pages

func _make_pages() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FAMILIES))
	var doc: Dictionary = parsed if parsed is Dictionary else {}
	var families: Dictionary = doc.get("families", {})
	for family: String in families:
		var ids: Array = families[family]
		var pages := ceili(float(ids.size()) / float(PER_PAGE))
		for p in pages:
			_pages.append({"name": "family:%s%s" % [family, "" if pages == 1 else ":%d" % (p + 1)], "kind": "family",
					"title": "%s%s" % [family.capitalize(), "" if pages == 1 else " (%d of %d)" % [p + 1, pages]],
					"ids": ids.slice(p * PER_PAGE, (p + 1) * PER_PAGE)})
	var bosses: Dictionary = doc.get("bosses", {})
	for group: String in bosses:
		for id: String in bosses[group]:
			_pages.append({"name": "boss:" + id, "kind": "boss", "id": id, "title": "%s (%s)" % [id.capitalize(), group.trim_suffix("s")]})
	_pages.append({"name": "hall:hoarfang", "kind": "hall", "id": "hoarfang", "title": "Hoarfang's hall: Winter Howl and Icefall"})
	_grid_pages("impacts", "impact:", false)
	_grid_pages("statuses", "status:", true)
	_grid_pages("trails", "weapon:", false)
	_grid_pages("essence skills", "skill:", false)
	_grid_pages("world", "world:", false)


## Effects of one prefix, 24 to a page, each played over a stand-in delver.
func _grid_pages(title: String, prefix: String, on_body: bool) -> void:
	var keys := FxBook.keys_of(prefix)
	var playable: Array[String] = []
	for k in keys:
		var e := FxBook.entry(k, "fire")
		for part: String in FxBook.PARTS:
			if e.has(part):
				playable.append(k)
				break
	var per := 24
	var pages := ceili(float(playable.size()) / float(per))
	for p in pages:
		_pages.append({"name": "%s:%d" % [title.replace(" ", "_"), p + 1], "kind": "grid", "on_body": on_body,
				"title": "%s%s" % [title.capitalize(), "" if pages == 1 else " (%d of %d)" % [p + 1, pages]],
				"keys": playable.slice(p * per, (p + 1) * per)})


func _find_page(name: String) -> int:
	if name.is_valid_int():
		return clampi(int(name), 0, _pages.size() - 1)
	for i in _pages.size():
		if String(_pages[i]["name"]) == name or String(_pages[i]["name"]).begins_with(name):
			return i
	return 0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		match (event as InputEventKey).keycode:
			KEY_RIGHT, KEY_D, KEY_PAGEDOWN:
				_open((_page + 1) % _pages.size())
			KEY_LEFT, KEY_A, KEY_PAGEUP:
				_open((_page - 1 + _pages.size()) % _pages.size())
			KEY_ESCAPE:
				closed.emit()


## Turns `by` pages on (or back): the on-screen buttons.
func step(by: int) -> void:
	if not _pages.is_empty():
		_open((_page + by + _pages.size()) % _pages.size())


func _open(index: int) -> void:
	_page = index
	for child in _root.get_children():
		child.queue_free()
	_fx.clear()
	_fx.stage.clear()
	_slots.clear()
	_labels.clear()
	_hall.clear()
	_clock = 0.0
	var page := _pages[_page]
	_tiles.configure(640, 360, [], "rimehollow" if String(page["kind"]) == "hall" else "lantern_caves")
	_tiles.set_doors([])
	_label("%s   %d / %d   (Left, Right: page.  Esc: back)" % [String(page["title"]), _page + 1, _pages.size()], Vector2(8, 11), Pal.RIME, true)
	match String(page["kind"]):
		"family":
			_family(page["ids"])
		"boss":
			_boss(String(page["id"]))
		"hall":
			_hall_page(String(page["id"]))
		"grid":
			_grid(page["keys"], bool(page["on_body"]))


func _actor(kind: String, at: Vector2) -> ActorSprite:
	var s := ActorSprite.new()
	_next_id += 1
	s.setup_monster(_next_id, kind)
	s.position = at
	s.set_meta("aim", 0)
	_root.add_child(s)
	_fx.stage[_next_id] = s
	return s


func _delver(race: String, class_id: String, at: Vector2, id: int = -1) -> ActorSprite:
	var s := ActorSprite.new()
	if id < 0:
		_next_id += 1
		id = _next_id
	s.setup_delver(id, race, class_id, 0, 1)
	s.position = at
	s.set_meta("aim", 128)
	_root.add_child(s)
	_fx.stage[id] = s
	return s


func _label(text: String, at: Vector2, colour: Color, big: bool = false, centred: bool = false) -> void:
	_labels.append({"text": text, "at": at, "colour": colour, "big": big, "centred": centred})


# ------------------------------------------------------------------ a monster family

## Columns of monsters; rows: idle turning and moving, the attack with its effect, the second
## attack with its effect (when it has one), and the death.
func _family(ids: Array) -> void:
	var rows: Array[String] = ["idle", "move", "attack", "attack2", "death"]
	var row_y: Array[float] = [70.0, 128.0, 196.0, 268.0, 336.0]
	for r in rows.size():
		_label(rows[r], Vector2(4, row_y[r] - 20), Pal.IRON)
	for i in ids.size():
		var id := String(ids[i])
		var x := 70.0 + float(i) * COL_W
		_label(id.replace("_", " "), Vector2(x, 30), Pal.ICE, false, true)
		for r in rows.size():
			var anim := rows[r]
			var strip := "monster/%s_%s" % [id, anim]
			if not SpriteBank.has(strip):
				continue
			var s := _actor(id, Vector2(x, row_y[r]))
			var slot := {"sprite": s, "strip": strip, "mode": anim, "offset": float(i) * 0.13}
			if anim.begins_with("attack"):
				var key := "monster:%s:%s" % [id, anim]
				slot["fx"] = key if FxBook.has(key) else ""
				if not FxBook.has(key) and not Characters.showcase:
					_label("no map entry", Vector2(x, row_y[r] + 8), Pal.SIGNAL, false, true)
			_slots.append(slot)


# ------------------------------------------------------------------ a boss

## The boss plays each move in turn (its strip and its effect from map_bosses) against a target
## delver; the move list on the right marks the one under way. Walk, stagger and death below.
func _boss(id: String) -> void:
	var moves: Array[String] = []
	for key in FxBook.keys_of("boss:%s:" % id):
		moves.append(key.get_slice(":", 2))
	for strip: String in _strips_of("boss/" + id + "_"):
		var move := strip.trim_prefix("boss/%s_" % id)
		if not move in ["idle", "walk", "death", "stagger"] and not moves.has(move):
			moves.append(move)
	var frame_h := float(SpriteBank.frame_size("boss/%s_idle" % id).y)
	var big := frame_h > 64.0
	var at := Vector2(150, 230 if big else 210)
	# The small walk, stagger and death below: a 64 px boss at 3/4, a bigger one at 64 px tall.
	var small := 0.75 if not big else 64.0 / frame_h
	var gap := 50.0 if not big else 64.0
	var s := _actor(id, at)
	var target := _delver("human", "vanguard", at + Vector2(TARGET_DX, 0), TARGET_ID)
	target.set_meta("aim", 128)
	_slots.append({"sprite": s, "mode": "boss", "id": id, "moves": moves, "at": 0, "t0": 0.0, "fired": false})
	_slots.append({"sprite": target, "strip": "delver/human_vanguard_idle", "mode": "idle_still", "offset": 0.0})
	for k in moves.size():
		var y := 34.0 + float(k) * 11.0
		var has_fx := FxBook.has("boss:%s:%s" % [id, moves[k]])
		_label(moves[k].replace("_", " ") + ("" if has_fx else "  (strip only)"), Vector2(470, y), Pal.ICE if has_fx else Pal.IRON)
	var extras: Array[String] = ["walk", "stagger", "death"]
	for k in extras.size():
		var strip := "boss/%s_%s" % [id, extras[k]]
		if SpriteBank.has(strip):
			var x := (330.0 if not big else 300.0) + float(k) * gap
			var e := _actor(id, Vector2(x, 340))
			e.scale = Vector2.ONE * small
			_slots.append({"sprite": e, "strip": strip, "mode": "loop", "offset": 0.0})
			_label(extras[k], Vector2(x, 352), Pal.IRON, false, true)


func _strips_of(prefix: String) -> Array[String]:
	var out: Array[String] = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SpriteBank.MANIFEST))
	if parsed is Dictionary:
		for key: String in (parsed as Dictionary).get("sheets", {}):
			if key.begins_with(prefix):
				out.append(key)
	out.sort()
	return out


# ------------------------------------------------------------------ Hoarfang's hall

## The Rimehollow's arena drawn from its content: the walls round the arena room, the pillars,
## Hoarfang in the middle, three delvers about the hall. The Winter Howl's warning fills the
## hall with the lee of every pillar left clear (TelegraphPainter.paint_hall), then the howl
## lands; Icefall's marks fall on the delvers in between.
func _hall_page(id: String) -> void:
	var rift := Content.rift_by_number(1)
	var map: Dictionary = rift.get("map", {})
	var arena: Dictionary = {}
	for room: Dictionary in map.get("rooms", []):
		if String(room.get("id", "")) == "arena":
			arena = room
	if arena.is_empty():
		_label("no arena in the Rimehollow's content", Vector2(320, 180), Pal.SIGNAL, true, true)
		return
	var ox := int(arena["x"]) - 1
	var oy := int(arena["y"]) - 1
	var walls: Array = []
	for ty in range(0, 23):
		for tx in range(0, 40):
			var ax := tx + ox
			var ay := ty + oy
			var inside: bool = ax >= int(arena["x"]) and ax < int(arena["x"]) + int(arena["w"]) and ay >= int(arena["y"]) and ay < int(arena["y"]) + int(arena["h"])
			if not inside:
				walls.append(Vector2i(tx, ty))
	var shift := Vector2(-ox * Grid.TILE, -oy * Grid.TILE)
	_tiles.configure(640, 368, walls, "rimehollow")
	var pillars: Array[Rect2] = []
	for p: Array in map.get("pillars", []):
		var r := Rect2(Vector2(int(p[0]) * Grid.TILE, int(p[1]) * Grid.TILE) + shift, Vector2(32, 32))
		pillars.append(r)
		var node := Sprite2D.new()
		node.texture = SpriteBank.texture("tiles/rimehollow_pillar")
		node.centered = false
		node.region_enabled = true
		node.region_rect = SpriteBank.region("tiles/rimehollow_pillar", 0, 0)
		node.offset = -SpriteBank.pivot("tiles/rimehollow_pillar")
		node.scale = Vector2(2, 2)
		node.position = Vector2(r.position.x + 16, r.end.y - 1)
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_root.add_child(node)
	var def := Content.monster(id)
	var hall: Dictionary = def.get("hall", {})
	var rect := Rect2(Vector2(float(hall.get("x", 0)), float(hall.get("y", 0))) + shift, Vector2(float(hall.get("w", 0)), float(hall.get("h", 0))))
	var centre: Array = hall.get("centre", [224, 160])
	var origin := rect.position + Vector2(float(centre[0]), float(centre[1]) + 24.0)
	var boss := _actor(id, origin)
	var party: Array[Vector2] = [origin + Vector2(-150, 80), origin + Vector2(120, -110), origin + Vector2(96, 60)]
	var races: Array[String] = ["dwarf", "elf", "dragonkin"]
	var classes: Array[String] = ["vanguard", "mender", "caster"]
	for k in party.size():
		_delver(races[k], classes[k], party[k], TARGET_ID + k)
		_slots.append({"sprite": _fx.stage[TARGET_ID + k], "strip": "delver/%s_%s_idle" % [races[k], classes[k]], "mode": "loop", "offset": float(k) * 0.3})
	_hall = {"rect": rect, "pillars": pillars, "origin": origin, "boss": boss, "party": party, "id": id, "phase": -1}


func _tick_hall() -> void:
	if _hall.is_empty():
		return
	var id := String(_hall["id"])
	var boss: ActorSprite = _hall["boss"]
	var t := fmod(_clock, 5.0)
	var phase := 0 if t < 1.6 else (1 if t < 2.0 else (2 if t < 3.2 else 3))
	if phase != int(_hall["phase"]):
		_hall["phase"] = phase
		match phase:
			1:
				_fx.play(FxBook.boss_key(id, "howl"), {"caster": boss.entity, "at": _hall["origin"]})
				for k in 3:
					_fx.play(FxBook.status_key("stun"), {"caster": TARGET_ID + k, "target": TARGET_ID + k, "seconds": 1.2})
			2:
				for k in 3:
					_fx.play(FxBook.boss_key(id, "icefall"), {"at": (_hall["party"] as Array)[k], "parts": ["travel"],
							"delay": 0.9 - FxLayer.FALL_SECONDS})
			3:
				for k in 3:
					_fx.play(FxBook.boss_key(id, "icefall"), {"at": (_hall["party"] as Array)[k], "parts": ["impact"]})
	var key := "boss/%s_%s" % [id, "howl" if phase <= 1 else "icefall"]
	boss.show_frame(key, 0, SpriteBank.once_frame(key, t if phase <= 1 else t - 2.0), false)
	boss.apply_material(_clock)


func _draw_hall() -> void:
	if _hall.is_empty():
		return
	var t := fmod(_clock, 5.0)
	var pillars: Array[Rect2] = []
	pillars.assign(_hall["pillars"])
	if t < 1.6:
		TelegraphPainter.paint_hall(_marks, _hall["rect"], _hall["origin"], pillars, t / 1.6, Pal.SOUL_LIGHT, "heavy", _clock)
	elif t < 1.76:
		TelegraphPainter.paint_hall(_marks, _hall["rect"], _hall["origin"], pillars, 1.0, Pal.SOUL_LIGHT, "heavy", _clock, 1.0 - (t - 1.6) / 0.16)
	elif t >= 2.0 and t < 3.2:
		for p: Vector2 in _hall["party"]:
			TelegraphPainter.paint(_marks, "circle", p, 0, {"radius": 32}, (t - 2.0) / 1.2, Pal.FROST, "heavy", false, _clock)


# ------------------------------------------------------------------ a grid of effects

## Every entry of a kind on a stand-in, replayed: impacts, status overlays, trails (tier by
## column), skills (cast, travel to a target, impact, zone) and world effects.
func _grid(keys: Array, on_body: bool) -> void:
	for i in keys.size():
		var key := String(keys[i])
		var col := i % 6
		var row := i / 6
		var at := Vector2(56 + col * 104, 80 + row * 76)
		var caster := _delver(["human", "elf", "dwarf", "beastfolk", "dragonkin", "barbarian"][col], "vanguard" if on_body else "caster", at)
		caster.set_meta("aim", 0)
		var target := -1
		var e := FxBook.entry(key, "fire")
		if e.has("travel") or FxBook.anchor(e, "impact") == "target" or e.has("marker"):
			_next_id += 1
			target = _next_id
			var dummy := Node2D.new()
			dummy.position = at + Vector2(48, 0)
			_root.add_child(dummy)
			_fx.stage[target] = dummy
		_slots.append({"sprite": caster, "strip": caster.prefix + "_idle", "mode": "fx", "fx": key, "target": target,
				"tier": col % 5 + 1, "offset": float(i) * 0.07, "on_body": on_body})
		_label(key.get_slice(":", 1) + (":" + key.get_slice(":", 2) if key.get_slice_count(":") > 2 else ""), at + Vector2(0, 10), Pal.ICE, false, true)


# ------------------------------------------------------------------ animating

func _process(delta: float) -> void:
	_clock += delta
	for slot in _slots:
		_animate(slot)
	_tick_hall()
	_marks.queue_redraw()


func _animate(slot: Dictionary) -> void:
	var s: ActorSprite = slot["sprite"]
	if not is_instance_valid(s):
		return
	var t := _clock + (0.0 if _shot_mode else float(slot.get("offset", 0.0)))
	match String(slot["mode"]):
		"idle":
			var turn := int(t / 1.2) % 4
			var face: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)]
			s.show_frame(String(slot["strip"]), face[turn].x, SpriteBank.loop_frame(String(slot["strip"]), t), face[turn].y == 1)
		"move", "loop", "idle_still":
			var face_side := 1 if String(slot["mode"]) == "move" else 0
			s.show_frame(String(slot["strip"]), face_side, SpriteBank.loop_frame(String(slot["strip"]), t), String(slot["mode"]) == "idle_still")
		"death":
			var dt := fmod(t, CYCLE * 1.5)
			s.show_frame(String(slot["strip"]), 0, SpriteBank.once_frame(String(slot["strip"]), dt), false)
		"attack", "attack2":
			_swing(slot, s, t)
		"boss":
			_boss_move(slot, s)
		"fx":
			s.show_frame(String(slot["strip"]), 1, SpriteBank.loop_frame(String(slot["strip"]), t), false)
			var cycle := int(t / CYCLE)
			if cycle != int(slot.get("cycle", -1)):
				slot["cycle"] = cycle
				var ctx := {"caster": s.entity, "aim": 0.0, "tier": int(slot["tier"]), "element": "fire", "seconds": CYCLE * 0.9,
						"tag": "grid:%d" % s.entity, "at": s.position + Vector2(48, 0)}
				if int(slot["target"]) >= 0:
					ctx["target"] = int(slot["target"])
				if bool(slot["on_body"]):
					ctx["target"] = s.entity
					ctx.erase("at")
				_fx.stop("grid:%d" % s.entity)
				_fx.play(String(slot["fx"]), ctx)
	s.apply_material(_clock)


## A monster's swing, looping: the attack strip facing right, its map effect on the strike
## frame (frame 2), a ranged attack's strip flying out to the right.
func _swing(slot: Dictionary, s: ActorSprite, t: float) -> void:
	var strip := String(slot["strip"])
	var dt := fmod(t, CYCLE)
	var cycle := int(t / CYCLE)
	s.show_frame(strip, 1, SpriteBank.once_frame(strip, dt), false)
	var strike := 2.0 / maxf(1.0, SpriteBank.fps(strip))
	if dt >= strike and cycle != int(slot.get("cycle", -1)) and not String(slot.get("fx", "")).is_empty():
		slot["cycle"] = cycle
		var key := String(slot["fx"])
		var e := FxBook.entry(key)
		var ctx := {"caster": s.entity, "aim": 0.0, "at": s.position + Vector2(40, 0), "to": s.position + Vector2(92, -10)}
		# A reused strip that loops is the shot itself: it flies.
		var cast := String(e.get("cast", ""))
		if not e.has("travel") and not cast.is_empty() and SpriteBank.loops(cast) and FxBook.anchor(e, "cast") == "caster":
			_fx.fly(cast, s.position + Vector2(0, -10), ctx["to"], 0.35)
		else:
			_fx.play(key, ctx)


## A boss's move cycle: each move's strip once, its effect on the strike frame, then the next.
func _boss_move(slot: Dictionary, s: ActorSprite) -> void:
	var moves: Array = slot["moves"]
	if moves.is_empty():
		return
	var id := String(slot["id"])
	var k := int(slot["at"]) % moves.size()
	var move := String(moves[k])
	var strip := "boss/%s_%s" % [id, move]
	if not SpriteBank.has(strip):
		strip = "boss/%s_idle" % id
	var dt := _clock - float(slot["t0"])
	var length := maxf(SpriteBank.length(strip), 0.6)
	s.show_frame(strip, 1, SpriteBank.once_frame(strip, dt), false)
	var strike := minf(2.0 / maxf(1.0, SpriteBank.fps(strip)), length * 0.5)
	if dt >= strike and not bool(slot["fired"]):
		slot["fired"] = true
		var target: Node2D = _fx.stage.get(TARGET_ID, null)
		var to: Vector2 = target.position if target != null else s.position + Vector2(TARGET_DX, 0)
		_fx.play("boss:%s:%s" % [id, move], {"caster": s.entity, "target": TARGET_ID, "aim": 0.0, "at": to, "to": to,
				"seconds": 1.4, "tag": "boss"})
	if dt > length + MOVE_GAP:
		_fx.stop("boss")
		slot["at"] = int(slot["at"]) + 1
		slot["t0"] = _clock
		slot["fired"] = false
	slot["current"] = k


func _draw_marks() -> void:
	_draw_hall()
	for slot in _slots:
		if String(slot["mode"]) == "boss":
			var y := 34.0 + float(int(slot.get("current", 0))) * 11.0
			_marks.draw_rect(Rect2(462, y - 7, 4, 4), Pal.LANTERN)
	for l in _labels:
		WorldView.outlined_text(_marks, WorldView.big_font() if bool(l["big"]) else WorldView.small_font(),
				String(l["text"]), l["at"], l["colour"], bool(l["centred"]))


# ------------------------------------------------------------------ screenshots

func _shoot_all(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	# Seconds after a page opens when its effects are in mid-play.
	var waits := {"family": 0.33, "grid": 0.14, "boss": 0.38, "hall": 1.2}
	for i in _pages.size():
		_open(i)
		await get_tree().create_timer(float(waits.get(String(_pages[i]["kind"]), SHOT_WAIT))).timeout
		await RenderingServer.frame_post_draw
		var path := "%s/%02d_%s.png" % [dir, i, String(_pages[i]["name"]).replace(":", "_")]
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path)
	SoundDirector.quit_when_silent(get_tree())
