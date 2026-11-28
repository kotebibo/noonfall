class_name PreviewCapture
## Screenshots for the preview scenes, so the art can be checked from a script:
##   godot --path game res://scenes/world/art_preview.tscn -- --shots out/a.png@1.5,out/b.png@3
## saves the view at each time (seconds after start) and quits after the last. Needs a window:
## a headless run renders nothing.


static func run(node: Node) -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--shots")
	if at < 0 or at + 1 >= args.size():
		return
	var plan: Array[Array] = []
	for item: String in args[at + 1].split(","):
		var parts := item.split("@")
		plan.append([parts[0], float(parts[1]) if parts.size() > 1 else 1.0])
	plan.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))
	var waited := 0.0
	for shot: Array in plan:
		var wait := float(shot[1]) - waited
		if wait > 0.0:
			await node.get_tree().create_timer(wait).timeout
			waited = float(shot[1])
		await RenderingServer.frame_post_draw
		var image := node.get_viewport().get_texture().get_image()
		var path := String(shot[0])
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		image.save_png(path)
		print("SHOT ", path)
	SoundDirector.quit_when_silent(node.get_tree())
