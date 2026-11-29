extends Node
## Entry point and navigation between the screens: the title, the character screen (roll,
## reveal, class, sheet and training, epitaph), the online lobby, a run (world, input, HUD) and
## the after-run screens, which hand back to the character screen or the title.
##
## Command line (after `--`), for smoke tests and screenshots:
##   --autostart                  a party of three pilots plays the training yard and quits with the result
##   --screen title|character|lobby|run|options|bestiary   a screen to open at boot (run: the training yard;
##                                options: sound, screen and controls over the title (--controls: that page);
##                                bestiary: every monster, boss and effect, which on the web
##                                fetches the art packs: a check of the web build's packs)
##   --fixture <state>            the offline mock with a canned character: none, rolled, dealt, alive,
##                                trained, descent, dead
##   --mock | --live              force the offline mock, or the live character routes (by default the
##                                client asks the server at boot and uses the mock when it has no routes)
##   --autopilot                  the local slot is played by a pilot too (in an online run as well:
##                                the reference pilot, Pilot.decide, for soak runs and screenshots)
##   --bots                       a party of three in the training yard (or in a Bell descent); offline,
##                                the bots are companions (Companion: they follow, assist and survive)
##   --pilot-bots                 with --bots offline: the bots are the reference pilot's (Pilot.record)
##   --lord <id> [--no-writ] [--lord-east <px>]   with --bell: the floor lord wakes on the first tick
##                                (its lord_wake stamp; a stand-in fight until sim T-122, LordPreview)
##   --party <race:class,...> [--blood]   with --bell: a party of those races (PartyPreview), and each
##                                race's mechanic shown (BloodLayer.preview) until the sim takes `blood`
##   --find-variant <kind>        with --bell: a seed whose rift opening the variant warden holds (grusk)
##   --record <path>              with --bell or --rift: keep the run as <path>.nfl and <path>.json
##   --replay <path>              with --screen run: play a recorded run on screen again (ReplayDriver)
##   --bell <offset>              with --screen run: an offline Bell descent of Floor 1 entered <offset> Bell
##                                ticks after the ring (practice only: the real Bell is started by the relay)
##   --floor <n>                  with --bell: the floor to descend on (1, or 2: the False Sky)
##   --class <id>                 with --bell: the local slot's class (a Baseline of it; vanguard by default)
##   --rift <n>                   with --screen run: a rift run of Baselines (1: the Rimehollow), with --bots a party
##   --playtest                   the playtest log (PlaytestLog) writes this session to user://playtest/
##   --start <way in>             from the title, as if it were chosen there (floor1, floor1_bots, training...)
##   --seed <n>                   with --bell: a fixed floor seed (the same floor, packs and opening each time)
##   --look <x>,<y>               the camera looks at these world pixels (screenshots of a place)
##   --fast <n>                   steps the simulation n times faster (presentation is unchanged)
##   --run-fixture <status>       the after-run screens read a canned run (verified, rejected, void,
##                                pending, writing) instead of the relay: to look at every verdict
##   --shot <file.png> [--shot-delay <s>] [--shot-tick <n>]   saves a screenshot after s seconds, or
##                                once the run reaches tick n, and quits (needs a window: headless
##                                draws nothing, so it only quits)
##   --perf <seconds> [--perf-from <tick>]   frame times of the run, uncapped (vsync off), with the dark's
##                                pass (T-149) and without it, alternating every 30 frames so both see the
##                                same fight: first with the sim running, then with it held still (the
##                                frame is then presentation only); prints PERF lines and quits (needs a window)
##   --tour [--tour-portal <tick>] [--tour-direct]  every slot of a Bell descent is played by the tour pilot (TourPilot):
##                                it fights, opens chests, channels into the rift and heads for the portal
##   --shots <dir> [--shot-every <ticks>] [--press <action>:<tick>,...]   screenshots of the whole run
##                                (ShotTaker): the first of each moment, one every n ticks, the after-run
##                                screens, and what the screen answered to each planned press; then quits
##   --demo <take>                debug builds: a scripted take for the trailer (scenes/demo/demo_director.gd),
##                                recorded with --write-movie; the music is muted and real input is dropped

const KITS: Array[String] = ["vanguard", "striker", "ranger"]

