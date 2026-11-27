class_name WorldView
extends Node2D
## Draws a run. It reads the Sim through a RunDriver and never writes to it, interpolates
## between ticks so 30 simulation ticks look smooth at any frame rate, and turns Sim.events
## into effects, sound and the character moments (C1). Layers, bottom to top:
##   tiles (TileLayer), ground (shadows, snares, telegraphs, orbs), actors (y-sorted
##   ActorSprites), fx (strips, projectiles, floating words), over (bars, marks, toasts).
## Built in code, so main.gd can make one with WorldView.new() and bind() it.

## A character moment for the HUD (the first-kill toast and friends): kind is the event type
## (first_kill, xp, level, orb, absorb, spoils, death, over) and info is the event.
signal moment(kind: String, info: Dictionary)

const TICK_SECONDS := 1.0 / 30.0
const SHAKE_PX := 2.0                  # projector rule: at most 2 px, and it can be turned off
const FIRST_ENTITY_ID := 16            # Sim: ids below are the delvers' slots
const SOUND_PREFIX: Dictionary = {
	"goblin": "goblin", "goblin_slinger": "slinger", "razorhound": "razorhound", "yeti": "yeti",
	"hoarfang": "hoarfang",
}
const SWING: Dictionary = {"vanguard": "axe_swing", "striker": "twinblade_swing", "ranger": "bow_release"}
const STATUS_WORDS: Dictionary = {
	"numb": "Numb", "chill": "Chilled", "poison": "Poisoned", "root": "Rooted", "stun": "Stunned",
}

static var shake_enabled: bool = true
static var _small_font: Font = null
static var _big_font: Font = null

## The HUD may draw the first-kill, level and absorb toasts itself and switch these off.
var world_toasts: bool = true
var driver: RunDriver = null
var input: InputCapture = null
var clock: float = 0.0                 # presentation seconds since the view was made
var alpha: float = 0.0                 # how far the display is between the last two ticks

var tiles: TileLayer = null
var ground: GroundLayer = null
var actors: Node2D = null
var fx: FxLayer = null
var over: OverLayer = null
var sound: SoundBoard = null

var _sim: Sim = null
var _prev: Dictionary = {}             # entity id -> Vector2 at the previous tick
var _curr: Dictionary = {}             # entity id -> Vector2 at the latest tick
var _since_tick: float = 0.0
var _actors: Dictionary = {}           # entity id -> ActorSprite
var _monsters: Dictionary = {}         # monster id -> Monster
var _telegraphs: Dictionary = {}       # monster id -> its telegraph at the last tick
var _shake_until: float = 0.0
var _shake_px: float = 0.0
var _surface: String = "stone"
var _blocked: Dictionary = {}          # slots that blocked during the tick being read
var _first_kill_tick: Dictionary = {}  # slot -> the tick its last first kill landed
var _status_shown: Dictionary = {}     # "target:status" -> clock it was last named


func _ready() -> void:
	_build()


func _build() -> void:
	if tiles != null:
		return
	tiles = TileLayer.new()
	add_child(tiles)
	ground = GroundLayer.new()
	ground.view = self
	add_child(ground)
	actors = Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	fx = FxLayer.new()
	fx.view = self
	add_child(fx)
	over = OverLayer.new()
	over.view = self
	add_child(over)
	sound = SoundBoard.new()
	add_child(sound)


func _exit_tree() -> void:
	release_caches()


## Lets go of the static caches (sheets, fonts); they reload on demand.
static func release_caches() -> void:
	SpriteBank.release()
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


## Where an entity is drawn now: between its last two simulated positions.
func entity_pos(id: int) -> Vector2:
	var a: Vector2 = _prev.get(id, _curr.get(id, Vector2.ZERO))
	var b: Vector2 = _curr.get(id, a)
	return a.lerp(b, alpha)


## Where an entity is at the latest tick (effects start here).
func latest_pos(id: int) -> Vector2:
	return _curr.get(id, _prev.get(id, Vector2.ZERO))


# ------------------------------------------------------------------ the run

