extends CanvasLayer
## Plays a scripted take for recording the trailer with Godot's movie maker. Debug builds only:
## main.gd adds it for `-- --demo <take>`. It drives what a player would (a drawn cursor that
## sends real mouse and key events to the game's own screens, or the reference pilots in a run),
## while real mouse and keyboard input is dropped, so touching the PC cannot disturb a take. The
## game's music is muted (the trailer runs one bed under every shot) and its sound is kept.
## Presentation only: runs are ordinary Sims stepped by a driver; the director never writes to one.
##
##   godot --path game --resolution 640x360 --write-movie take.png --fixed-fps 30 -- --mock --demo city
##   (one game pixel per movie pixel; the clips are scaled 3x with nearest neighbour afterwards)
##
## Takes: title, roll, epitaph, city (screens, a cursor); floor1, noonfall, rift, hoarfang, floor2
## (runs, pilots); monsters, bosses (showcases); wait (main's own command line sets the scene).
## Several takes run in turn, comma-separated, each with its own options after @:
##   --demo title,roll,floor1@seed=9@live=30,bosses@boss-group=lords
## Options: seed (a run's seed), live (seconds shown), ff (ticks fast-forwarded first, cut from the
## clip), offset (Bell ticks after the ring), left (noonfall: ticks before the floor closes), rift
## (hoarfang: the sealed rift whose arena is staged), veteran (Baselines with their essences), zone
## (the floor's entry zone), close (a run's world at 2x, the HUD not), boss-group (wardens, lords,
## all, boss:<id>), deaths (bosses shown falling), class and name (roll), family, per and zoom
## (monsters), hints (keep the first-time hints).
## Each beat prints "DEMO MARK <frame> <name>" (frames drawn, as the movie counts them) for cutting.

const ARROW: Array[String] = [
	"X..........",
	"XX.........",
	"XOX........",
	"XOOX.......",
	"XOOOX......",
	"XOOOOX.....",
	"XOOOOOX....",
	"XOOOOOOX...",
	"XOOOOOOOX..",
	"XOOOOOOOOX.",
	"XOOOOOXXXXX",
	"XOOXOOX....",
	"XOX.XOOX...",
	"XX..XOOX...",
	"X....XOOX..",
	".....XXX...",
]

## Events this script sends carry this device id; every other mouse and key event is dropped.
const DEVICE := 7
## A party of five, one of each class, of mixed races and looks (Baseline sheets).
const PARTY: Array[Dictionary] = [
	{"base": "vanguard_b1", "race": "dwarf", "look": 2, "name": "Brannoc"},
	{"base": "striker_b1", "race": "elf", "look": 1, "name": "Ilwen"},
	{"base": "ranger_b1", "race": "dragonkin", "look": 3, "name": "Saresh"},
	{"base": "mender_b1", "race": "human", "look": 0, "name": "Maelis"},
	{"base": "caster_b1", "race": "beastfolk", "look": 1, "name": "Tamsk"},
]
## Each boss's arena look for the showcase (the tileset of its rift or floor) and the moves it shows.
const BOSS_STAGE: Dictionary = {
	"hoarfang": ["rimehollow", ["cleave", "charge", "howl"]],
	"grusk": ["rimehollow", ["club_sweep", "rime_breath", "smother"]],
	"ser_halrec": ["sanguine_bastion", ["oathblade_cut", "perjury_lunge", "shackle_ring"]],
	"duke_veyran": ["sanguine_bastion", ["crimson_arc", "mist_step", "feast"]],
	"the_foreman": ["verdigris_shaft", ["pick_swing", "cave_in", "firedamp"]],
	"ferrun": ["iron_barrow", ["rivet_hammer", "anvil_verdict", "rivet_volley"]],
	"hael": ["echo_bastion", ["lance", "raise_walls", "leap"]],
	"last_vigil": ["pale_sanctum", ["cut", "lance", "ward"]],
	"likeness": ["gilded_ruin", ["shatterglass", "crystallise", "face_turn"]],
	"ocul": ["burning_court", ["searing", "stone_gaze", "lash"]],
	"orc_warchief": ["shale_waste", ["cleave", "war_banner", "war_cry"]],
	"orc_overlord": ["shale_waste", ["skull_splitter", "war_cry", "loom"]],
	"morrowgrim": ["lantern_caves", ["rake", "dread_howl", "shroud_of_doubt"]],
	"old_hollowmaw": ["lantern_caves", ["tongue_lash", "inhale", "shelf_break"]],
	"vhal": ["long_roads", ["censer_swing", "litany", "staff_fall"]],
	"curator": ["undercroft", ["frost_slam", "winter_howl", "lunge"]],
	"mute_sovereign": ["slagmere", ["sceptre_arc", "court_of_ash", "decree"]],
	"leagueswallow": ["saltdeep", ["spout", "tail_sweep", "ram"]],
	"nightfather": ["gloomwold", ["reaping_arm", "total_night", "grasp"]],
	"dawnkeeper": ["first_light", ["lance_of_morning", "noonfall", "gloria"]],
}
const WARDENS: Array[String] = ["hoarfang", "grusk", "ser_halrec", "duke_veyran", "the_foreman", "ferrun", "hael",
		"last_vigil", "likeness", "ocul", "orc_warchief", "orc_overlord"]
const LORDS: Array[String] = ["morrowgrim", "old_hollowmaw", "vhal", "curator", "mute_sovereign", "leagueswallow",
		"nightfather", "dawnkeeper"]

var take: String = ""
var main: Node = null
var _cursor: Control
var _pos: Vector2 = Vector2(600, 330)   # canvas coordinates
var _down: bool = false
var _args: PackedStringArray = PackedStringArray()
var _sweep: int = 0
var _take_args: Dictionary = {}          # this take's own options (take@key=value@flag)

# the showcases' stage
var _stage: Node2D = null
var _tiles: TileLayer = null
var _root: Node2D = null
var _fx: FxLayer = null
var _marks: Node2D = null
var _clock: float = 0.0
var _anims: Array[Dictionary] = []      # {sprite, strip, row, flip, t0, loop, then}
var _next_id: int = 100
var _telegraphs: Array[Dictionary] = []  # {shape, at, aim, dims, t0, seconds, colour}
var _cam_world: WorldView = null          # bosscam: the world view whose camera follows the boss
var _cam_at: Vector2 = Vector2.INF
var _rng_state: int = 12345              # the staged fights' damage numbers (presentation only)
var _fighting: bool = false              # a staged fight's party keeps swinging while this holds


