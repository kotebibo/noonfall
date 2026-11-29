class_name ReplayDriver
extends RunDriver
## Plays a recorded run on screen (main.gd `--screen run --replay <path>`, T-135, T-136): the C3
## log <path>.nfl, row by row with its written stamps, on the config kept beside it in <path>.json
## (SheetDriver --record). An offline preview's set-up (a lord's stand-in, the blood shown) is put
## back first, so the replay is the same run tick for tick. The world view, the HUD and the
## after-run screens see an ordinary driver; nothing is sent anywhere.

var log: Nfl = null
var _t: int = 0
var _over_sent: bool = false


## Reads the recording; "" when it can be played, else why not.
func open(path: String) -> String:
	if not FileAccess.file_exists(path + ".nfl") or not FileAccess.file_exists(path + ".json"):
		return "no recording at %s(.nfl, .json)" % path
	log = Nfl.from_bytes(FileAccess.get_file_as_bytes(path + ".nfl"))
	if not log.error.is_empty():
		return log.error
	if log.sim_version != Sim.SIM_VERSION:
		return "recorded with sim version %d, this build runs %d" % [log.sim_version, Sim.SIM_VERSION]
	var side: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	if not side is Dictionary:
		return "cannot read %s.json" % path
	var config := config_from_json((side as Dictionary).get("config", {}))
	var extra: Dictionary = (side as Dictionary).get("extra", {})
	BloodLayer.preview.clear()
	for k: String in (extra.get("blood", {}) as Dictionary):
		BloodLayer.preview[int(k)] = (extra["blood"] as Dictionary)[k]
	var lord := String(extra.get("lord", ""))
	if not lord.is_empty():
		LordPreview.install(lord, null)
	sim = Sim.create(config)
	if sim == null:
		return "the simulation refused the recorded config"
	if not lord.is_empty():
		LordPreview.install(lord, sim, int(extra.get("lord_east", 150)))
	var hashes := sim.sheet_hashes()
	for k in mini(hashes.size(), log.sheet_hashes.size()):
		if hashes[k] != log.sheet_hashes[k]:
			return "sheet hash mismatch in slot %d" % k
	_t = 0
	_over_sent = false
	return ""


func begin() -> void:
	started.emit(sim)


func _physics_process(_delta: float) -> void:
	if sim == null or _over_sent or log == null:
		return
	if _t >= log.ticks() or sim.is_over():
		_over_sent = true
		ended.emit(sim.result())
		return
	sim.step(log.row(_t), log.stamps_at(_t))
	_t += 1
	ticked.emit(sim)
	if sim.is_over():
		_over_sent = true
		ended.emit(sim.result())


## A config with its byte arrays as hex, for JSON.
static func config_to_json(config: Dictionary) -> Dictionary:
	var out := {}
	for k: String in config:
		var v: Variant = config[k]
		if v is PackedByteArray:
			out[k] = {"hex": (v as PackedByteArray).hex_encode()}
		elif k == "next_seeds" and v is Array:
			var list: Array = []
			for b: Variant in v:
				list.append((b as PackedByteArray).hex_encode())
			out[k] = {"hexes": list}
		else:
			out[k] = v
	return out


## The config again, JSON's floats back to whole numbers where the sim wants them.
static func config_from_json(j: Dictionary) -> Dictionary:
	var out := {}
	for k: String in j:
		var v: Variant = j[k]
		if v is Dictionary and (v as Dictionary).has("hex"):
			out[k] = String((v as Dictionary)["hex"]).hex_decode()
		elif v is Dictionary and (v as Dictionary).has("hexes"):
			var list: Array = []
			for h: Variant in (v as Dictionary)["hexes"]:
				list.append(String(h).hex_decode())
			out[k] = list
		else:
			out[k] = _ints(v)
	return out


static func _ints(v: Variant) -> Variant:
	if v is float and float(v) == floorf(float(v)):
		return int(v)
	if v is Array:
		var a: Array = []
		for x: Variant in v:
			a.append(_ints(x))
		return a
	if v is Dictionary:
		var d := {}
		for k: Variant in v:
			d[k] = _ints((v as Dictionary)[k])
		return d
	return v
