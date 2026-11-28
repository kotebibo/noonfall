extends SceneTree
## Drives the windowed client through milestone 1's screens by pressing their own buttons, and
## saves a screenshot at each step (tools/e2e/m1-local.mts drives the bots and the chain's clock).
## Local play only: the wallet is a keypair file (game/autoload/wallet.gd, desktop mode) and the
## server runs the in-memory chain (NOONFALL_CHAIN=fake).
##
##   godot --path game -s <repo>/tools/e2e/walk.gd -- --url http://127.0.0.1:8791 \
##       --wallet <file> --phase create|caves|train|pool|payout|epitaph --shots <dir> \
##       --handoff <dir> [--class vanguard] [--name Isolde] [--pool 1] [--party 3] [--autopilot]
##
## Phases: create (title, connect, roll, reveal, class), caves (host a Lantern Caves descent, wait
## for the party, play it with the reference pilot, the verdict and the write), train (spend the
## training), pool (stake a band I pass for a hosted Rimehollow room, play it, verdict, write),
## payout (standings and payouts), epitaph (the dead character, then ROLL AGAIN shown). The room
## code is written to <handoff>/room.txt for the bots to join.

const TIMEOUT_S := 40.0 * 60.0

var _opts: Dictionary = {}
var _main: Node = null
var _shots := ""
var _failed := false


func _initialize() -> void:
	_opts = _parse(OS.get_cmdline_user_args())
	_shots = String(_opts.get("shots", "user://walk"))
	DirAccess.make_dir_recursive_absolute(_shots)
	root.get_node("Api").set("base_url", String(_opts.get("url", "http://127.0.0.1:8791")))
	create_timer(TIMEOUT_S).timeout.connect(func() -> void: _fail("timed out"))
	# Say so when the window is closed from outside (a person, Alt+F4), rather than vanish.
	auto_accept_quit = false
	root.close_requested.connect(func() -> void:
		printerr("walk: the window was closed from outside")
		quit(3))
	_go.call_deferred()


func _go() -> void:
	change_scene_to_file("res://scenes/main/main.tscn")
	await process_frame
	await process_frame
	_main = current_scene
	var phase := String(_opts.get("phase", "create"))
	print("walk: phase ", phase)
	match phase:
		"create":
			await _create()
		"caves":
			await _descent(2, false)
		"train":
			await _train()
		"pool":
			await _descent(1, true)
		"payout":
			await _payout()
		"epitaph":
			await _epitaph()
	if not _failed:
		print("walk: phase ", phase, " done")
		quit(0)


# ---------------------------------------------------------------- phases

func _create() -> void:
	await _sleep(1.5)
	await _shot("01-title")
	var screen := await _open_character()
	if not await _press("Play as a guest", 20):
		return
	if not await _wait_button("ROLL", 30):
		_fail("no ROLL button after connecting: " + _texts(screen))
		return
	await _shot("02-roll")
	await _press("ROLL", 5)
	await _sleep(0.3)
	await _shot("03-roll-sealed")
	if not await _wait_button("Choose a class", 60):
		_fail("no reveal: " + _texts(screen))
		return
	await _sleep(1.0)
	await _shot("04-reveal")
	await _press("Choose a class", 5)
	await _sleep(0.5)
	screen.call("_pick", String(_opts.get("class", "vanguard")), 1)
	var edit: Variant = screen.get("_name_edit")
	if edit is LineEdit:
		(edit as LineEdit).text = String(_opts.get("name", "Isolde"))
		(edit as LineEdit).text_changed.emit((edit as LineEdit).text)
	screen.call("_refresh_confirm")
	await _sleep(0.5)
	await _shot("05-class")
	await _press("Confirm", 5, true)
	await _sleep(0.5)
	await _shot("06-class-confirm")
	await _press("Confirm for life", 5)
	if not await _wait(func() -> bool: return _has_text(screen, "TRAIN") or _has_text(screen, "LEVEL"), 60):
		_fail("no sheet after the class: " + _texts(screen))
		return
	await _sleep(1.0)
	await _shot("07-sheet")


