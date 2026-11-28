class_name FxLayer
extends Node2D
## The one effect player. Every effect is played by key from the art's effect maps (FxBook):
## a weapon trail, an impact, a status overlay, a skill's cast, travel, impact and zone, a
## monster's or a boss's attack, a world event. The map says which strips make it, where each
## is anchored (caster, target, ground, line), whether it turns to the aim or picks a facing
## row, whether it loops, how it is tinted and how big it is; nothing here names an id.
## Also draws the projectiles in flight (their strips come from the same maps), the essence
## orbs and the floating numbers and words. The world view starts effects from Sim.events;
## the galleries start them by hand, with `stage` standing in for the world's positions.

const TEXT_SECONDS := 0.9
const TEXT_RISE := 14.0
const TRAVEL_PX_PER_S := 280.0      # a mote or bolt with no projectile in the sim
const FALL_PX := 88.0               # a ground travel (a shard, a rock) falls this far
const FALL_SECONDS := 0.24
const LOOP_SECONDS := 1.2           # a looping part with no duration given
const TIER_SHADER := "res://assets/shaders/fx_tier.gdshader"

var view: WorldView = null
## With no world view (the galleries): entity id -> Node2D whose position is the entity's feet.
var stage: Dictionary = {}
var stage_clock: float = 0.0
var _fx: Array[Dictionary] = []      # instances, see _spawn()
var _texts: Array[Dictionary] = []   # {text, at, t0, colour, seconds, big, follow}
var _painters: Dictionary = {}       # tier swap key -> Node2D drawing with the recolour shader
var _font: Font = null
var _font_big: Font = null


func _ready() -> void:
	_font = WorldView.small_font()
	_font_big = WorldView.big_font()


func now() -> float:
	return view.clock if view != null else stage_clock


## Where an entity's feet are drawn now.
func where(id: int) -> Vector2:
	if view != null:
		return view.entity_pos(id)
	var n: Node2D = stage.get(id, null)
	return n.position if n != null else Vector2.ZERO


## An entity's aim in angle units (0 east, 64 south).
func aim_of(id: int) -> int:
	if view != null and view.sim() != null:
		var s := view.sim()
		if id >= 0 and id < s.delvers.size() and id < WorldView.FIRST_ENTITY_ID:
			return s.delvers[id].aim
		var m := view.monster(id)
		return m.aim if m != null else 0
	var n: Node2D = stage.get(id, null)
	return int(n.get_meta("aim", 0)) if n != null else 0


func knows(id: int) -> bool:
	if view != null:
		return view.actor(id) != null
	return stage.has(id)


## Half the height of an entity's body above its feet, where centred effects attach.
func body_lift(id: int) -> float:
	var prefix := ""
	if view != null:
		var a := view.actor(id)
		if a != null:
			prefix = a.prefix
	else:
		var n: Node2D = stage.get(id, null)
		if n is ActorSprite:
			prefix = (n as ActorSprite).prefix
	if prefix.is_empty():
		return 12.0
	var key := prefix + "_idle"
	if not SpriteBank.has(key):
		return 12.0
	return roundf(SpriteBank.pivot(key).y * 0.42)


# ------------------------------------------------------------------ playing

