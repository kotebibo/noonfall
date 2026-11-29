class_name BloodLayer
extends Node2D
## The race mechanics of milestone 4 on the delvers (T-137, C9 M4 `blood`, C20): a Barbarian's
## marks painted on the body, one stroke a stage in its branch's colour (Ember, Iron, Feral), raw
## and glowing while the newest stage still has Raw Mark to serve; a Beastfolk's pact beast at its
## side, one size a stage, in its clan's form, and the clan's sense as a slow ring; a Dragonkin's
## heart reserve as a beat on the chest in its set's colour, and Dread Presence's radius.
## It reads `blood` from each delver's sheet (C9 M4), and until the sim accepts that key (sim
## T-123 to T-125), from BloodLayer.preview (main.gd --blood, previews only). The Sim is only read.

## Previews only (main.gd --blood): slot -> a C9 M4 `blood` dictionary.
static var preview: Dictionary = {}

const BRANCH := {"": Color("c2512e"), "ember": Color("ee8a34"), "iron": Color("b8c0cf"), "feral": Color("9bcf5a")}
const HEART := {"body": Color("e02f4f"), "mind": Color("5fb0e8"), "spirit": Color("a57be0")}
const CLAN := {"ember_lynx": Color("ee8a34"), "tar_bear": Color("7d5238"), "snow_hare": Color("d6eef2"), "slate_wolf": Color("8a8f9e")}
const BEAST_SCALE := [0.0, 0.6, 0.75, 0.9, 1.05, 1.2]     # one size a stage, 1 to 5
const DREAD_PX := 56.0             # Dread Presence's radius as drawn (races.json once sim T-125 has it)
const FOLLOW_PX := 18.0

var view: WorldView = null
var _beasts: Dictionary = {}       # slot -> {node: Sprite2D, at: Vector2, moving: bool, t0: float}
var _top: Node2D = null


func _init() -> void:
	_top = Node2D.new()
	_top.draw.connect(_draw_top)


func top() -> Node2D:
	return _top


## A delver's C9 M4 blood: the sheet's, else the preview's, else {}.
static func blood_of(d: Delver) -> Dictionary:
	var b: Variant = d.sheet.get("blood")
	if b is Dictionary:
		return b
	return preview.get(d.slot, {})


## A new place: the actors' nodes (the beasts among them) are being freed by the world view.
func clear() -> void:
	_beasts.clear()


func _process(delta: float) -> void:
	if view == null or view.sim() == null:
		return
	var s := view.sim()
	for d in s.delvers:
		var b := blood_of(d)
		_update_marks(d, b)
		if b.has("pact") and int(b.get("beast", 0)) > 0 and String(b.get("pact", "")) == "summon":
			_show_beast(d, b, delta)
		elif _beasts.has(d.slot):
			((_beasts[d.slot] as Dictionary)["node"] as Sprite2D).visible = false
	queue_redraw()
	_top.queue_redraw()


## The pact beast beside its delver (until sim T-124 makes it a summon): it trots after the delver,
## faces where it goes, and lies down when the delver falls.
func _show_beast(d: Delver, b: Dictionary, delta: float) -> void:
	var clan := String(b.get("clan", "slate_wolf"))
	var prefix := "monster/pact_%s" % clan
	if not SpriteBank.has(prefix + "_idle"):
		return
	var info: Dictionary = _beasts.get(d.slot, {})
	var held: Variant = info.get("node")
	var node: Sprite2D = held as Sprite2D if is_instance_valid(held) else null
	var me := view.entity_pos(d.slot)
	if not is_instance_valid(node):
		node = Sprite2D.new()
		node.centered = false
		node.region_enabled = true
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		view.actors.add_child(node)
		info = {"node": node, "at": me + Vector2(-FOLLOW_PX, 6), "moving": false, "t0": view.clock}
		_beasts[d.slot] = info
	node.visible = true
	var at: Vector2 = info["at"]
	var side := -1.0 if cos(float(d.aim) / 256.0 * TAU) >= 0.0 else 1.0
	var want := me + Vector2(FOLLOW_PX * side, 6)
	var gap := want - at
	var moving := gap.length() > 3.0 and d.alive()
	if moving:
		at += gap.normalized() * minf(gap.length(), maxf(40.0, gap.length() * 4.0) * delta)
	info["at"] = at
	var anim := "death" if not d.alive() else ("move" if moving else "idle")
	var key := "%s_%s" % [prefix, anim]
	if not SpriteBank.has(key):
		key = prefix + "_idle"
	node.texture = SpriteBank.texture(key)
	var frames := SpriteBank.frames(key)
	var f := mini(int((view.clock - float(info["t0"])) * 4.0), frames - 1) if anim == "death" else int(view.clock * (8.0 if moving else 4.0)) % maxi(1, frames)
	var face := SpriteBank.facing(Geo.heading(0, 0, int(gap.x * 256.0), int(gap.y * 256.0)) if moving else d.aim)
	var row := clampi(face.x, 0, SpriteBank.rows(key) - 1)
	node.region_rect = SpriteBank.region(key, row, f)
	node.flip_h = face.y == 1 and SpriteBank.rows(key) > 1
	var piv := SpriteBank.pivot(key)
	var size := SpriteBank.frame_size(key)
	node.offset = Vector2(-(float(size.x) - piv.x) if node.flip_h else -piv.x, -piv.y)
	node.scale = Vector2.ONE * float(BEAST_SCALE[clampi(int(b.get("beast", 1)), 1, 5)])
	node.position = at


