class_name LocalDriver
extends RunDriver
## Runs a Sim on this machine with no server: the local player in one slot and scripted
## pilots in the others. For offline play, for building scenes without a relay, and for
## showing a full party on one screen. Steps once per physics frame (30 per second).

var bots: bool = true
## When true the local slot is played by a pilot too (smoke tests, attract mode).
var autopilot: bool = false
var _over_sent: bool = false


## Offline practice uses a baseline for each selected class.
func start(classes: Array[String], slot: int = 0, rift: int = 0, seed: PackedByteArray = PackedByteArray()) -> void:
	if seed.size() != 32:
		seed = Crypto.new().generate_random_bytes(32)
	var party: Array = []
	for i in classes.size():
		party.append({"slot": i, "sheet": Content.baseline(classes[i].trim_suffix("_b1") + "_b1")})
	local_slot = slot
	_over_sent = false
	sim = Sim.create({"seed": seed, "rift": rift, "party": party})
	started.emit(sim)


func _physics_process(_delta: float) -> void:
	if sim == null or _over_sent:
		return
	var row := PackedByteArray()
	for d in sim.delvers:
		if d.slot == local_slot and not autopilot:
			row.append_array(_record)
		elif bots:
			row.append_array(Pilot.record(sim, d.slot))
		else:
			row.append_array(SimInput.neutral())
	sim.step(row)
	ticked.emit(sim)
	if sim.is_over():
		_over_sent = true
		ended.emit(sim.result())