## Plays a map entry ("impact:cold", "skill:frost_slam", "boss:hoarfang:cleave") or a bare
## strip ("fx/roll_dust"). The context, all optional:
##   caster, target   entity ids (the anchors "caster" and "target"; -1 for none)
##   at               a ground point in world pixels (the anchor "ground"; else the target's or caster's feet)
##   to               where a travel or a line ends (else the target, else `length` along the aim)
##   aim              radians; rotates single-row strips and picks the facing row of three-row ones
##   tier             the weapon tier for strips recoloured by tier (1 to 5)
##   element          picks a by_element table and the "element" tint
##   large            the large impact (a heavy hit, 15% of the target's health, a boss)
##   seconds          how long the looping parts (zone, overlay, marker, a looping cast) last
##   radius, length   sizes in pixels the strip is scaled to (else the map's)
##   parts            only these parts (["cast"]), else all of them
##   delay            seconds before it starts
##   tag              loops carry it, so stop(tag) can end them
##   tint             a Color multiplied in
## Returns the seconds until the impact lands (its travel time), for whoever chains on it.
func play(key: String, ctx: Dictionary = {}) -> float:
	if key.begins_with("fx/"):
		if SpriteBank.has(key):
			_part(key, "cast", {"anchor": String(ctx.get("anchor", "ground" if ctx.has("at") else "caster"))}, ctx, now() + float(ctx.get("delay", 0.0)))
		return 0.0
	var e := FxBook.entry(key, String(ctx.get("element", "")))
	if e.is_empty():
		return 0.0
	var parts: Array = ctx.get("parts", FxBook.PARTS)
	var start := now() + float(ctx.get("delay", 0.0))
	var arrive := start
	if parts.has("cast") and e.has("cast"):
		_part(String(e["cast"]), "cast", e, ctx, start)
	if parts.has("travel") and e.has("travel"):
		arrive = _travel(String(e["travel"]), e, ctx, start)
		if parts.has("travel_body") and e.has("travel_body"):
			_travel(String(e["travel_body"]), e, ctx, start)
	var impact := String(e.get("impact", ""))
	if bool(ctx.get("large", false)) and e.has("impact_large"):
		impact = String(e["impact_large"])
	if parts.has("impact") and not impact.is_empty():
		_part(impact, "impact", e, ctx, arrive)
	for part: String in ["zone", "overlay", "marker"]:
		if parts.has(part) and e.has(part):
			_part(String(e[part]), part, e, ctx, arrive if part == "zone" else start)
	return arrive - now()


## A strip flown from one point to another over `seconds`, turned to its heading: a shot with
## no projectile in a sim behind it (the galleries).
func fly(strip: String, from: Vector2, to: Vector2, seconds: float, tint: Color = Color.WHITE) -> void:
	if not SpriteBank.has(strip):
		return
	var t0 := now()
	var inst := _instance(strip, from, -1, Vector2.ZERO, t0, (to - from).angle(), 0, false, Vector2.ONE, tint, [],
			true, t0 + seconds, "")
	inst["travel"] = {"from": from, "to": to, "to_id": -1, "t1": t0 + seconds}
	inst["turns"] = true
	_fx.append(inst)


## Ends the loops started with this tag (a status that ran out, a guard lowered).
func stop(tag: String) -> void:
	var keep: Array[Dictionary] = []
	for f in _fx:
		if String(f.get("tag", "")) != tag:
			keep.append(f)
	_fx = keep


func has_tag(tag: String) -> bool:
	for f in _fx:
		if String(f.get("tag", "")) == tag:
			return true
	return false


## Ends everything that follows an entity (it died or left).
func stop_following(id: int) -> void:
	var keep: Array[Dictionary] = []
	for f in _fx:
		if int(f.get("follow", -1)) != id or not bool(f.get("loop", false)):
			keep.append(f)
	_fx = keep


## Plays fx/<name> once at `at`. `follow` >= 0 keeps it on that entity.
func spawn(fx_name: String, at: Vector2, clock: float, angle: float = 0.0, tint: Color = Color.WHITE,
		follow: int = -1, flip: bool = false) -> void:
	var key := "fx/" + fx_name
	if not SpriteBank.has(key):
		return
	_fx.append(_instance(key, at, follow, Vector2.ZERO, clock, angle, 0, flip, Vector2.ONE, tint, [], false, -1.0, ""))


## A floating word or number that rises and fades.
func text(message: String, at: Vector2, colour: Color, clock: float, big: bool = false,
		seconds: float = TEXT_SECONDS, follow: int = -1) -> void:
	# Stack words that land on the same spot in the same moment.
	var lift := 0.0
	for t in _texts:
		if clock - float(t["t0"]) < 0.2 and (t["at"] as Vector2).distance_to(at) < 10.0:
			lift += 8.0
	_texts.append({"text": message, "at": at - Vector2(0, lift), "t0": clock, "colour": colour,
			"seconds": seconds, "big": big, "follow": follow})


