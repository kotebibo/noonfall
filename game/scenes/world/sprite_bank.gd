class_name SpriteBank
extends RefCounted
## Every sprite sheet the world draws, read once from assets/sprites/manifest.json (C8):
## `<category>/<id>_<animation>` keys with frame size, frame count, rows, frames per second,
## loop and pivot. Also the look palettes of delver/looks.json, given to the sprite shader.

const MANIFEST := "res://assets/sprites/manifest.json"
const LOOKS := "res://assets/sprites/delver/looks.json"
const SHADER := "res://assets/shaders/sprite.gdshader"
const ROW_DOWN := 0
const ROW_SIDE := 1
const ROW_UP := 2

static var _sheets: Dictionary = {}     # key -> manifest entry
static var _textures: Dictionary = {}   # key -> Texture2D
static var _looks: Array = []
static var _shader: Shader = null
static var _loaded: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var text := FileAccess.get_file_as_string(MANIFEST)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_sheets = (parsed as Dictionary).get("sheets", {})
	else:
		push_error("SpriteBank: cannot read %s" % MANIFEST)
	var looks: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOOKS))
	if looks is Dictionary:
		_looks = (looks as Dictionary).get("looks", [])
	_shader = load(SHADER) as Shader


## Drops the cached textures and shader (they load again on demand), so nothing is held
## when the game quits.
static func release() -> void:
	_textures.clear()
	_shader = null
	_loaded = false


static func has(key: String) -> bool:
	_load()
	return _sheets.has(key)


static func info(key: String) -> Dictionary:
	_load()
	return _sheets.get(key, {})


static func texture(key: String) -> Texture2D:
	_load()
	if _textures.has(key):
		return _textures[key]
	var path := "res://assets/sprites/%s.png" % key
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_textures[key] = tex
	return tex


static func frame_size(key: String) -> Vector2i:
	var f: Array = info(key).get("frame", [16, 16])
	return Vector2i(int(f[0]), int(f[1]))


static func frames(key: String) -> int:
	return int(info(key).get("frames", 1))


static func rows(key: String) -> int:
	return int(info(key).get("rows", 1))


static func fps(key: String) -> float:
	return float(info(key).get("fps", 8))


static func loops(key: String) -> bool:
	return bool(info(key).get("loop", false))


static func pivot(key: String) -> Vector2:
	var p: Array = info(key).get("pivot", [0, 0])
	return Vector2(float(p[0]), float(p[1]))


## The source rectangle of one frame of one row.
static func region(key: String, row: int, frame: int) -> Rect2:
	var size := frame_size(key)
	var r := clampi(row, 0, rows(key) - 1)
	var f := clampi(frame, 0, frames(key) - 1)
	return Rect2(f * size.x, r * size.y, size.x, size.y)


## The frame a looping strip shows `seconds` after it started.
static func loop_frame(key: String, seconds: float) -> int:
	return int(floor(seconds * fps(key))) % maxi(1, frames(key))


## The frame a one-shot strip shows `seconds` after it started; it holds the last frame.
static func once_frame(key: String, seconds: float) -> int:
	return mini(int(floor(seconds * fps(key))), frames(key) - 1)


## Seconds a one-shot strip takes to play.
static func length(key: String) -> float:
	return float(frames(key)) / maxf(1.0, fps(key))


## The row and mirroring for an aim in angle units (0 east, 64 south, 128 west, 192 north):
## rows are down, side, up, and the side row faces right, mirrored for left (C8).
static func facing(aim: int) -> Vector2i:
	var a := aim & 255
	if a >= 32 and a < 96:
		return Vector2i(ROW_DOWN, 0)
	if a >= 96 and a < 160:
		return Vector2i(ROW_SIDE, 1)
	if a >= 160 and a < 224:
		return Vector2i(ROW_UP, 0)
	return Vector2i(ROW_SIDE, 0)


static func look_count() -> int:
	_load()
	return _looks.size()


static func look_name(look: int) -> String:
	_load()
	if look < 0 or look >= _looks.size():
		return ""
	return String((_looks[look] as Dictionary).get("name", ""))


## A material for one sprite: the look swap when `look` >= 0, the flash, outline and fade.
static func material(look: int = -1) -> ShaderMaterial:
	_load()
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	set_look(mat, look)
	return mat


static func set_look(mat: ShaderMaterial, look: int) -> void:
	if look < 0 or _looks.is_empty():
		mat.set_shader_parameter("use_look", false)
		return
	var entry: Dictionary = _looks[clampi(look, 0, _looks.size() - 1)]
	mat.set_shader_parameter("use_look", true)
	for part: String in ["hair", "cloth"]:
		var pairs: Array = entry.get(part, [])
		for i in mini(2, pairs.size()):
			var pair: Dictionary = pairs[i]
			mat.set_shader_parameter("%s_from_%d" % [part, i], _rgb(pair.get("from", [0, 0, 0])))
			mat.set_shader_parameter("%s_to_%d" % [part, i], _rgb(pair.get("to", [0, 0, 0])))


static func _rgb(c: Array) -> Vector3:
	return Vector3(float(c[0]) / 255.0, float(c[1]) / 255.0, float(c[2]) / 255.0)