var _restore_on_boot: bool = true
var _run: Node = null
var _layer: CanvasLayer = null      # the screen shown when no run is (title, character, lobby)
var _character: Dictionary = {}     # the newest character view, for the title's chip
var _again: Callable = Callable()   # starts the last offline run again (the after-run's Again)
var _city_class: String = ""         # the class of the character the city showed (its gate's descent)


func _ready() -> void:
	UiKit.install_font_fallbacks()
	# The web build's profile and presentation switches (?perf, ?dark=0, ?half, ...): web only.
	WebTune.read()
	WebTune.apply_window(get_window())
	if WebTune.on("perf"):
		var tune := WebTune.new()
		tune.main = self
		add_child(tune)
	var args := OS.get_cmdline_user_args()
	if args.has("--demo") and OS.is_debug_build():
		add_child((load("res://scenes/demo/demo_director.gd") as GDScript).new())
	var fast := args.find("--fast")
	if fast >= 0 and fast + 1 < args.size():
		Engine.physics_ticks_per_second = 30 * int(args[fast + 1])
		Engine.max_physics_steps_per_frame = 64
	if args.has("--autostart"):
		var driver := LocalDriver.new()
		driver.autopilot = true
		driver.ended.connect(func(result: Dictionary) -> void:
			print("SMOKE RESULT ", JSON.stringify(result))
			var cleared: bool = result["outcome"] == "clear" or int(result.get("clearTick", 0)) > 0
			_quit(0 if cleared else 1))
		_begin_run(driver)
		driver.start(KITS, 0, 0)
		_shot_later(args)
		return
	# Live character routes or the offline mock: settled once, before any screen reads it.
	await Characters.decide()
	var fixture := args.find("--run-fixture")
	if fixture >= 0 and fixture + 1 < args.size():
		AfterRun.fixture = _run_fixture(args[fixture + 1])
	var screen := args.find("--screen")
	var which := args[screen + 1] if screen >= 0 and screen + 1 < args.size() else "title"
	match which:
		"character":
			_open_character()
		"lobby":
			_open_lobby(OnlineLobby.Mode.HOST)
		"city":
			var page := args.find("--city-page")
			_open_city(args[page + 1] if page >= 0 and page + 1 < args.size() else "map")
		"run":
			var bell := args.find("--bell")
			var rift_at := args.find("--rift")
			var replay_at := args.find("--replay")
			if replay_at >= 0 and replay_at + 1 < args.size():
				_start_replay(args[replay_at + 1])
			elif rift_at >= 0 and rift_at + 1 < args.size():
				_start_rift(int(args[rift_at + 1]), args.has("--bots"))
			elif bell >= 0 and bell + 1 < args.size():
				var cls_at := args.find("--class")
				_start_bell(int(args[bell + 1]), args.has("--bots"), args.has("--autopilot"),
						args[cls_at + 1] if cls_at >= 0 and cls_at + 1 < args.size() else "vanguard")
			else:
				await _start_training(args.has("--bots"), args.has("--autopilot"))
		"options":
			_show_title()
			var panel := OptionsPanel.open(_layer)
			if args.has("--controls"):
				panel.show_controls.call_deferred()
		"bestiary":
			_open_bestiary()
		_:
			_show_title()
			# The playtest launcher goes in through the title, as a click on its first way in would.
			var start := args.find("--start")
			if start >= 0 and start + 1 < args.size():
				_on_title_chosen(args[start + 1])
	_shot_later(args)
	_perf_later(args)


func _shot_later(args: PackedStringArray) -> void:
	var shot := args.find("--shot")
	if shot < 0 or shot + 1 >= args.size():
		return
	var delay := 1.5
	var at := args.find("--shot-delay")
	if at >= 0 and at + 1 < args.size():
		delay = float(args[at + 1])
	var tick_at := args.find("--shot-tick")
	if tick_at >= 0 and tick_at + 1 < args.size():
		# The run's own clock: the same moment whatever the machine's load.
		var want := int(args[tick_at + 1])
		while _run_tick() < want:
			await get_tree().process_frame
		await get_tree().process_frame
	else:
		await get_tree().create_timer(delay, true, false, true).timeout
	var image: Image = null if DisplayServer.get_name() == "headless" else get_viewport().get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_png(args[shot + 1])
	else:
		print("--shot: nothing drawn to save (headless); run with a window for a screenshot")
	_quit(0)


