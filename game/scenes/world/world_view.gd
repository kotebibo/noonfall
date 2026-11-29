class_name WorldView
extends Node2D
## Draws a run. It reads the Sim through a RunDriver and never writes to it, interpolates
## between ticks so 30 simulation ticks look smooth at any frame rate, and turns Sim.events
## into effects, sound and the character moments (C1). Layers, bottom to top:
##   tiles (TileLayer: floor, walls, doors), decals (the bog, the bodies' shadows), the dark's pass
##   (DarkLayer.mask, T-149: the floor's mood and the rule's dark, with the lights), wall lights
##   (WallLights: torches and braziers), ground (snares, telegraphs, items, finds), actors (y-sorted
##   ActorSprites, each shaded by the dark at its feet, and the props: braziers, pillars), dark (what
##   the dark never hides: telegraphs on a dark floor, glints, flares), fx (FxLayer: every effect
##   strip, projectiles, orbs, floating words), over (bars, marks, toasts). The HUD is a CanvasLayer of
##   its own: nothing here dims it.
## Effects are played by key from the art's effect maps (FxBook), so any monster, boss,
## skill or status the sim names draws without code here knowing it.
## Built in code, so main.gd can make one with WorldView.new() and bind() it.

## A character moment for the HUD (the first-kill toast and friends): kind is the event type
## (first_kill, xp, level, orb, absorb, spoils, death, over) and info is the event.
signal moment(kind: String, info: Dictionary)

const TICK_SECONDS := 1.0 / 30.0
const SHAKE_PX := 2.0                  # projector rule: at most 2 px, and it can be turned off
const FIRST_ENTITY_ID := 16            # Sim: ids below are the delvers' slots
const LARGE_HIT_PCT := 15              # a hit of 15% of the target's health uses the large impact
const FALL_LEAD_TICKS := 7             # a ground travel (a shard) starts falling this many ticks before it lands
const BOSS_LOW_PCT := 20                # a warden under 20% health: the fight theme's intensity 2
## A floor zone's crystal light (T-073): the glow under its clusters, by the zone's stone.
const ZONE_GLOW: Dictionary = {"north": Color("ee8a34"), "east": Color("9bcf5a"), "south": Color("a57be0"),
		"west": Color("8fb0c8"), "centre": Color("f9d25c")}
const SEEN_PX := 160.0                 # a room within this of a living delver is seen (the floor's light)
## The body strip a delver plays for an active, when it is not the cast (dashes play none).
const ACTIVE_BODY: Dictionary = {
	"shield_bash": "attack", "pinning_shot": "heavy", "sidestep": "", "lunge": "", "glacier_charge": "",
}
## A boss's mark on its target ("boss:<kind>:mark"); a boss without one uses the quarry mark.
const MARK_FALLBACK := "fx/hael_mark"
## The floating word for each row of the sim's status table (statuses.json).
const STATUS_WORDS: Dictionary = {
	"fallen": "Fallen in", "corroded": "Corroded", "mired": "Mired", "withered": "Withered",
	"numb": "Numb", "chill": "Chilled", "poison": "Poisoned", "heavy_poison": "Heavily poisoned",
	"root": "Rooted", "stun": "Stunned", "bleeding": "Bleeding", "paralysis": "Paralysed", "pin": "Pinned",
	"hitstun": "Reeling",
}

static var shake_enabled: bool = true
## The web build (single-threaded wasm) leaves the monsters out of view alone each frame: hidden,
## not placed, shaded or animated, and the overlay skips their marks. Presentation only; a monster
## is placed again the frame it comes into view. (The page's ?cull=0 turns it off: WebTune.)
static var cull_offscreen: bool = OS.has_feature("web")
static var _small_font: Font = null
static var _big_font: Font = null

## The HUD may draw the first-kill, level and absorb toasts itself and switch these off.
var world_toasts: bool = true
var driver: RunDriver = null
var input: InputCapture = null
var clock: float = 0.0                 # presentation seconds since the view was made
var alpha: float = 0.0                 # how far the display is between the last two ticks
## Previews only: draw every delver's gear and trails at this tier (0: their weapon's own).
var tier_override: int = 0
## Previews only: the camera looks here (world pixels) instead of at the local delver.
var focus_override: Vector2 = Vector2.INF

var tiles: TileLayer = null
var ground: GroundLayer = null
var actors: Node2D = null
var fx: FxLayer = null
var dark: DarkLayer = null              # the dark of a Bell floor, and what it never hides (T-107, T-149)
var walls: WallLights = null            # the wall torches and braziers of a lit room (T-149)
var over: OverLayer = null
var rift: RiftLayer = null              # the M4 rifts' devices, rims, clouds, lamps and holds (T-135)
var blood: BloodLayer = null            # the race mechanics on the delvers (T-137)
var sound: SoundBoard = null

var _sim: Sim = null
var _prev: Dictionary = {}             # entity id -> Vector2 at the previous tick
var _curr: Dictionary = {}             # entity id -> Vector2 at the latest tick
var _since_tick: float = 0.0
## Ticks applied since the last frame, and in the frame before: more than two a frame is a
## driver catching up (a rejoined run replays from tick 0), so one-shot sounds are hushed.
var _ticks_this_frame: int = 0
var _ticks_last_frame: int = 0
var _actors: Dictionary = {}           # entity id -> ActorSprite
var _monsters: Dictionary = {}         # monster id -> Monster
var _telegraphs: Dictionary = {}       # telegraph key -> the telegraph at the last tick
var _moves: Dictionary = {}            # telegraph key -> the warden move it belongs to
var _props: Array[Dictionary] = []     # {node: Sprite2D, kind: brazier|pillar, index}
var _shake_until: float = 0.0
var _shake_px: float = 0.0
var _surface: String = "stone"
var _blocked: Dictionary = {}          # slots that blocked during the tick being read
var _first_kill_tick: Dictionary = {}  # slot -> the tick its last first kill landed
var _status_shown: Dictionary = {}     # "target:status" -> clock it was last named
var _skill_now: Dictionary = {}        # slot -> the active used this tick (its hits take its impact)
var _place: Dictionary = {}            # where the party is (cues.json places): music, ambience, surface
var _floor_place: Dictionary = {}      # the floor's own place, for a party leaving a rift
var _fighting: int = -1                # the boss whose theme plays, or -1
## Rooms and corridors of a generated floor seen this Bell (by index), for the minimap (T-073).
var seen_rooms: Dictionary = {}
## Delvers holding INTERACT on an orb (CR-010): slot -> {t0, orb}; FxLayer draws the hold ring.
var absorbing: Dictionary = {}
var seen_corridors: Dictionary = {}
var _cull_rect: Rect2 = Rect2()        # this frame's view, grown further: what is placed when culling
var _on_screen: Rect2 = Rect2()        # this frame's view, grown: the bodies the dark shades


func _ready() -> void:
	_build()


func _build() -> void:
	if tiles != null:
		return
	tiles = TileLayer.new()
	add_child(tiles)
	ground = GroundLayer.new()
	ground.view = self
	add_child(ground.decals)
	dark = DarkLayer.new()
	dark.view = self
	add_child(dark.mask)
	walls = WallLights.new()
	walls.view = self
	add_child(walls)
	add_child(ground)
	rift = RiftLayer.new()
	rift.view = self
	add_child(rift)
	blood = BloodLayer.new()
	blood.view = self
	add_child(blood)
	actors = Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	add_child(dark)
	fx = FxLayer.new()
	fx.view = self
	add_child(fx)
	over = OverLayer.new()
	over.view = self
	add_child(over)
	add_child(rift.top())
	add_child(blood.top())
	sound = SoundBoard.new()
	add_child(sound)


func _exit_tree() -> void:
	release_caches()


## Lets go of the static caches (sheets, maps, fonts); they reload on demand.
static func release_caches() -> void:
	SpriteBank.release()
	FxBook.release()
	_small_font = null
	_big_font = null


func bind(run_driver: RunDriver, input_capture: InputCapture) -> void:
	driver = run_driver
	input = input_capture
	driver.started.connect(_on_started)
	driver.ticked.connect(_on_ticked)


# ------------------------------------------------------------------ what the layers read

func sim() -> Sim:
	return _sim


func local_slot() -> int:
	return driver.local_slot if driver != null else 0


func actor(id: int) -> ActorSprite:
	return _actors.get(id, null)


func monster(id: int) -> Monster:
	return _monsters.get(id, null)


## Where a word over an entity sits: `px` above the feet, or above the head of a warden or lord
## drawn taller than that (its frame's pivot in the manifest says how tall).
func over_head(id: int, px: float) -> Vector2:
	var a := actor(id)
	if a != null and a.kind == ActorSprite.KIND_BOSS and not a.prefix.is_empty():
		return Vector2(0, -maxf(px, SpriteBank.pivot(a.prefix + "_idle").y * 0.85))
	return Vector2(0, -px)


## Where an entity is drawn now: between its last two simulated positions.
func entity_pos(id: int) -> Vector2:
	var a: Vector2 = _prev.get(id, _curr.get(id, Vector2.ZERO))
	var b: Vector2 = _curr.get(id, a)
	return a.lerp(b, alpha)


## Where an entity is at the latest tick (effects start here).
func latest_pos(id: int) -> Vector2:
	return _curr.get(id, _prev.get(id, Vector2.ZERO))


## The move a warden has under way (the rotation entry's "do"), or "".
static func warden_move(m: Monster) -> String:
	if m != null and String(m.def.get("behaviour", "")) == "lord":
		return m.l_move          # a floor lord's pattern under way (lord.gd), "" between patterns
	if m == null or String(m.def.get("behaviour", "")) != "warden":
		return ""
	var phases: Array = m.def.get("phases", [])
	if m.w_phase < 0 or m.w_phase >= phases.size():
		return ""
	var rotation: Array = (phases[m.w_phase] as Dictionary).get("rotation", [])
	if m.w_act < 0 or m.w_act >= rotation.size():
		return ""
	return String((rotation[m.w_act] as Dictionary).get("do", ""))


