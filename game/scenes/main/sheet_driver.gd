class_name SheetDriver
extends LocalDriver
## Offline play with real character sheets (C9) instead of Baseline ids: the player's own
## character in its slot and Baseline pilots beside it. Only the party is built differently;
## stepping is LocalDriver's. (Net lane: LocalDriver could take sheets itself, then this goes.)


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