func _train() -> void:
	var screen := await _open_character()
	await _press("Play as a guest", 10)
	# Train stays disabled until a point is added.
	if not await _wait(func() -> bool: return _button(root, "Train") != null, 30):
		_fail("no Train button: " + _texts(screen))
		return
	await _sleep(1.0)
	# What the Lantern Caves wrote to the account: level, first kills, essences, training to spend.
	await _shot("11-written-sheet")
	# Thirty bp at level 2: three points of 10 bp stats, wherever the race's ceilings leave room.
	for code: String in ["BON", "END", "STR", "AGI", "PR"]:
		for i in 3:
			var spend: Dictionary = screen.get("_spend")
			var points := 0
			for c: String in spend:
				points += int(spend[c])
			if points >= 3:
				break
			screen.call("_add_point", code)
	await _sleep(0.5)
	await _shot("12-training")
	await _press("Train", 5)
	await _sleep(3.0)
	await _wait(func() -> bool: return not _has_text(screen, "WRITING TO YOUR CHARACTER"), 60)
	await _sleep(1.0)
	await _shot("13-trained")


## Hosts a room on `rift` (2 the Lantern Caves, 1 the Rimehollow; with `pool`, a band I pass),
## waits for the party, plays it with the pilot, and shoots the run and the after-run screen.
func _descent(rift: int, pool: bool) -> void:
	var prefix := "20" if pool else "08"
	var lobby: Node = await _open_lobby()
	if not await _press("Connect wallet", 20):
		return
	if not await _wait(func() -> bool: return lobby.get("_character") is Dictionary and not (lobby.get("_character") as Dictionary).is_empty(), 30):
		_fail("the lobby has no character: " + _texts(lobby))
		return
	# The mode: Descent for the caves, Pool for the rift pass.
	var want_mode := "Mode: Pool" if pool else ("Mode: Practice" if _opts.has("practice") else "Mode: Descent")
	for i in 3:
		if _button_text(lobby, "Mode:").begins_with(want_mode):
			break
		await _press("Mode:", 5)
		await _sleep(0.6)
	if not pool:
		for i in 4:
			if _button_text(lobby, "Rift:").contains("Lantern"):
				break
			await _press("Rift:", 5)
	else:
		if not await _wait(func() -> bool: return _button_text(lobby, "Pool #") != "", 20):
			_fail("no pool in the lobby: " + _texts(lobby))
			return
		var want_pool := "Pool #%s " % String(_opts.get("pool", "1"))
		for i in 6:
			if _button_text(lobby, "Pool #").begins_with(want_pool):
				break
			await _press("Pool #", 5)
			await _sleep(0.3)
	await _sleep(0.5)
	await _shot(prefix + "-lobby-host")
	if not await _press("Create", 10):
		return
	if not await _wait(func() -> bool: return String(lobby.get("_room_code")) != "", 20):
		_fail("no room: " + _texts(lobby))
		return
	var code := String(lobby.get("_room_code"))
	print("walk: room ", code)
	if pool:
		# The lobby opens the stake view for the chosen pool.
		if not await _wait_button("Stake", 20):
			_fail("no stake view: " + _texts(root))
			return
		await _sleep(1.0)
		await _shot("21-stake")
		await _press("Stake", 5)
		if not await _wait(func() -> bool: return _has_text(lobby, "Stake confirmed") or _has_text(root, "Standings ·"), 60):
			_fail("the stake did not land: " + _texts(root))
			return
		await _sleep(1.0)
		await _shot("22-staked")
		if _button_text(root, "Back") != "" and not _has_text(lobby, "Stake confirmed"):
			await _press("Back", 5)
	_handoff("room.txt", code)
	var party := int(_opts.get("party", 3))
	if not await _wait(func() -> bool: return _cards(lobby) >= party, 240):
		_fail("the party did not gather: " + _texts(lobby))
		return
	var ready: Variant = lobby.get("_ready_button")
	if ready is BaseButton:
		(ready as BaseButton).button_pressed = true
	await _sleep(2.0)
	await _shot(prefix + "-lobby-party")
	var start_at := Time.get_ticks_msec()
	while _main.call("_run_tick") < 0 and Time.get_ticks_msec() - start_at < 60_000:
		var start: Variant = lobby.get("_start_button") if is_instance_valid(lobby) else null
		if start is Button and (start as Button).visible and not (start as Button).disabled:
			(start as Button).pressed.emit()
		await _sleep(1.5)
	if _main.call("_run_tick") < 0:
		_fail("the run did not start: " + (_texts(lobby) if is_instance_valid(lobby) else ""))
		return
	print("walk: run started")
	for at: int in ([600, 4500, 12000] if not pool else [450, 3000, 7500]):
		if not await _wait(func() -> bool: return _main.call("_run_tick") >= at or _after_run() != null, 900):
			break
		if _after_run() != null:
			break
		await _shot("%s-run-%05d" % [prefix if not pool else "23", at])
	if not await _wait(func() -> bool: return _after_run() != null, 1200):
		_fail("no after-run screen")
		return
	await _sleep(2.0)
	await _shot(("24" if pool else "09") + "-outcome")
	var after: Node = _after_run()
	if not await _wait(func() -> bool: return not _has_text(after, "VERIFYING"), 120):
		_fail("no verdict: " + _texts(after))
		return
	await _sleep(1.0)
	await _shot(("25" if pool else "10") + "-verdict")
	await _wait(func() -> bool: return not _has_text(after, "WRITING TO YOUR CHARACTER"), 120)
	await _sleep(1.5)
	await _shot(("26" if pool else "11") + "-written")
	print("walk: after-run ", _texts(after))


