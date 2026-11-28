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
	sim = Sim.create(bell_config(seed, party, bell_offset, floor_number))
	if sim == null:
		failed.emit("the Bell descent was refused by the simulation")
		return false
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
	sim = Sim.create({"seed": seed, "rift": rift, "party": party})
	if sim == null:
		failed.emit("the character sheet was refused by the simulation")
		return false
	started.emit(sim)
	return true


func _physics_process(delta: float) -> void:
	if not first_stamps.is_empty() and sim != null and sim.tick == 0 and not _over_sent:
		var first := PackedByteArray()
		for d in sim.delvers:
			if tour:
				first.append_array(TourPilot.decide(sim, d.slot))
			elif d.slot == local_slot and not autopilot:
				first.append_array(_record)
			elif bots:
				first.append_array(Pilot.record(sim, d.slot))
			else:
				first.append_array(SimInput.neutral())
		sim.step(first, first_stamps)
		first_stamps = PackedByteArray()
		ticked.emit(sim)
		return
	if not tour:
		super(delta)
		return
	if sim == null or _over_sent:
		return
	var row := PackedByteArray()
	for d in sim.delvers:
		row.append_array(TourPilot.decide(sim, d.slot))
	sim.step(row)
	ticked.emit(sim)
	if sim.is_over():
		_over_sent = true
		ended.emit(sim.result())
