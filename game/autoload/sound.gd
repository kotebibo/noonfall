class_name SoundDirector
extends Node
## The autoload "Sound": everything heard outside a run's positional voices (scenes/world/
## sound_board.gd), so it carries across screens.
##  - The mixer: buses Music (with Score under it, the music that ducks), Ambience, SFX, Voices,
##    Cues (telegraph cues and character moments, never ducked) and UI, at the start mix of
##    cues.json; the player's five volumes (master, music, effects, voices, interface), mute,
##    screen shake and the floors' Darkness (T-142: the mood only, never the rule's dark), kept in
##    user://settings.cfg.
##  - Music and ambience by place, crossfaded; the fight themes with both intensities started
##    together and crossfaded by playhead over one bar; stingers with the score ducked under them.
##  - The interface: every button clicks (back buttons sound back) and hovers; the screens'
##    moments by name (cues.json "moments").
## On the web, music and ambience stream from the server (AssetPacks.stream) and start when they
## arrive; a fight's second intensity that arrives late joins at the first one's playhead.

signal settings_changed()

const SETTINGS := "user://settings.cfg"
const FADE := 1.5
const SILENT_DB := -60.0
const HOVER_GAP_MS := 70
## Volume groups and the buses each one sets.
const GROUPS: Dictionary = {
	"master": ["Master"], "music": ["Music"], "effects": ["SFX", "Ambience", "Cues"],
	"voices": ["Voices"], "interface": ["UI"],
}
const GROUP_NAMES: Dictionary = {
	"master": "Master", "music": "Music", "effects": "Effects", "voices": "Voices", "interface": "Interface",
}
## Bus -> the bus it sends to (Score is the music that ducks under stingers and cues).
const SENDS: Dictionary = {"Music": "Master", "Score": "Music", "Ambience": "Master", "SFX": "Master",
		"Voices": "Master", "Cues": "Master", "UI": "Master"}
const BACK_WORDS: Array[String] = ["back", "go back", "cancel", "close", "leave", "not now", "exit"]

## Where the settings are kept (a check points it elsewhere).
var settings_path: String = SETTINGS
var volumes: Dictionary = {"master": 1.0, "music": 1.0, "effects": 1.0, "voices": 1.0, "interface": 1.0}
var muted: bool = false
var shake: bool = true
## The Darkness setting (T-142): 1 the floors' own mood, down to 0 for no mood at all.
var darkness: float = 1.0

var _score: Array[AudioStreamPlayer] = []      # place music, crossfaded between the two
var _score_on: int = 0
var _amb: Array[AudioStreamPlayer] = []
var _amb_on: int = 0
var _fight: Array[AudioStreamPlayer] = []      # intensity 1 and 2, in step
var _fight_theme: Dictionary = {}
var _intensity: int = 0                        # 0: no fight
var _stinger: AudioStreamPlayer = null
var _ui: Array[AudioStreamPlayer] = []
var _place_music: String = ""
var _place_ambience: String = ""
var _streams: Dictionary = {}                  # sound -> AudioStream, or null when it is nowhere
var _waiting: Dictionary = {}                  # sound -> Array of Callables for a stream on its way
var _duck_tweens: Dictionary = {}
var _last_hover: int = 0
var _tweens: Dictionary = {}                   # player -> its volume tween
var _trace: bool = false                       # --sound-log: print what the music does


## The autoload, or null where there is none (a headless check run with -s).
static func find() -> SoundDirector:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("Sound") as SoundDirector


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_trace = OS.get_cmdline_user_args().has("--sound-log")
	ensure_buses()
	load_settings()
	for i in 2:
		_score.append(_player("Score"))
		_amb.append(_player("Ambience"))
		_fight.append(_player("Score"))
	_stinger = _player("Music")
	for i in 3:
		_ui.append(_player("UI"))
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	silence()


## Stops every player at once and lets go of every stream (the game quitting: the audio server
## drops a stopped playback on its next mix, so quit a frame later).
func silence() -> void:
	for t: Tween in _tweens.values():
		t.kill()
	_tweens.clear()
	for p: AudioStreamPlayer in _score + _amb + _fight + _ui + [_stinger]:
		if p != null:
			p.stop()
			p.stream = null
			p.remove_meta("sound")
	_intensity = 0
	_fight_theme = {}
	_streams.clear()
	_waiting.clear()


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = SILENT_DB
	add_child(p)
	return p