## The attack a monster has under way: its attack, or a warden's move with its id.
static func attack_of(m: Monster) -> Dictionary:
	if m == null:
		return {}
	var move := warden_move(m)
	if not move.is_empty():
		var mv: Dictionary = (m.def.get("moves", {}) as Dictionary).get(move, {}).duplicate()
		mv["id"] = move
		mv["shape"] = String(mv.get("kind", mv.get("shape", "")))
		if String(mv.get("hit", "")) == "ruin":
			mv["hit"] = "lethal"     # a lord's ruin kills from full health: the lethal cue and edge flash
		return mv
	return m.attack()


## The gear tier a delver is drawn at: its class weapon's tier (tools/art/layers/README.md).
func tier_of(d: Delver) -> int:
	if tier_override > 0:
		return tier_override
	return clampi(int(d.weapon.get("tier", 1)), 1, 5)


static func aim_radians(aim: int) -> float:
	return float(aim & 255) / 256.0 * TAU


# ------------------------------------------------------------------ the run

## Called on the driver's started signal, or by main.gd for a driver already running.
func _on_started(started_sim: Sim) -> void:
	_build()
	_sim = started_sim
	_prev.clear()
	_curr.clear()
	_telegraphs.clear()
	_moves.clear()
	for child in actors.get_children():
		child.queue_free()
	_actors.clear()
	_props.clear()
	fx.clear()
	dark.clear()
	ground.ghosts.clear()
	over.toasts.clear()
	_index(started_sim)
	_snapshot(started_sim)
	_prev = _curr.duplicate()
	_sync_actors(started_sim)
	var atlas := atlas_of(started_sim)
	# On the web, fetch the run's packs at once: its monsters, its atlas, its delvers' gear.
	var kinds: Array = []
	for m in started_sim.monsters:
		if not kinds.has(m.kind):
			kinds.append(m.kind)
	var gear := {}
	for d in started_sim.delvers:
		gear[d.class_id] = maxi(int(gear.get(d.class_id, 1)), tier_of(d))
	AssetPacks.prefetch(kinds, atlas, gear)
	tiles.configure(started_sim.arena_w, started_sim.arena_h, wall_tiles(started_sim), atlas)
	tiles.set_doors(started_sim.doors)
	tiles.set_floor(floor_look(started_sim, atlas))
	walls.build(started_sim, tiles)
	seen_rooms.clear()
	seen_corridors.clear()
	_see(started_sim)
	_make_props(started_sim, atlas)
	rift.rebuild(started_sim)
	blood.clear()
	_fighting = -1
	_floor_place = Cues.place_of(started_sim)
	_enter_place(_floor_place)
	# The voices the run's monsters will use start on their way (a pack on the web).
	var voices: Array = []
	for kind: String in kinds:
		for move: String in Cues.MOVES:
			voices.append(String(Cues.voice(kind, move, String(Content.monster(kind).get("family", ""))).get("sound", "")))
	sound.prefetch(voices)
	if started_sim.bell_descent() and started_sim.tick == 0:
		_director_call("stinger", ["bell"])     # the Bell rings: a cohort descends
	_place_view(started_sim)


func _on_ticked(ticked_sim: Sim) -> void:
	if ticked_sim != _sim:
		_on_started(ticked_sim)
	_prev = _curr.duplicate()
	_index(ticked_sim)
	_snapshot(ticked_sim)
	_since_tick = 0.0
	_ticks_this_frame += 1
	sound.hush = _ticks_this_frame > 2 or _ticks_last_frame > 2
	_blocked.clear()
	_skill_now.clear()
	for e: Dictionary in ticked_sim.events:
		_event(e, ticked_sim)
	_diff_telegraphs(ticked_sim)
	_see(ticked_sim)


func _index(s: Sim) -> void:
	_monsters.clear()
	for m in s.monsters:
		_monsters[m.id] = m


func _snapshot(s: Sim) -> void:
	_curr = {}
	for d in s.delvers:
		_curr[d.slot] = Vector2(Fx.to_float(d.x), Fx.to_float(d.y))
	for m in s.monsters:
		_curr[m.id] = Vector2(Fx.to_float(m.x), Fx.to_float(m.y))
	for p in s.projectiles:
		_curr[p.id] = Vector2(Fx.to_float(p.x), Fx.to_float(p.y))


## One ActorSprite per delver and monster; monsters that leave the sim's list leave the screen.
func _sync_actors(s: Sim) -> void:
	for d in s.delvers:
		if not _actors.has(d.slot):
			var a := ActorSprite.new()
			a.setup_delver(d.slot, d.race_id, d.class_id, int(d.sheet.get("look", 0)), tier_of(d))
			actors.add_child(a)
			_actors[d.slot] = a
	for m in s.monsters:
		if not _actors.has(m.id):
			var a := ActorSprite.new()
			a.setup_monster(m.id, m.kind, m.order)
			actors.add_child(a)
			_actors[m.id] = a
	if _actors.size() > s.delvers.size() + s.monsters.size():
		for id: int in _actors.keys():
			if id >= FIRST_ENTITY_ID and not _monsters.has(id):
				(_actors[id] as ActorSprite).queue_free()
				_actors.erase(id)


## The rift's standing things, y-sorted with the actors: braziers and pillars, drawn from the
## atlas's own sheets ("<atlas>_brazier", "<atlas>_pillar") when it has them.
func _make_props(s: Sim, atlas: String) -> void:
	for k in s.braziers.size():
		var key := "tiles/%s_brazier" % atlas
		if not SpriteBank.has(key):
			key = "tiles/rimehollow_brazier"
		var z := s.braziers[k]
		_add_prop(key, Vector2(z.tx * Grid.TILE + Grid.TILE / 2, z.ty * Grid.TILE + Grid.TILE - 1), "brazier", k, 1.0)
	for k in s.pillars.size():
		var key := "tiles/%s_pillar" % atlas
		if not SpriteBank.has(key):
			key = "tiles/rimehollow_pillar"
		var p: Dictionary = s.pillars[k]
		var foot := Vector2(int(p["tx"]) * Grid.TILE + Grid.TILE, (int(p["ty"]) + 2) * Grid.TILE - 1)
		# The sheet is one tile wide; a pillar stands on 2 x 2 tiles, so it is drawn at twice the size.
		var footprint: Array = SpriteBank.info(key).get("solid_footprint_px", [16, 16])
		_add_prop(key, foot, "pillar", k, float(footprint[0]) / float(SpriteBank.frame_size(key).x))


## The tile atlas of a run: a Bell descent's floor by its floors.json id ("lantern_caves"), when
## the art has it; a rift by TileLayer.atlas_for.
static func atlas_of(s: Sim) -> String:
	if s.bell_descent() and s.rift_now != 0:
		return TileLayer.atlas_for(Content.rift_by_number(s.rift_now))
	if s.bell_descent():
		var table := Content.table("floors")
		for id: String in table:
			if int((table[id] as Dictionary).get("number", 0)) == s.floor:
				if SpriteBank.has("tiles/%s_atlas" % id):
					return id
				# A floor drawn by its regions keeps a base atlas for its crossroads (T-107).
				if FLOOR_BASE.has(id) and SpriteBank.has("tiles/%s_atlas" % String(FLOOR_BASE[id])):
					return String(FLOOR_BASE[id])
	return TileLayer.atlas_for(s.rift)


## Floors with no atlas of their own: the base their crossroads is drawn in. The False Sky's
## regions (the Kennel Wilds, the Barrowfields, the Shale Waste, the Sump) take their own atlases
## by zone (floors.json zones' `region`), and its single crossroads stands among the star cairns.
const FLOOR_BASE := {"false_sky": "star_cairns"}


## A generated floor's look for the tile layer (T-073), from Sim.layout: each floor cell's zone
## atlas ("<atlas>_<zone>" when the art has it; a cell with no room takes its nearest room's zone),
## the unlit cells of the outer edge, a crystal cluster in each lit room of a zone (its
## crystal_points: five in the portal's zone, three elsewhere), the Stele and the portal.
static func floor_look(s: Sim, atlas: String) -> Dictionary:
	var layout := s.layout
	var rooms: Array = layout.get("rooms", [])
	if s.rift_now != 0 or not layout.has("zones") or rooms.is_empty():
		return {}
	var cols := 0
	var rows := 0
	for r: Dictionary in rooms:
		var c: Array = r.get("cell", [0, 0])
		cols = maxi(cols, int(c[0]) + 1)
		rows = maxi(rows, int(c[1]) + 1)
	var cell_px := Vector2i(s.arena_w / maxi(1, cols), s.arena_h / maxi(1, rows))
	var zone_of: Dictionary = {}
	var dark: Dictionary = {}
	var queue: Array[Vector2i] = []
	for r: Dictionary in rooms:
		var c: Array = r.get("cell", [0, 0])
		var cell := Vector2i(int(c[0]), int(c[1]))
		zone_of[cell] = String(r.get("zone", ""))
		if not bool(r.get("lit", true)):
			dark[cell] = true
		queue.append(cell)
	# Every other cell takes the zone of its nearest room cell (breadth first, in a fixed order).
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := at + step
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows or zone_of.has(n):
				continue
			zone_of[n] = zone_of[at]
			if dark.has(at):
				dark[n] = true
			queue.append(n)
	var zone_atlas: Dictionary = {}
	var zone_defs: Dictionary = Content.floor_by_number(s.floor).get("zones", {})
	for cell: Vector2i in zone_of:
		var zone := String(zone_of[cell])
		var name := "%s_%s" % [atlas, zone]
		var region := String((zone_defs.get(zone, {}) as Dictionary).get("region", ""))
		if not region.is_empty() and SpriteBank.has("tiles/%s_atlas" % region):
			name = region
		zone_atlas[cell] = name if SpriteBank.has("tiles/%s_atlas" % name) else atlas
	var props: Array[Dictionary] = []
	var zones: Dictionary = layout["zones"]
	for zone: String in zones:
		var z: Dictionary = zones[zone]
		var kind := "crystal_5" if int(z.get("crystal_points", 3)) >= 5 else "crystal_3"
		for room_id: int in z.get("rooms", []):
			if room_id < 0 or room_id >= rooms.size():
				continue
			var r: Dictionary = rooms[room_id]
			if not bool(r.get("lit", true)):
				continue
			props.append({"kind": kind, "x": int(r["x"]) + int(r["w"]) / 2, "y": int(r["y"]) + 22,
					"glow": ZONE_GLOW.get(zone, Pal.LANTERN)})
	var stele: Variant = layout.get("stele")
	if stele is Dictionary:
		props.append({"kind": "stele", "x": int((stele as Dictionary)["x"]), "y": int((stele as Dictionary)["y"])})
	var portal: Variant = layout.get("portal")
	if portal is Dictionary:
		props.append({"kind": "portal", "x": int((portal as Dictionary)["x"]), "y": int((portal as Dictionary)["y"])})
	return {"zone_atlas": zone_atlas, "cell_px": cell_px, "dark": dark, "props": props}


