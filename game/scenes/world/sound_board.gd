class_name SoundBoard
extends Node2D
## Plays the run's sounds (assets/audio/AUDIO_NOTES.md): a pool of positional voices for the
## fight, a few flat voices for cues and character moments, and one player each for music and
## ambience. The world view calls it from Sim.events only. Buses are made here if the project
## has none, with the notes' suggested mix: SFX 0 dB, Cues 0 dB (never ducked), Ambience -6 dB,
## Music -4 dB.

const VOICES := 14
const FLAT_VOICES := 4
const BUSES: Dictionary = {"SFX": 0.0, "Cues": 0.0, "Music": -4.0, "Ambience": -6.0}
const SAME_SOUND_GAP_MS := 45     # the same sound twice within this is one sound
const FADE_SECONDS := 1.5

const MANIFEST := "res://assets/audio/manifest.json"

static var muted: bool = false
static var _names: Array[String] = []

## Set by the world view while it replays ticks faster than real time (a rejoin catching up):
## one-shot sounds are skipped, loops (music, ambience) carry on.
var hush: bool = false

var _voices: Array[AudioStreamPlayer2D] = []
var _flat: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer = null
var _ambience: AudioStreamPlayer = null
var _streams: Dictionary = {}     # sound -> AudioStream (or null when missing)
var _last: Dictionary = {}        # sound -> msec it last started
var _later: Array[Dictionary] = []
var _next_voice: int = 0
var _last_footstep: int = -1
var _pending: Dictionary = {}     # loops asked for before the board was in the tree
var _waiting: Dictionary = {}     # player -> the streamed loop it waits for


## Players are made here, so a run can ask for music before the view enters the tree.
func _init() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer2D.new()
		p.bus = "SFX"
		p.max_distance = 4000.0
		p.attenuation = 0.5
		add_child(p)
		_voices.append(p)
	for i in FLAT_VOICES:
		var f := AudioStreamPlayer.new()
		f.bus = "Cues"
		add_child(f)
		_flat.append(f)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = "Ambience"
	add_child(_ambience)


func _ready() -> void:
	ensure_buses()
	for player: AudioStreamPlayer in _pending:
		_loop(player, String(_pending[player]))
	_pending.clear()


## Everything stops when the run's view goes, so no stream outlives it.
func _exit_tree() -> void:
	for p in _voices:
		p.stop()
	for f in _flat:
		f.stop()
	_music.stop()
	_ambience.stop()
	_music.stream = null
	_ambience.stream = null
	_streams.clear()
	_waiting.clear()


static func ensure_buses() -> void:
	for bus: String in BUSES:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, "Master")
		AudioServer.set_bus_volume_db(index, float(BUSES[bus]))


## Every sound's name (the audio manifest's file names without folder or extension).
static func names() -> Array[String]:
	if _names.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if parsed is Dictionary:
			for path: String in parsed:
				_names.append(path.get_file().get_basename())
	return _names


## A creature's voice for one of its moves: "<prefix>_<move>", or the one sound of that creature
## whose name ends in the move ("hoarfang_winter_howl" for the howl).
static func voice(prefix: String, move: String) -> String:
	var exact := "%s_%s" % [prefix, move]
	var all := names()
	if all.has(exact):
		return exact
	for n in all:
		if n.begins_with(prefix + "_") and n.ends_with("_" + move):
			return n
	return exact


func stream(sound: String) -> AudioStream:
	if _streams.has(sound):
		return _streams[sound]
	# Whether a sound loops is its import setting (the audio manifest's "loop": loops/ and
	# music/ do, sfx/ never); the full-game creature voices are sfx/*.ogg. On the web a
	# creature's voice may be in a pack still on its way (asked for, and tried again next time),
	# and music and ambience stream from the server (fetched, then played: _fetch()).
	for path: String in ["res://assets/audio/sfx/%s.wav", "res://assets/audio/sfx/%s.ogg",
			"res://assets/audio/loops/%s.ogg", "res://assets/audio/music/%s.ogg"]:
		var p := path % sound
		if ResourceLoader.exists(p):
			var s := load(p) as AudioStream
			_streams[sound] = s
			return s
		if not AssetPacks.pack_of(p).is_empty():
			AssetPacks.want(AssetPacks.pack_of(p))
			return null
		if AssetPacks.streams(p):
			_fetch(sound, p)
			return null
	_streams[sound] = null
	return null