func _ready() -> void:
	layer = 200
	process_mode = Node.PROCESS_MODE_ALWAYS
	_args = OS.get_cmdline_user_args()
	take = _arg("--demo", "")
	main = get_parent()
	_cursor = Control.new()
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.draw.connect(_draw_cursor)
	add_child(_cursor)
	_cursor.visible = false
	_set_pos(_pos)
	_mute_music()
	# The floors' own dark (the Darkness setting at its default) and the screen shake on.
	DarkLayer.darkness_setting = 1.0
	WorldView.shake_enabled = true
	# No first-time hints over the footage (read once, switched off for this session, never saved).
	Hints._load()
	Hints._enabled = _has("--hints")
	print("DEMO take ", take)
	_play.call_deferred()


## A take's option: from the take itself ("floor1@seed=9@live=20"), else the command line.
func _arg(flag: String, fallback: String) -> String:
	var key := flag.trim_prefix("--")
	if _take_args.has(key):
		return String(_take_args[key])
	var at := _args.find(flag)
	return _args[at + 1] if at >= 0 and at + 1 < _args.size() else fallback


func _has(flag: String) -> bool:
	return _take_args.has(flag.trim_prefix("--")) or _args.has(flag)


func _process(delta: float) -> void:
	_clock += delta
	_sweep += 1
	if _sweep % 6 == 0:
		_hide_mock(get_tree().root)
	if _stage != null:
		_animate_stage()
	if _cam_world != null and is_instance_valid(_cam_world):
		_follow_boss()


## The music is muted on its bus (the score, the fight themes and the stingers all play there);
## effects, voices, cues, ambience and the interface are kept. Nothing is saved to the settings.
func _mute_music() -> void:
	var index := AudioServer.get_bus_index("Music")
	if index >= 0:
		AudioServer.set_bus_mute(index, true)


## The offline mock's labels are for the team, not for a trailer.
func _hide_mock(n: Node) -> void:
	for c in n.get_children():
		if (c is Label or c is BaseButton) and (c as CanvasItem).visible:
			var words := String(c.get("text")).to_upper()
			if words.contains("MOCK") or words.contains("NOT ON CHAIN"):
				(c as CanvasItem).visible = false
		_hide_mock(c)


func mark(beat: String) -> void:
	print("DEMO MARK %d %s" % [Engine.get_frames_drawn(), beat])


func _play() -> void:
	# main.gd settles the character routes (the mock) and opens its first screen first.
	for i in 6:
		await get_tree().process_frame
	mark("start")
	# Several takes in one run, comma-separated: each starts from a clean screen.
	var takes := take.split(",")
	for i in takes.size():
		if i > 0:
			await _reset()
		var parts := takes[i].split("@")
		_take_args.clear()
		for k in range(1, parts.size()):
			var kv := parts[k].split("=")
			_take_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
		mark("take:" + takes[i])
		await _one(parts[0])
		mark("take_end:" + takes[i])
	mark("end")
	await wait(0.2)
	Sound.silence()
	await get_tree().process_frame
	get_tree().quit(0)


func _one(name: String) -> void:
	match name:
		"title":
			_fixture("trained")
			main.call("_show_title")
			await _title()
		"noonfall": await _noonfall()
		"roll":
			_fixture("none")
			await _roll()
		"epitaph":
			_fixture("dead")
			await _epitaph()
		"city":
			_fixture("trained")
			await _city()
		"monsters": await _monsters()
		"bosses": await _bosses()
		"floor1": await _floor1()
		"rift": await _rift()
		"hoarfang": await _hoarfang()
		"floor2": await _floor2()
		"wait":
			# main.gd's own command line sets the scene (a preview of its own): the director only
			# mutes the music, drops real input and lets it play.
			_close_up()
			mark("live")
			await wait(float(_arg("--live", "30")))
		_:
			push_warning("demo: no take named %s" % name)


## The offline mock's canned character for a screen take (none, dead, trained...).
func _fixture(spec: String) -> void:
	if Characters.mock != null:
		Characters.mock.fixture(spec)


## Between takes: no run, no screen, no stage, the cursor away and the clock at its own rate.
func _reset() -> void:
	Engine.physics_ticks_per_second = 30
	Engine.max_physics_steps_per_frame = 8
	TourPilot.direct = false
	TourPilot.portal_after = 9000
	get_viewport().canvas_transform = Transform2D.IDENTITY
	_cam_world = null
	_cam_at = Vector2.INF
	_fighting = false
	show_cursor(false)
	_down = false
	main.call("_end_run")
	main.call("_clear_screen")
	if _stage != null:
		_stage.queue_free()
		_stage = null
	_anims.clear()
	_telegraphs.clear()
	for i in 3:
		await get_tree().process_frame


# ---------------------------------------------------------------- cursor and events

func _input(event: InputEvent) -> void:
	if (event is InputEventMouse or event is InputEventKey) and event.device != DEVICE:
		get_viewport().set_input_as_handled()


func _draw_cursor() -> void:
	for y in ARROW.size():
		var row: String = ARROW[y]
		for x in row.length():
			var ch := row[x]
			if ch == "X":
				_cursor.draw_rect(Rect2(x, y, 1, 1), Color("0e0f14"))
			elif ch == "O":
				_cursor.draw_rect(Rect2(x, y, 1, 1), Color("f1ede0") if not _down else Color("f2c230"))