## Rooms and corridors of a generated floor within the light of a living delver are seen.
func _see(s: Sim) -> void:
	var rooms: Array = s.layout.get("rooms", [])
	if rooms.is_empty() or not s.layout.has("zones"):
		return
	var corridors: Array = s.layout.get("corridors", [])
	for d in s.delvers:
		if not d.alive():
			continue
		var p := Vector2(Fx.to_float(d.x), Fx.to_float(d.y))
		for i in rooms.size():
			if seen_rooms.has(i):
				continue
			var r: Dictionary = rooms[i]
			if Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"])).grow(SEEN_PX).has_point(p):
				seen_rooms[i] = true
		for i in corridors.size():
			if seen_corridors.has(i):
				continue
			var c: Array = corridors[i]
			if Rect2(float(c[0]), float(c[1]), float(c[2]), float(c[3])).grow(SEEN_PX).has_point(p):
				seen_corridors[i] = true


## The grid's walls without the tiles the props stand on: a brazier or a standing pillar is
## drawn as itself, on floor, not as a block of wall.
static func wall_tiles(s: Sim) -> Array:
	var skip := {}
	for z in s.braziers:
		skip[Vector2i(z.tx, z.ty)] = true
	for p: Dictionary in s.pillars:
		for dy in 2:
			for dx in 2:
				skip[Vector2i(int(p["tx"]) + dx, int(p["ty"]) + dy)] = true
	var out: Array = []
	for t: Vector2i in TileLayer.grid_walls(s.grid):
		if not skip.has(t):
			out.append(t)
	return out


func _add_prop(key: String, at: Vector2, kind: String, index: int, scale_by: float) -> void:
	var node := Sprite2D.new()
	node.texture = SpriteBank.texture(key)
	node.centered = false
	node.region_enabled = true
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.position = at
	node.scale = Vector2.ONE * scale_by
	var piv := SpriteBank.pivot(key)
	node.offset = -piv
	node.region_rect = SpriteBank.region(key, 0, 0)
	actors.add_child(node)
	_props.append({"node": node, "key": key, "kind": kind, "index": index})


func _animate_props(s: Sim) -> void:
	var shaded := dark.active()
	for p in _props:
		var node: Sprite2D = p["node"]
		var key := String(p["key"])
		node.modulate = DarkLayer.as_modulate(dark.body_shade(node.position)) if shaded else Color.WHITE
		var info := SpriteBank.info(key)
		var frame := 0
		if node.texture == null:
			node.texture = SpriteBank.texture(key)
		match String(p["kind"]):
			"brazier":
				var z := s.braziers[int(p["index"])]
				var lit: Array = info.get("lit_frames", [0, 1])
				frame = int(info.get("unlit_frame", 2))
				if z.lit():
					frame = int(lit[SpriteBank.loop_frame(key, clock) % maxi(1, lit.size())])
			"pillar":
				var standing := bool(s.pillars[int(p["index"])].get("standing", true))
				frame = 0 if standing else SpriteBank.frames(key) - 1
				node.visible = standing or int(p.get("fell", 0)) > 0
		node.region_rect = SpriteBank.region(key, 0, frame)


func _process(delta: float) -> void:
	clock += delta
	_ticks_last_frame = _ticks_this_frame
	_ticks_this_frame = 0
	if driver == null or _sim == null:
		return
	_since_tick += delta
	alpha = clampf(_since_tick / TICK_SECONDS, 0.0, 1.0)
	_sync_actors(_sim)
	_place_view(_sim)
	dark.prepare(_sim)
	var shaded := dark.active()
	_on_screen = Rect2(-position, get_viewport_rect().size).grow(64.0)
	_cull_rect = _on_screen.grow(128.0)
	var slot := local_slot()
	for d in _sim.delvers:
		var a := actor(d.slot)
		var at := entity_pos(d.slot)
		a.position = at.round()
		_shade(a, at, shaded)
		a.animate_delver(d, _moved(d.slot), clock, alpha, d.slot == slot)
		if d.slot == slot and a.footstep:
			sound.footstep(_surface, at)
	var me := _delver(_sim, slot)
	for m in _sim.monsters:
		var a := actor(m.id)
		if not in_view(entity_pos(m.id)):
			a.visible = false
			continue
		a.position = entity_pos(m.id).round()
		_shade(a, entity_pos(m.id), shaded)
		# A Shale Wyrm underground is unseen (T-082): the ground layer draws its ripple instead.
		a.visible = not m.burrowed
		a.animate_monster(m, _moved(m.id), clock, alpha, m.hidden and _sees_hidden(_sim, me, m))
	_animate_props(_sim)
	_place_view(_sim)
	if input != null:
		input.aim_origin = global_position - _shake() + entity_pos(slot)
		driver.set_input(input.take_record())
	ground.queue_redraw()
	ground.decals.queue_redraw()
	fx.queue_redraw()
	over.queue_redraw()


## A body takes the dark at its feet: a share of the mood with a faint cold rim, all of the rule's
## dark (DarkLayer.body_shade, T-149). Out of the dark, nothing.
func _shade(a: ActorSprite, at: Vector2, shaded: bool) -> void:
	if not shaded:
		a.shade = Color(0, 0, 0, 0)
		a.rim = Color(1, 1, 1, 0)
		return
	if not _on_screen.has_point(at):
		return                       # off screen: it is shaded again when it comes into view
	var t0 := Time.get_ticks_usec()
	a.shade = dark.body_shade(at)
	a.rim = dark.rim_at(at, a.shade)
	DarkLayer.prepare_usec += Time.get_ticks_usec() - t0


## A hidden ambusher shows as an outline inside a living party delver's trap detection
## (24 + 2 x SIX px), or to the local delver's Tremor Sense (Sim.tremor_sees).
func _sees_hidden(s: Sim, me: Delver, m: Monster) -> bool:
	if me != null and s.tremor_sees(me, m):
		return true
	for d in s.delvers:
		if not d.alive():
			continue
		var r := float(24 + 2 * d.stat("SIX"))
		if latest_pos(d.slot).distance_squared_to(latest_pos(m.id)) <= r * r:
			return true
	return false


## True when a point is near enough the view to be drawn (always, unless culling).
func in_view(at: Vector2) -> bool:
	return not cull_offscreen or _cull_rect.has_point(at)


func _moved(id: int) -> bool:
	var a: Vector2 = _prev.get(id, Vector2.ZERO)
	var b: Vector2 = _curr.get(id, a)
	return a.distance_squared_to(b) > 0.01


## Centres an arena that fits the view; a bigger one follows the local delver, clamped to its
## edges. Shake is added on top and never moves the aim.
func _place_view(s: Sim) -> void:
	var view := get_viewport_rect().size
	var arena := Vector2(s.arena_w, s.arena_h)
	var base := ((view - arena) / 2.0).floor()
	if arena.x > view.x or arena.y > view.y:
		var focus := entity_pos(local_slot()) if focus_override == Vector2.INF else focus_override
		base = (view / 2.0 - focus).floor()
		if arena.x > view.x:
			base.x = clampf(base.x, view.x - arena.x - 16.0, 16.0)
		if arena.y > view.y:
			base.y = clampf(base.y, view.y - arena.y - 16.0, 32.0)
	position = base + _shake()


func _shake() -> Vector2:
	if not shake_enabled or clock >= _shake_until:
		return Vector2.ZERO
	var k := int(clock * 60.0)
	return Vector2(float((k * 7) % 3 - 1), float((k * 13) % 3 - 1)) * _shake_px


func shake(px: float, seconds: float = 0.15) -> void:
	_shake_px = minf(SHAKE_PX, maxf(px, _shake_px if clock < _shake_until else 0.0))
	_shake_until = clock + seconds


# ------------------------------------------------------------------ events