## Called on the driver's started signal, or by main.gd for a driver already running.
func _on_started(started_sim: Sim) -> void:
	_build()
	_sim = started_sim
	_prev.clear()
	_curr.clear()
	_telegraphs.clear()
	for child in actors.get_children():
		child.queue_free()
	_actors.clear()
	fx.clear()
	ground.ghosts.clear()
	over.toasts.clear()
	_index(started_sim)
	_snapshot(started_sim)
	_prev = _curr.duplicate()
	_sync_actors(started_sim)
	var atlas := TileLayer.atlas_for(started_sim.rift)
	tiles.configure(started_sim.arena_w, started_sim.arena_h, TileLayer.grid_walls(started_sim.grid), atlas)
	_surface = "snow" if atlas == "rimehollow" else "stone"
	if atlas == "rimehollow":
		sound.ambience("rimehollow_wind")
		sound.music("music_rimehollow")
	else:
		sound.ambience("cave_ambience")
		sound.music("music_caves")
	_place(started_sim)


func _on_ticked(ticked_sim: Sim) -> void:
	if ticked_sim != _sim:
		_on_started(ticked_sim)
	_prev = _curr.duplicate()
	_index(ticked_sim)
	_snapshot(ticked_sim)
	_since_tick = 0.0
	_blocked.clear()
	for e: Dictionary in ticked_sim.events:
		_event(e, ticked_sim)
	_diff_telegraphs(ticked_sim)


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
			a.setup_delver(d.slot, d.race_id, d.class_id, int(d.sheet.get("look", 0)))
			actors.add_child(a)
			_actors[d.slot] = a
	for m in s.monsters:
		if not _actors.has(m.id):
			var a := ActorSprite.new()
			a.setup_monster(m.id, m.kind)
			actors.add_child(a)
			_actors[m.id] = a
	if _actors.size() > s.delvers.size() + s.monsters.size():
		for id: int in _actors.keys():
			if id >= FIRST_ENTITY_ID and not _monsters.has(id):
				(_actors[id] as ActorSprite).queue_free()
				_actors.erase(id)


func _process(delta: float) -> void:
	clock += delta
	if driver == null or _sim == null:
		return
	_since_tick += delta
	alpha = clampf(_since_tick / TICK_SECONDS, 0.0, 1.0)
	_sync_actors(_sim)
	var slot := local_slot()
	for d in _sim.delvers:
		var a := actor(d.slot)
		var at := entity_pos(d.slot)
		a.position = at.round()
		a.animate_delver(d, _moved(d.slot), clock, alpha, d.slot == slot)
		if d.slot == slot and a.footstep:
			sound.footstep(_surface, at)
	for m in _sim.monsters:
		var a := actor(m.id)
		a.position = entity_pos(m.id).round()
		a.animate_monster(m, _moved(m.id), clock, alpha)
	_place(_sim)
	if input != null:
		input.aim_origin = global_position - _shake() + entity_pos(slot)
		driver.set_input(input.take_record())
	ground.queue_redraw()
	fx.queue_redraw()
	over.queue_redraw()


func _moved(id: int) -> bool:
	var a: Vector2 = _prev.get(id, Vector2.ZERO)
	var b: Vector2 = _curr.get(id, a)
	return a.distance_squared_to(b) > 0.01


