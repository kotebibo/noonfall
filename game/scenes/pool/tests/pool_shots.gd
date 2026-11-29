extends SceneTree
## Screenshots of the pool screens (stake, standings, payout) on canned answers shaped as
## GET /api/pools and /api/pools/:id answer them (server/src/chain/pools.ts), and a line of every
## glyph past ASCII the fonts carry, at the sizes the screens use: for T-187's check that no
## character draws as a box. Needs a window:
##   godot --path game -s res://scenes/pool/tests/pool_shots.gd -- --dir <folder>
## Also fails (exit 1) when a UI string of the client uses a character the fonts lack.

const WALLET := "8pNYq2W7cEo1fX3s9LrB4kTm6Zd5Hh8Jv2Wu9Qy3WV3w"

var _started := false
var _dir := ""


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_main()
	return false


func _main() -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--dir")
	_dir = args[at + 1] if at >= 0 and at + 1 < args.size() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_dir)
	var missing := _missing_glyphs()
	for m in missing:
		printerr("MISSING GLYPH: ", m)
	var pool := {"id": "1", "band": 1, "state": "closed", "entryLamports": 50_000_000, "parties": 3, "partySize": 3,
		"rift": 2, "entryLevel": 1, "levelCap": 4, "bestGrade": 7,
		"standings": [
			{"rank": 1, "partyId": "1", "room": "GLAZ", "full": true, "attempts": 1, "ticks": 5120, "deaths": 0, "members": [{"wallet": WALLET}, {}, {}]},
			{"rank": 2, "partyId": "2", "room": "MOKA", "full": true, "attempts": 2, "ticks": 6875, "deaths": 1, "members": [{}, {}, {}], "bot": true},
			{"rank": 0, "partyId": "3", "room": "TIRN", "full": false, "attempts": 1, "ticks": null, "deaths": null, "members": [{}, {}]}],
		"payouts": {"refund": false, "totalLamports": 450_000_000, "rakeLamports": 22_500_000, "potLamports": 427_500_000, "paidPlaces": 1,
			"members": [
				{"wallet": WALLET, "partyId": "1", "memberIndex": 0, "lamports": 142_500_000, "signature": "5Kx9wQm2c8Hn4TfZr1PaVj7LdS3uYbE6GkN0oXqWiRt"},
				{"wallet": "6rQ4kD2mZ8p1sLwT5vXy7NbC3hJ9eFgA0uRqW4t9fAf", "partyId": "1", "memberIndex": 1, "lamports": 142_500_000},
				{"wallet": "FSpzQ3xYw8LmT2vB6nK1cJ5dR9hG4eA7uPqZs0CDBQ", "partyId": "2", "memberIndex": 0, "lamports": 0}]}}
	await _shot("stake", func(v: Control) -> void:
		v.set("_character_view", {"name": "Brannoc", "level": 2, "state": "alive"})
		v.set("_pool_views", [pool, {"id": "2", "band": 2, "state": "open", "entryLamports": 100_000_000, "parties": 1, "partySize": 5, "rift": 1}])
		v.call("_render"))
	await _shot("standings", func(v: Control) -> void:
		v.set("pool_id", "1")
		v.set("your_wallet", WALLET)
		v.call("_render", pool))
	await _shot("payout", func(v: Control) -> void:
		v.set("pool_id", "1")
		v.set("your_wallet", WALLET)
		v.call("_render", pool))
	await _glyph_sheet()
	print("POOL SHOTS DONE (%d missing glyphs)" % missing.size())
	quit(1 if not missing.is_empty() else 0)


func _shot(name: String, fill: Callable) -> void:
	var view: Control = (load("res://scenes/pool/%s.gd" % name) as GDScript).new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(view)
	await create_timer(0.8).timeout      # the view's own refresh finds no server and says so
	fill.call(view)
	await create_timer(0.6).timeout
	await process_frame
	_save("pool_%s.png" % name)
	view.queue_free()
	await process_frame


func _glyph_sheet() -> void:
	var col := VBoxContainer.new()
	col.position = Vector2(16, 16)
	root.add_child(col)
	var sample := "MIDDLE · DASHES – — ELLIPSIS … STAR ★ TIMES × QUOTES ‘ ’ “ ” ARROWS ← → DEGREE ° NUMERO №9311"
	for spec: Array in [[false, 1], [true, 1], [false, 2]]:
		var l: Label = _uk().call("label", sample, Color("d6eef2"), bool(spec[0]), int(spec[1]))
		col.add_child(l)
	var odd := Label.new()      # the theme's font at a size a screen might ask for
	odd.text = "Room GLAZ · slot 0  /  6rQ4…9fAf · paid"
	odd.add_theme_font_size_override("font_size", 13)
	col.add_child(odd)
	await create_timer(0.4).timeout
	await process_frame
	_save("glyphs.png")
	col.queue_free()


## UiKit, reached at run time (a `-s` script is compiled before the autoloads it names exist).
func _uk() -> GDScript:
	return load("res://assets/theme/ui_kit.gd") as GDScript


func _save(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var image := root.get_texture().get_image()
	if image != null:
		image.save_png(_dir.path_join(file))
		print("saved ", file)


## Every character past ASCII in a string of the client's scripts that a font lacks.
func _missing_glyphs() -> Array[String]:
	var out: Array[String] = []
	var fonts: Array[Font] = [_uk().call("font") as Font, _uk().call("font_small") as Font]
	var seen := {}
	for path in _scripts("res://scenes") + _scripts("res://autoload"):
		var text := FileAccess.get_file_as_string(path)
		var in_string := false
		for i in text.length():
			var ch := text[i]
			if ch == "\"" and (i == 0 or text[i - 1] != "\\"):
				in_string = not in_string
			elif in_string and ch.unicode_at(0) > 126 and not seen.has(ch):
				seen[ch] = true
				for f in fonts:
					var ff := f as FontFile
					if ff != null and not ff.has_char(ch.unicode_at(0)):
						out.append("%s (U+%04X) in %s" % [ch, ch.unicode_at(0), path])
						break
	return out


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out