func _event(e: Dictionary, s: Sim) -> void:
	var type := String(e.get("type", ""))
	match type:
		"hit":
			_on_hit(e, s)
		"death":
			_on_death(e, s)
		"dodge":
			var slot := int(e["slot"])
			_play_row(type, latest_pos(slot))
			fx.play("fx/roll_dust", {"caster": slot})
		"dodged":
			fx.text("dodged", latest_pos(int(e["slot"])) + Vector2(0, -22), Pal.RIME, clock)
		"blocked":
			var slot := int(e["slot"])
			_blocked[slot] = true
			var at := latest_pos(slot)
			_play_row(type, at)
			var toward := (latest_pos(int(e.get("by", -1))) - at).normalized()
			fx.play("status:blocked", {"at": at + Vector2(0, -12) + toward * 8.0})
			fx.text("blocked", at + Vector2(0, -22), Pal.ICE, clock)
		"guard_up":
			var d := _delver(s, int(e["slot"]))
			if d != null:
				fx.play(FxBook.skill_key("guard"), {"caster": d.slot, "aim": aim_radians(d.aim), "parts": ["cast"],
						"seconds": 3600.0, "tag": "guard:%d" % d.slot, "face": true})
		"guard_down":
			fx.stop("guard:%d" % int(e["slot"]))
		"attack_start":
			var d := _delver(s, int(e["slot"]))
			if d != null and d.class_id == "ranger":
				_play_row(type, latest_pos(d.slot), -4.0)
		"attack_strike":
			var d := _delver(s, int(e["slot"]))
			if d != null:
				sound.play_at(Cues.weapon_sound(String(d.weapon.get("family", ""))), latest_pos(d.slot))
				# The weapon's trail on the strike, recoloured for the weapon's tier; a bow's
				# arrow and trail fly with the sim's projectile.
				fx.play(FxBook.weapon_key(d.weapon, bool(e.get("heavy", false))), {"caster": d.slot,
						"aim": aim_radians(d.aim), "tier": tier_of(d), "parts": ["cast"]})
		"active":
			_on_active(e, s)
		"interrupt":
			var at := latest_pos(int(e["monster"]))
			_play_row(type, at)
			fx.text("interrupted", at + over_head(int(e["monster"]), 26.0), Pal.LANTERN, clock)
		"stagger":
			var m := monster(int(e["monster"]))
			if m != null and m.boss():
				sound.play_at(Cues.boss_sound(m.kind, "stagger"), latest_pos(m.id))
				fx.play(FxBook.boss_key(m.kind, "stagger"), {"caster": m.id})
		"status":
			_on_status(e)
		"cold":
			# Hypothermia's stage shows on the body until it changes (status:hypothermia).
			var slot := int(e["slot"])
			fx.stop("cold:%d" % slot)
			var key := FxBook.cold_key(String(e.get("stage", "")))
			if not key.is_empty():
				fx.play(key, {"caster": slot, "target": slot, "seconds": 36000.0, "tag": "cold:%d" % slot})
				if slot == local_slot():
					fx.text(String(e.get("stage", "")).capitalize(), latest_pos(slot) + Vector2(0, -34), Pal.FROST, clock)
		"alert", "taunt":
			# The creature's alert, and its visual twin: a mark over it. A boss waking starts its theme.
			var m := monster(int(e["monster"]))
			if m != null:
				var db := float(Cues.event(type).get("db", -3.0)) if type == "taunt" else -3.0
				sound.voice_at(m.kind, "alert", latest_pos(m.id), m.id, db, String(m.def.get("family", "")))
				fx.text("!", latest_pos(m.id) + over_head(m.id, 30.0), Pal.SIGNAL if type == "alert" else Pal.LANTERN, clock, true, 0.9)
				if m.boss():
					_begin_fight(m)
		"telegraph_start":
			_on_telegraph(e, s)
		"mark":
			# The Charge's target: a mark over the delver until the charge resolves.
			var m := monster(int(e["monster"]))
			var key := FxBook.boss_key(m.kind, "mark") if m != null else ""
			fx.play(key if not key.is_empty() else MARK_FALLBACK, {"caster": int(e["slot"]), "target": int(e["slot"]),
					"loop": true, "seconds": 1.4, "tag": "mark:%d" % int(e["monster"])})
		"roar":
			var m := monster(int(e["monster"]))
			if m != null:
				sound.play_at(Cues.boss_sound(m.kind, "roar"), latest_pos(m.id))
				fx.play(FxBook.boss_key(m.kind, "roar"), {"caster": m.id})
				shake(2.0, float(e.get("ticks", 30)) / 60.0)
				_begin_fight(m)
		"phase":
			var m := monster(int(e["monster"]))
			if m != null:
				fx.text("phase %d" % int(e.get("phase", 1)), latest_pos(m.id) + over_head(m.id, 56.0), Pal.SIGNAL, clock, true, 1.6)
				# The last phase turns the fight theme to its second intensity.
				if int(e.get("phase", 1)) >= (m.def.get("phases", []) as Array).size():
					_director_call("intensity", [2])
		"dazed":
			var m := int(e["monster"])
			var dm := monster(m)
			var dazed_sound := Cues.boss_sound(dm.kind, "stagger") if dm != null else ""
			sound.play_at(dazed_sound if not dazed_sound.is_empty() else String(Cues.event(type).get("sound", "")), latest_pos(m),
					float(Cues.event(type).get("db", -4.0)))
			_play_status(m, "stun", int(e.get("ticks", 90)))
			fx.text("dazed", latest_pos(m) + over_head(m, 48.0), Pal.LANTERN, clock, true)
		"add":
			var at := Vector2(Fx.to_float(int(e["x"])), Fx.to_float(int(e["y"])))
			fx.play("fx/landing_dust_cold" if _surface == "snow" else "fx/landing_dust", {"at": at})
			sound.footstep(_surface, at, float(Cues.event(type).get("db", -2.0)))
		"pillar_shattered":
			_on_pillar(e, s)
		"door_open":
			tiles.configure(s.arena_w, s.arena_h, wall_tiles(s), tiles.atlas)
			tiles.set_doors(s.doors)
			for door: Dictionary in s.doors:
				if String(door.get("id", "")) == String(e.get("door", "")):
					var at := Vector2((float(door["x"]) + float(door["w"]) / 2.0) * Grid.TILE, (float(door["y"]) + float(door["h"])) * Grid.TILE)
					fx.play("fx/landing_dust", {"at": at, "scale": 0.6})
					_play_row(type, at)
		"brazier_lit":
			var z := _brazier(s, int(e["id"]))
			if z != null:
				var at := brazier_pos(z)
				fx.play("fx/brazier_flame", {"at": at})
				_play_row(type, at)
		"brazier_out":
			var z := _brazier(s, int(e["id"]))
			if z != null:
				fx.play("fx/death_puff", {"at": brazier_pos(z) + Vector2(0, -10), "scale": 0.6})
		"sealed":
			_play_row(type, Vector2.ZERO)
			shake(2.0, 0.4)
			moment.emit("sealed", e)
		"item":
			var at := Vector2(Fx.to_float(int(e["x"])), Fx.to_float(int(e["y"])))
			fx.play(FxBook.world_key("chest_open"), {"at": at})
			_play_row(type, at)
		"pickup":
			var slot := int(e["slot"])
			_play_row(type, latest_pos(slot))
			fx.text("taken", latest_pos(slot) + Vector2(0, -34), Pal.LANTERN, clock)
		"loot":
			moment.emit("loot", e)
		"first_kill":
			_on_first_kill(e, s)
		"xp":
			var slot := int(e["slot"])
			if slot == local_slot():
				fx.text("+%d XP" % int(e.get("amount", 0)), latest_pos(slot) + Vector2(0, -36), Pal.FAIR, clock, true, 1.4)
			moment.emit("xp", e)
		"level":
			_on_level(e, s)
		"orb":
			var orb_owner := int(e.get("owner", -1))
			if orb_owner == -1 or orb_owner == local_slot():
				var at := Vector2(Fx.to_float(int(e["x"])), Fx.to_float(int(e["y"])))
				_play_row(type, at, 0.0 if orb_owner == local_slot() else -6.0)
				moment.emit("orb", e)
		"absorb":
			absorbing.erase(int(e["slot"]))
			_on_absorb(e)
		"snare":
			_play_row(type, Vector2(Fx.to_float(int(e["x"])), Fx.to_float(int(e["y"]))))
		"snare_triggered":
			_play_row(type, latest_pos(int(e.get("slot", -1))))
		"snare_sprung":
			var target := int(e.get("slot", e.get("monster", -1)))
			_play_row(type, latest_pos(target))
			fx.play("fx/pin_root", {"caster": target})
		"snare_disarmed":
			var slot := int(e["slot"])
			_play_row(type, latest_pos(slot))
			fx.text("disarmed", latest_pos(slot) + Vector2(0, -30), Pal.LANTERN, clock)
		"seen":
			fx.text("seen", latest_pos(int(e["slot"])) + Vector2(0, -30), Pal.IRON, clock)
		"heal":
			# What was actually restored (T-054); nothing shows for a heal into full health.
			var amount := int(e.get("amount", 0))
			var slot := int(e["slot"])
			var healer := int(e.get("by", slot))
			fx.play(FxBook.skill_key("mend"), {"caster": healer, "target": slot, "parts": ["travel", "impact"]})
			if amount > 0:
				fx.text("+%d" % amount, latest_pos(slot) + Vector2(0, -24), Pal.VENOM, clock)
			moment.emit("heal", e)
		"spoils":
			_play_row(type, Vector2.ZERO)
			moment.emit("spoils", e)
		"over":
			_on_over(e)
		"noonfall", "quake", "mouth", "rift_enter", "rift_leave", "collapse", "channel_refused", "warden_roll":
			_on_bell_event(type, e, s)
		"collapsed", "rise", "reveal", "hide", "split", "blink", "burrow", "emerge":
			_on_monster_event(type, e)
		"channel":
			# The leader's channel at the mouth begins (the ground layer fills its ring).
			_play_row(type, latest_pos(local_slot()))
		"reprieve":
			var slot := int(e.get("slot", -1))
			_play_row(type, latest_pos(slot))
			fx.text("reprieve!", latest_pos(slot) + Vector2(0, -34), Pal.LANTERN, clock, true, 1.6)
		"shards_lost":
			var slot := int(e.get("slot", -1))
			_play_row(type, latest_pos(slot))
			fx.text("-%d shards" % int(e.get("amount", 0)), latest_pos(slot) + Vector2(0, -30), Pal.SIGNAL, clock)
		"horn", "alarm", "roam_join":
			_play_row(type, Vector2.ZERO)
			moment.emit(type, e)
		"trap_seen", "trap_fired", "trap_disarmed":
			_on_trap_event(type, e, s)
		"curse":
			var slot := int(e["slot"])
			_play_row(type, latest_pos(slot))
			fx.text("+%d curse" % int(e.get("added", 0)), latest_pos(slot) + Vector2(0, -30), Pal.SOUL_LIGHT, clock, true)
			moment.emit(type, e)
		"absorb_start":
			_play_row(type, latest_pos(int(e["slot"])))
			absorbing[int(e["slot"])] = {"t0": clock, "orb": int(e.get("orb", -1))}
		"absorb_cancel":
			var slot := int(e["slot"])
			_play_row(type, latest_pos(slot))
			absorbing.erase(slot)
			fx.text(String(e.get("why", "")).replace("_", " "), latest_pos(slot) + Vector2(0, -30), Pal.IRON, clock)
		"glint", "light", "hunger", "use", "use_refused", "rummage", "portal_ring", "descend", "shard", "shard_pickup":
			_on_false_sky(type, e, s)
		"chest", "drop", "remains", "take", "phial", "stash", "summon", "unsummon":
			_on_find(type, e)
		"surface", "dive":
			var id := int(e.get("monster", -1))
			var at := latest_pos(id)
			_play_row(type, at)
			fx.play("fx/landing_dust", {"at": at})
			fx.text("surfaces!" if type == "surface" else "dives", at + Vector2(0, -24), Pal.SIGNAL if type == "surface" else Pal.IRON, clock, type == "surface")
		_:
			rift.on_event(type, e, s)
			if type == "lord_rise":
				_on_lord_rise(e, s)
			_on_m4_event(type, e, s)
			if type in MOMENTS_M4:
				moment.emit(type, e)
	# A family's extra strip for an event that names a monster (T-074): art, not code.
	if e.has("monster") and type in ActorSprite.EXTRA_EVENTS:
		var a := actor(int(e["monster"]))
		if a != null:
			a.play_extra(type, clock)