func clear() -> void:
	_fx.clear()
	_texts.clear()


func count() -> int:
	return _fx.size()


# ------------------------------------------------------------------ parts

func _instance(strip: String, at: Vector2, follow: int, offset: Vector2, t0: float, angle: float, row: int,
		flip: bool, scale_v: Vector2, tint: Color, swap: Array, loop: bool, until: float, tag: String) -> Dictionary:
	return {"strip": strip, "at": at, "follow": follow, "offset": offset, "t0": t0, "angle": angle, "row": row,
			"flip": flip, "scale": scale_v, "tint": tint, "swap": swap, "loop": loop, "until": until, "tag": tag,
			"mat": _swap_key(swap)}


## One non-moving part at its anchor.
func _part(strip: String, part: String, e: Dictionary, ctx: Dictionary, t0: float) -> void:
	if not SpriteBank.has(strip):
		return
	var anchor := FxBook.anchor(e, part)
	var caster := int(ctx.get("caster", -1))
	var target := int(ctx.get("target", -1))
	var follow := -1
	var at: Vector2 = ctx.get("at", Vector2.ZERO)
	match anchor:
		"caster":
			follow = caster
		"target":
			follow = target if target >= 0 else -1
			if follow < 0 and not ctx.has("at"):
				follow = caster
		"line":
			follow = caster
	if follow >= 0 and not knows(follow):
		follow = -1
	if follow < 0 and not ctx.has("at") and caster >= 0:
		at = where(caster)
	var offset := Vector2.ZERO
	if follow >= 0 and not _feet_pivot(strip):
		offset = Vector2(0, -body_lift(follow))
	var aim := float(ctx.get("aim", 0.0))
	var row := 0
	var flip := false
	var angle := 0.0
	if SpriteBank.rows(strip) == 3:
		var f := SpriteBank.facing(int(roundf(aim / TAU * 256.0)) & 255)
		row = f.x
		flip = f.y == 1
	elif _turns(strip, e):
		angle = aim
	# Zones, overlays and markers last; a cast lasts when its entry loops (a status, the guard).
	var loop := part in ["zone", "overlay", "marker"] or (part == "cast" and (bool(e.get("loop", false)) or bool(ctx.get("loop", false))))
	var until := -1.0
	if loop:
		until = t0 + float(ctx.get("seconds", LOOP_SECONDS))
	var tint := _tint(e, ctx)
	var inst := _instance(strip, at, follow, offset, t0, angle, row, flip, _scale(strip, e, ctx), tint,
			FxBook.tier_swap(e, int(ctx.get("tier", 1))), loop, until, String(ctx.get("tag", "")))
	if bool(ctx.get("face", false)) and follow >= 0 and SpriteBank.rows(strip) == 3:
		inst["face_of"] = follow        # a held glint turns with its delver
	_fx.append(inst)