## Under the actors: a clan's sense ring and Dread Presence's radius.
func _draw() -> void:
	if view == null or view.sim() == null:
		return
	for d in view.sim().delvers:
		if not d.alive():
			continue
		var b := blood_of(d)
		var at := view.entity_pos(d.slot)
		if b.has("clan"):
			var c: Color = CLAN.get(String(b["clan"]), Pal.ICE)
			var t := fmod(view.clock * 0.5 + float(d.slot) * 0.37, 1.0)
			draw_arc(at, 12.0 + 60.0 * t, 0.0, TAU, 48, Color(c, 0.35 * (1.0 - t)), 1.0)
		if b.has("heart"):
			var hc: Color = HEART.get(String(b["heart"]), Pal.SIGNAL)
			draw_arc(at, DREAD_PX, 0.0, TAU, 56, Color(hc, 0.18), 1.0)
			draw_circle(at, DREAD_PX, Color(hc, 0.035))


## Over the actors: nothing yet (the marks and the heart are drawn on the delver's own sprite, so a
## body in front hides them as it hides the delver).
func _draw_top() -> void:
	pass


## The marks on a Barbarian's body and a Dragonkin's heart, a child of the delver's sprite: drawn
## with it, y-sorted with it, hidden with it.
class Marks:
	extends Node2D
	var stage: int = 0
	var branch: Color = Color.WHITE
	var raw: bool = false
	var heart: Color = Color(0, 0, 0, 0)
	var t: float = 0.0

	func _draw() -> void:
		if stage > 0:
			var glow := 0.6 + 0.4 * absf(sin(t * 3.0)) if raw else 1.0
			# Strokes on the shoulders and down the upper arms, one a stage, mirrored.
			for k in mini(stage, 6):
				var x := 3.0 + float(k / 2) * 2.0
				var y := -17.0 + float(k % 2) * 3.0
				for sx: float in [-1.0, 1.0]:
					draw_rect(Rect2(Vector2(sx * x - 0.5, y), Vector2(1, 2)), Color(branch, 0.95 * glow))
			if raw:
				draw_circle(Vector2(0, -15), 7.0, Color(branch, 0.10 * glow))
		if heart.a > 0.0:
			var beat := absf(sin(t * 4.2))
			draw_circle(Vector2(0, -13), 3.5 + 1.5 * beat, Color(heart, 0.16 + 0.12 * beat))
			draw_rect(Rect2(Vector2(-1, -14), Vector2(2, 2)), Color(heart, 0.95))


func _update_marks(d: Delver, b: Dictionary) -> void:
	var a := view.actor(d.slot)
	if a == null:
		return
	var m := a.get_node_or_null("BloodMarks") as Marks
	var wants := int(b.get("marks", 0)) > 0 or b.has("heart")
	if m == null:
		if not wants:
			return
		m = Marks.new()
		m.name = "BloodMarks"
		a.add_child(m)
	m.visible = wants and d.alive()
	m.stage = int(b.get("marks", 0))
	m.branch = BRANCH.get(String(b.get("branch", "")), BRANCH[""])
	m.raw = int(b.get("raw", 0)) > 0
	m.heart = HEART.get(String(b.get("heart", "")), Color(0, 0, 0, 0)) if b.has("heart") else Color(0, 0, 0, 0)
	m.t = view.clock
	m.queue_redraw()