# ------------------------------------------------------------------ M4 events (C1 M4)

## The sub-kind keys of the M4 events: a device's kind, a lamp's or a beast's what, a boss state,
## a rite, a Word; the cue row's table of the same name gives each its sound.
const M4_SUBS: Dictionary = {"kind": "kinds", "what": "whats", "state": "states", "word": "words", "rite": "rites"}
## The M4 events the HUD words (Hud._on_moment): the rifts' (T-135), the lords' (T-136), the bloods' (T-137).
const MOMENTS_M4: Array[String] = ["device", "stele", "stele_refused", "rite", "rite_refused", "lasting_mark", "curse_stage",
	"break", "boss_state", "lamp", "firedamp", "keyed", "lord_wake", "lord_rise", "lord_leave", "toll", "reeling", "drum",
	"raw_mark", "word", "beast", "upgrade"]


## An event with no drawing of its own yet (the rifts, lords and bloods of M4 until T-135 to T-137
## give them their screens): its sound from its cues.json row (by sub-kind where the row has a
## table), placed where the event happened, and its effect from map_m4.json (event:<type>:<sub>,
## else event:<type>). Unknown types stay silent.
func _on_m4_event(type: String, e: Dictionary, s: Sim) -> void:
	var row := Cues.event(type)
	if row.is_empty():
		return
	var sub := ""
	var snd: Variant = row.get("sound")
	for k: String in M4_SUBS:
		if e.has(k):
			sub = String(e[k])
			var table: Dictionary = row.get(M4_SUBS[k], {})
			if table.has(sub):
				snd = table[sub]
			break
	var id := int(e.get("monster", e.get("id", -1)))
	if id < 0 and e.has("lord"):
		for m: Monster in s.monsters:
			if Content.lord_of_monster(m.kind) == String(e["lord"]):
				id = m.id
				break
	var at := Vector2.ZERO
	if e.has("slot") and int(e["slot"]) >= 0:
		at = latest_pos(int(e["slot"]))
	elif e.has("x") and e.has("y"):
		at = Vector2(float(int(e["x"])), float(int(e["y"])))
	elif id >= 0:
		at = latest_pos(id)
	var plain := snd is String and not String(snd).is_empty() and not String(snd).contains("<") and not String(snd).contains(":")
	if plain and not String(snd) in ["swing", "skill", "telegraph", "outcome"]:
		var db := float(row.get("db", 0.0))
		if String(row.get("at", "")) == "flat":
			sound.play_cue(String(snd), db)
		else:
			sound.play_at(String(snd), at, db)
	var key := FxBook.event_key(type, sub)
	if not key.is_empty():
		# A ground effect lands on the event's own point (the lodestone a hum drags towards, a
		# cloud); a body effect on the delver it names, else the monster or lord.
		var ground := Vector2(float(int(e["x"])), float(int(e["y"]))) if e.has("x") and e.has("y") else at
		var who := int(e["slot"]) if e.has("slot") and int(e["slot"]) >= 0 else id
		fx.play(key, {"at": ground, "caster": who, "target": who, "large": who == id and id >= 0})
		if type == "hum" and who >= 0 and FxBook.has("event:hum:slide"):
			fx.play("event:hum:slide", {"caster": who, "aim": (ground - at).angle()})


## A floor lord rises in its place (C1 M4, T-136): its rising strip, the ground shaking under it,
## its roar, and its fight's theme.
func _on_lord_rise(e: Dictionary, s: Sim) -> void:
	var id := int(e.get("id", -1))
	_index(s)
	_sync_actors(s)
	_snapshot(s)
	var m := monster(id)
	var a := actor(id)
	if a != null:
		a.play_once("rise", clock)
	shake(2.0, 1.2)
	if m != null:
		var roar := Cues.boss_sound(m.kind, "roar")
		if not roar.is_empty():
			sound.play_at(roar, latest_pos(id))
		_begin_fight(m)


# ------------------------------------------------------------------ light, hunger and the False Sky (T-107)

## Light and Hunger's events and the portal (C1 M3): a glint shows at its attacker above the dark
## and sounds from its side; a torch or a flare flares up; a delver's hunger, its items and its
## rummage get their words; the ring and the descent; the haul's shards on the ground.
func _on_false_sky(type: String, e: Dictionary, s: Sim) -> void:
	var slot := int(e.get("slot", -1))
	match type:
		"glint":
			dark.add_glint(e)
			var id := int(e.get("monster", -1))
			_play_row(type, latest_pos(id) if monster(id) != null else Vector2(float(int(e.get("x", 0))), float(int(e.get("y", 0)))))
		"light":
			var at := Vector2(float(int(e.get("x", 0))), float(int(e.get("y", 0))))
			_play_row(type, at)
			match String(e.get("what", "")):
				"torch_lit":
					fx.text("torch lit", at + Vector2(0, -30), Pal.LANTERN, clock)
				"torch_out":
					fx.text("torch out", at + Vector2(0, -30), Pal.IRON, clock)
				"flare":
					fx.play("fx/landing_dust", {"at": at})
					fx.text("flare", at + Vector2(0, -16), Pal.FLAME, clock)
			moment.emit(type, e)
		"hunger":
			if slot >= 0:
				var state := String(e.get("state", "fed"))
				if state != "fed":
					_play_row(type, latest_pos(slot))
				fx.text(state, latest_pos(slot) + Vector2(0, -30), Pal.SIGNAL if state == "starving" else (Pal.FLAME if state == "hungry" else Pal.VENOM), clock)
				moment.emit(type, e)
		"use", "use_refused", "rummage":
			if slot >= 0:
				_play_row(type, latest_pos(slot))
				var name := String(Content.item(String(e.get("item", ""))).get("name", String(e.get("item", "")))).to_lower()
				var words := name
				if type == "use_refused":
					# An empty button is not "none left": the HUD's line says how to fill it.
					words = "empty button" if String(e.get("item", "")).is_empty() else String(e.get("why", "")).replace("_", " ")
				elif type == "rummage":
					words = "%s on %d" % [name, int(e.get("button", 0))]
				fx.text(words, latest_pos(slot) + Vector2(0, -30), Pal.IRON if type == "use_refused" else Pal.RIME, clock)
				moment.emit(type, e)
		"portal_ring":
			_play_row(type, Vector2.ZERO)
			moment.emit(type, e)
		"descend":
			_play_row(type, Vector2.ZERO)
			# A new floor under the same simulation: its tiles, props, music and dark.
			_on_started(s)
			moment.emit(type, e)
		"shard":
			_play_row(type, Vector2(float(int(e.get("x", 0))), float(int(e.get("y", 0)))))
		"shard_pickup":
			if slot >= 0:
				_play_row(type, latest_pos(slot))
				fx.text("+%d" % int(e.get("share", e.get("value", 0))), latest_pos(slot) + Vector2(0, -30), Pal.LANTERN, clock)


## Finds, remains, phials and summons (C1 M3, T-085 to T-087, T-082): their sound and words,
## ready for the sim's events (the ground layer draws `ground` and `remains` when the sim has them).
func _on_find(type: String, e: Dictionary) -> void:
	var at := Vector2(float(int(e.get("x", 0))), float(int(e.get("y", 0))))
	if e.has("slot") and not e.has("x"):
		at = latest_pos(int(e["slot"]))
	elif e.has("id") and not e.has("x"):
		at = latest_pos(int(e["id"]))
	_play_row(type, at)
	match type:
		"chest":
			fx.play("fx/landing_dust", {"at": at})
			fx.text("mimic!" if bool(e.get("mimic", false)) else "chest", at + Vector2(0, -20), Pal.SIGNAL if bool(e.get("mimic", false)) else Pal.LANTERN, clock, bool(e.get("mimic", false)))
		"take":
			fx.text("taken", at + Vector2(0, -30), Pal.RIME, clock)
		"phial":
			fx.text("phial %s" % ("filled" if String(e.get("what", "")) == "fill" else "opened"), at + Vector2(0, -30), Pal.SOUL_LIGHT, clock)
		"stash":
			# The Hidden Hold: the pack's stacks drawn into the Hold, or let out again.
			fx.text("stowed" if String(e.get("what", "")) == "in" else "unpacked", at + Vector2(0, -30), Pal.SOUL_LIGHT, clock)
		"unsummon":
			fx.play("fx/death_puff", {"at": at + Vector2(0, -4), "scale": 0.6})