## --perf: frame times with the dark's pass and without, alternating every 30 frames from the tick
## --perf-from (300 by default: the first fight of a Bell with bots), for `seconds` in all.
func _perf_later(args: PackedStringArray) -> void:
	var at := args.find("--perf")
	if at < 0 or at + 1 >= args.size():
		return
	var seconds := float(args[at + 1])
	var from_at := args.find("--perf-from")
	var from := int(args[from_at + 1]) if from_at >= 0 and from_at + 1 < args.size() else 300
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	while _run_tick() < from:
		await get_tree().process_frame
	for held: bool in [false, true]:
		await _perf_sample(seconds / 2.0, held)
	_quit(0)


func _perf_sample(seconds: float, held: bool) -> void:
	var driver: RunDriver = null
	for child in (_run.get_children() if _run != null else []):
		if child is RunDriver:
			driver = child as RunDriver
	if driver != null:
		driver.set_physics_process(not held)
	var lit_times: Array[float] = []
	var unlit_times: Array[float] = []
	var prepare := {true: 0, false: 0}
	# The frame's parts: _process (all scripts), and the viewport's draw on the CPU and the GPU.
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var parts := {true: Vector3.ZERO, false: Vector3.ZERO}
	var fx_peak := 0
	var lights_peak := 0
	var began := Time.get_ticks_usec()
	var last := began
	var frame := 0
	while float(Time.get_ticks_usec() - began) / 1000000.0 < seconds:
		var lit := (frame / 30) % 2 == 0
		DarkLayer.disabled = not lit
		var before := DarkLayer.prepare_usec
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if frame % 30 != 0:             # the first frame after a switch carries the switch
			(lit_times if lit else unlit_times).append(float(now - last) / 1000.0)
			prepare[lit] = int(prepare[lit]) + DarkLayer.prepare_usec - before
			parts[lit] = (parts[lit] as Vector3) + Vector3(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
					RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
					RenderingServer.viewport_get_measured_render_time_gpu(vp))
		last = now
		frame += 1
		lights_peak = maxi(lights_peak, DarkLayer.last_light_count)
		for child in (_run.get_children() if _run != null else []):
			if child is WorldView:
				fx_peak = maxi(fx_peak, (child as WorldView).fx.count())
	DarkLayer.disabled = false
	var size := get_viewport().get_visible_rect().size
	var window := DisplayServer.window_get_size()
	for lit: bool in [true, false]:
		var t: Array[float] = lit_times if lit else unlit_times
		var sorted := t.duplicate()
		sorted.sort()
		var total := 0.0
		for v in t:
			total += v
		var n := maxi(1, t.size())
		var part: Vector3 = (parts[lit] as Vector3) / float(maxi(1, t.size()))
		print("PERF %s %s window=%dx%d view=%dx%d frames=%d mean_ms=%.2f p50_ms=%.2f p95_ms=%.2f max_ms=%.2f fps=%.0f light_cpu_ms=%.3f process_ms=%.2f draw_cpu_ms=%.2f draw_gpu_ms=%.2f" % [
			"held" if held else "running", "lit" if lit else "unlit", window.x, window.y, int(size.x), int(size.y), t.size(), total / n,
			sorted[n / 2] if t.size() > 0 else 0.0, sorted[mini(t.size() - 1, n * 95 / 100)] if t.size() > 0 else 0.0,
			sorted[t.size() - 1] if t.size() > 0 else 0.0, 1000.0 / maxf(0.001, total / n), float(int(prepare[lit])) / 1000.0 / n,
			part.x, part.y, part.z])
	var s: Sim = null
	for child in (_run.get_children() if _run != null else []):
		if child is RunDriver:
			s = (child as RunDriver).sim
	print("PERF scene delvers=%d monsters=%d effects_peak=%d lights_peak=%d tick=%d" % [
		s.delvers.size() if s != null else 0, s.monsters.size() if s != null else 0, fx_peak, lights_peak, _run_tick()])
	if driver != null:
		driver.set_physics_process(true)


## The tick of the run being shown, or -1 when there is none yet.
func _run_tick() -> int:
	if _run == null:
		return -1
	for child in _run.get_children():
		if child is RunDriver and (child as RunDriver).sim != null:
			return (child as RunDriver).sim.tick
	return -1