# ---------------------------------------------------------------- the mixer

## Makes the buses the game plays on, once, at cues.json's start mix, with a gain stage on each
## bus that ducks (index 0, an Amplify the ducking moves, so the player's volume is never touched).
static func ensure_buses() -> void:
	var start: Dictionary = Cues.section("buses")
	for bus: String in ["Music", "Score", "Ambience", "SFX", "Voices", "Cues", "UI"]:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, String(SENDS[bus]))
		AudioServer.set_bus_volume_db(index, float(start.get(bus, 0.0)))
		if bus in (Cues.section("duck").get("buses", []) as Array) or bus == "Score":
			AudioServer.add_bus_effect(index, AudioEffectAmplify.new(), 0)


static func base_db(bus: String) -> float:
	return float(Cues.section("buses").get(bus, 0.0))


func set_volume(group: String, value: float) -> void:
	volumes[group] = clampf(value, 0.0, 1.0)
	_apply()
	save_settings()
	settings_changed.emit()


func set_muted(on: bool) -> void:
	muted = on
	_apply()
	save_settings()
	settings_changed.emit()


func set_shake(on: bool) -> void:
	shake = on
	WorldView.shake_enabled = on
	save_settings()
	settings_changed.emit()


## The floors' Darkness, an accessibility setting: it lightens the mood's dark only (DarkLayer).
func set_darkness(value: float) -> void:
	darkness = clampf(value, 0.0, 1.0)
	DarkLayer.darkness_setting = darkness
	save_settings()
	settings_changed.emit()


func _apply() -> void:
	for group: String in GROUPS:
		var v := float(volumes.get(group, 1.0))
		for bus: String in GROUPS[group]:
			var index := AudioServer.get_bus_index(bus)
			if index < 0:
				continue
			AudioServer.set_bus_volume_db(index, base_db(bus) + (linear_to_db(v) if v > 0.001 else -80.0))
			AudioServer.set_bus_mute(index, v <= 0.001)
	AudioServer.set_bus_mute(0, muted)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		for group: String in GROUPS:
			volumes[group] = clampf(float(cfg.get_value("audio", group, 1.0)), 0.0, 1.0)
		muted = bool(cfg.get_value("audio", "muted", false))
		shake = bool(cfg.get_value("view", "shake", true))
		darkness = clampf(float(cfg.get_value("view", "darkness", 1.0)), 0.0, 1.0)
	WorldView.shake_enabled = shake
	DarkLayer.darkness_setting = darkness
	_apply()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	for group: String in GROUPS:
		cfg.set_value("audio", group, snappedf(float(volumes[group]), 0.01))
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("view", "shake", shake)
	cfg.set_value("view", "darkness", snappedf(darkness, 0.01))
	cfg.save(settings_path)


## Ducks the score, ambience, effects and voices for a while (a telegraph cue, a stinger); the
## Cues and UI buses are never ducked.
func duck(db: float, seconds: float, buses: Array = []) -> void:
	if buses.is_empty():
		buses = Cues.section("duck").get("buses", ["Score", "Ambience", "SFX", "Voices"])
	for bus: String in buses + ["Score"]:
		var index := AudioServer.get_bus_index(bus)
		if index < 0 or AudioServer.get_bus_effect_count(index) == 0:
			continue
		var amp := AudioServer.get_bus_effect(index, 0) as AudioEffectAmplify
		if amp == null:
			continue
		if _duck_tweens.has(bus):
			(_duck_tweens[bus] as Tween).kill()
		amp.volume_db = minf(amp.volume_db, db)
		var t := create_tween()
		t.tween_interval(maxf(0.0, seconds - 0.25))
		t.tween_property(amp, "volume_db", 0.0, 0.25)
		_duck_tweens[bus] = t


# ---------------------------------------------------------------- streams

