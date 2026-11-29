class_name SheetDriver
extends LocalDriver
## Offline play with real character sheets (C9) instead of Baseline ids: the player's own
## character in its slot and Baseline pilots beside it. Only the party is built differently;
## stepping is LocalDriver's. (Net lane: LocalDriver could take sheets itself, then this goes.)

## Soak runs and screenshots only (main.gd --tour): every slot is played by the tour pilot, so the
## whole party walks to the chests, the rift's mouth and the portal's ring together.
var tour: bool = false
## Previews only (main.gd --lord): the C13 stamps of the run's first tick, a lord's waking.
var first_stamps: PackedByteArray = PackedByteArray()
## main.gd --record <path>: the run is kept as a C3 log (<path>.nfl) with its config and the
## preview's set-up beside it (<path>.json), for ReplayDriver to play on screen again.
var record_path: String = ""
## What the recording's sidecar keeps besides the config (the lord preview, the blood preview).
var record_extra: Dictionary = {}
## T-190: the bot slots are played by Companion (they follow the player, assist, guard, heal and
## step out of telegraphs) instead of the reference pilot's Pilot.record. main.gd --pilot-bots
## keeps the old pilots, for comparisons.
var companions: bool = not OS.get_cmdline_user_args().has("--pilot-bots")
var _config: Dictionary = {}
var _log: Nfl = null


## An offline Bell descent of Floor 1 (C1 as amended for M2): the Bell config a relay would send,
## made here from one seed, for practice and previews. Bell 0, no rift on cooldown, Tethered.
static func bell_config(seed: PackedByteArray, party: Array, bell_offset: int, floor_number: int = 1) -> Dictionary:
	var party_seed := PackedByteArray()
	for b in seed:
		party_seed.append((b * 7 + 3) & 0xFF)
	var close := int(Content.floor_by_number(floor_number).get("close_tick", 21600))
	# C12 M3: one seed for each floor below whose portal is open (offline: derived from the seed).
	var next_seeds: Array = []
	for n: int in Sim.floors_below(floor_number):
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(seed + ("floor:%d" % n).to_utf8_buffer())
		next_seeds.append(h.finish())
	return {"seed": seed, "party_seed": party_seed, "floor": floor_number, "bell": 0, "next_seeds": next_seeds,
		"bell_offset": clampi(bell_offset, 0, close - 1), "tether": true, "rift_cooldown": 0, "party": party}


## Starts an offline Bell descent with these sheets (see bell_config).
func start_bell(sheets: Array, bell_offset: int, slot: int = 0, seed: PackedByteArray = PackedByteArray(), floor_number: int = 1) -> bool:
	if seed.size() != 32:
		seed = Crypto.new().generate_random_bytes(32)
	var party: Array = []
	for i in sheets.size():
		party.append({"slot": i, "sheet": sheets[i]})
	local_slot = slot
	_over_sent = false
	_config = bell_config(seed, party, bell_offset, floor_number)
	sim = Sim.create(_config)
	if sim == null:
		failed.emit("the Bell descent was refused by the simulation")
		return false
	_begin_log()
	started.emit(sim)
	return true


func start_sheets(sheets: Array, slot: int = 0, rift: int = 0, seed: PackedByteArray = PackedByteArray()) -> bool:
	if seed.size() != 32:
		seed = Crypto.new().generate_random_bytes(32)
	var party: Array = []
	for i in sheets.size():
		party.append({"slot": i, "sheet": sheets[i]})
	local_slot = slot
	_over_sent = false
	_config = {"seed": seed, "rift": rift, "party": party}
	sim = Sim.create(_config)
	if sim == null:
		failed.emit("the character sheet was refused by the simulation")
		return false
	_begin_log()
	started.emit(sim)
	return true


func _physics_process(delta: float) -> void:
	if first_stamps.is_empty() and record_path.is_empty() and not tour and not companions:
		super(delta)
		return
	if sim == null or _over_sent:
		return
	var row := PackedByteArray()
	for d in sim.delvers:
		if tour:
			row.append_array(TourPilot.decide(sim, d.slot))
		elif d.slot == local_slot and not autopilot:
			row.append_array(_record)
		elif d.slot == local_slot or (bots and not companions):
			row.append_array(Pilot.record(sim, d.slot))
		elif bots:
			row.append_array(Companion.decide(sim, d.slot, local_slot))
		else:
			row.append_array(SimInput.neutral())
	var stamps := first_stamps if sim.tick == 0 else PackedByteArray()
	first_stamps = PackedByteArray()
	if _log != null:
		if not stamps.is_empty():
			_log.add_stamp(stamps)
		_log.add_row(row)
	sim.step(row, stamps)
	ticked.emit(sim)
	if sim.is_over():
		_over_sent = true
		_save_log()
		ended.emit(sim.result())


## The recording's C3 header from the run's config (main.gd --record).
func _begin_log() -> void:
	if record_path.is_empty():
		_log = null
		return
	_log = Nfl.new()
	_log.version = 2
	_log.sim_version = Sim.SIM_VERSION
	_log.players = sim.delvers.size()
	_log.seed = _config["seed"]
	if _config.has("floor"):
		_log.rift = int(_config["floor"])
		_log.flags = Nfl.FLAG_BELL | (Nfl.FLAG_TETHERED if bool(_config.get("tether", false)) else 0)
		_log.bell = int(_config.get("bell", 0))
		_log.bell_offset = int(_config.get("bell_offset", 0))
		_log.party_seed = _config["party_seed"]
		_log.rift_cooldown = int(_config.get("rift_cooldown", 0))
	else:
		_log.rift = int(_config.get("rift", 0))
	for h in sim.sheet_hashes():
		_log.sheet_hashes.append(h)


## Writes <path>.nfl and <path>.json once the run is over, or when the window closes first.
func _save_log() -> void:
	if _log == null or record_path.is_empty():
		return
	var f := FileAccess.open(record_path + ".nfl", FileAccess.WRITE)
	if f != null:
		f.store_buffer(_log.to_bytes())
		f.close()
	var side := {"config": ReplayDriver.config_to_json(_config), "extra": record_extra, "ticks": _log.ticks(), "simVersion": Sim.SIM_VERSION}
	var j := FileAccess.open(record_path + ".json", FileAccess.WRITE)
	if j != null:
		j.store_string(JSON.stringify(side, "  "))
		j.close()
	print("recorded %d ticks to %s.nfl" % [_log.ticks(), record_path])


func _exit_tree() -> void:
	if not _over_sent:
		_save_log()
