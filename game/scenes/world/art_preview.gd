extends Node2D
## The delvers in the engine: all 30 race and class pairs (six races, five classes, the Mender
## and the Caster among them), every gear tier drawn by the delver_gear overlay rule, the four
## looks swapped by the shader, every strip of one pair, and the weapon trails recoloured for
## each tier on the strike.
##   godot --path game res://scenes/world/art_preview.tscn
##   ... -- --shots ../build/shots/art.png@2,../build/shots/art_b.png@5   (PreviewCapture)
## Left: the 30 pairs walking through their facings, each at a different tier and look, so all
## five tiers and four looks show at once. Right: each class at tiers 1 to 5; its race changes
## every few seconds. Below: the four looks, every strip of one pair, and the trails by tier.

const RACES: Array[String] = ["human", "barbarian", "dwarf", "beastfolk", "elf", "dragonkin"]
const CLASSES: Array[String] = ["vanguard", "striker", "ranger", "mender", "caster"]
const ANIMS: Array[String] = ["idle", "walk", "attack", "heavy", "roll", "cast", "death"]
const TURN_SECONDS := 1.5
const RACE_SECONDS := 3.0
const STRIKE_SECONDS := 1.0
## Facings in turn: down, right, up, left.
const TURNS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)]
const ROW_Y := 66.0
const ROW_DY := 43.0

var _clock: float = 0.0
var _items: Array[Dictionary] = []   # {sprite, anim, turning}
var _tiers: Array[ActorSprite] = []  # the right block, class-major, five tiers each
var _strikers: Array[ActorSprite] = []
var _labels: Array[Dictionary] = []  # {text, at, colour, big}
var _shadows: Node2D = null
var _sprites: Node2D = null
var _marks: Node2D = null
var _fx: FxLayer = null
var _race_shown: int = -1
var _last_strike: int = -1


func _ready() -> void:
	var bg := TileLayer.new()
	bg.margin = Vector3i(0, 0, 0)
	add_child(bg)
	bg.configure(640, 360, [], "lantern_caves")
	_shadows = Node2D.new()
	add_child(_shadows)
	_shadows.draw.connect(_draw_shadows)
	_sprites = Node2D.new()
	add_child(_sprites)
	_fx = FxLayer.new()
	add_child(_fx)
	_marks = Node2D.new()
	add_child(_marks)
	_marks.draw.connect(_draw_marks)
	var tier_names: Dictionary = FxBook.doc().get("tier_names", {})
	_label("Noonfall delvers: 30 pairs, 5 gear tiers, 4 looks", Vector2(8, 11), Pal.RIME, true)
	# Left: the 30 pairs; tier and look vary across the grid so every one of them shows.
	for c in CLASSES.size():
		_label(CLASSES[c], Vector2(4, ROW_Y + c * ROW_DY - 6), Pal.ICE)
		for r in RACES.size():
			if c == 0:
				_label(RACES[r], Vector2(70 + r * 44, 28), Pal.ICE, false, true)
			var tier := (r + c) % 5 + 1
			var look := (r + 2 * c) % 4
			var at := Vector2(70 + r * 44, ROW_Y + c * ROW_DY)
			var s := _delver(RACES[r], CLASSES[c], look, tier, "walk", at, true)
			_label("t%d L%d" % [tier, look], at + Vector2(0, 8), Pal.IRON, false, true)
	# Right: each class at tiers 1 to 5.
	for t in 5:
		var tier_name := String(tier_names.get(str(t + 1), ""))
		_label("tier %d" % (t + 1), Vector2(366 + t * 56, 24), Pal.ICE, false, true)
		_label(tier_name, Vector2(366 + t * 56, 31), Pal.IRON, false, true)
	for c in CLASSES.size():
		for t in 5:
			var s := _delver(RACES[c % RACES.size()], CLASSES[c], 0, t + 1, "idle", Vector2(366 + t * 56, ROW_Y + c * ROW_DY), false)
			_tiers.append(s)
	# Below: the four looks of a Mender, every strip of a Caster, and the trails by tier.
	var base_y := ROW_Y + 5 * ROW_DY + 22
	_label("looks", Vector2(4, base_y - 16), Pal.ICE)
	for k in 4:
		_delver("elf", "mender", k, 1, "walk", Vector2(24 + k * 30, base_y + 10), false)
		_label("look %d" % k, Vector2(24 + k * 30, base_y + 18 + (k % 2) * 7), Pal.IRON, false, true)
	_label("dwarf caster, tier 3: every strip", Vector2(140, base_y - 16), Pal.ICE)
	for i in ANIMS.size():
		var at := Vector2(152 + i * 30, base_y + 10)
		_delver("dwarf", "caster", 2, 3, ANIMS[i], at, false)
		_label(ANIMS[i], at + Vector2(0, 8), Pal.IRON, false, true)
	_label("axe trails by tier", Vector2(372, base_y - 16), Pal.ICE)
	for t in 5:
		var s := _delver("human", "vanguard", 0, t + 1, "attack", Vector2(392 + t * 52, base_y + 10), false)
		_fx.stage[1000 + t] = s
		s.set_meta("aim", 0)
		_strikers.append(s)
	PreviewCapture.run(self)