func _delver(s: Sim, slot: int) -> Delver:
	return s.delvers[slot] if slot >= 0 and slot < s.delvers.size() else null


func _brazier(s: Sim, id: int) -> Brazier:
	for z in s.braziers:
		if z.id == id:
			return z
	return null


static func brazier_pos(z: Brazier) -> Vector2:
	return Vector2(z.tx * Grid.TILE + Grid.TILE / 2, z.ty * Grid.TILE + Grid.TILE - 1)


## A hit: the flash, the number, the sound, and the impact for its damage type or element
## (the skill's own impact when the hit came from an active this tick), with the weak or
## resist pop when the target's affinities touch the element.
func _on_hit(e: Dictionary, s: Sim) -> void:
	var target := int(e["target"])
	var by := int(e.get("by", -1))
	var amount := int(e.get("amount", 0))
	var fixed := bool(e.get("fixed", false))
	var at := latest_pos(target)
	var a := actor(target)
	if a != null and not fixed:
		a.hit(clock)
	var info := _hit_kind(e, s)
	var element := String(info["element"])
	var large := bool(info["heavy"]) or amount * 100 >= LARGE_HIT_PCT * maxi(1, _max_hp(s, target))
	var tm := monster(target)
	if tm != null and tm.boss():
		large = true
	var skill := String(_skill_now.get(by, ""))
	var played := false
	if not skill.is_empty() and not fixed:
		var se := FxBook.entry(FxBook.skill_key(skill), element)
		if se.has("impact") and FxBook.anchor(se, "impact") == "target":
			fx.play(FxBook.skill_key(skill), {"caster": by, "target": target, "parts": ["impact"], "element": element, "large": large})
			played = true
	if not played:
		var key := "impact:" + ("fixed" if fixed else FxBook.impact_name(String(info["type"])))
		fx.play(key, {"caster": target, "target": target, "large": large})
	var pop := String(e.get("eff", info["eff"]))
	if not pop.is_empty():
		fx.play("impact:" + pop, {"caster": target, "target": target})
	if target < FIRST_ENTITY_ID:
		fx.text(str(amount), at + Vector2(0, -24), Pal.VENOM if fixed else Pal.SIGNAL, clock, amount >= 30)
		if fixed:
			return
		if not _blocked.has(target):
			var d := _delver(s, target)
			sound.play_at("hit_armour" if d != null and d.class_id == "vanguard" else "hit_flesh", at)
		if target == local_slot():
			shake(2.0 if large else 1.0)
		return
	# A critical hit (T-046) is the big number in lantern gold.
	var crit := bool(e.get("crit", false))
	fx.text(str(amount), at + Vector2(0, -24), Pal.VENOM if fixed else (Pal.LANTERN if crit else Pal.WHITE), clock, amount >= 30 or crit)
	if fixed:
		return
	var by_d := _delver(s, by)
	if by_d != null and int(by_d.weapon.get("speed", 0)) > 0 and skill.is_empty():
		sound.play_at("arrow_hit", at, -2.0)
	if tm != null and tm.alive():
		# Its hurt voice (cues.json: its set at its pitch); a boss has none, and is heard by its roars.
		if not tm.boss() and not sound.voice_at(tm.kind, "hurt", at, tm.id, -3.0, String(tm.def.get("family", ""))):
			sound.play_at("hit_flesh", at, -4.0)
		if tm.boss():
			_begin_fight(tm)
		# A warden under a fifth of its health: the fight theme's second intensity.
		if tm.boss() and tm.id == _fighting and tm.hp * 100 < tm.max_hp * BOSS_LOW_PCT:
			_director_call("intensity", [2])


func _max_hp(s: Sim, id: int) -> int:
	if id < FIRST_ENTITY_ID:
		var d := _delver(s, id)
		return d.max_hp if d != null else 1
	var m := monster(id)
	return m.max_hp if m != null else 1


## What a hit was made of, until the sim names it on the event: a delver's weapon type or the
## element of the active it used this tick; a monster's attack or a warden's move type. With
## the target's weak and resist lists (monsters) or its elemental resistance (delvers), the
## pop to show: weak, resist or "".
func _hit_kind(e: Dictionary, s: Sim) -> Dictionary:
	var by := int(e.get("by", -1))
	var target := int(e["target"])
	var damage_type := String(e.get("dtype", e.get("element", "")))
	var heavy := String(e.get("class", "")) == "heavy" or bool(e.get("heavy", false))
	if damage_type.is_empty():
		if by >= 0 and by < FIRST_ENTITY_ID:
			var d := _delver(s, by)
			var skill := String(_skill_now.get(by, ""))
			var def := _active_def(d, skill) if d != null and not skill.is_empty() else {}
			damage_type = String(def.get("element", "")) if not def.is_empty() else ""
			if damage_type.is_empty() and d != null:
				damage_type = FxBook.weapon_impact(d.weapon)
		else:
			var atk := attack_of(monster(by))
			damage_type = String(atk.get("type", "slashing"))
			heavy = heavy or String(atk.get("hit", "")) in ["heavy", "crushing", "lethal"]
	var element := damage_type if Sheet.ELEMENTS.has(damage_type) else ""
	var eff := ""
	if not element.is_empty():
		var tm := monster(target)
		if tm != null:
			var aff := tm.affinity(element)
			eff = "immune" if aff == 0 else ("weak" if aff > 100 else ("resist" if aff < 100 else ""))
		else:
			var d := _delver(s, target)
			if d != null:
				var res := d.stat("RES_" + element.to_upper())
				eff = "resist" if res > 0 else ("weak" if res < 0 else "")
	return {"type": damage_type, "element": element, "eff": eff, "heavy": heavy}


func _on_death(e: Dictionary, s: Sim) -> void:
	var target := int(e["target"])
	var at := latest_pos(target)
	fx.stop_following(target)
	if target < FIRST_ENTITY_ID:
		if target == local_slot():
			sound.play_cue("death_sting")
			shake(2.0, 0.3)
		else:
			sound.play_at("hit_flesh", at)
		var d := _delver(s, target)
		fx.text("fallen", at + Vector2(0, -34), Pal.SIGNAL, clock, true, 1.6)
		moment.emit("death", e)
		if d != null and _all_fallen(s):
			sound.stop_music()
		return
	fx.play("fx/death_puff", {"at": at + Vector2(0, -6)})
	var m := monster(target)
	if m != null:
		if not sound.voice_at(m.kind, "death", at, m.id, 0.0, String(m.def.get("family", ""))):
			sound.play_at("hit_armour", at)
		if m.id == _fighting:
			# The warden falls: its theme ends, and the rift's music with it (AUDIO_NOTES).
			_fighting = -1
			_director_call("end_fight", [false])


func _all_fallen(s: Sim) -> bool:
	for d in s.delvers:
		if d.alive():
			return false
	return true


## The class actives and the essence actives: the body strip, the sound, and the skill's
## effect from map_skills (cast at the caster, travel along the aim, a zone, an overlay for
## the active's own duration). Hits it lands this tick take its impact.
func _on_active(e: Dictionary, s: Sim) -> void:
	var slot := int(e["slot"])
	var d := _delver(s, slot)
	var a := actor(slot)
	if d == null or a == null:
		return
	var at := latest_pos(slot)
	var id := String(e.get("id", ""))
	_skill_now[slot] = id
	var body := String(ACTIVE_BODY.get(id, "cast"))
	if not body.is_empty():
		a.play_once(body, clock)
	var def := _active_def(d, id)
	var heading := d.aim
	match d.state:
		Delver.ST_LUNGE, Delver.ST_CHARGE:
			heading = d.dash_dir
		Delver.ST_SIDESTEP:
			heading = d.move_dir
	var ctx := {"caster": slot, "aim": aim_radians(heading), "element": String(def.get("element", ""))}
	if def.has("radius"):
		ctx["radius"] = float(def["radius"])
	for k: String in ["distance", "range"]:
		if def.has(k):
			ctx["length"] = float(def[k])
	var ticks := int(def.get("ticks", def.get("lasts", 0)))
	if ticks > 0:
		ctx["seconds"] = float(ticks) / 30.0
	# A shot the sim flies itself (Pinning Shot) draws its travel there, and lands with its hit.
	var parts: Array = FxBook.PARTS.duplicate()
	for p in s.projectiles:
		if p.slot == slot and p.monster < 0 and p.travelled <= p.speed:
			parts = ["cast", "zone", "overlay"]
	var target := _nearest_monster(s, d, heading, float(ctx.get("length", 120.0)))
	if target >= 0:
		ctx["target"] = target
	ctx["parts"] = parts.filter(func(p: String) -> bool: return p != "impact" or FxBook.anchor(FxBook.entry(FxBook.skill_key(id)), "impact") != "target")
	fx.play(FxBook.skill_key(id), ctx)
	sound.play_at(Cues.active_sound(id), at)


## The definition of an active a delver used: its class active or a bound essence active.
static func _active_def(d: Delver, id: String) -> Dictionary:
	if String(d.active.get("id", "")) == id:
		return d.active
	for b: Dictionary in d.bar:
		var act: Dictionary = b.get("active", {})
		if String(act.get("id", "")) == id:
			return act
	return {}


## The living monster nearest the aim within reach: where a skill's travel goes.
func _nearest_monster(s: Sim, d: Delver, heading: int, reach: float) -> int:
	var best := -1
	var best_d := reach * reach
	var me := latest_pos(d.slot)
	var dir := Vector2.from_angle(aim_radians(heading))
	for m in s.monsters:
		if not m.alive():
			continue
		var to := latest_pos(m.id) - me
		var d2 := to.length_squared()
		if d2 <= best_d and (d2 < 1.0 or to.normalized().dot(dir) > 0.7):
			best = m.id
			best_d = d2
	return best