## Quits once the run's players have let go of their streams: the audio server drops a stopped
## playback on its next mix, and a quit before that reports the music and ambience as leaked.
func _quit(code: int) -> void:
	_end_run()
	_clear_screen()
	Sound.silence()
	await get_tree().process_frame
	await get_tree().create_timer(0.1, true, false, true).timeout
	get_tree().quit(code)


# ---------------------------------------------------------------- screens

func _clear_screen() -> void:
	if _layer != null:
		_layer.queue_free()
		_layer = null


func _end_run() -> void:
	if _run != null:
		_run.queue_free()
		_run = null


func _show_title() -> void:
	_end_run()
	_clear_screen()
	_layer = CanvasLayer.new()
	add_child(_layer)
	Sound.screen("title")
	var title := TitleScreen.new()
	_layer.add_child(title)
	title.chosen.connect(_on_title_chosen)
	title.refresh()
	if _restore_on_boot and not Characters.showcase:
		_restore_on_boot = false
		var saved: Dictionary = OnlineLobby.saved_room()
		if not saved.is_empty():
			_open_lobby(OnlineLobby.Mode.JOIN, saved)


func _on_title_chosen(what: String) -> void:
	PlaytestLog.remark("title", {"chose": what})
	match what:
		"floor1":
			_start_bell(0, false, false, TitleScreen.floor_class)
		"floor1_bots":
			_start_bell(0, true, false, TitleScreen.floor_class)
		"floor2":
			_start_bell(0, true, false, TitleScreen.floor_class, 2)
		"bestiary":
			_open_bestiary()
		"character":
			_open_character()
		"training":
			await _start_training(false, false)
		"training_bots":
			await _start_training(true, false)
		"host":
			_open_lobby(OnlineLobby.Mode.HOST)
		"join":
			_open_lobby(OnlineLobby.Mode.JOIN)
		"city":
			_open_city("map")


## Dunmarrow between Bells (T-102): the wards and their panels, then the gate (the party board
## in the lobby), the character screen or the title.
func _open_city(page: String = "map") -> void:
	_end_run()
	_clear_screen()
	_layer = CanvasLayer.new()
	add_child(_layer)
	Sound.screen("character")
	var city := CityScreen.new()
	city.page = page
	_layer.add_child(city)
	city.closed.connect(func(target: String) -> void:
		_city_class = String(city.view.get("class", "")) if city.view.get("class") is String else ""
		_city_closed(target))


## The bestiary from the title: every monster, boss and effect, paged with Left and Right or the
## buttons, and Esc or Back to the title.
func _open_bestiary() -> void:
	_end_run()
	_clear_screen()
	_layer = CanvasLayer.new()
	add_child(_layer)
	Sound.screen("character")
	var book: Node = (load("res://scenes/world/bestiary.tscn") as PackedScene).instantiate()
	_layer.add_child(book)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(ui)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.offset_left = -170
	bar.offset_top = -22
	bar.offset_right = -6
	bar.offset_bottom = -4
	ui.add_child(bar)
	for pair: Array in [["<", -1], [">", 1]]:
		var step := int(pair[1])
		var b := Button.new()
		b.text = String(pair[0])
		b.custom_minimum_size = Vector2(26, 0)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: book.call("step", step))
		bar.add_child(b)
	var back := Button.new()
	back.text = "Back"
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(_show_title)
	bar.add_child(back)
	if book.has_signal("closed"):
		book.connect("closed", _show_title)


func _city_closed(target: String) -> void:
	match target:
		"gate":
			if Characters.showcase:
				# Offline, the gate is a descent of Floor 1 with a party, as the character's class.
				_start_bell(0, true, false, _city_class if not _city_class.is_empty() else TitleScreen.floor_class)
			else:
				_open_lobby(OnlineLobby.Mode.HOST)
		"character":
			_open_character()
		_:
			_show_title()


func _after_run_closed(target: String) -> void:
	match target:
		"again":
			if _again.is_valid():
				_again.call()
			else:
				_show_title()
		"character":
			_open_character()
		"city":
			_open_city("map")
		_:
			_show_title()