func _delver(race: String, class_id: String, look: int, tier: int, anim: String, at: Vector2, turning: bool) -> ActorSprite:
	var s := ActorSprite.new()
	s.setup_delver(_items.size(), race, class_id, look, tier)
	_sprites.add_child(s)
	s.position = at
	_items.append({"sprite": s, "anim": anim, "turning": turning})
	return s


func _label(text: String, at: Vector2, colour: Color, big: bool = false, centred: bool = false) -> void:
	_labels.append({"text": text, "at": at, "colour": colour, "big": big, "centred": centred})


func _exit_tree() -> void:
	WorldView.release_caches()


func _process(delta: float) -> void:
	_clock += delta
	# The right block's races turn every few seconds, so all six show over a short watch.
	var race := int(_clock / RACE_SECONDS) % RACES.size()
	if race != _race_shown:
		_race_shown = race
		for i in _tiers.size():
			var c := i / 5
			var s := _tiers[i]
			s.setup_delver(s.entity, RACES[(race + c) % RACES.size()], CLASSES[c], 0, i % 5 + 1)
			s.strip = ""
	var turn := TURNS[int(_clock / TURN_SECONDS) % TURNS.size()]
	var strike := int(_clock / STRIKE_SECONDS)
	var strike_t := fmod(_clock, STRIKE_SECONDS)
	for item in _items:
		var s: ActorSprite = item["sprite"]
		var key := "%s_%s" % [s.prefix, String(item["anim"])]
		var face := turn if bool(item["turning"]) else Vector2i(0, 0)
		if String(item["anim"]) in ["attack", "heavy", "roll", "cast"]:
			face = Vector2i(1, 0)
		var frame := SpriteBank.loop_frame(key, _clock + s.phase)
		if s in _strikers:
			frame = SpriteBank.once_frame(key, strike_t)
		s.show_frame(key, face.x, frame, face.y == 1)
		s.apply_material(_clock)
	# The trails: on each swing's strike frame, recoloured for the swinging delver's tier.
	if strike != _last_strike and strike_t >= 2.0 / 12.0:
		_last_strike = strike
		for t in _strikers.size():
			_fx.play(FxBook.weapon_key(Content.item("axe_shield"), false), {"caster": 1000 + t, "aim": 0.0,
					"tier": t + 1, "parts": ["cast"]})
	_shadows.queue_redraw()
	_marks.queue_redraw()


func _draw_shadows() -> void:
	for item in _items:
		var s: ActorSprite = item["sprite"]
		_shadows.draw_set_transform(s.position + Vector2(0, -1), 0.0, Vector2(1.0, 0.4))
		_shadows.draw_circle(Vector2.ZERO, 7.0, Pal.SHADOW)
	_shadows.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_marks() -> void:
	for l in _labels:
		WorldView.outlined_text(_marks, WorldView.big_font() if bool(l["big"]) else WorldView.small_font(),
				String(l["text"]), l["at"], l["colour"], bool(l["centred"]))
	for i in _tiers.size():
		if i % 5 == 0:
			var s := _tiers[i]
			WorldView.outlined_text(_marks, WorldView.small_font(), s.prefix.get_file().split("_")[0],
					s.position + Vector2(-26, -4), Pal.IRON, false)