## A moving part: a bolt or mote from the caster to its end, a beam laid along the line, or a
## shard falling onto a ground point. Returns when it arrives.
func _travel(strip: String, e: Dictionary, ctx: Dictionary, t0: float) -> float:
	if not SpriteBank.has(strip):
		return t0
	var anchor := FxBook.anchor(e, "travel")
	var caster := int(ctx.get("caster", -1))
	var target := int(ctx.get("target", -1))
	var aim := float(ctx.get("aim", 0.0))
	var tint := _tint(e, ctx)
	var swap := FxBook.tier_swap(e, int(ctx.get("tier", 1)))
	var origin: Vector2 = where(caster) - Vector2(0, body_lift(caster)) if caster >= 0 else ctx.get("at", Vector2.ZERO)
	var info := SpriteBank.info(strip)
	# A beam: one strip as long as the line (it has a length of its own in the manifest).
	if info.has("length_px") or info.has("tile_along"):
		var want := float(ctx.get("length", e.get("length_px", info.get("length_px", 64))))
		if ctx.has("to"):
			var to: Vector2 = ctx["to"]
			want = origin.distance_to(to)
			aim = (to - origin).angle()
		var sx := want / maxf(1.0, float(info.get("length_px", SpriteBank.frame_size(strip).x)))
		var sy := 1.0
		if ctx.has("width") and info.has("width_px"):
			sy = float(ctx["width"]) / float(info["width_px"])
		_fx.append(_instance(strip, origin, -1, Vector2.ZERO, t0, aim, 0, false, Vector2(sx, sy), tint, swap,
				false, -1.0, String(ctx.get("tag", ""))))
		return t0 + SpriteBank.length(strip) * 0.5
	# A fall onto the ground (Icefall's shards, a falling rock).
	if anchor == "ground":
		var land: Vector2 = ctx.get("at", where(target) if target >= 0 else origin)
		var inst := _instance(strip, land - Vector2(0, FALL_PX), -1, Vector2.ZERO, t0, 0.0, 0, false,
				_scale(strip, e, ctx), tint, swap, true, t0 + FALL_SECONDS, String(ctx.get("tag", "")))
		inst["travel"] = {"from": land - Vector2(0, FALL_PX), "to": land, "to_id": -1, "t1": t0 + FALL_SECONDS}
		_fx.append(inst)
		return t0 + FALL_SECONDS
	# A trail of the caster's own dash (a charge's dust, a lunge): it rides with the caster.
	if anchor == "caster" and caster >= 0 and target < 0 and knows(caster):
		var seconds := float(ctx.get("seconds", 0.0))
		var inst := _instance(strip, origin, caster, Vector2(0, -body_lift(caster)), t0, aim, 0, false,
				_scale(strip, e, ctx), tint, swap, seconds > 0.0, t0 + seconds, String(ctx.get("tag", "")))
		_fx.append(inst)
		return t0
	# A bolt or a mote: from the caster to the target, a point, or along the aim.
	var end: Vector2 = origin + Vector2.from_angle(aim) * float(ctx.get("length", e.get("length_px", 96)))
	var to_id := -1
	if ctx.has("to"):
		end = ctx["to"]
	elif target >= 0 and knows(target):
		to_id = target
		end = where(target) - Vector2(0, body_lift(target))
	var seconds := maxf(0.08, origin.distance_to(end) / TRAVEL_PX_PER_S)
	var inst := _instance(strip, origin, -1, Vector2.ZERO, t0, (end - origin).angle(), 0, false, _scale(strip, e, ctx),
			tint, swap, true, t0 + seconds, String(ctx.get("tag", "")))
	inst["travel"] = {"from": origin, "to": end, "to_id": to_id, "t1": t0 + seconds}
	inst["turns"] = true
	_fx.append(inst)
	return t0 + seconds


func _feet_pivot(strip: String) -> bool:
	return SpriteBank.pivot(strip).y >= float(SpriteBank.frame_size(strip).y) * 0.75


## A single-row strip turns to the aim when the map says so, or when it is drawn facing right
## or as an arc or cone.
func _turns(strip: String, e: Dictionary) -> bool:
	if bool(e.get("rotate", false)):
		return true
	var info := SpriteBank.info(strip)
	return info.has("faces") or info.has("arc_deg") or info.has("cone_deg")


## Scaled to the radius the game asks for (or the map's), when the strip knows its own.
func _scale(strip: String, e: Dictionary, ctx: Dictionary) -> Vector2:
	if ctx.has("scale"):
		return Vector2.ONE * float(ctx["scale"])
	var info := SpriteBank.info(strip)
	var own := float(info.get("radius_px", 0))
	var want := float(ctx.get("radius", e.get("radius_px", 0)))
	if own > 0.0 and want > 0.0:
		return Vector2.ONE * clampf(want / own, 0.25, 6.0)
	return Vector2.ONE