func _open_character() -> void:
	_end_run()
	_clear_screen()
	_layer = CanvasLayer.new()
	add_child(_layer)
	Sound.screen("character")
	var screen := preload("res://scenes/character/character_screen.tscn").instantiate() as CharacterScreen
	_layer.add_child(screen)
	screen.closed.connect(_show_title)
	screen.play_requested.connect(func() -> void: _start_training(false, false))
	screen.online_requested.connect(func(join: bool) -> void: _open_lobby(OnlineLobby.Mode.JOIN if join else OnlineLobby.Mode.HOST))


func _open_lobby(mode: int, saved: Dictionary = {}) -> void:
	_clear_screen()
	_layer = CanvasLayer.new()
	add_child(_layer)
	Sound.screen("lobby")
	var lobby := preload("res://scenes/lobby/lobby.tscn").instantiate() as OnlineLobby
	lobby.configure(mode)
	_layer.add_child(lobby)
	lobby.run_began.connect(func(client: LockstepClient) -> void:
		_clear_screen()
		client.run_closed.connect(func(_id: String, _ticks: int, _reason: String) -> void: OnlineLobby.forget_room(), CONNECT_ONE_SHOT)
		_begin_run(client, true, false, false))
	lobby.exited.connect(_show_title)
	if not saved.is_empty():
		lobby.resume_room(saved)


## The training yard. With a living character whose class is chosen, it plays that character's
## sheet; otherwise a Baseline sheet. With the offline mock the run is written to the mock character.
func _start_training(with_bots: bool, autopilot: bool) -> void:
	_again = func() -> void: _start_training(with_bots, autopilot)
	var view: Dictionary = await Characters.living_character() if Characters.is_connected_to_wallet() or Characters.is_mock() else {}
	_clear_screen()
	var sheet: Variant = view.get("sheet")
	var own := sheet is Dictionary and String(view.get("state", "")) == "alive"
	if own:
		var driver := SheetDriver.new()
		driver.autopilot = autopilot
		var sheets: Array = [sheet]
		if with_bots:
			for k in KITS:
				if k != String(view.get("class", "")) and sheets.size() < 3:
					sheets.append(Content.baseline(k + "_b1"))
		var mock := Characters.is_mock() and AfterRun.fixture.is_empty()
		_begin_run(driver, not AfterRun.fixture.is_empty(), not mock and AfterRun.fixture.is_empty(), mock)
		if not driver.start_sheets(sheets, 0, 0):
			return
		if mock:
			Characters.mock_begin_descent(String(view.get("asset", "")), "offline-%d" % Time.get_ticks_msec())
		return
	var local := LocalDriver.new()
	local.autopilot = autopilot
	var kits: Array[String] = ["vanguard"]
	if with_bots:
		kits = KITS.duplicate()
	_begin_run(local, false, true, false)
	local.start(kits, 0, 0)


