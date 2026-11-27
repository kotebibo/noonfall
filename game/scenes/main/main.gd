extends Node
## Entry point. Shows a plain title menu and starts a run on a RunDriver. The foundation
## offers offline play (solo, or a party of three with bots in the other slots); the online
## lobby plugs in here as another menu entry that hands over a LockstepClient.

const KITS: Array[String] = ["vanguard", "striker", "ranger"]

var _restore_on_boot: bool = true
var _run: Node = null
var _kit_index: int = 1


func _ready() -> void:
	# `-- --autostart` plays a party of three pilots with no input and quits with the result:
	# a smoke test of the whole offline path. Add `--shot <file.png>` (not headless) to save a
	# screenshot two seconds in.
	var args := OS.get_cmdline_user_args()
	if args.has("--autostart"):
		var driver := LocalDriver.new()
		driver.autopilot = true
		driver.ended.connect(func(result: Dictionary) -> void:
			print("SMOKE RESULT ", JSON.stringify(result))
			var cleared: bool = result["outcome"] == "clear" or int(result.get("clearTick", 0)) > 0
			get_tree().quit(0 if cleared else 1))
		_begin_run(driver)
		driver.start(KITS, 0, 0)
		var shot := args.find("--shot")
		if shot >= 0 and shot + 1 < args.size():
			await get_tree().create_timer(2.0).timeout
			get_viewport().get_texture().get_image().save_png(args[shot + 1])
		return
	_show_menu()


func _show_menu() -> void:
	if _run != null:
		_run.queue_free()
		_run = null
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-110, -90)
	box.custom_minimum_size = Vector2(220, 0)
	box.add_theme_constant_override("separation", 6)
	layer.add_child(box)

	var title := Label.new()
	title.text = "NOONFALL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	box.add_child(title)

	var kit := Button.new()
	kit.text = "Kit: %s" % KITS[_kit_index]
	kit.pressed.connect(func() -> void:
		_kit_index = (_kit_index + 1) % KITS.size()
		kit.text = "Kit: %s" % KITS[_kit_index])
	box.add_child(kit)

	var solo := Button.new()
	solo.text = "Training yard, solo"
	solo.pressed.connect(func() -> void: _start_offline(layer, [KITS[_kit_index]]))
	box.add_child(solo)

	var party := Button.new()
	party.text = "Training yard, party of three (bots)"
	party.pressed.connect(func() -> void:
		var kits: Array[String] = [KITS[_kit_index]]
		for k in KITS:
			if k != KITS[_kit_index]:
				kits.append(k)
		_start_offline(layer, kits))
	box.add_child(party)

	var host_button := Button.new()
	host_button.text = "Host online room"
	host_button.pressed.connect(func() -> void: _open_lobby(layer, OnlineLobby.Mode.HOST))
	box.add_child(host_button)

	var join_button := Button.new()
	join_button.text = "Join by room code"
	join_button.pressed.connect(func() -> void: _open_lobby(layer, OnlineLobby.Mode.JOIN))
	box.add_child(join_button)

	var hint := Label.new()
	hint.text = "WASD move · mouse aim · left click attack\nright click guard · space dodge"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 10)
	box.add_child(hint)
	solo.grab_focus()
	if _restore_on_boot:
		_restore_on_boot = false
		var saved: Dictionary = OnlineLobby.saved_room()
		if not saved.is_empty():
			_open_lobby(layer, OnlineLobby.Mode.JOIN, saved)


func _open_lobby(menu_layer: Node, mode: int, saved: Dictionary = {}) -> void:
	menu_layer.hide()
	var lobby := preload("res://scenes/lobby/lobby.tscn").instantiate() as OnlineLobby
	lobby.configure(mode)
	add_child(lobby)
	lobby.run_began.connect(func(client: LockstepClient) -> void:
		menu_layer.queue_free()
		lobby.queue_free()
		client.run_closed.connect(func(_id: String, _ticks: int, _reason: String) -> void: OnlineLobby.forget_room(), CONNECT_ONE_SHOT)
		_begin_run(client))
	lobby.exited.connect(func() -> void:
		lobby.queue_free()
		menu_layer.show())
	if not saved.is_empty():
		lobby.resume_room(saved)


func _start_offline(menu_layer: Node, kits: Array[String]) -> void:
	menu_layer.queue_free()
	var driver := LocalDriver.new()
	_begin_run(driver)
	driver.start(kits, 0, 0)


## Wires a world view, input and HUD to any RunDriver. The online lobby calls this too.
func _begin_run(driver: RunDriver) -> void:
	_run = Node.new()
	add_child(_run)
	_run.add_child(driver)
	var input := InputCapture.new()
	_run.add_child(input)
	var world := WorldView.new()
	_run.add_child(world)
	world.bind(driver, input)
	# The lobby hands over an online driver during its first started signal.
	if driver.sim != null:
		world._on_started(driver.sim)
	var hud := Hud.new()
	_run.add_child(hud)
	hud.bind(driver)


func _unhandled_input(event: InputEvent) -> void:
	if _run != null and event.is_action_pressed("ui_accept"):
		for child in _run.get_children():
			if child is RunDriver and not (child as RunDriver).is_running():
				_show_menu()
				return