func _tint(e: Dictionary, ctx: Dictionary) -> Color:
	var c: Color = ctx.get("tint", Color.WHITE)
	var t: Variant = e.get("tint", null)
	if t is String:
		if String(t) == "element":
			c *= Pal.element(String(ctx.get("element", ""))).lerp(Color.WHITE, 0.35)
		else:
			c *= Pal.named(String(t))
	elif e.has("tint_hint"):
		# Monster swings drawn in a neutral key take a hint of the monster's colour.
		c *= Pal.named(String(e["tint_hint"])).lerp(Color.WHITE, 0.45)
	return c


# ------------------------------------------------------------------ drawing

func _swap_key(swap: Array) -> String:
	if swap.is_empty():
		return ""
	var to: Array = swap[1]
	var parts: PackedStringArray = []
	for c: Color in to:
		parts.append(c.to_html(false))
	return ",".join(parts)


func _painter(mat_key: String, swap: Array) -> Node2D:
	if _painters.has(mat_key):
		return _painters[mat_key]
	var p := Node2D.new()
	var mat := ShaderMaterial.new()
	mat.shader = load(TIER_SHADER) as Shader
	var from: Array = swap[0]
	var to: Array = swap[1]
	for i in mini(5, from.size()):
		var a: Color = from[i]
		var b: Color = to[i]
		mat.set_shader_parameter("key_%d" % i, Vector3(a.r, a.g, a.b))
		mat.set_shader_parameter("to_%d" % i, Vector3(b.r, b.g, b.b))
	p.material = mat
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(p)
	p.draw.connect(_draw_set.bind(p, mat_key))
	p.set_meta("extra", [])
	_painters[mat_key] = p
	return p


## Drops what has finished, makes sure every recolour has its painter, and redraws them all.
func _process(delta: float) -> void:
	if view == null:
		stage_clock += delta
	var clock := now()
	var keep: Array[Dictionary] = []
	for f in _fx:
		var age := clock - float(f["t0"])
		if bool(f["loop"]):
			if clock > float(f["until"]):
				continue
		elif age > SpriteBank.length(String(f["strip"])):
			continue
		if int(f["follow"]) >= 0 and not knows(int(f["follow"])):
			continue
		keep.append(f)
		if not String(f["mat"]).is_empty():
			_painter(String(f["mat"]), f["swap"])
	_fx = keep
	queue_redraw()
	for k: String in _painters:
		(_painters[k] as Node2D).queue_redraw()


func _draw() -> void:
	if view != null and view.sim() != null:
		_draw_orbs(view.sim())
		_draw_projectiles()
	_draw_set(self, "")
	_draw_texts(now())


## A strip drawn once this frame by a recolour painter (an arrow's tier trail).
func _paint_later(swap: Array, args: Array) -> void:
	var p := _painter(_swap_key(swap), swap)
	(p.get_meta("extra") as Array).append(args)


## Draws the live instances that use one material (the plain ones on the layer itself).
func _draw_set(ci: CanvasItem, mat_key: String) -> void:
	var clock := now()
	if ci != self:
		for a: Array in ci.get_meta("extra"):
			paint_strip(ci, String(a[0]), 0, int(a[1]), a[2], float(a[3]), false, Vector2.ONE, Color.WHITE)
		ci.set_meta("extra", [])
	for f in _fx:
		if String(f["mat"]) != mat_key:
			continue
		var age := clock - float(f["t0"])
		if age < 0.0:
			continue
		var strip := String(f["strip"])
		var pose := _pose(f, age)
		var at: Vector2 = pose[0]
		var angle := float(pose[1])
		var row := int(f["row"])
		var flip := bool(f["flip"])
		if f.has("face_of"):
			var facing := SpriteBank.facing(aim_of(int(f["face_of"])))
			row = facing.x
			flip = facing.y == 1
		var frame := SpriteBank.loop_frame(strip, age) if bool(f["loop"]) else SpriteBank.once_frame(strip, age)
		paint_strip(ci, strip, row, frame, at, angle, flip, f["scale"], f["tint"])


