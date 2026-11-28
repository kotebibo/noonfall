class_name SoundBoard
extends Node2D
## A run's sounds in the world (assets/audio/AUDIO_NOTES.md, chosen through Cues from
## assets/audio/cues.json): a pool of positional voices for the fight (effects on the SFX bus,
## creature voices on the Voices bus), a few flat voices for telegraph cues and character moments
## on the Cues bus, which is never ducked. Music, ambience, the fight themes and stingers belong
## to the Sound autoload (autoload/sound.gd), which outlives the run's view; the music calls here
## hand over to it. The world view calls this from Sim.events only.

const VOICES := 14
const FLAT_VOICES := 4
const SAME_SOUND_GAP_MS := 45     # the same sound twice within this is one sound

const MANIFEST := "res://assets/audio/manifest.json"

static var muted: bool = false
static var _names: Array[String] = []

## Set by the world view while it replays ticks faster than real time (a rejoin catching up):
## one-shot sounds are skipped, loops (music, ambience) carry on.
var hush: bool = false

var _voices: Array[AudioStreamPlayer2D] = []
var _flat: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}     # sound -> AudioStream (or null when missing)
var _last: Dictionary = {}        # sound -> msec it last started
var _later: Array[Dictionary] = []
var _next_voice: int = 0
var _last_footstep: int = -1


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


func _ready() -> void:
	ensure_buses()


## Everything stops when the run's view goes, so no stream outlives it.
func _exit_tree() -> void:
	for p in _voices:
		p.stop()
		p.stream = null
	for f in _flat:
		f.stop()
		f.stream = null
	_streams.clear()


static func ensure_buses() -> void:
	SoundDirector.ensure_buses()


## Every sound's name (the audio manifest's file names without folder or extension).
static func names() -> Array[String]:
	if _names.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if parsed is Dictionary:
			for path: String in parsed:
				_names.append(path.get_file().get_basename())
	return _names


## A boss's sound for a move from cues.json, or the one sound of that boss whose name ends in the
## move ("hoarfang_winter_howl" for the howl).
static func voice(prefix: String, move: String) -> String:
	var cued := Cues.boss_sound(prefix, move)
	if not cued.is_empty():
		return cued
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
	# creature's voice may be in a pack still on its way (asked for, and tried again next time).
	for path: String in ["res://assets/audio/sfx/%s.wav", "res://assets/audio/sfx/%s.ogg"]:
		var p := path % sound
		if ResourceLoader.exists(p):
			var s := load(p) as AudioStream
			_streams[sound] = s
			return s
		if not AssetPacks.pack_of(p).is_empty():
			AssetPacks.want(AssetPacks.pack_of(p))
			return null
	_streams[sound] = null
	return null


## Any sound by name from wherever it lives in res:// (sfx, loops or music), or null: for checks
## and tools; a run plays loops through the Sound autoload, which also streams them on the web.
static func load_sound(sound: String) -> AudioStream:
	for path: String in ["res://assets/audio/sfx/%s.wav", "res://assets/audio/sfx/%s.ogg",
			"res://assets/audio/loops/%s.ogg", "res://assets/audio/music/%s.ogg"]:
		if ResourceLoader.exists(path % sound):
			return load(path % sound) as AudioStream
	return null


## Asks for the sounds a run will need (its monsters' voices): on the web the pack that holds them
## starts on its way at once, not at the first growl.
func prefetch(sounds: Array) -> void:
	for sound: String in sounds:
		var p := "res://assets/audio/sfx/%s.ogg" % sound
		if not ResourceLoader.exists(p) and not AssetPacks.pack_of(p).is_empty():
			AssetPacks.want(AssetPacks.pack_of(p))


## A sound in the world at `at` (local pixels of the world view).
func play_at(sound: String, at: Vector2, volume_db: float = 0.0, pitch: float = 1.0, bus: String = "SFX") -> void:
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
	p.bus = bus
	p.position = at
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


## A creature's voice for a move (alert, attack, hurt, death) from cues.json: its set at its
## pitch, +-3% for this one creature; a boss's move by its sound. Returns false when it has none.
func voice_at(kind: String, move: String, at: Vector2, instance: int, volume_db: float = 0.0, family: String = "") -> bool:
	var v := Cues.voice(kind, move, family, instance)
	var sound := String(v.get("sound", ""))
	if sound.is_empty() or stream(sound) == null:
		return false
	play_at(sound, at, volume_db, float(v.get("pitch", 1.0)), "Voices")
	return true


## A flat sound on the Cues bus: telegraph cues and the character moments. A telegraph cue
## (`duck`) lowers the score, ambience, effects and voices under it.
func play_cue(sound: String, volume_db: float = 0.0, duck: bool = false) -> void:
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
	if duck:
		var d := SoundDirector.find()
		if d != null:
			var cfg := Cues.section("duck")
			d.duck(float(cfg.get("cue_db", -5.0)), minf(s.get_length(), float(cfg.get("cue_seconds", 0.7))))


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


## The place's music and ambience go through the Sound autoload, which outlives this view.
func place(where: Dictionary) -> void:
	var d := SoundDirector.find()
	if d != null:
		d.place(String(where.get("music", "")), String(where.get("ambience", "")))


func music(sound: String) -> void:
	var d := SoundDirector.find()
	if d != null:
		d.place(sound, d.place_ambience())


func ambience(sound: String) -> void:
	var d := SoundDirector.find()
	if d != null:
		d.place(d.place_music(), sound)


func stop_music() -> void:
	var d := SoundDirector.find()
	if d != null:
		d.stop_music()


func stop_all() -> void:
	var d := SoundDirector.find()
	if d != null:
		d.stop_all()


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