## Centres an arena that fits the view; a bigger one follows the local delver, clamped to its
## edges. Shake is added on top and never moves the aim.
func _place(s: Sim) -> void:
	var view := get_viewport_rect().size
	var arena := Vector2(s.arena_w, s.arena_h)
	var base := ((view - arena) / 2.0).floor()
	if arena.x > view.x or arena.y > view.y:
		var focus := entity_pos(local_slot())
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
			sound.play_at("dodge_roll", latest_pos(slot))
			fx.spawn("roll_dust", latest_pos(slot), clock)
		"dodged":
			fx.text("dodged", latest_pos(int(e["slot"])) + Vector2(0, -22), Pal.RIME, clock)
		"blocked":
			var slot := int(e["slot"])
			_blocked[slot] = true
			var at := latest_pos(slot)
			var toward := (latest_pos(int(e.get("by", -1))) - at).normalized()
			sound.play_at("guard_block", at)
			fx.spawn("block_spark", at + Vector2(0, -12) + toward * 8.0, clock)
			fx.text("blocked", at + Vector2(0, -22), Pal.ICE, clock)
		"attack_start":
			var d := _delver(s, int(e["slot"]))
			if d != null and d.class_id == "ranger":
				sound.play_at("bow_draw", latest_pos(d.slot), -4.0)
		"attack_strike":
			var d := _delver(s, int(e["slot"]))
			if d != null:
				sound.play_at(String(SWING.get(d.class_id, "axe_swing")), latest_pos(d.slot))
		"active":
			_on_active(e, s)
		"interrupt":
			var at := latest_pos(int(e["monster"]))
			fx.text("interrupted", at + Vector2(0, -26), Pal.LANTERN, clock)
		"stagger":
			var m := monster(int(e["monster"]))
			if m != null and m.boss():
				sound.play_at("hoarfang_stagger", latest_pos(m.id))
		"status":
			# A status renewed every few ticks (poison from Tainted Shot) is named once a second.
			var target := int(e["target"])
			var status := String(e.get("status", ""))
			var key := "%d:%s" % [target, status]
			if clock - float(_status_shown.get(key, -10.0)) >= 1.0:
				_status_shown[key] = clock
				fx.text(String(STATUS_WORDS.get(status, status)), latest_pos(target) + Vector2(0, -30), _status_colour(status), clock)
		"alert":
			var m := monster(int(e["monster"]))
			if m != null:
				var prefix := String(SOUND_PREFIX.get(m.kind, ""))
				sound.play_at("hoarfang_roar" if prefix == "hoarfang" else prefix + "_alert", latest_pos(m.id), -3.0)
		"telegraph_start":
			_on_telegraph(e)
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
				sound.play_at("essence_orb_appear", at, 0.0 if orb_owner == local_slot() else -6.0)
				moment.emit("orb", e)
		"absorb":
			_on_absorb(e)
		"snare":
			sound.play_at("snare_trap_arm", Vector2(Fx.to_float(int(e["x"])), Fx.to_float(int(e["y"]))), -2.0)
		"snare_sprung":
			var target := int(e.get("slot", e.get("monster", -1)))
			sound.play_at("snare_trap_snap", latest_pos(target))
			fx.spawn("pin_root", latest_pos(target), clock)
		"snare_disarmed":
			var slot := int(e["slot"])
			sound.play_at("ui_click", latest_pos(slot))
			fx.text("disarmed", latest_pos(slot) + Vector2(0, -30), Pal.LANTERN, clock)
		"seen":
			fx.text("seen", latest_pos(int(e["slot"])) + Vector2(0, -30), Pal.IRON, clock)
		"spoils":
			sound.play_cue("spoils_open")
			moment.emit("spoils", e)
		"over":
			_on_over(e)


func _delver(s: Sim, slot: int) -> Delver:
	return s.delvers[slot] if slot >= 0 and slot < s.delvers.size() else null


func _on_hit(e: Dictionary, s: Sim) -> void:
	var target := int(e["target"])
	var amount := int(e.get("amount", 0))
	var fixed := bool(e.get("fixed", false))
	var at := latest_pos(target)
	var a := actor(target)
	if a != null and not fixed:
		a.hit(clock)
	if target < FIRST_ENTITY_ID:
		fx.text(str(amount), at + Vector2(0, -24), Pal.VENOM if fixed else Pal.SIGNAL, clock, amount >= 30)
		if fixed:
			return
		if not _blocked.has(target):
			var d := _delver(s, target)
			sound.play_at("hit_armour" if d != null and d.class_id == "vanguard" else "hit_flesh", at)
		fx.spawn("hit_heavy" if amount >= 30 else "hit_light", at + Vector2(0, -12), clock)
		if target == local_slot():
			shake(2.0 if amount >= 30 else 1.0)
		return
	fx.text(str(amount), at + Vector2(0, -24), Pal.VENOM if fixed else Pal.WHITE, clock, amount >= 30)
	if fixed:
		return
	fx.spawn("hit_heavy" if amount >= 30 else "hit_light", at + Vector2(0, -10), clock)
	var by := _delver(s, int(e.get("by", -1)))
	if by != null and int(by.weapon.get("speed", 0)) > 0:
		sound.play_at("arrow_hit", at, -2.0)
	var m := monster(target)
	if m != null and m.alive():
		var prefix := String(SOUND_PREFIX.get(m.kind, ""))
		if not prefix.is_empty() and prefix != "hoarfang":
			sound.play_at(prefix + "_hurt", at, -3.0)
		elif prefix.is_empty():
			sound.play_at("hit_flesh", at, -4.0)