func _to_window(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


func _set_pos(p: Vector2) -> void:
	var rel := p - _pos
	_pos = p
	_cursor.position = p
	var e := InputEventMouseMotion.new()
	e.device = DEVICE
	e.position = _to_window(p)
	e.global_position = e.position
	e.relative = rel * 3.0
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if _down else 0
	Input.parse_input_event(e)


func _button(pressed: bool) -> void:
	_down = pressed
	_cursor.queue_redraw()
	var e := InputEventMouseButton.new()
	e.device = DEVICE
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = _to_window(_pos)
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Waits (up to `limit` seconds) until `ready_now` answers true.
func until(ready_now: Callable, limit: float = 10.0) -> bool:
	var t := 0.0
	while not bool(ready_now.call()):
		await get_tree().process_frame
		t += 1.0 / 30.0
		if t > limit:
			return false
	return true


## Moves the cursor in an eased arc to a canvas point (or a Control's centre, or a text).
func move(target: Variant, t: float = 0.55, off: Vector2 = Vector2.ZERO) -> void:
	var to: Vector2 = _target(target) + off
	var from := _pos
	var bend := (to - from).orthogonal().normalized() * minf(18.0, from.distance_to(to) * 0.12)
	var n := maxi(2, roundi(t * 30.0))
	for i in range(1, n + 1):
		var k := float(i) / n
		var e := k * k * (3.0 - 2.0 * k)
		_set_pos(from.lerp(to, e) + bend * sin(PI * e))
		await get_tree().process_frame


func click(hold: float = 0.08) -> void:
	_button(true)
	await wait(hold)
	_button(false)
	await wait(0.05)


## Types into the focused control with real key events, a letter at a time.
func type_text(text: String, gap: float = 0.07) -> void:
	for ch in text:
		var e := InputEventKey.new()
		e.device = DEVICE
		e.pressed = true
		e.unicode = ch.unicode_at(0)
		e.keycode = OS.find_keycode_from_string(ch.to_upper()) if ch != " " else KEY_SPACE
		Input.parse_input_event(e)
		var up := e.duplicate() as InputEventKey
		up.pressed = false
		Input.parse_input_event(up)
		await wait(gap)


func _target(target: Variant) -> Vector2:
	if target is Vector2:
		return target
	if target is Control:
		return (target as Control).get_global_rect().get_center()
	if target is String:
		var c := find_text(target)
		if c:
			return c.get_global_rect().get_center()
		push_warning("demo: no control with text %s" % target)
	return _pos


## The first visible Button (else Label) whose text contains `text` (case-insensitive); a label
## inside a button resolves to the button.
func find_text(text: String, root: Node = null) -> Control:
	var start: Node = root if root else get_tree().root
	var hit := _find(start, text.to_upper(), true)
	if hit == null:
		hit = _find(start, text.to_upper(), false)
	if hit is Label:
		var p := hit.get_parent()
		while p and not p is BaseButton and p is Control:
			p = p.get_parent()
		if p is BaseButton:
			return p
	return hit


func _find(n: Node, text: String, buttons: bool) -> Control:
	for c in n.get_children():
		if c == self:
			continue
		if c is CanvasItem and not (c as CanvasItem).is_visible_in_tree():
			continue
		if (c is Button or (c is Label and not buttons)) and String(c.get("text")).to_upper().contains(text):
			return c
		var deep := _find(c, text, buttons)
		if deep:
			return deep
	return null


func find_class(cls: String, root: Node = null) -> Node:
	var start := root if root else get_tree().root
	for c in start.get_children():
		if c.get_script() and (c.get_script() as Script).get_global_name() == cls:
			return c
		var deep := find_class(cls, c)
		if deep:
			return deep
	return null


func show_cursor(on: bool) -> void:
	_cursor.visible = on


# ---------------------------------------------------------------- runs

## A sheet of the trailer's party: a Baseline of the class with its race, look and name; fresh
## (no first kills, no essences) so every kill is a first kill and every slot is open for an orb,
## or a veteran: the Baseline's own first kills and essences, as a rift's party carries them.
static func party_sheets(size: int = 5, bon: int = 0, fresh: bool = true, zone: String = "") -> Array:
	var out: Array = []
	for i in mini(size, PARTY.size()):
		var p: Dictionary = PARTY[i]
		var sheet: Dictionary = Content.baseline(String(p["base"])).duplicate(true)
		if sheet.is_empty():
			continue
		sheet["race"] = p["race"]
		sheet["look"] = p["look"]
		sheet["name"] = p["name"]
		if not zone.is_empty():
			sheet["zone"] = zone   # the gate the party enters a floor by (a sheet's dealt zone)
		if fresh:
			sheet["firstKills"] = []
			sheet["essences"] = []
		if bon > 0:
			(sheet["stats"] as Dictionary)["BON"] = bon
		out.append(sheet)
	return out


static func seed_bytes(n: int) -> PackedByteArray:
	var seed := PackedByteArray()
	for k in 32:
		seed.append((k * 37 + 11 + n * 7) & 0xFF)
	return seed


## Starts an offline Bell descent through main.gd (world, HUD and all), every slot piloted.
func start_bell(offset: int, floor_number: int, tour: bool, sheets: Array) -> SheetDriver:
	main.call("_end_run")
	main.call("_clear_screen")
	var driver := SheetDriver.new()
	driver.autopilot = true
	driver.companions = false   # the takes were cut with the reference pilot's bots (T-190)
	driver.tour = tour
	main.set("_again", Callable())
	main.call("_begin_run", driver, false, true, false)
	driver.start_bell(sheets, offset, 0, seed_bytes(int(_arg("--seed", "0"))), floor_number)
	_close_up()
	return driver


## Starts a rift run (a sealed rift's number; 950 + n starts in its warden's arena).
func start_rift(rift: int, sheets: Array) -> SheetDriver:
	main.call("_end_run")
	main.call("_clear_screen")
	var driver := SheetDriver.new()
	driver.autopilot = true
	driver.companions = false
	main.set("_again", Callable())
	main.call("_begin_run", driver, false, true, false)
	driver.start_sheets(sheets, 0, rift, seed_bytes(int(_arg("--seed", "0"))))
	_close_up()
	return driver


## A close-up (option close=2): the world, not the HUD, at a whole multiple about the middle of the
## screen, so its pixels stay whole. The world view keeps its delver in the middle as it always does.
func _close_up() -> void:
	var k := float(maxi(1, int(_arg("--close", "1"))))
	var c := get_viewport().get_visible_rect().size / 2.0
	get_viewport().canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, (c - c * k).round())


## Steps the run `ticks` ticks at `speed` times the normal rate (frames still drawn; the clip is
## cut after it), then back to 30 a second.
func fast_forward(driver: RunDriver, ticks: int, speed: int = 24) -> void:
	if ticks <= 0 or driver.sim == null:
		return
	var want := driver.sim.tick + ticks
	Engine.max_physics_steps_per_frame = 64
	Engine.physics_ticks_per_second = 30 * speed
	while driver.sim != null and driver.sim.tick < want - speed and not driver.sim.is_over():
		await get_tree().process_frame
	Engine.physics_ticks_per_second = 30
	while driver.sim != null and driver.sim.tick < want and not driver.sim.is_over():
		await get_tree().process_frame
	Engine.max_physics_steps_per_frame = 8


func until_tick(driver: RunDriver, tick: int, limit: float = 120.0) -> void:
	await until(func() -> bool: return driver.sim == null or driver.sim.tick >= tick or driver.sim.is_over(), limit)