## Fetches a streamed loop; a music or ambience player that asked for it starts when it comes.
func _fetch(sound: String, path: String) -> void:
	var loop := bool((_loops().get(path.trim_prefix("res://assets/audio/"), false)))
	AssetPacks.stream(path, loop, func(s: AudioStream) -> void:
		if s == null or not is_instance_valid(self):
			return
		_streams[sound] = s
		for player: AudioStreamPlayer in _waiting.keys():
			if String(_waiting[player]) == sound:
				_waiting.erase(player)
				_loop(player, sound))


static var _loop_flags: Dictionary = {}


## The audio manifest's loop flag of every file (by its path under assets/audio).
static func _loops() -> Dictionary:
	if _loop_flags.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if parsed is Dictionary:
			for path: String in parsed:
				_loop_flags[path] = bool(((parsed as Dictionary)[path] as Dictionary).get("loop", false))
	return _loop_flags


## A sound in the world at `at` (local pixels of the world view).
func play_at(sound: String, at: Vector2, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _ready_stream(sound)
	if s == null or not is_inside_tree():
		return
	var p := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	# Prefer a free voice; otherwise the oldest one is taken.
	for k in _voices.size():
		var cand := _voices[(_next_voice + k) % _voices.size()]
		if not cand.playing:
			p = cand
			break
	p.stream = s
	p.position = at
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


## A flat sound on the Cues bus: telegraph cues and the character moments.
func play_cue(sound: String, volume_db: float = 0.0) -> void:
	var s := _ready_stream(sound)
	if s == null or not is_inside_tree():
		return
	var p := _flat[0]
	for f in _flat:
		if not f.playing:
			p = f
			break
	p.stream = s
	p.volume_db = volume_db
	p.play()


## A cue that waits: level_up follows first_kill instead of stacking on it.
func play_cue_later(sound: String, seconds: float, volume_db: float = 0.0) -> void:
	_later.append({"sound": sound, "at": Time.get_ticks_msec() + int(seconds * 1000.0), "db": volume_db})


## One of three footsteps for a surface, never the same one twice in a row, pitch within 4%.
func footstep(surface: String, at: Vector2, volume_db: float = -10.0) -> void:
	var pick := randi() % 3
	if pick == _last_footstep:
		pick = (pick + 1) % 3
	_last_footstep = pick
	play_at("footstep_%s_%d" % [surface, pick + 1], at, volume_db, randf_range(0.96, 1.04))


func music(sound: String) -> void:
	_loop(_music, sound)


func ambience(sound: String) -> void:
	_loop(_ambience, sound)


func stop_music() -> void:
	_waiting.erase(_music)
	_fade_out(_music)


func stop_all() -> void:
	_waiting.clear()
	_fade_out(_music)
	_fade_out(_ambience)


func _loop(player: AudioStreamPlayer, sound: String) -> void:
	if not is_inside_tree():
		_pending[player] = sound
		return
	var s := stream(sound)
	if s == null:
		if not _streams.has(sound):
			_waiting[player] = sound      # streaming: it starts when it comes
		return
	if muted:
		return
	_waiting.erase(player)
	if player.stream == s and player.playing:
		return
	player.stream = s
	player.volume_db = -40.0
	player.play()
	var tween := create_tween()
	tween.tween_property(player, "volume_db", 0.0, FADE_SECONDS)


func _fade_out(player: AudioStreamPlayer) -> void:
	if player == null or not player.playing:
		return
	var tween := create_tween()
	tween.tween_property(player, "volume_db", -40.0, FADE_SECONDS)
	tween.tween_callback(player.stop)


func _ready_stream(sound: String) -> AudioStream:
	if muted or hush:
		return null
	var now := Time.get_ticks_msec()
	if now - int(_last.get(sound, -100000)) < SAME_SOUND_GAP_MS:
		return null
	_last[sound] = now
	return stream(sound)


func _process(_delta: float) -> void:
	if _later.is_empty():
		return
	var now := Time.get_ticks_msec()
	var keep: Array[Dictionary] = []
	for item in _later:
		if now >= int(item["at"]):
			play_cue(String(item["sound"]), float(item["db"]))
		else:
			keep.append(item)
	_later = keep
