extends RefCounted
class_name BandCheck
## The band-entry refusal from the program's perspective (C6, constants.rs), used by
## the stake screen so a player is told why `enter_party` or `join_party` would refuse
## before a transaction is built. The program reads only `rated` on each essence slot:
## grade 1 is the strongest, grade 9 the weakest, and a band's cap is the weakest grade
## it allows in; a slot rated below `BAND_BEST_GRADE[band]` is therefore stronger than
## the band permits, which is what `EssenceAboveBand` refuses.

const BAND_ENTRY_LEVEL: Array[int] = [0, 2, 4, 6, 7, 9]   # 1-indexed by band
const BAND_LEVEL_CAP:   Array[int] = [0, 3, 5, 6, 8, 10]
const BAND_BEST_GRADE:  Array[int] = [0, 7, 5, 4, 3, 1]


## "" when the member could enter the pool; a one-line refusal otherwise. Mirrors
## `enter_party` / `join_party` in programs/noonfall, in the same order the program
## checks (owner, state, level band, essence grade). The character view is the C5
## one (state as a string, level as an int, essences as an array of {rated, ...}).
static func refusal(character: Dictionary, pool: Dictionary) -> String:
	if character.is_empty():
		return "Roll a character first."
	var state_name: String = String(character.get("state", ""))
	if state_name == "dead":
		return "This character has fallen; its pass cannot be staked."
	if state_name == "descent":
		return "This character is in a descent; wait for the record."
	if state_name == "rolled" or state_name == "dealt":
		return "This character has not chosen a class."
	if state_name != "alive":
		return "This character is not alive."
	var band: int = int(pool.get("band", 0))
	if band < 1 or band >= BAND_ENTRY_LEVEL.size():
		return "The pool reports a band the program does not know."
	var pool_state: String = String(pool.get("state", ""))
	if pool_state != "open":
		return "Entries for this pool have closed."
	var level: int = int(character.get("level", 1))
	var entry_level: int = int(pool.get("entryLevel", BAND_ENTRY_LEVEL[band]))
	var level_cap: int = int(pool.get("levelCap", BAND_LEVEL_CAP[band]))
	if level < entry_level:
		return "Below the band: level %d < %d (clear the Lantern Caves first)." % [level, entry_level]
	if level > level_cap:
		return "Above the band: level %d > %d." % [level, level_cap]
	var best_grade: int = int(pool.get("bestGrade", BAND_BEST_GRADE[band]))
	var essences: Variant = character.get("essences")
	if typeof(essences) == TYPE_ARRAY:
		for e_v in essences as Array:
			if typeof(e_v) != TYPE_DICTIONARY:
				continue
			var rated: int = int((e_v as Dictionary).get("rated", 0))
			if rated <= 0:
				continue  # empty slot
			if rated < best_grade:
				return "Essence rated %d is stronger than this band allows (cap %d)." % [rated, best_grade]
	return ""


## The band's human label for the three screens.
static func band_name(band: int) -> String:
	match band:
		1: return "Band I · Lantern Caves"
		2: return "Band II · Rimehollow"
		3: return "Band III"
		4: return "Band IV"
		5: return "Band V"
		_: return "Band %d" % band
