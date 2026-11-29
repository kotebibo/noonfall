class_name ShotTaker
extends Node
## Screenshots of a whole run for review (main.gd --shots <dir>): one every `every` ticks, one at
## the first of each event a player should notice (the quake, the mouth, a death, the portal...),
## and the after-run screens; then `finished` (main.gd quits). Presentation only: it reads
## the run's events and saves what the window shows.

signal finished()

## The events worth a picture the first time they happen.
const MOMENTS: Array[String] = ["quake", "mouth", "channel", "rift_enter", "telegraph_start", "warden_roll", "rift_leave",
		"portal_ring", "descend", "noonfall", "death", "chest", "trap_fired", "trap_seen", "level", "absorb", "first_kill",
		"curse", "horn", "alarm", "remains", "hunger", "over", "use_refused", "glint", "pickup", "collapse",
		"lord_wake", "lord_rise", "toll", "reeling", "lord_leave", "boss_state", "break", "curse_stage", "device", "rite",
		"rite_refused", "hum", "lamp", "cloud", "firedamp", "stele", "stele_refused", "lasting_mark", "smother", "rimeblood"]

var dir: String = ""
var every: int = 0              # ticks between periodic shots (0: none)
## Presses to make as a player would (main.gd --press attack:30,skill_3:60): {tick: [actions]}, each
## sent through the engine's input like a key, then a shot of what the screen answered.
var presses: Dictionary = {}
var _seen: Dictionary = {}
var _next_tick: int = 0


func watch(driver: RunDriver) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	driver.ticked.connect(_on_ticked)
	driver.ended.connect(_on_ended)
	driver.failed.connect(func(_why: String) -> void: _on_ended({}))


## Reads "action:tick,action:tick" into `presses`.
func plan_presses(spec: String) -> void:
	for part in spec.split(",", false):
		var bits := part.split(":")
		if bits.size() == 2 and bits[1].is_valid_int():
			var at := int(bits[1])
			var list: Array = presses.get(at, [])
			list.append(bits[0])
			presses[at] = list


func _press(action: String, tick: int) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().create_timer(0.12, true, false, true).timeout
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	_later("%06d-press-%s" % [tick, action], 0.45)


func _on_ticked(sim: Sim) -> void:
	if presses.has(sim.tick):
		for action: String in presses[sim.tick]:
			_press(action, sim.tick)
	for e: Dictionary in sim.events:
		var type := String(e.get("type", ""))
		if type in MOMENTS and not _seen.has(type):
			_seen[type] = true
			_later("%06d-%s" % [sim.tick, type], 0.35)
	if sim.tick % 1800 == 0:
		print("shots: tick %d, %d delvers standing, %d monsters" % [sim.tick, _standing(sim), sim.monsters.size()])
	if every > 0 and sim.tick >= _next_tick:
		_next_tick = sim.tick + every
		_later("%06d-every" % sim.tick, 0.0)


static func _standing(sim: Sim) -> int:
	var n := 0
	for d in sim.delvers:
		if d.alive():
			n += 1
	return n


func _on_ended(result: Dictionary) -> void:
	print("shots: the run ended: ", JSON.stringify(result.get("outcome", "?")), " at tick ", result.get("ticks", "?"))
	await get_tree().create_timer(Hud.NOONFALL_HOLD_S + 2.0, true, false, true).timeout
	await _save("zz-after-run-1")
	await get_tree().create_timer(4.0, true, false, true).timeout
	await _save("zz-after-run-2")
	finished.emit()


func _later(name: String, seconds: float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds, true, false, true).timeout
	_save(name)


func _save(name: String) -> void:
	# A headless run draws nothing (and never posts a drawn frame): there is nothing to save.
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var image := get_viewport().get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_png(dir.path_join(name + ".png"))
		print("shot: ", name)