func _on_death(e: Dictionary, s: Sim) -> void:
	var target := int(e["target"])
	var at := latest_pos(target)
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
	fx.spawn("death_puff", at + Vector2(0, -6), clock)
	var m := monster(target)
	if m != null:
		var prefix := String(SOUND_PREFIX.get(m.kind, ""))
		sound.play_at(prefix + "_death" if not prefix.is_empty() else "hit_armour", at)


func _all_fallen(s: Sim) -> bool:
	for d in s.delvers:
		if d.alive():
			return false
	return true


## The class R actives and the essence actives: their sound, strip and effect.
func _on_active(e: Dictionary, s: Sim) -> void:
	var slot := int(e["slot"])
	var d := _delver(s, slot)
	var a := actor(slot)
	if d == null or a == null:
		return
	var at := latest_pos(slot)
	var id := String(e.get("id", ""))
	var aim := float(d.aim & 255) / 256.0 * TAU
	match id:
		"shield_bash":
			a.play_once("attack", clock)
			fx.spawn("shield_bash", at + Vector2(0, -12), clock, aim)
		"sidestep":
			fx.spawn("roll_dust", at, clock)
		"pinning_shot":
			a.play_once("heavy", clock)
		"lunge":
			fx.spawn("lunge_trail", at + Vector2(0, -10), clock, float(d.dash_dir & 255) / 256.0 * TAU)
		"glacier_charge":
			fx.spawn("glacier_charge", at + Vector2(0, -10), clock, float(d.dash_dir & 255) / 256.0 * TAU)
		"frost_slam":
			a.play_once("cast", clock)
			fx.spawn("frost_burst", at, clock)
		"winter_howl":
			a.play_once("cast", clock)
			fx.spawn("howl_ring", at, clock)
		_:
			a.play_once("cast", clock)
	sound.play_at("snare_trap_arm" if id == "snare_trap" else id, at)


## A telegraph's cue sound by class (heavy: a rising tick, crushing: a horn, lethal: a drone and
## the screen-edge flash) and the monster's own voice for the swing.
func _on_telegraph(e: Dictionary) -> void:
	var m := monster(int(e["monster"]))
	if m == null:
		return
	var atk := m.attack()
	match String(atk.get("hit", "")):
		"heavy":
			sound.play_cue("telegraph_heavy", -4.0)
		"crushing":
			sound.play_cue("telegraph_crushing")
		"lethal":
			sound.play_cue("telegraph_lethal")
			over.edge_flash_t0 = clock
	var prefix := String(SOUND_PREFIX.get(m.kind, ""))
	if prefix == "hoarfang":
		var id := String(e.get("attack", atk.get("id", "")))
		sound.play_at("hoarfang_" + id, latest_pos(m.id))
	elif not prefix.is_empty() and String(e.get("shape", "")) != "snare":
		sound.play_at(prefix + "_attack", latest_pos(m.id), -4.0)


## Telegraphs that left the list this tick: a white flash where the hit landed, a fade where it
## was cut off. A shot leaving the sling sounds here.
func _diff_telegraphs(s: Sim) -> void:
	var now := {}
	for t: Dictionary in s.telegraphs:
		now[int(t.get("monster", -1))] = t
	for id: int in _telegraphs:
		if now.has(id):
			continue
		var t: Dictionary = _telegraphs[id]
		var m := monster(id)
		var resolved := m != null and m.alive() and (m.state == Monster.ST_ACTIVE or m.state == Monster.ST_RECOVER)
		var shape := String(t.get("shape", ""))
		if shape == "projectile" and resolved:
			sound.play_at("sling_stone", latest_pos(id), -2.0)
			continue
		if shape == "snare" and resolved:
			continue
		ground.add_ghost(t, m, resolved)
	_telegraphs = now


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
	sound.stop_music()
	moment.emit("over", e)


static func _status_colour(status: String) -> Color:
	match status:
		"chill":
			return Pal.FROST
		"poison":
			return Pal.VENOM
		"root":
			return Pal.TAN
		"numb":
			return Pal.RIME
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