func _on_status(e: Dictionary) -> void:
	# A status renewed every few ticks (poison from Tainted Shot) is named once a second.
	var target := int(e["target"])
	var status := String(e.get("status", ""))
	if e.has("ticks") and int(e["ticks"]) <= 0:
		# Ended early (a Pin broken by damage): the overlay goes with it.
		fx.stop("st:%d:%s" % [target, status])
		return
	_play_status(target, status, int(e.get("ticks", 30)))
	var key := "%d:%s" % [target, status]
	if clock - float(_status_shown.get(key, -10.0)) >= 1.0:
		_status_shown[key] = clock
		fx.text(String(STATUS_WORDS.get(status, status)), latest_pos(target) + Vector2(0, -30), _status_colour(status), clock)


## A status overlay loops on the body for the status's ticks; a renewal restarts it.
func _play_status(target: int, status: String, ticks: int) -> void:
	var key := FxBook.status_key(status)
	if key.is_empty():
		return
	var tag := "st:%d:%s" % [target, status]
	fx.stop(tag)
	fx.play(key, {"caster": target, "target": target, "seconds": float(maxi(1, ticks)) / 30.0, "tag": tag})


## A telegraph's cue sound by class (heavy: a rising tick, crushing: a horn, lethal: a drone and
## the screen-edge flash) and the monster's own voice for the swing.
func _on_telegraph(e: Dictionary, s: Sim) -> void:
	if e.has("trap"):
		_on_trap_telegraph(e)
		return
	var m := monster(int(e.get("monster", -1)))
	if m == null:
		return
	if m.boss():
		_begin_fight(m)        # a warden's first move is its wake: it has no alert of its own
	var atk := attack_of(m)
	match String(atk.get("hit", "")):
		"heavy":
			sound.play_cue("telegraph_heavy", -4.0, true)
		"crushing":
			sound.play_cue("telegraph_crushing", 0.0, true)
		"lethal":
			sound.play_cue("telegraph_lethal", 0.0, true)
			over.edge_flash_t0 = clock
	var move := warden_move(m)
	if not move.is_empty():
		# Remember the move for the telegraph, so a volley's marks land as that move's effect.
		if e.has("x") and e.has("y"):
			_moves["%d:%s:%d:%d" % [m.id, String(e.get("shape", "")), int(e["x"]), int(e["y"])]] = move
		sound.play_at(SoundBoard.voice(m.kind, move), latest_pos(m.id))
		return
	if String(e.get("shape", "")) != "snare":
		sound.voice_at(m.kind, "attack", latest_pos(m.id), m.id, -4.0, String(m.def.get("family", "")))


static func telegraph_key(t: Dictionary) -> String:
	return "%d:%s:%d:%d" % [int(t.get("monster", -1)), String(t.get("shape", "")), int(t.get("x", 0)), int(t.get("y", 0))]


## Telegraphs that left the list this tick: a white flash where the hit landed and the
## attack's effect from the maps, a fade where it was cut off. A ground travel (Icefall's
## shard) starts falling a few ticks before its telegraph lands.
func _diff_telegraphs(s: Sim) -> void:
	var now := {}
	for t: Dictionary in s.telegraphs:
		var key := telegraph_key(t)
		now[key] = t
		var left := int(t.get("total", 0)) - int(t.get("elapsed", 0))
		if left == FALL_LEAD_TICKS:
			_fall(t, key)
	for key: String in _telegraphs:
		if now.has(key):
			continue
		var t: Dictionary = _telegraphs[key]
		var id := int(t.get("monster", -1))
		var m := monster(id)
		var ran := int(t.get("elapsed", 0)) + 1 >= int(t.get("total", 0))
		var resolved := m != null and m.alive() and (ran or m.state == Monster.ST_ACTIVE or m.state == Monster.ST_RECOVER)
		var shape := String(t.get("shape", ""))
		if resolved:
			_strike(t, m, key)
		_moves.erase(key)
		if shape == "projectile" and resolved:
			sound.play_at("sling_stone", latest_pos(id), -2.0)
			continue
		if shape == "snare" and resolved:
			continue
		ground.add_ghost(t, m, resolved)
	_telegraphs = now


## The effect of a monster's or a warden's attack as it lands: from the telegraph's own
## geometry (origin, aim, size), keyed by the attack in the maps.
func _strike(t: Dictionary, m: Monster, key: String) -> void:
	var shape := String(t.get("shape", ""))
	if shape == "snare" or shape == "projectile":
		return
	var effect := _attack_effect(m, key)
	if effect.is_empty():
		return
	var warden := not warden_move(m).is_empty() or _moves.has(key)
	if warden and shape == "circle" and not _moves.has(key):
		return        # a warden's side circle (the Charge's pillar shards) has its own event
	var origin := Vector2(Fx.to_float(int(t["x"])), Fx.to_float(int(t["y"])))
	var aim := aim_radians(int(t.get("aim", m.aim)))
	var atk := attack_of(m)
	var ctx := {"caster": m.id, "aim": aim}
	match shape:
		"circle", "ring":
			ctx["at"] = origin + Vector2.from_angle(aim) * float(t.get("ahead", 0))
			if t.has("radius"):
				ctx["radius"] = float(t["radius"])
		"line":
			var length := float(t.get("length", 40))
			ctx["length"] = length
			ctx["at"] = origin
			if atk.has("speed"):
				# A dash: its trail rides with the monster for as long as the dash takes.
				ctx["seconds"] = length / maxf(1.0, float(atk["speed"]) * 30.0)
			else:
				ctx["to"] = origin + Vector2.from_angle(aim) * length
		"cone":
			ctx["radius"] = float(t.get("range", 20))
		"all", "hall":
			ctx["at"] = latest_pos(m.id)
	if _moves.has(key) and shape == "circle":
		# A mark landing: its shard already fell (_fall); now the burst.
		ctx["parts"] = ["impact", "zone"]
	fx.play(effect, ctx)


func _attack_effect(m: Monster, key: String) -> String:
	var move := String(_moves.get(key, warden_move(m)))
	if not move.is_empty():
		return FxBook.boss_key(m.kind, move)
	return FxBook.monster_attack_key(m.kind, m.attack(), m.def)


## A ground travel falls onto a telegraph about to land (Icefall's shards).
func _fall(t: Dictionary, key: String) -> void:
	var m := monster(int(t.get("monster", -1)))
	if m == null or not _moves.has(key):
		return
	var effect := _attack_effect(m, key)
	var e := FxBook.entry(effect)
	if not e.has("travel") or FxBook.anchor(e, "travel") != "ground":
		return
	var at := Vector2(Fx.to_float(int(t["x"])), Fx.to_float(int(t["y"])))
	fx.play(effect, {"at": at, "parts": ["travel"], "delay": float(FALL_LEAD_TICKS) * TICK_SECONDS - FxLayer.FALL_SECONDS})


func _on_pillar(e: Dictionary, s: Sim) -> void:
	var k := int(e.get("pillar", -1))
	if k < 0 or k >= s.pillars.size():
		return
	var p: Dictionary = s.pillars[k]
	var at := Vector2((int(p["tx"]) + 1) * Grid.TILE, (int(p["ty"]) + 1) * Grid.TILE)
	var boss := ""
	for m in s.monsters:
		if m.boss():
			boss = m.kind
	var key := FxBook.boss_key(boss, "pillar_shards")
	fx.play(key if not key.is_empty() else "fx/death_puff", {"at": at})
	sound.play_at("frost_slam", at)
	shake(2.0, 0.25)
	tiles.configure(s.arena_w, s.arena_h, wall_tiles(s), tiles.atlas)
	tiles.set_doors(s.doors)
	for prop in _props:
		if String(prop["kind"]) == "pillar" and int(prop["index"]) == k:
			prop["fell"] = 1


func _on_first_kill(e: Dictionary, s: Sim) -> void:
	var slot := int(e["slot"])
	var kind := String(e.get("monster", ""))
	var monster_name := String(Content.monster(kind).get("name", kind.capitalize()))
	if slot == local_slot():
		sound.play_cue("first_kill")
		_first_kill_tick[slot] = s.tick
		over.toast("first_kill", slot, "First kill", monster_name)
	else:
		fx.text("first kill", latest_pos(slot) + Vector2(0, -40), Pal.FAIR, clock)
	moment.emit("first_kill", e)


func _on_level(e: Dictionary, s: Sim) -> void:
	var slot := int(e["slot"])
	fx.spawn("level_up", latest_pos(slot), clock, 0.0, Color.WHITE, slot)
	if slot == local_slot():
		# Never stacked on the first kill's sting: the level follows it.
		if int(_first_kill_tick.get(slot, -1)) == s.tick:
			sound.play_cue_later("level_up", 1.0)
		else:
			sound.play_cue("level_up")
		over.toast("level", slot, "Level %d" % int(e.get("level", 0)), "a new essence slot opens")
	else:
		fx.text("level %d" % int(e.get("level", 0)), latest_pos(slot) + Vector2(0, -40), Pal.LANTERN, clock, false, 1.4)
	moment.emit("level", e)


func _on_absorb(e: Dictionary) -> void:
	var slot := int(e["slot"])
	var colour := Pal.essence(String(e.get("colour", "")), clock)
	fx.spawn("orb_absorb", latest_pos(slot) + Vector2(0, -12), clock, 0.0, colour, slot)
	var essence := String(e.get("essence", ""))
	var essence_name := String(Content.essence(essence).get("name", essence.capitalize()))
	if slot == local_slot():
		sound.play_cue("essence_absorb")
		over.toast("absorb", slot, "Absorbed", "%s, slot %d" % [essence_name, int(e.get("index", 0)) + 1])
	else:
		sound.play_at("essence_absorb", latest_pos(slot), -8.0)
		fx.text("absorbed", latest_pos(slot) + Vector2(0, -40), Pal.SOUL_LIGHT, clock)
	moment.emit("absorb", e)