## Watches a run's events and prints them with the frame and tick (a log to cut the clip by).
func log_events(driver: RunDriver, types: Array[String]) -> void:
	driver.ticked.connect(func(s: Sim) -> void:
		for e: Dictionary in s.events:
			var type := String(e.get("type", ""))
			if (types.is_empty() and not type in ["hit", "projectile", "telegraph", "status"]) or types.has(type):
				print("DEMO EVENT %d tick=%d %s %s" % [Engine.get_frames_drawn(), s.tick, type, JSON.stringify(e).left(160)]))


# ---------------------------------------------------------------- takes: the screens

## The title: the logo and the ways in; the cursor looks them over and takes Floor 1 with a party.
func _title() -> void:
	await until(func() -> bool: return find_text("FLOOR 1 WITH A PARTY") != null)
	show_cursor(true)
	_set_pos(Vector2(560, 320))
	await wait(1.6)
	mark("title_hold")
	await move("FLOOR 1: THE LANTERN CAVES", 0.8)
	await wait(0.5)
	await move("FLOOR 1 WITH A PARTY", 0.3)
	await wait(0.4)
	await move("TRAINING YARD", 0.3)
	await wait(0.35)
	await move("DUNMARROW, BETWEEN", 0.3)
	await wait(0.6)
	await move("FLOOR 1 WITH A PARTY", 0.45)
	await wait(0.35)
	mark("click")
	await click()
	show_cursor(false)
	# The title's way in starts the party with the local slot played by hand: the pilot plays it.
	await until(func() -> bool: return find_class("SheetDriver") != null)
	var driver := find_class("SheetDriver") as SheetDriver
	if driver != null:
		driver.autopilot = true
	mark("run")
	await wait(7.0)


## The floor clock's last seconds: amber, red, a toll each second of the last ten, Noonfall's
## banner over the closing floor, and the haul after it.
func _noonfall() -> void:
	var close := int(Content.floor_by_number(1).get("close_tick", 21600))
	var ff := int(_arg("--ff", "0"))
	var left := int(_arg("--left", "600"))
	var driver := start_bell(close - left - ff, 1, false, party_sheets())
	log_events(driver, ["noonfall", "death", "over"])
	await fast_forward(driver, ff)
	mark("live")
	await until(func() -> bool: return driver.sim == null or driver.sim.is_over(), 60.0)
	mark("noonfall")
	await wait(9.0)


## Rolling a character: ROLL, the sealed roll, the reveal of race and the dealt stats, the five
## class cards, a look, a name typed, and the class confirmed for life.
func _roll() -> void:
	main.call("_open_character")
	await until(func() -> bool: return find_text("ROLL") != null and find_text("NO LIVING CHARACTER") != null)
	show_cursor(true)
	_set_pos(Vector2(470, 300))
	await wait(1.4)
	await move("ROLL", 0.7)
	await wait(0.3)
	mark("roll")
	await click()
	await until(func() -> bool: return find_text("CHOOSE A CLASS") != null, 20.0)
	mark("reveal")
	await move(Vector2(520, 300), 0.6)
	var next := find_text("CHOOSE A CLASS")
	await until(func() -> bool: return next != null and is_instance_valid(next) and not (next as Button).disabled, 10.0)
	await wait(1.0)
	await move(next, 0.6)
	await wait(0.2)
	await click()
	mark("classes")
	await wait(0.6)
	var screen := find_class("CharacterScreen")
	var cards: Dictionary = screen.get("_class_cards") if screen != null else {}
	for cls: String in ["vanguard", "striker", "ranger", "mender", "caster"]:
		if cards.has(cls):
			await move(cards[cls], 0.32, Vector2(-60, 0))
			await click()
			await wait(0.55)
	var pick := _arg("--class", "caster")
	if cards.has(pick):
		await move(cards[pick], 0.4, Vector2(-60, 0))
		await click()
		await wait(0.5)
	var looks: Array = screen.get("_look_buttons") if screen != null else []
	for i: int in [1, 3, 2]:
		if i < looks.size():
			await move(looks[i], 0.3)
			await click()
			await wait(0.45)
	var edit: LineEdit = (screen.get("_name_edit") as LineEdit) if screen != null else null
	if edit != null:
		await move(edit, 0.4)
		await click()
		mark("name")
		await type_text(_arg("--name", "Isolde Vane"))
		await wait(0.4)
	await move("CONFIRM", 0.5)
	await wait(0.2)
	await click()
	await wait(1.0)
	mark("confirm")
	await move("CONFIRM FOR LIFE", 0.5)
	await wait(0.3)
	await click()
	await until(func() -> bool: return find_text("FOR LIFE.") != null or find_text("BP UNSPENT") != null or find_text("TRAINING") != null, 10.0)
	mark("sheet")
	await move(Vector2(600, 330), 0.8)
	await wait(3.0)


## A fallen character's epitaph: the stone, the record, ROLL AGAIN.
func _epitaph() -> void:
	main.call("_open_character")
	await until(func() -> bool: return find_text("HERE FELL") != null)
	mark("epitaph")
	show_cursor(true)
	_set_pos(Vector2(600, 330))
	await wait(3.0)
	await move("THE RECORD", 0.9, Vector2(0, 20))
	await wait(1.6)
	await move("ROLL AGAIN", 0.8)
	await wait(2.0)


## Dunmarrow between Bells: the ward map, the Scales and the listing board, the temple, the Noon Wall.
func _city() -> void:
	main.call("_open_city", "map")
	await until(func() -> bool: return find_text("WARD TO WARD") != null, 15.0)
	mark("map")
	show_cursor(true)
	_set_pos(Vector2(600, 330))
	await wait(1.2)
	var city := find_class("CityScreen")
	var centre: Node = city.get("_centre") if city != null else null
	for words: String in ["CROWNWARD", "SCALE 2", "GREENWARD", "ASHLOT", "3"]:
		await move(find_text(words, centre), 0.4)
		await wait(0.35)
	await move(find_text("SCALE 1", centre), 0.4)
	await wait(0.3)
	await click()
	await wait(1.2)
	mark("scales")
	await move("THE LISTING BOARD", 0.6)
	await wait(0.2)
	await click()
	await wait(0.6)
	mark("market")
	await move(Vector2(310, 150), 0.7)
	await wait(0.8)
	await move(Vector2(310, 200), 0.5)
	await wait(1.2)
	await move("THE GATEWARDS", 0.7)
	await click()
	await wait(0.8)
	await move("TEMPLE OF THE TRIUNE", 0.5)
	await click()
	await wait(0.6)
	mark("temple")
	await move(Vector2(310, 170), 0.7)
	await wait(2.2)
	await move("THE NOON WALL", 0.6)
	await click()
	await wait(0.6)
	mark("wall")
	await move(Vector2(300, 200), 0.8)
	await wait(2.6)


