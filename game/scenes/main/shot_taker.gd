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
		"curse", "horn", "alarm", "remains", "hunger", "over", "use_refused", "glint", "pickup", "collapse"]

var dir: String = ""
var every: int = 0              # ticks between periodic shots (0: none)
var _seen: Dictionary = {}
var _next_tick: int = 0


func watch(driver: RunDriver) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	driver.ticked.connect(_on_ticked)
	driver.ended.connect(_on_ended)
	driver.failed.connect(func(_why: String) -> void: _on_ended({}))


func _on_ticked(sim: Sim) -> void:
	for e: Dictionary in sim.events:
		var type := String(e.get("type", ""))
		if type in MOMENTS and not _seen.has(type):
			_seen[type] = true
			_later("%06d-%s" % [sim.tick, type], 0.35)
	if every > 0 and sim.tick >= _next_tick:
		_next_tick = sim.tick + every
		_later("%06d-every" % sim.tick, 0.0)


func _on_ended(_result: Dictionary) -> void:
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
	await RenderingServer.frame_post_draw
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var image := get_viewport().get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_png(dir.path_join(name + ".png"))
		print("shot: ", name)