func _on_over(e: Dictionary) -> void:
	match String(e.get("outcome", "")):
		"clear":
			sound.play_cue("rift_clear")
		"wipe":
			sound.play_cue("wipe")
		"enrage":
			sound.play_cue("enrage")
	_fighting = -1
	sound.stop_music()
	moment.emit("over", e)


# ------------------------------------------------------------------ Floor 1's monsters and hazards

## Floor 1's monster events (T-050, T-082): the undead core's collapse and rise, an ambusher
## revealed (and hiding again, in silence), the Slime's split, a blink, and a burrower going under
## and coming up, each with its voice (cues.json) and words.
func _on_monster_event(type: String, e: Dictionary) -> void:
	var id := int(e.get("monster", -1))
	var m := monster(id)
	var at := latest_pos(id)
	var row := Cues.event(type)
	var snd := String(row.get("sound", "")) if row.get("sound") is String else ""
	if snd.begins_with("voice:") and m != null:
		sound.voice_at(m.kind, snd.trim_prefix("voice:"), at, m.id, float(row.get("db", 0.0)), String(m.def.get("family", "")))
	elif not snd.is_empty():
		_play_row(type, at)
	match type:
		"collapsed":
			fx.text("collapsed", at + Vector2(0, -20), Pal.IRON, clock)
			fx.play("fx/death_puff", {"at": at + Vector2(0, -4), "scale": 0.7})
		"rise":
			fx.text("risen", at + Vector2(0, -28), Pal.SIGNAL, clock, true)
		"reveal":
			fx.text("ambush!" if bool(e.get("struck", false)) else "!", at + Vector2(0, -28), Pal.SIGNAL, clock, true, 1.2)
			fx.play("fx/landing_dust", {"at": at})
		"burrow":
			fx.play("fx/landing_dust", {"at": at})
			fx.text("burrows", at + Vector2(0, -20), Pal.IRON, clock)
		"emerge":
			fx.play("fx/landing_dust", {"at": at})
			fx.text("!", at + Vector2(0, -28), Pal.SIGNAL, clock, true, 0.9)
		"split":
			fx.text("split", at + Vector2(0, -24), Pal.VENOM, clock)
		"blink":
			fx.play("fx/death_puff", {"at": at + Vector2(0, -6), "scale": 0.5})


## A trap's telegraph (T-051): its tell where it lies; the ground layer draws its circle from
## Sim.traps. Its warning class follows its telegraph ticks (24 for the heaviest, Hazards).
func _on_trap_telegraph(e: Dictionary) -> void:
	var at := Vector2(float(e.get("x", 0)), float(e.get("y", 0)))         # pixels
	sound.play_at("trap_tell", at)
	if int(e.get("ticks", 15)) >= 24:
		sound.play_cue("telegraph_crushing", 0.0, true)
	else:
		sound.play_cue("telegraph_heavy", -4.0, true)
	fx.text("trap!", at + Vector2(0, -18), Pal.SIGNAL, clock, true)


func _on_trap_event(type: String, e: Dictionary, s: Sim) -> void:
	var t := _trap(s, int(e.get("id", -1)))
	var at := Vector2(float(e.get("x", 0)), float(e.get("y", 0))) if e.has("x") else \
			(Vector2(Fx.to_float(t.x()), Fx.to_float(t.y())) if t != null else latest_pos(local_slot()))
	match type:
		"trap_seen":
			_play_row(type, at)
			fx.text("trap", at + Vector2(0, -16), Pal.LANTERN, clock)
		"trap_fired":
			_play_row(type, at)
			fx.play("fx/landing_dust", {"at": at})
			shake(1.0, 0.2)
		"trap_disarmed":
			_play_row(type, latest_pos(int(e.get("slot", local_slot()))))
			fx.text("disarmed", at + Vector2(0, -16), Pal.LANTERN, clock)
	moment.emit(type, e)


static func _trap(s: Sim, id: int) -> Trap:
	for t in s.traps:
		if t.id == id:
			return t
	return null


## The party went into an open rift or came back out (T-052): the sim's arena is the other place
## now, so the tiles, the floor's look, the props and the actors are drawn again for it.
func _rebuild_arena(s: Sim) -> void:
	for child in actors.get_children():
		child.queue_free()
	_actors.clear()
	_props.clear()
	_telegraphs.clear()
	_moves.clear()
	_index(s)
	var atlas := atlas_of(s)
	tiles.configure(s.arena_w, s.arena_h, wall_tiles(s), atlas)
	tiles.set_doors(s.doors)
	tiles.set_floor(floor_look(s, atlas) if s.rift_now == 0 else {})
	walls.build(s, tiles)
	_make_props(s, atlas)
	rift.rebuild(s)
	blood.clear()
	_sync_actors(s)
	_snapshot(s)
	_prev = _curr.duplicate()


# ------------------------------------------------------------------ sound by place and event

## Plays an event's sound from its row in cues.json: flat on the Cues bus, or in the world at `at`.
## `volume_db` overrides the row's level.
func _play_row(type: String, at: Vector2, volume_db: float = INF) -> void:
	var row := Cues.event(type)
	var name: Variant = row.get("sound")
	if not name is String or String(name).is_empty() or String(name).contains(":"):
		return
	var db := volume_db if volume_db != INF else float(row.get("db", 0.0))
	if String(row.get("at", "")) == "flat":
		sound.play_cue(String(name), db)
	else:
		sound.play_at(String(name), at, db)


## The party is somewhere new (the run's floor or rift, or an open rift entered): its music,
## ambience and footsteps (cues.json places).
func _enter_place(where: Dictionary) -> void:
	_place = where
	_surface = String(where.get("surface", "stone"))
	sound.place(where)


## A boss wakes: its fight theme (the warden or raid pair, or the place's own) replaces the music.
func _begin_fight(m: Monster) -> void:
	if _fighting == m.id or not m.alive():
		return
	var theme := Cues.fight_theme(m.kind, _place)
	if theme.is_empty():
		return
	_fighting = m.id
	_director_call("fight", [theme])


## Music and stingers belong to the Sound autoload; nothing here when there is none (a check run).
func _director_call(method: String, args: Array) -> void:
	var d := SoundDirector.find()
	if d == null or (method == "stinger" and sound.hush):
		return
	d.callv(method, args)


## The Bell's events (C1 as amended for M2): each sound with a visual twin, and a moment for the
## HUD. Noonfall's stinger; the quake's rumble and shake; a rift's mouth; passing in and out of an
## open rift with its music and ambience; a collapse pulse; a channel the cooldown refused; the
## warden's three rolls. T-076 draws the rift's own pictures.
func _on_bell_event(type: String, e: Dictionary, s: Sim) -> void:
	var me := latest_pos(local_slot())
	match type:
		"noonfall":
			_director_call("stinger", ["noonfall"])
			_director_call("stop_music", [3.0])      # its visual twin is the HUD's Noonfall banner
		"quake":
			_play_row(type, me)
			shake(2.0, float(e.get("ticks", 90)) / 30.0)
			fx.text("the ground shakes", me + Vector2(0, -44), Pal.LANTERN, clock, true, 2.0)
		"mouth":
			var at := Vector2(float(e.get("x", 0)), float(e.get("y", 0)))       # pixels
			rift.on_event(type, e, s)      # the rim's colour (C7 M4 tell)
			_play_row(type, at)
			fx.text("a rift's mouth", at + Vector2(0, -24), Pal.SOUL_LIGHT, clock, true, 2.0)
		"rift_enter":
			_play_row(type, me)
			_rebuild_arena(s)
			var where := Cues.rift_place(String(e.get("rift", "")))
			if not where.is_empty():
				_enter_place(where)
		"rift_leave":
			_play_row(type, me)
			_fighting = -1
			_director_call("end_fight", [false])
			_rebuild_arena(s)
			_enter_place(_floor_place)
		"collapse":
			_play_row(type, me)
			shake(1.0, 0.3)
			fx.text("the rift collapses", me + Vector2(0, -44), Pal.SIGNAL, clock, true, 1.6)
		"channel_refused":
			_play_row(type, me)
			var barred: PackedStringArray = []
			for slot: int in e.get("slots", []):
				var d := _delver(s, slot)
				if d != null:
					barred.append(String(d.sheet.get("name", "slot %d" % slot)))
			fx.text("barred: " + ", ".join(barred), me + Vector2(0, -44), Pal.SIGNAL, clock, true, 2.4)
		"warden_roll":
			_play_row(type, me)
	moment.emit(type, e)


static func _status_colour(status: String) -> Color:
	match status:
		"chill":
			return Pal.FROST
		"poison", "heavy_poison", "paralysis":
			return Pal.VENOM
		"root", "pin":
			return Pal.TAN
		"numb":
			return Pal.RIME
		"bleeding":
			return Pal.SIGNAL
		"stun":
			return Pal.LANTERN
	return Pal.WHITE


# ------------------------------------------------------------------ text

static func small_font() -> Font:
	if _small_font == null:
		_small_font = _font_at("res://assets/fonts/noonfall_small.fnt")
	return _small_font


static func big_font() -> Font:
	if _big_font == null:
		_big_font = _font_at("res://assets/fonts/noonfall.fnt")
	return _big_font


static func _font_at(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f := load(path) as Font
		if f != null:
			return f
	return ThemeDB.fallback_font


static func font_px(font: Font) -> int:
	if font is FontFile and (font as FontFile).fixed_size > 0:
		return (font as FontFile).fixed_size
	return 8


## Text with a one-pixel Ink outline, `at` being the baseline (its centre when `centred`).
static func outlined_text(ci: CanvasItem, font: Font, text: String, at: Vector2, colour: Color, centred: bool) -> void:
	if font == null:
		return
	var px := font_px(font)
	var pos := at.round()
	if centred:
		pos.x -= floor(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2.0)
	var ink := Color(Pal.INK, colour.a)
	for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		ci.draw_string(font, pos + o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)