# ---------------------------------------------------------------- takes: runs

func _floor1() -> void:
	var tour := not _has("--no-tour")
	if _has("--portal-after"):
		TourPilot.portal_after = int(_arg("--portal-after", "9000"))
	var driver := start_bell(int(_arg("--offset", "0")), 1, tour, party_sheets())
	log_events(driver, [])
	await fast_forward(driver, int(_arg("--ff", "0")))
	mark("live")
	await wait(float(_arg("--live", "30")))


## The rift on Floor 1: the quake, the camera on the mouth as it opens, the party running to it,
## channelling into it and the Rimehollow beyond. Long walks are fast-forwarded (cut from the clip).
func _rift() -> void:
	TourPilot.direct = not _has("--no-direct")
	var offset := int(_arg("--offset", "0"))
	var zone := ""
	if _has("--near"):
		# The party enters by the zone the mouth stands in (a sheet's dealt zone): a probe of the
		# same floor, read and thrown away, says which.
		var probe_party: Array = []
		var probe_sheets := party_sheets(5)
		for i in probe_sheets.size():
			probe_party.append({"slot": i, "sheet": probe_sheets[i]})
		var probe := Sim.create(SheetDriver.bell_config(seed_bytes(int(_arg("--seed", "0"))), probe_party, offset, 1))
		if probe != null and not probe.opening.is_empty():
			zone = _zone_at(probe, Vector2(float(probe.opening["x"]), float(probe.opening["y"])))
	var driver := start_bell(offset, 1, true, party_sheets(5, int(_arg("--bon", "0")), not _has("--veteran"), zone))
	log_events(driver, [])
	var world := find_class("WorldView") as WorldView
	var opening: Dictionary = driver.sim.opening
	if opening.is_empty():
		push_warning("demo: this seed has no rift on Floor 1")
		return
	var quake := int(opening["quake"]) - driver.sim.bell_offset
	var mouth := Vector2(float(opening["x"]), float(opening["y"]))
	await fast_forward(driver, quake - 75)
	mark("live:quake_soon")
	await until_tick(driver, quake + 45)
	mark("mouth_camera")
	world.focus_override = mouth
	await until_tick(driver, quake + 90 + 150)
	world.focus_override = Vector2.INF
	mark("party_running")
	await wait(2.0)
	# the long run to the mouth, fast
	await fast_until(driver, func(s: Sim) -> bool:
		return s.delvers[0].alive() == false or Vector2(float(s.delvers[0].x >> 16), float(s.delvers[0].y >> 16)).distance_to(mouth) < 150.0)
	mark("live:near_mouth")
	await until(func() -> bool: return driver.sim == null or driver.sim.rift_now != 0 or driver.sim.is_over(), 40.0)
	mark("entered_rift")
	await wait(float(_arg("--live", "12")))


## The zone of the floor's room nearest a point (world pixels), from the Sim's layout view.
static func _zone_at(s: Sim, at: Vector2) -> String:
	var best := ""
	var best_d := INF
	for r: Dictionary in s.layout.get("rooms", []):
		var centre := Vector2(float(r["x"]) + float(r["w"]) / 2.0, float(r["y"]) + float(r["h"]) / 2.0)
		var d := centre.distance_squared_to(at)
		if d < best_d and r.has("zone"):
			best_d = d
			best = String(r["zone"])
	return best


## bosscam: the camera holds the living boss, leaning a third of the way towards the party, eased
## so it never jumps (presentation only: the world view's focus_override).
func _follow_boss() -> void:
	var s := _cam_world.sim()
	if s == null:
		return
	var boss_at := Vector2.INF
	for m in s.monsters:
		if m.boss() and m.alive():
			boss_at = _cam_world.entity_pos(m.id)
			break
	if boss_at == Vector2.INF:
		_cam_world.focus_override = Vector2.INF
		return
	var party := Vector2.ZERO
	var n := 0
	for d in s.delvers:
		if d.alive():
			party += _cam_world.entity_pos(d.slot)
			n += 1
	var want := boss_at if n == 0 else boss_at.lerp(party / float(n), 0.33)
	_cam_at = want if _cam_at == Vector2.INF else _cam_at.lerp(want, 0.12)
	_cam_world.focus_override = _cam_at.round()
	# The world view keeps its camera inside the arena; at a close-up, centre the boss on the
	# screen all the same (the zoom pivots on where it is drawn, not on the screen's middle).
	var k := float(maxi(1, int(_arg("--close", "1"))))
	if k > 1.0:
		var c := get_viewport().get_visible_rect().size / 2.0
		var on_screen := _cam_world.position + _cam_at
		get_viewport().canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, (c - on_screen * k).round())


## Fast-forwards until `done` answers true of the Sim (or it ends), then back to 30 ticks a second.
func fast_until(driver: RunDriver, done: Callable, speed: int = 24, limit_ticks: int = 20000) -> void:
	var start := driver.sim.tick
	Engine.max_physics_steps_per_frame = 64
	Engine.physics_ticks_per_second = 30 * speed
	while driver.sim != null and not driver.sim.is_over() and not bool(done.call(driver.sim)) and driver.sim.tick - start < limit_ticks:
		await get_tree().process_frame
	Engine.physics_ticks_per_second = 30
	Engine.max_physics_steps_per_frame = 8


## Hoarfang's hall (the Rimehollow staged with its arena first, as the world preview does): the
## party against the Tyrant, his cleave, charge and howl, the party's skills, the kill and the spoils.
func _hoarfang() -> void:
	var number := int(_arg("--rift", "1"))
	var preview: GDScript = load("res://scenes/world/world_preview.gd")
	# arena=0: the rift from its door (the party arriving), else staged in its warden's arena.
	var staged: int = number if _arg("--arena", "1") == "0" else int(preview.call("_stage_arena", number))
	var driver := start_rift(staged, party_sheets(5, int(_arg("--bon", "0")), not _has("--veteran")))
	if _has("--bosscam"):
		_cam_world = find_class("WorldView") as WorldView
	log_events(driver, [])
	await fast_forward(driver, int(_arg("--ff", "0")))
	mark("live")
	await wait(float(_arg("--live", "30")))


