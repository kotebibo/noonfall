extends Node2D
## T-015's check in the engine: all 18 race and class pairs walking through their four
## facings, the four looks swapped by the shader, every animation of one pair, the monsters
## and Hoarfang, and both tile atlases autotiled around walls.
##   godot --path game res://scenes/world/art_preview.tscn
##   ... -- --shots ../shots/art.png@2   (PreviewCapture)

const RACES: Array[String] = ["human", "barbarian", "dwarf", "beastfolk", "elf", "dragonkin"]
const CLASSES: Array[String] = ["vanguard", "striker", "ranger"]
const ANIMS: Array[String] = ["idle", "walk", "attack", "heavy", "roll", "cast", "death"]
const MONSTERS: Array[String] = ["goblin", "goblin_slinger", "razorhound", "yeti", "hoarfang"]
const TURN_SECONDS := 1.5
## Facings in turn: down, right, up, left.
const TURNS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)]

var _clock: float = 0.0
var _items: Array[Dictionary] = []   # {sprite, key or anim, turning}
var _labels: Array[Dictionary] = []  # {text, at, colour, big}
var _shadows: Node2D = null
var _sprites: Node2D = null
var _marks: Node2D = null


func _ready() -> void:
	var bg := TileLayer.new()
	bg.margin = Vector3i(0, 0, 0)
	add_child(bg)
	bg.configure(640, 360, [], "lantern_caves")
	_shadows = Node2D.new()
	add_child(_shadows)
	_shadows.draw.connect(_draw_shadows)
	_add_samples()
	_sprites = Node2D.new()
	add_child(_sprites)
	_marks = Node2D.new()
	add_child(_marks)
	_marks.draw.connect(_draw_marks)
	_label("Noonfall art: 18 race and class pairs, 4 looks, 7 animations", Vector2(8, 11), Pal.RIME, true)
	# The 18 pairs: races across, classes down; looks vary so all four show.
	for c in CLASSES.size():
		_label(CLASSES[c], Vector2(6, 62 + c * 50), Pal.ICE)
		for r in RACES.size():
			if c == 0:
				_label(RACES[r], Vector2(70 + r * 46, 24), Pal.ICE, false, true)
			var look := (r + c) % 4
			var at := Vector2(70 + r * 46, 66 + c * 50)
			_delver(RACES[r], CLASSES[c], look, "walk", at, true)
			_label("look %d" % look, at + Vector2(0, 8), Pal.IRON, false, true)
	# The four looks of two pairs.
	_label("looks", Vector2(352, 24), Pal.ICE)
	for k in 4:
		_delver("human", "striker", k, "walk", Vector2(372 + k * 70, 62), false)
		_delver("dwarf", "vanguard", k, "idle", Vector2(372 + k * 70, 104), false)
		_label(SpriteBank.look_name(k), Vector2(372 + k * 70, 114 + (k % 2) * 8), Pal.IRON, false, true)
	# The monsters and the warden.
	_label("monsters", Vector2(352, 134), Pal.ICE)
	var xs: Array[float] = [366.0, 414.0, 464.0, 516.0, 590.0]
	for i in MONSTERS.size():
		var s := ActorSprite.new()
		s.setup_monster(100 + i, MONSTERS[i])
		_sprites.add_child(s)
		s.position = Vector2(xs[i], 200)
		var move := "_walk" if s.kind == ActorSprite.KIND_BOSS else "_move"
		_items.append({"sprite": s, "key": s.prefix + move, "turning": true})
		_label(MONSTERS[i].replace("_", " "), Vector2(xs[i], 208 + (i % 2) * 8), Pal.IRON, false, true)
	# Every animation of one pair.
	_label("dwarf vanguard, look 1: every strip", Vector2(8, 208), Pal.ICE)
	for i in ANIMS.size():
		var at := Vector2(26 + i * 40, 256)
		_delver("dwarf", "vanguard", 1, ANIMS[i], at, false)
		_label(ANIMS[i], at + Vector2(0, 8), Pal.IRON, false, true)
	PreviewCapture.run(self)


func _delver(race: String, class_id: String, look: int, anim: String, at: Vector2, turning: bool) -> void:
	var s := ActorSprite.new()
	s.setup_delver(_items.size(), race, class_id, look)
	_sprites.add_child(s)
	s.position = at
	_items.append({"sprite": s, "key": "%s_%s" % [s.prefix, anim], "turning": turning})


func _add_samples() -> void:
	# Two small arenas with a pillar and a wall run, to show the autotiling of both atlases.
	var walls: Array = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(6, 3), Vector2i(6, 4), Vector2i(7, 3)]
	var places: Array[Vector2] = [Vector2(312, 262), Vector2(480, 262)]
	var atlases: Array[String] = ["lantern_caves", "rimehollow"]
	for i in 2:
		var t := TileLayer.new()
		t.margin = Vector3i(1, 2, 1)
		t.position = places[i]
		add_child(t)
		t.configure(128, 80, walls, atlases[i])
		_label(atlases[i].replace("_", " ") + " atlas", places[i] + Vector2(64, -38), Pal.ICE, false, true)


func _label(text: String, at: Vector2, colour: Color, big: bool = false, centred: bool = false) -> void:
	_labels.append({"text": text, "at": at, "colour": colour, "big": big, "centred": centred})


func _exit_tree() -> void:
	WorldView.release_caches()


func _process(delta: float) -> void:
	_clock += delta
	var turn := TURNS[int(_clock / TURN_SECONDS) % TURNS.size()]
	for item in _items:
		var s: ActorSprite = item["sprite"]
		var key := String(item["key"])
		var face := turn if bool(item["turning"]) else Vector2i(0, 0)
		if key.ends_with("_attack") or key.ends_with("_heavy") or key.ends_with("_roll") or key.ends_with("_cast"):
			face = Vector2i(1, 0)
		s.show_frame(key, face.x, SpriteBank.loop_frame(key, _clock + s.phase), face.y == 1)
		s.apply_material(_clock)
	_shadows.queue_redraw()
	_marks.queue_redraw()


func _draw_shadows() -> void:
	for item in _items:
		var s: ActorSprite = item["sprite"]
		var rx := maxf(6.0, float(SpriteBank.frame_size(String(item["key"])).x) * 0.28)
		_shadows.draw_set_transform(s.position + Vector2(0, -1), 0.0, Vector2(1.0, 0.4))
		_shadows.draw_circle(Vector2.ZERO, rx, Pal.SHADOW)
	_shadows.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_marks() -> void:
	# The spoils window of a sealed rift, which no rift in the data has yet.
	OverLayer.paint_spoils(_marks, Vector2(150, 296), float(Sim.SPOILS_TICKS) - fposmod(_clock * 30.0 * 20.0, float(Sim.SPOILS_TICKS)))
	for l in _labels:
		WorldView.outlined_text(_marks, WorldView.big_font() if bool(l["big"]) else WorldView.small_font(),
				String(l["text"]), l["at"], l["colour"], bool(l["centred"]))
