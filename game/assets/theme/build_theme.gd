extends SceneTree
## Writes res://assets/theme/noonfall.tres from UiKit.build_theme(), the theme that
## project.godot names as gui/theme/custom. Run after the UI art or the fonts change:
##   godot --headless --path game -s res://assets/theme/build_theme.gd
## The resource UIDs are left out so the file does not depend on one machine's import cache.


func _init() -> void:
	var theme := UiKit.build_theme()
	var err := ResourceSaver.save(theme, UiKit.THEME_PATH)
	if err != OK:
		push_error("build_theme: cannot save %s (%d)" % [UiKit.THEME_PATH, err])
		quit(1)
		return
	var path := ProjectSettings.globalize_path(UiKit.THEME_PATH)
	var text := FileAccess.get_file_as_string(path)
	var uid := RegEx.create_from_string(" uid=\"uid://[a-z0-9]+\"")
	text = uid.sub(text, "", true)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("build_theme: wrote ", UiKit.THEME_PATH)
	quit(0)