func _payout() -> void:
	var lobby: Node = await _open_lobby()
	await _press("Connect wallet", 20)
	await _sleep(2.0)
	await _press("Pools and standings", 10)
	if not await _wait_button("Standings", 20):
		_fail("no pool list: " + _texts(root))
		return
	await _sleep(1.0)
	await _shot("30-pools")
	await _press("Standings", 5)
	if not await _wait(func() -> bool: return _has_text(root, "Standings ·"), 20):
		_fail("no standings: " + _texts(root))
		return
	await _sleep(1.5)
	await _shot("31-standings")
	await _press("See payouts", 5)
	if not await _wait(func() -> bool: return _has_text(root, "Payouts ·"), 20):
		_fail("no payouts: " + _texts(root))
		return
	await _sleep(1.5)
	await _shot("32-payout")
	print("walk: payout ", _texts(root))


func _epitaph() -> void:
	var screen := await _open_character()
	await _press("Play as a guest", 10)
	if not await _wait_button("ROLL AGAIN", 30):
		_fail("no epitaph: " + _texts(screen))
		return
	await _sleep(1.5)
	await _shot("40-epitaph")
	print("walk: epitaph ", _texts(screen))
	if _opts.has("roll-again"):
		await _press("ROLL AGAIN", 5)
		await _wait_button("Choose a class", 60)
		await _sleep(1.0)
		await _shot("41-rolled-again")


# ---------------------------------------------------------------- screens

func _open_character() -> Node:
	_title().emit_signal("chosen", "character")
	await _wait(func() -> bool: return _find(root, func(n: Node) -> bool: return _is(n, "CharacterScreen")) != null, 10)
	await _sleep(1.0)
	return _find(root, func(n: Node) -> bool: return _is(n, "CharacterScreen"))


func _open_lobby() -> Node:
	_title().emit_signal("chosen", "host")
	await _wait(func() -> bool: return _find(root, func(n: Node) -> bool: return _is(n, "OnlineLobby")) != null, 10)
	await _sleep(1.0)
	return _find(root, func(n: Node) -> bool: return _is(n, "OnlineLobby"))


func _title() -> Node:
	return _find(root, func(n: Node) -> bool: return _is(n, "TitleScreen"))