## Where an instance is drawn `age` seconds in, and its angle: [at, angle].
func _pose(f: Dictionary, age: float) -> Array:
	var at: Vector2 = f["at"]
	var angle := float(f["angle"])
	if f.has("travel"):
		var tr: Dictionary = f["travel"]
		var to: Vector2 = tr["to"]
		if int(tr["to_id"]) >= 0 and knows(int(tr["to_id"])):
			to = where(int(tr["to_id"])) - Vector2(0, body_lift(int(tr["to_id"])))
		var span := maxf(0.001, float(tr["t1"]) - float(f["t0"]))
		var from: Vector2 = tr["from"]
		at = from.lerp(to, clampf(age / span, 0.0, 1.0))
		if bool(f.get("turns", false)):
			angle = (to - from).angle()
	elif int(f["follow"]) >= 0:
		at = where(int(f["follow"])) + (f["offset"] as Vector2)
	return [at, angle]


## The light of the effects playing now (T-142), for the dark's pass: each instance whose strip
## glows in the art's light map (fx/lights.json: fire and sparks warm, frost cold) lights round where
## it is drawn, rising fast as it starts and fading as it ends; a loop (a status, a zone) glows
## steadily. The effects come from Sim.events, so their light does too. Presentation only.
func lights(rect: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var map := light_map()
	if map.is_empty():
		return out
	var clock := now()
	for f in _fx:
		var strip := String(f["strip"])
		var li: Dictionary = map.get(strip, {})
		if li.is_empty():
			continue
		var age := clock - float(f["t0"])
		if age < 0.0:
			continue
		var k := 0.85
		if not bool(f["loop"]):
			var u := clampf(age / maxf(0.05, SpriteBank.length(strip)), 0.0, 1.0)
			k = minf(1.0, u * 6.0) * (1.0 - u * u)
		if k <= 0.02:
			continue
		var at: Vector2 = _pose(f, age)[0]
		var sc: Vector2 = f["scale"]
		var glow := float(li.get("radius", 48)) * clampf(maxf(absf(sc.x), absf(sc.y)), 0.5, 2.0)
		if not rect.grow(glow).has_point(at):
			continue
		out.append({"at": at, "glow": glow, "power": float(li.get("power", 0.5)) * k,
				"colour": Pal.named(String(li.get("colour", "flame"))), "rule": 0.0})
	return out


static var _light_map: Dictionary = {}
static var _light_map_loaded: bool = false


## The art's light map of effect strips (tools/art/fam_lights.py), read once.
static func light_map() -> Dictionary:
	if not _light_map_loaded:
		_light_map_loaded = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/fx/lights.json"))
		if parsed is Dictionary:
			_light_map = (parsed as Dictionary).get("lights", {})
	return _light_map


## One frame of a strip at `at` (its pivot), turned, mirrored and scaled.
static func paint_strip(ci: CanvasItem, key: String, row: int, frame: int, at: Vector2, angle: float, flip: bool,
		scale_v: Vector2, tint: Color) -> void:
	var tex := SpriteBank.texture(key)
	if tex == null:
		return
	var size := Vector2(SpriteBank.frame_size(key))
	var piv := SpriteBank.pivot(key)
	var src := SpriteBank.region(key, row, frame)
	ci.draw_set_transform(at.round(), angle, Vector2(-scale_v.x if flip else scale_v.x, scale_v.y))
	ci.draw_texture_rect_region(tex, Rect2(-piv, size), src, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_texts(clock: float) -> void:
	var kept_texts: Array[Dictionary] = []
	for t in _texts:
		var age := clock - float(t["t0"])
		var seconds := float(t["seconds"])
		if age > seconds:
			continue
		kept_texts.append(t)
		var at: Vector2 = t["at"]
		if int(t["follow"]) >= 0:
			at = where(int(t["follow"])) + Vector2(0, -30)
		var rise := TEXT_RISE * minf(1.0, age / 0.35)
		var a := clampf((seconds - age) / 0.25, 0.0, 1.0)
		WorldView.outlined_text(self, _font_big if bool(t["big"]) else _font, String(t["text"]),
				at - Vector2(0, rise), Color(t["colour"] as Color, a), true)
	_texts = kept_texts


## Projectiles where the sim has them. A delver's arrow is its weapon's travel body with the
## tier's trail behind it; a monster's shot is the strip its attack names in the map.
func _draw_projectiles() -> void:
	var sim := view.sim()
	if sim == null:
		return
	for p in sim.projectiles:
		var at := view.entity_pos(p.id) + Vector2(0, -10)
		var angle := float(p.dir & 255) / 256.0 * TAU
		if p.monster >= 0:
			var m := view.monster(p.monster)
			var def: Dictionary = m.def if m != null else Content.monster(p.kind)
			var atk: Dictionary = m.attack() if m != null else {}
			var e := FxBook.entry(FxBook.monster_attack_key(p.kind, atk, def))
			var body := String(e.get("travel_body", e.get("travel", e.get("cast", "fx/sling_stone"))))
			if not SpriteBank.has(body):
				body = "fx/sling_stone"
			paint_strip(self, body, 0, SpriteBank.loop_frame(body, view.clock), at, angle if _turns(body, e) else 0.0,
					false, Vector2.ONE, Color.WHITE)
			continue
		var d: Delver = sim.delvers[p.slot] if p.slot >= 0 and p.slot < sim.delvers.size() else null
		var e := FxBook.entry(FxBook.skill_key("pinning_shot")) if p.pin else {}
		var weapon_e := FxBook.entry(FxBook.weapon_key(d.weapon if d != null else {}, false))
		var trail := String(weapon_e.get("travel", ""))
		var body := String(e.get("travel", weapon_e.get("travel_body", "fx/arrow")))
		var tier := view.tier_of(d) if d != null else 1
		if SpriteBank.has(trail):
			var swap := FxBook.tier_swap(weapon_e, tier)
			var frame := SpriteBank.loop_frame(trail, view.clock)
			if swap.is_empty():
				paint_strip(self, trail, 0, frame, at, angle, false, Vector2.ONE, Color.WHITE)
			else:
				_paint_later(swap, [trail, frame, at, angle])
		if SpriteBank.has(body):
			paint_strip(self, body, 0, SpriteBank.loop_frame(body, view.clock), at, angle, false, Vector2.ONE,
					Pal.RIME if p.pin else Color.WHITE)


## Orbs the local delver can see (Sim.orbs_for): a first-lesson orb is its owner's alone and
## glows for them; the ring empties as the orb's lifetime runs out.
func _draw_orbs(sim: Sim) -> void:
	var slot := view.local_slot()
	if slot < 0 or slot >= sim.delvers.size():
		return
	var key := "fx/orb_float"
	var tex := SpriteBank.texture(key)
	for o in sim.orbs_for(slot):
		var at := Vector2(Fx.to_float(o.x), Fx.to_float(o.y))
		var colour := Pal.essence(o.colour, view.clock)
		var bob := roundf(sin(view.clock * 3.0 + float(o.id)) * 1.5)
		var centre := at + Vector2(0, -6 + bob)
		if o.owner == slot:
			var pulse := 0.5 + 0.5 * sin(view.clock * 5.0)
			draw_circle(centre, 11.0 + pulse * 2.0, Color(colour, 0.12 + 0.1 * pulse))
			draw_circle(centre, 7.0, Color(colour, 0.25))
		if tex != null:
			draw_texture_rect_region(tex, Rect2(centre - SpriteBank.pivot(key), Vector2(SpriteBank.frame_size(key))),
					SpriteBank.region(key, 0, SpriteBank.loop_frame(key, view.clock)), colour)
		var left := float(o.ticks_left) / float(Orb.LIFETIME)
		draw_arc(centre, 9.0, -PI / 2.0, -PI / 2.0 + TAU * left, 32, Color(colour, 0.85), 1.0)