func _floor2() -> void:
	var driver := start_bell(int(_arg("--offset", "0")), 2, not _has("--no-tour"), party_sheets(5, 0, true, _arg("--zone", "")))
	log_events(driver, [])
	await fast_forward(driver, int(_arg("--ff", "0")))
	mark("live")
	await wait(float(_arg("--live", "30")))


# ---------------------------------------------------------------- the showcases' stage

## A room of a tileset filling the screen, with actors, effects and telegraphs drawn as a run
## draws them (ActorSprite, FxLayer, TelegraphPainter), at the showcase's pixel scale.
func _make_stage(atlas: String) -> void:
	main.call("_end_run")
	main.call("_clear_screen")
	if _stage != null:
		_stage.queue_free()
	var zoom := maxi(1, int(_arg("--zoom", "1")))
	_stage = Node2D.new()
	_stage.scale = Vector2.ONE * zoom
	main.add_child(_stage)
	var w := 640 / zoom
	var h := 368 / zoom
	_tiles = TileLayer.new()
	_tiles.margin = Vector3i(0, 0, 0)
	_stage.add_child(_tiles)
	_root = Node2D.new()
	_root.y_sort_enabled = true
	_stage.add_child(_root)
	_marks = Node2D.new()
	_marks.draw.connect(_draw_telegraphs)
	_stage.add_child(_marks)
	_marks.z_index = 0
	_root.z_index = 1
	_fx = FxLayer.new()
	_fx.z_index = 2
	_stage.add_child(_fx)
	_set_atlas(atlas, w, h)


func _set_atlas(atlas: String, w: int, h: int) -> void:
	var walls: Array = []
	var tw := ceili(w / 16.0)
	var th := ceili(h / 16.0)
	for tx in tw:
		for ty in th:
			if ty <= 1 or ty >= th - 1 or tx == 0 or tx == tw - 1:
				walls.append(Vector2i(tx, ty))
	_tiles.configure(w, h, walls, atlas if SpriteBank.has("tiles/%s_atlas" % atlas) else "lantern_caves")
	_tiles.set_doors([])


func _clear_stage() -> void:
	for c in _root.get_children():
		c.queue_free()
	_fx.clear()
	_fx.stage.clear()
	_anims.clear()
	_telegraphs.clear()


func _monster(kind: String, at: Vector2, aim: int = 0) -> ActorSprite:
	var s := ActorSprite.new()
	_next_id += 1
	s.setup_monster(_next_id, kind)
	s.position = at
	s.set_meta("aim", aim)
	_root.add_child(s)
	_fx.stage[_next_id] = s
	return s


func _delver(race: String, class_id: String, look: int, at: Vector2, aim: int, tier: int = 2) -> ActorSprite:
	var s := ActorSprite.new()
	_next_id += 1
	s.setup_delver(_next_id, race, class_id, look, tier)
	s.position = at
	s.set_meta("aim", aim)
	_root.add_child(s)
	_fx.stage[_next_id] = s
	return s


## Plays a strip on an actor: once (then the `then` strip loops) or looping.
func _show(s: ActorSprite, strip: String, row: int, flip: bool, loop: bool, then: String = "") -> void:
	for a in _anims:
		if a["sprite"] == s:
			_anims.erase(a)
			break
	_anims.append({"sprite": s, "strip": strip, "row": row, "flip": flip, "t0": _clock, "loop": loop, "then": then})


func _animate_stage() -> void:
	_fx.stage_clock = _clock
	for a in _anims:
		var s: ActorSprite = a["sprite"]
		if not is_instance_valid(s):
			continue
		var strip := String(a["strip"])
		var dt := _clock - float(a["t0"])
		if not bool(a["loop"]) and dt >= SpriteBank.length(strip) and not String(a["then"]).is_empty():
			a["strip"] = a["then"]
			a["loop"] = true
			a["t0"] = _clock
			strip = String(a["then"])
			dt = 0.0
		var f := SpriteBank.loop_frame(strip, dt + s.phase) if bool(a["loop"]) else SpriteBank.once_frame(strip, dt)
		s.show_frame(strip, int(a["row"]), f, bool(a["flip"]))
		s.apply_material(_clock)
	_marks.queue_redraw()


func _telegraph(shape: String, at: Vector2, aim: int, dims: Dictionary, seconds: float, colour: Color) -> void:
	_telegraphs.append({"shape": shape, "at": at, "aim": aim, "dims": dims, "t0": _clock, "seconds": seconds, "colour": colour})


func _draw_telegraphs() -> void:
	var keep: Array[Dictionary] = []
	for t in _telegraphs:
		var k := (_clock - float(t["t0"])) / float(t["seconds"])
		if k > 1.0:
			continue
		keep.append(t)
		TelegraphPainter.paint(_marks, String(t["shape"]), t["at"], int(t["aim"]), t["dims"], clampf(k, 0.0, 1.0),
				t["colour"], "heavy", false, _clock)
	_telegraphs = keep


# ---------------------------------------------------------------- takes: the showcases

## Every monster family of the bestiary in turn: its members in rows on the floor, idle, then each
## one's attack with its effect in a ripple, then the second attack where it has one.
func _monsters() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/families.json"))
	var families: Dictionary = (parsed as Dictionary).get("families", {}) if parsed is Dictionary else {}
	var zoom := maxi(1, int(_arg("--zoom", "1")))
	var per := float(_arg("--per", "2.6"))
	_make_stage("lantern_caves")
	var looks := {"goblins": "lantern_caves", "beasts": "kennel_wilds", "undead": "barrowfields", "constructs": "gilded_ruin",
			"orcs": "shale_waste", "fey": "hagwood", "fiends": "scorch_gorge", "seaborn": "saltdeep", "scaled": "ashfall_range",
			"giants": "rimerock", "aberrations": "sump", "machines": "engine_ruins"}
	var order: Array[String] = ["goblins", "beasts", "undead", "constructs", "orcs", "fey", "fiends", "giants", "scaled",
			"seaborn", "aberrations", "machines"]
	var only := _arg("--family", "")
	# At 2x a family is shown eight at a time (two rows of four), a page each.
	var page_size := 99 if zoom == 1 else 8
	for family in order:
		if not families.has(family) or (not only.is_empty() and family != only):
			continue
		var all: Array = families[family]
		var pages := ceili(float(all.size()) / page_size)
		for p in pages:
			await _monster_page(family, all.slice(p * page_size, (p + 1) * page_size), String(looks.get(family, "lantern_caves")), zoom, per)