## An offline Bell descent of Floor 1 (practice: nothing is locked or written), Baseline sheets:
## the local slot plays `local_class`, and with bots every other playable class beside it.
func _start_bell(offset: int, with_bots: bool, autopilot: bool, local_class: String = "vanguard", floor_n: int = 0) -> void:
	_again = func() -> void: _start_bell(offset, with_bots, autopilot, local_class, floor_n)
	_clear_screen()
	if Content.baseline(local_class + "_b1").is_empty():
		local_class = "vanguard"
	var sheets: Array = [Content.baseline(local_class + "_b1")]
	if with_bots:
		# A party of every playable class's Baseline (five once the Mender and Caster play).
		for cls in CharacterScreen.playable_classes():
			if cls != local_class and not Content.baseline(cls + "_b1").is_empty():
				sheets.append(Content.baseline(cls + "_b1"))
	var pargs := OS.get_cmdline_user_args()
	var party_at := pargs.find("--party")
	if party_at >= 0 and party_at + 1 < pargs.size():
		# Previews (T-137): a party of chosen races, and with --blood each race's mechanic shown.
		var chosen := PartyPreview.sheets(pargs[party_at + 1])
		if not chosen.is_empty():
			sheets = chosen
		BloodLayer.preview.clear()
		if pargs.has("--blood"):
			for i in sheets.size():
				var race := String((sheets[i] as Dictionary).get("race", ""))
				if PartyPreview.SHOWCASE.has(race):
					BloodLayer.preview[i] = (PartyPreview.SHOWCASE[race] as Dictionary).duplicate(true)
	var driver := SheetDriver.new()
	driver.autopilot = autopilot
	_record_into(driver)
	_begin_run(driver, false, true, false)
	var args := OS.get_cmdline_user_args()
	var seed := PackedByteArray()
	var at := args.find("--seed")
	if at >= 0 and at + 1 < args.size():
		for k in 32:
			seed.append((k * 37 + 11 + int(args[at + 1]) * 7) & 0xFF)
	var variant_at := args.find("--find-variant")
	if variant_at >= 0 and variant_at + 1 < args.size():
		# Previews (T-135): the first seed whose opening a rift's variant warden holds (Grusk in the
		# Rimehollow), entered a little before its quake.
		var found := find_variant(args[variant_at + 1], sheets)
		if not found.is_empty():
			seed = found["seed"]
			offset = maxi(0, int(found["quake"]) - 240)
	var floor_at := args.find("--floor")
	var lord_at := args.find("--lord")
	var lord := args[lord_at + 1] if lord_at >= 0 and lord_at + 1 < args.size() else ""
	if not lord.is_empty():
		# A floor lord's waking and fight, offline (T-136): its lord_wake stamp on the first tick.
		LordPreview.install(lord, null)
	if floor_n <= 0:
		floor_n = int(args[floor_at + 1]) if floor_at >= 0 and floor_at + 1 < args.size() else 1
	if not driver.start_bell(sheets, offset, 0, seed, floor_n):
		return
	var east := int(args[args.find("--lord-east") + 1]) if args.find("--lord-east") >= 0 else 150
	if not lord.is_empty() and LordPreview.install(lord, driver.sim, east):
		driver.first_stamps = LordPreview.stamp(lord, not args.has("--no-writ"))
		driver.record_extra["lord"] = lord
		driver.record_extra["lord_east"] = east


## A rift run of Baseline sheets (main's --rift <number>: 1 is the Rimehollow and Hoarfang), for
## soak runs and screenshots of a rift on its own; the local slot is a Vanguard.
func _start_rift(rift: int, with_bots: bool) -> void:
	_again = func() -> void: _start_rift(rift, with_bots)
	_clear_screen()
	var sheets: Array = [Content.baseline("vanguard_b1")]
	if with_bots:
		for cls in CharacterScreen.playable_classes():
			if cls != "vanguard" and not Content.baseline(cls + "_b1").is_empty():
				sheets.append(Content.baseline(cls + "_b1"))
	var driver := SheetDriver.new()
	driver.autopilot = OS.get_cmdline_user_args().has("--autopilot")
	_record_into(driver)
	_begin_run(driver, false, true, false)
	driver.start_sheets(sheets, 0, rift)


## The first of 400 seeds whose Floor-1 opening the variant warden `kind` holds, by the sim's own
## draw (C7 M4 variant: child(floor seed, "variant:<rift>:<opening>") below its chance), read here
## only to choose a seed: {seed, quake}, or {}.
static func find_variant(kind: String, sheets: Array) -> Dictionary:
	var party: Array = []
	for i in sheets.size():
		party.append({"slot": i, "sheet": sheets[i]})
	for n in 400:
		var seed := PackedByteArray()
		for k in 32:
			seed.append((k * 37 + 11 + n * 7) & 0xFF)
		var sim := Sim.create(SheetDriver.bell_config(seed, party, 0, 1))
		if sim == null or sim.opening.is_empty():
			continue
		var sheet: Dictionary = Content.table("rifts").get(String(sim.opening.get("rift", "")), {})
		var v: Dictionary = sheet.get("variant", {})
		if String(v.get("kind", "")) != kind:
			continue
		var w := Seeds.child(seed, "variant:%d:%d" % [int(sim.opening["number"]), int(sim.opening.get("opening", 0))])
		if w.decode_u32(0) % 100 < int(v.get("chance", 10)):
			print("--find-variant: seed %d opens %s held by %s (quake at %d)" % [n, String(sim.opening["rift"]), kind, int(sim.opening.get("quake", 0))])
			return {"seed": seed, "quake": int(sim.opening.get("quake", 0))}
	print("--find-variant: no seed of 400 gives %s" % kind)
	return {}