## A sound's stream: loaded from res:// (or a fetched pack), or fetched from the server for a
## streamed loop; `done` is called with it, at once when it is here, or when it arrives.
func with_stream(sound: String, done: Callable) -> void:
	if sound.is_empty():
		return
	if _streams.has(sound):
		if _streams[sound] != null:
			done.call(_streams[sound])
		return
	for path: String in ["res://assets/audio/music/%s.ogg", "res://assets/audio/loops/%s.ogg",
			"res://assets/audio/sfx/%s.ogg", "res://assets/audio/sfx/%s.wav"]:
		var p := path % sound
		if ResourceLoader.exists(p):
			var s := load(p) as AudioStream
			_streams[sound] = s
			done.call(s)
			return
		if AssetPacks.streams(p):
			if _waiting.has(sound):
				(_waiting[sound] as Array).append(done)
				return
			_waiting[sound] = [done]
			AssetPacks.stream(p, not p.contains("/sfx/"), func(s: AudioStream) -> void:
				_streams[sound] = s
				var all: Array = _waiting.get(sound, [])
				_waiting.erase(sound)
				if s != null:
					for cb: Callable in all:
						if cb.is_valid():
							cb.call(s))
			return
		if not AssetPacks.pack_of(p).is_empty():
			AssetPacks.want(AssetPacks.pack_of(p))
			return
	_streams[sound] = null


# ---------------------------------------------------------------- music

## The music and ambience of a place (cues.json "places"); "" stops that layer. A fight under way
## keeps its theme until it ends; the place's music returns after it.
func place(music: String, ambience: String) -> void:
	_log("place music=%s ambience=%s" % [music, ambience])
	_place_music = music
	_place_ambience = ambience
	if _intensity == 0:
		_crossfade(_score, music, true)
	_crossfade(_amb, ambience, false)


## A screen's music (title, character, lobby, city_day, city_eve), with no ambience.
func screen(name: String) -> void:
	end_fight(false)
	place(Cues.screen_music(name), "")


func place_music() -> String:
	return _place_music


func place_ambience() -> String:
	return _place_ambience


func _crossfade(pair: Array[AudioStreamPlayer], sound: String, is_score: bool) -> void:
	var on := _score_on if is_score else _amb_on
	var current := pair[on]
	if not sound.is_empty() and String(current.get_meta("sound", "")) == sound:
		if current.playing:
			_fade(current, 0.0, FADE)     # already playing (or on its way): no restart
		return
	var next := pair[1 - on]
	_fade(current, SILENT_DB, FADE, true)
	if is_score:
		_score_on = 1 - on
	else:
		_amb_on = 1 - on
	if sound.is_empty():
		return
	next.set_meta("sound", sound)
	with_stream(sound, func(s: AudioStream) -> void:
		if String(next.get_meta("sound", "")) != sound:
			return
		next.stream = s
		next.volume_db = SILENT_DB
		next.play()
		_fade(next, 0.0, FADE))


func _fade(p: AudioStreamPlayer, to_db: float, seconds: float, stop_after: bool = false) -> void:
	if _tweens.has(p):
		(_tweens[p] as Tween).kill()
	if stop_after:
		p.remove_meta("sound")
	if not p.playing:
		p.volume_db = to_db
		return
	var t := create_tween()
	t.tween_property(p, "volume_db", to_db, seconds)
	if stop_after:
		t.tween_callback(p.stop)
	_tweens[p] = t


## A fight begins: the theme's intensity-1 track replaces the place's music, and its intensity-2
## track starts with it, silent, so the two stay on one bar grid (AUDIO_NOTES).
func fight(theme: Dictionary) -> void:
	var tracks: Array = theme.get("tracks", [])
	if tracks.is_empty() or (_intensity > 0 and _fight_theme == theme):
		return
	end_fight(false)
	_log("fight %s" % [tracks])
	_fight_theme = theme
	_intensity = 1
	_fade(_score[_score_on], SILENT_DB, FADE, true)
	for i in mini(2, tracks.size()):
		var p := _fight[i]
		var sound := String(tracks[i])
		p.set_meta("sound", sound)
		with_stream(sound, func(s: AudioStream) -> void:
			if String(p.get_meta("sound", "")) != sound or _intensity == 0:
				return
			p.stream = s
			p.volume_db = SILENT_DB
			# A track that arrives late joins at the other's playhead.
			var other := _fight[1 - i]
			var at := other.get_playback_position() if other.playing and other.stream != null else 0.0
			p.play(fmod(at, maxf(0.01, s.get_length())) if s.get_length() > 0.0 else 0.0)
			if i == _intensity - 1:
				_fade(p, 0.0, FADE))