func _monster_page(family: String, ids: Array, atlas: String, zoom: int, per: float) -> void:
	_clear_stage()
	_set_atlas(atlas, 640 / zoom, 368 / zoom)
	var cols := mini(ids.size(), 6 if zoom == 1 else 4)
	var rows := ceili(float(ids.size()) / cols)
	var w := 640.0 / zoom
	var h := 360.0 / zoom
	var actors: Array[ActorSprite] = []
	for i in ids.size():
		var r := i / cols
		var c := i % cols
		var in_row := mini(cols, ids.size() - r * cols)
		var gap := (w - 80.0 / zoom) / maxf(1.0, float(cols))
		var x := w / 2.0 + (float(c) - float(in_row - 1) / 2.0) * gap - 16.0 / zoom
		var y := 40.0 / zoom + (h - 40.0 / zoom) * (float(r) + 0.62) / float(rows)
		var s := _monster(String(ids[i]), Vector2(roundf(x), roundf(y)), 0)
		_show(s, s.prefix + "_idle", 1, false, true)
		actors.append(s)
	mark("family:%s:%d" % [family, ids.size()])
	await wait(0.3)
	for i in actors.size():
		_attack(actors[i], String(ids[i]), "attack")
		await wait(0.05)
	await wait(maxf(0.2, per - 0.3 - 0.05 * actors.size()) * 0.55)
	for i in actors.size():
		if SpriteBank.has(actors[i].prefix + "_attack2"):
			_attack(actors[i], String(ids[i]), "attack2")
			await wait(0.04)
	await wait(maxf(0.2, per - 0.3 - 0.05 * actors.size()) * 0.45)


## A monster's swing facing right, its map effect on the strike frame (as the bestiary plays it).
func _attack(s: ActorSprite, id: String, anim: String) -> void:
	var strip := "%s_%s" % [s.prefix, anim]
	if not SpriteBank.has(strip):
		return
	_show(s, strip, 1, false, false, s.prefix + "_idle")
	var key := "monster:%s:%s" % [id, anim]
	if not FxBook.has(key):
		return
	var strike := 2.0 / maxf(1.0, SpriteBank.fps(strip))
	var at := s.position
	get_tree().create_timer(strike).timeout.connect(func() -> void:
		if not is_instance_valid(s):
			return
		var e := FxBook.entry(key)
		var ctx := {"caster": s.entity, "aim": 0.0, "at": at + Vector2(34, 0), "to": at + Vector2(70, -8)}
		var cast := String(e.get("cast", ""))
		if not e.has("travel") and not cast.is_empty() and SpriteBank.loops(cast) and FxBook.anchor(e, "cast") == "caster":
			_fx.fly(cast, at + Vector2(0, -10), ctx["to"], 0.3)
		else:
			_fx.play(key, ctx))


## Every boss on an arena of its tileset against a party of three: idle, then its moves in turn,
## each with a telegraph, its strip and its effect, the party flashing where it lands.
func _bosses() -> void:
	var group := _arg("--boss-group", "all")
	var ids: Array[String] = []
	if group in ["wardens", "all"]:
		ids.append_array(WARDENS)
	if group in ["lords", "all"]:
		ids.append_array(LORDS)
	if group.begins_with("boss:"):
		ids.assign([group.trim_prefix("boss:")])
	if group.begins_with("pick:"):
		ids.assign(group.trim_prefix("pick:").split("+"))
	_make_stage("rimehollow")
	for id in ids:
		if _has("--fight"):
			await _boss_fight(id)
		else:
			await _boss(id)


func _boss(id: String) -> void:
	var stage: Array = BOSS_STAGE.get(id, ["lantern_caves", []])
	_clear_stage()
	_set_atlas(String(stage[0]), 640, 368)
	var size := SpriteBank.frame_size("boss/%s_idle" % id)
	var big := size.y > 160
	var at := Vector2(250 if big else 262, 262 if big else 244)
	var boss := _monster(id, at, 0)
	_show(boss, boss.prefix + "_idle", 1, false, true)
	var party: Array[ActorSprite] = []
	var spots: Array[Vector2] = [Vector2(452, 196), Vector2(476, 252), Vector2(440, 304)]
	var who: Array[Array] = [["dwarf", "vanguard", 2], ["elf", "ranger", 1], ["human", "caster", 0]]
	for k in 3:
		var d := _delver(String(who[k][0]), String(who[k][1]), int(who[k][2]), spots[k], 128, 3)
		_show(d, d.prefix + "_idle", 1, true, true)
		party.append(d)
	mark("boss:%s" % id)
	if LORDS.has(id):
		# A floor lord wakes: the lord's rise effect (map_m4 event:lord_rise), and its rise strip where it has one.
		var rise := boss.prefix + "_rise"
		if SpriteBank.has(rise):
			_show(boss, rise, 1, false, false, boss.prefix + "_idle")
		if FxBook.has("event:lord_rise"):
			_fx.play("event:lord_rise", {"caster": boss.entity, "at": boss.position})
		await wait(maxf(1.1, SpriteBank.length(rise) + 0.3 if SpriteBank.has(rise) else 1.1))
	else:
		await wait(1.1)
	var moves: Array = stage[1]
	var n := 0
	for move: String in moves:
		var strip := "boss/%s_%s" % [id, move]
		if not SpriteBank.has(strip):
			continue
		n += 1
		mark("boss:%s:%s" % [id, move])
		# the telegraph: a short wind-up under the party (the Sim's warning, here as the painter draws it)
		var target: ActorSprite = party[1]
		var wind := 0.5
		_telegraph("circle", target.position, 0, {"radius": 30}, wind, Pal.SIGNAL)
		await wait(wind)
		_show(boss, strip, 1, false, false, boss.prefix + "_idle")
		var strike := minf(2.0 / maxf(1.0, SpriteBank.fps(strip)), SpriteBank.length(strip) * 0.5)
		await wait(strike)
		var key := "boss:%s:%s" % [id, move]
		if FxBook.has(key):
			_fx.play(key, {"caster": boss.entity, "target": target.entity, "aim": 0.0, "at": target.position,
					"to": target.position, "seconds": 1.2, "tag": "boss", "large": true})
		for d in party:
			d.hit(_clock)
		# the party answers: the vanguard swings, the ranger shoots, the caster casts
		get_tree().create_timer(0.35).timeout.connect(_party_answers.bind(party, boss))
		await wait(maxf(0.5, SpriteBank.length(strip) - strike) + 0.75)
		_fx.stop("boss")
	if n == 0:
		await wait(2.0)
	if id in _arg("--deaths", "hoarfang").split(","):
		# The kill: the death strip held on its last frame, and the spoils' sparkle where it fell.
		mark("boss:%s:death" % id)
		_show(boss, boss.prefix + "_death", 0, false, false)
		await wait(SpriteBank.length(boss.prefix + "_death"))
		if FxBook.has("world:item_drop_sparkle"):
			_fx.play("world:item_drop_sparkle", {"at": boss.position + Vector2(0, -4)})
		await wait(1.4)
	await wait(0.3)