## main.gd --record <path>: the offline run is kept for ReplayDriver (<path>.nfl and .json).
func _record_into(driver: SheetDriver) -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--record")
	if at < 0 or at + 1 >= args.size():
		return
	driver.record_path = args[at + 1]
	var shown := {}
	for slot: int in BloodLayer.preview:
		shown[str(slot)] = BloodLayer.preview[slot]
	if not shown.is_empty():
		driver.record_extra["blood"] = shown


## main.gd --replay <path>: a recorded run played on screen again, tick for tick (T-135, T-136).
func _start_replay(path: String) -> void:
	_again = func() -> void: _start_replay(path)
	_clear_screen()
	var driver := ReplayDriver.new()
	var why := driver.open(path)
	if not why.is_empty():
		push_error("--replay: " + why)
		print("REPLAY REFUSED: ", why)
		_quit(1)
		return
	_begin_run(driver, false, true, false)
	driver.begin()


## A canned GET /api/runs/:id answer for the screenshot harness (never used in a real run).
static func _run_fixture(status: String) -> Dictionary:
	var hex := "9f3a51c0de4b7e2a18c6d0f4b2a79e13c5d8e0f1a2b3c4d5e6f708192a3b4c5d"
	var run := {"status": status, "practice": false, "inputHash": hex, "stateHash": hex.reverse(), "reason": null,
		"chainStatus": "written", "records": ["5Kx9wQm2c8Hn4TfZr1PaVj7LdS3uYbE6GkN0oXqWiRt", "3Hn8sLp0QaZ2xV7mKc5JdT9wFbR4yE1uGoN6iPtYhXe"]}
	match status:
		"rejected":
			run["reason"] = "Slot 2 reported a different state hash at tick 900: a desync."
		"void":
			run["reason"] = "The re-run could not replay the log: the server restarted during this run."
			run["chainStatus"] = "written"
			run["records"] = []
		"writing":
			run["status"] = "verified"
			run["chainStatus"] = "writing"
			run["chainError"] = "blockhash expired; retrying"
	return run


## Wires a world view, input and HUD to any RunDriver. The online lobby hands over its client.
func _begin_run(driver: RunDriver, online: bool = false, practice: bool = true, mock_write: bool = false) -> void:
	_end_run()
	_run = Node.new()
	add_child(_run)
	_run.add_child(driver)
	PlaytestLog.run_began(driver)
	var input := InputCapture.new()
	_run.add_child(input)
	var world := WorldView.new()
	_run.add_child(world)
	var args := OS.get_cmdline_user_args()
	var piloted := online and args.has("--autopilot")
	var touring := args.has("--tour")
	world.bind(driver, null if piloted or touring else input)
	if piloted:
		var steer := func(sim: Sim) -> void: driver.set_input(Pilot.decide(sim, driver.local_slot, 0))
		driver.started.connect(steer)
		driver.ticked.connect(steer)
	elif touring:
		var at := args.find("--tour-portal")
		if at >= 0 and at + 1 < args.size():
			TourPilot.portal_after = int(args[at + 1])
		if driver is SheetDriver:
			(driver as SheetDriver).tour = true
		TourPilot.direct = args.has("--tour-direct")
	var shots := args.find("--shots")
	if shots >= 0 and shots + 1 < args.size():
		var taker := ShotTaker.new()
		taker.dir = args[shots + 1]
		var every := args.find("--shot-every")
		taker.every = int(args[every + 1]) if every >= 0 and every + 1 < args.size() else 0
		var press := args.find("--press")
		if press >= 0 and press + 1 < args.size():
			taker.plan_presses(args[press + 1])
		add_child(taker)
		taker.watch(driver)
		taker.finished.connect(func() -> void: _quit(0))
	# The lobby hands over an online driver during its first started signal.
	if driver.sim != null:
		world._on_started(driver.sim)
	var look := OS.get_cmdline_user_args().find("--look")
	if look >= 0 and look + 1 < OS.get_cmdline_user_args().size():
		var xy := OS.get_cmdline_user_args()[look + 1].split(",")
		if xy.size() == 2:
			world.focus_override = Vector2(float(xy[0]), float(xy[1]))
	var hud := Hud.new()
	hud.again = _again.is_valid() and not online
	hud.online = online
	hud.practice = practice
	hud.mock_write = mock_write
	_run.add_child(hud)
	hud.bind(driver)
	hud.bind_world(world)
	hud.after_run_closed.connect(_after_run_closed)
	WebTune.apply_run(world, hud)