## Intensity 2 of the theme (the last phase, an enrage, the warden under 20%): a crossfade over
## one bar, never a restart.
func intensity(level: int) -> void:
	if _intensity == 0 or level == _intensity:
		return
	var tracks: Array = _fight_theme.get("tracks", [])
	if level > tracks.size():
		return
	_intensity = level
	var bar := 240.0 / float(_fight_theme.get("bpm", 120))
	_log("intensity %d over %.2f s" % [level, bar])
	for i in 2:
		if _fight[i].playing:
			_fade(_fight[i], 0.0 if i == level - 1 else SILENT_DB, bar)


func fight_intensity() -> int:
	return _intensity


## The fight is over: its theme fades; with `resume` the place's music comes back.
func end_fight(resume: bool = true) -> void:
	if _intensity == 0:
		return
	_log("end fight resume=%s" % resume)
	_intensity = 0
	_fight_theme = {}
	for p in _fight:
		_fade(p, SILENT_DB, FADE * 2.0, true)
	if resume:
		_crossfade(_score, _place_music, true)


## Everything that plays fades out (the end of a run).
func stop_all(seconds: float = FADE) -> void:
	_intensity = 0
	_fight_theme = {}
	for p: AudioStreamPlayer in _score + _amb + _fight:
		_fade(p, SILENT_DB, seconds, true)


## Only the music fades (a wipe, the warden's death): the ambience carries on.
func stop_music(seconds: float = FADE) -> void:
	_log("stop music")
	_intensity = 0
	_fight_theme = {}
	for p: AudioStreamPlayer in _score + _fight:
		_fade(p, SILENT_DB, seconds, true)


## A stinger (cues.json "stingers": bell, noonfall, rolled, epitaph, tithe) with the score, the
## ambience and the effects ducked by 6 dB for its length.
func stinger(name: String) -> void:
	var sound := Cues.stinger(name)
	if sound.is_empty():
		return
	_log("stinger %s" % sound)
	with_stream(sound, func(s: AudioStream) -> void:
		_stinger.stream = s
		_stinger.volume_db = 0.0
		_stinger.play()
		duck(float(Cues.section("duck").get("stinger_db", -6.0)), s.get_length()))


## Quits once every stream is let go (tools and previews; main.gd waits the same way).
static func quit_when_silent(tree: SceneTree, code: int = 0) -> void:
	var d := find()
	if d != null:
		d.silence()
	await tree.process_frame
	await tree.create_timer(0.1, true, false, true).timeout
	tree.quit(code)


func _log(what: String) -> void:
	if _trace:
		print("SOUND ", what)


# ---------------------------------------------------------------- the interface

## An interface sound by name (click, hover, confirm, back, error) or any sound by its file name.
func ui(name: String, volume_db: float = 0.0) -> void:
	var sound := Cues.ui(name) if Cues.section("ui").has(name) else name
	with_stream(sound, func(s: AudioStream) -> void:
		var p := _ui[0]
		for u in _ui:
			if not u.playing:
				p = u
				break
		p.stream = s
		p.volume_db = volume_db
		p.play())


## A screen's moment (cues.json "moments": reveal, class_confirm, verified, written, ...).
func moment(name: String, volume_db: float = 0.0) -> void:
	var sound := Cues.moment(name)
	if not sound.is_empty():
		ui(sound, volume_db)


## Every button made anywhere clicks when pressed (a button whose text says back, cancel or
## close sounds back; `ui_sound` metadata names another) and hovers when the pointer enters.
func _on_node_added(node: Node) -> void:
	var b := node as BaseButton
	if b == null or b.has_meta("ui_wired"):
		return
	b.set_meta("ui_wired", true)
	b.pressed.connect(func() -> void:
		var name := String(b.get_meta("ui_sound", ""))
		if name.is_empty():
			var text := (b as Button).text.strip_edges().to_lower() if b is Button else ""
			name = "back" if BACK_WORDS.has(text) else "click"
		ui(name))
	b.mouse_entered.connect(func() -> void:
		if b.disabled:
			return
		var now := Time.get_ticks_msec()
		if now - _last_hover >= HOVER_GAP_MS:
			_last_hover = now
			ui("hover"))