func _party_answers(party: Array[ActorSprite], boss: ActorSprite) -> void:
	if not is_instance_valid(boss):
		return
	for d in party:
		if not is_instance_valid(d):
			return
		var attack := d.prefix + "_attack"
		if SpriteBank.has(attack):
			_show(d, attack, 1, true, false, d.prefix + "_idle")
	var aim := PI
	_fx.play("weapon:axe_shield:light", {"caster": party[0].entity, "aim": aim, "tier": 3})
	_fx.play("weapon:bow:light", {"caster": party[1].entity, "aim": aim, "tier": 3, "target": boss.entity})
	_fx.play("weapon:focus:light", {"caster": party[2].entity, "aim": aim, "tier": 3, "target": boss.entity, "element": "fire"})
	_fx.play("impact:cut", {"target": boss.entity, "at": boss.position + Vector2(18, -24), "delay": 0.15})
	get_tree().create_timer(0.2).timeout.connect(func() -> void:
		if is_instance_valid(boss):
			boss.hit(_clock))


## A staged fight (option fight): the boss big in the frame (a 128 px warden at 2x, a lord at 1x)
## with three delvers in melee hacking at it - swings, trails, shots and damage numbers - while it
## throws its moves back fast, each with its effect, and falls at the end. Presentation only.
func _boss_fight(id: String) -> void:
	var stage: Array = BOSS_STAGE.get(id, ["lantern_caves", []])
	var size := SpriteBank.frame_size("boss/%s_idle" % id)
	var zoom := 1 if size.y > 160 else 2
	_stage.scale = Vector2.ONE * zoom
	_clear_stage()
	var w := 640.0 / zoom
	var h := 368.0 / zoom
	_set_atlas(String(stage[0]), int(w), int(h))
	var at := Vector2(roundf(w * 0.40), roundf(h * (0.80 if zoom == 2 else 0.72)))
	var boss := _monster(id, at, 0)
	_show(boss, boss.prefix + "_idle", 1, false, true)
	var reach := float(size.x) * 0.30
	var spots: Array[Vector2] = [at + Vector2(reach + 6, -22), at + Vector2(reach + 22, 2), at + Vector2(reach + 2, 22)]
	var who: Array[Array] = [["dwarf", "vanguard", 2], ["elf", "striker", 1], ["human", "caster", 0]]
	var party: Array[ActorSprite] = []
	for k in 3:
		var d := _delver(String(who[k][0]), String(who[k][1]), int(who[k][2]), spots[k].round(), 128, 3)
		_show(d, d.prefix + "_idle", 1, true, true)
		party.append(d)
	mark("boss:%s" % id)
	_fighting = true
	_party_loop(party, boss)
	if LORDS.has(id) and FxBook.has("event:lord_rise"):
		_fx.play("event:lord_rise", {"caster": boss.entity, "at": boss.position})
	await wait(0.5)
	for move: String in stage[1]:
		var strip := "boss/%s_%s" % [id, move]
		if not SpriteBank.has(strip):
			continue
		mark("boss:%s:%s" % [id, move])
		_telegraph("circle", party[1].position, 0, {"radius": 20}, 0.3, Pal.SIGNAL)
		await wait(0.3)
		_show(boss, strip, 1, false, false, boss.prefix + "_idle")
		var strike := minf(2.0 / maxf(1.0, SpriteBank.fps(strip)), SpriteBank.length(strip) * 0.5)
		await wait(strike)
		var key := "boss:%s:%s" % [id, move]
		if FxBook.has(key):
			_fx.play(key, {"caster": boss.entity, "target": party[1].entity, "aim": 0.0, "at": party[1].position,
					"to": party[1].position, "seconds": 0.9, "tag": "boss", "large": true})
		for d in party:
			d.hit(_clock)
			_fx.text(str(18 + _rand(30)), d.position + Vector2(0, -26), Pal.SIGNAL, _clock)
		await wait(maxf(0.35, SpriteBank.length(strip) - strike) + 0.25)
		_fx.stop("boss")
	_fighting = false
	mark("boss:%s:death" % id)
	_show(boss, boss.prefix + "_death", 0, false, false)
	_fx.text(str(120 + _rand(80)), boss.position + Vector2(0, -float(size.y) * 0.6), Pal.LANTERN, _clock, true)
	await wait(SpriteBank.length(boss.prefix + "_death"))
	if FxBook.has("world:item_drop_sparkle"):
		_fx.play("world:item_drop_sparkle", {"at": boss.position + Vector2(0, -4)})
	await wait(0.9)


## The party's side of a staged fight: each delver swings or shoots in turn, its weapon's trail,
## the boss flashing and a white number over it, while the fight lasts.
func _party_loop(party: Array[ActorSprite], boss: ActorSprite) -> void:
	var weapons: Array[String] = ["weapon:axe_shield:light", "weapon:twin_blades:light", "weapon:focus:light"]
	var k := 0
	while _fighting and is_instance_valid(boss):
		var d: ActorSprite = party[k % party.size()]
		if is_instance_valid(d):
			var attack := d.prefix + ("_cast" if k % 3 == 2 and SpriteBank.has(d.prefix + "_cast") else "_attack")
			if SpriteBank.has(attack):
				_show(d, attack, 1, true, false, d.prefix + "_idle")
			var key := weapons[k % weapons.size()]
			if FxBook.has(key):
				_fx.play(key, {"caster": d.entity, "aim": PI, "tier": 3, "target": boss.entity, "element": "fire"})
			if k % 2 == 0:
				boss.hit(_clock)   # a two-frame flash on every other blow, so the boss stays readable
			var lift := float(SpriteBank.frame_size(boss.prefix + "_idle").y) * 0.55
			_fx.text(str(9 + _rand(14)), boss.position + Vector2(-8 + _rand(16), -lift), Color.WHITE, _clock)
		k += 1
		await wait(0.22)


## A small deterministic number for the staged fights' damage numbers.
func _rand(n: int) -> int:
	_rng_state = (_rng_state * 1103515245 + 12345) & 0x7fffffff
	return (_rng_state >> 8) % maxi(1, n)
