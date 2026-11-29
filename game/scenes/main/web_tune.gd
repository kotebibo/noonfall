class_name WebTune
extends Node
## Web-only presentation switches and a frame-time log, read from the page's query string, to
## profile and tune the web build (single-threaded wasm): ?perf prints a PERF line every 2 s to the
## browser console; ?dark=0 turns the dark's pass off, ?half renders at the 640x360 base and scales
## up, ?fx=0 hides the effects, ?minimap=0 hides the minimap. Presentation only: nothing here
## touches the sim. Elsewhere than the web every flag is off.

static var flags: Dictionary = {}

var main: Node = null
var _t: float = 0.0
var _frames: int = 0
var _proc: float = 0.0
var _phys: float = 0.0
var _worst: float = 0.0
var _tick0: int = -1
var _dark0: int = 0


static func read() -> void:
	flags.clear()
	if not OS.has_feature("web"):
		# Desktop checks of the web's drawing (the same frames with and without): -- --chunked --cull.
		var args := OS.get_cmdline_user_args()
		if args.has("--chunked"):
			TileLayer.chunked = true
		if args.has("--cull"):
			WorldView.cull_offscreen = true
		return
	var q := str(JavaScriptBridge.eval("window.location.search", true)).trim_prefix("?")
	for part in q.split("&", false):
		var kv := part.split("=")
		flags[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if not flags.is_empty():
		print("WebTune: ", flags)


static func on(name: String) -> bool:
	return flags.has(name) and String(flags[name]) != "0"


static func off(name: String) -> bool:
	return flags.has(name) and String(flags[name]) == "0"


## The switches that act on the whole window (at boot).
static func apply_window(w: Window) -> void:
	if on("half"):
		w.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT


## The switches that act on a run's world and HUD (each time one begins).
static func apply_run(world: Node, hud: Node) -> void:
	if off("dark"):
		DarkLayer.disabled = true
	if off("cull"):
		WorldView.cull_offscreen = false
	if off("fx"):
		var fx: Variant = world.get("fx")
		if fx is CanvasItem:
			(fx as CanvasItem).visible = false
	if off("minimap"):
		var mm: Variant = hud.get("_minimap")
		if mm is CanvasItem:
			(mm as CanvasItem).visible = false


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(delta: float) -> void:
	_t += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	_proc += Performance.get_monitor(Performance.TIME_PROCESS)
	_phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	if _t < 2.0:
		return
	var tick: int = int(main.call("_run_tick")) if main != null else -1
	var vp := get_viewport().get_viewport_rid()
	print("PERF fps=%.1f frame_ms=%.1f worst_ms=%.0f process_ms=%.2f tick_ms=%.2f ticks_per_s=%.1f dark_ms=%.2f draw_cpu_ms=%.2f draw_gpu_ms=%.2f" % [
		_frames / _t, 1000.0 * _t / _frames, 1000.0 * _worst, 1000.0 * _proc / _frames, 1000.0 * _phys / _frames,
		float(tick - _tick0) / _t if _tick0 >= 0 and tick >= 0 else 0.0,
		float(DarkLayer.prepare_usec - _dark0) / 1000.0 / _frames,
		RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
		RenderingServer.viewport_get_measured_render_time_gpu(vp)])
	_t = 0.0
	_frames = 0
	_proc = 0.0
	_phys = 0.0
	_worst = 0.0
	_tick0 = tick
	_dark0 = DarkLayer.prepare_usec