func _after_run() -> Node:
	return _find(root, func(n: Node) -> bool: return _is(n, "AfterRun"))


func _cards(lobby: Node) -> int:
	var box: Variant = lobby.get("_cards_box")
	return (box as Node).get_child_count() if box is Node else 0


# ---------------------------------------------------------------- helpers

## By class_name, without naming the class: this script is compiled before the autoloads those
## screens use are registered, so a static reference would break their compilation.
func _is(n: Node, global_name: String) -> bool:
	var script: Variant = n.get_script()
	return script is Script and (script as Script).get_global_name() == global_name


func _find(node: Node, pred: Callable) -> Node:
	if pred.call(node):
		return node
	for child in node.get_children():
		var hit := _find(child, pred)
		if hit != null:
			return hit
	return null


func _visible(n: Node) -> bool:
	return n is CanvasItem and (n as CanvasItem).is_visible_in_tree()


func _button(under: Node, text: String) -> Button:
	return _find(under, func(n: Node) -> bool:
		return n is Button and _visible(n) and (n as Button).text.to_lower().begins_with(text.to_lower())) as Button


func _button_text(under: Node, text: String) -> String:
	var b := _button(under, text)
	return b.text if b != null else ""


func _wait_button(text: String, seconds: float) -> bool:
	return await _wait(func() -> bool:
		var b := _button(root, text)
		return b != null and not b.disabled, seconds)


## Presses the first visible, enabled button whose text starts with `text`.
func _press(text: String, seconds: float, quiet: bool = false) -> bool:
	if not await _wait_button(text, seconds):
		if not quiet:
			_fail("no button '%s': %s" % [text, _texts(root)])
		return false
	var b := _button(root, text)
	print("walk: press ", b.text)
	b.pressed.emit()
	return true


func _has_text(under: Node, text: String) -> bool:
	return _find(under, func(n: Node) -> bool:
		return (n is Label and _visible(n) and (n as Label).text.contains(text)) \
			or (n is RichTextLabel and _visible(n) and (n as RichTextLabel).text.contains(text))) != null


## The visible labels and buttons under `under`, for a failure message.
func _texts(under: Node) -> String:
	var out: PackedStringArray = []
	var stack: Array[Node] = [under]
	while not stack.is_empty() and out.size() < 60:
		var n: Node = stack.pop_back()
		if n == null or not is_instance_valid(n):
			continue
		if (n is Label or n is Button) and _visible(n):
			var t := String(n.get("text")).strip_edges()
			if not t.is_empty():
				out.append(t.replace("\n", " "))
		for c in n.get_children():
			stack.push_front(c)
	return " | ".join(out)


func _wait(cond: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if cond.call():
			return true
		await create_timer(0.25).timeout
	return bool(cond.call())


func _sleep(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(name: String) -> void:
	# A minimised window draws nothing, and its texture keeps the last frame: bring it back
	# (it stays where walk.sh put it, off the screen) and draw before reading the texture.
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED:
		print("walk: the window was minimised; restoring it to draw")
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	await process_frame
	await process_frame
	RenderingServer.force_draw()
	var image := root.get_viewport().get_texture().get_image()
	var path := _shots.path_join(name + ".png")
	if image != null and not image.is_empty():
		image.save_png(path)
		print("walk: shot ", path)


func _handoff(file: String, text: String) -> void:
	var dir := String(_opts.get("handoff", _shots))
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join(file), FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()


func _fail(reason: String) -> void:
	if _failed:
		return
	_failed = true
	printerr("walk: FAILED: ", reason)
	await _shot("zz-failed-" + String(_opts.get("phase", "")))
	quit(1)


static func _parse(args: PackedStringArray) -> Dictionary:
	var out := {}
	var i := 0
	while i < args.size():
		var key := args[i].trim_prefix("--")
		if i + 1 < args.size() and not args[i + 1].begins_with("--"):
			out[key] = args[i + 1]
			i += 2
		else:
			out[key] = true
			i += 1
	return out
