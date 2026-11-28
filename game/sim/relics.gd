class_name Relics
## Reckoned relics (Reckoned Relics, Relic Catalogue): picks from a rift's list and the rules a band
## sets on what a character wears. Each relic's own rule lives where it acts (sim.gd, delver.gd).

## The entry a pick selects from a rift's `relics` list (Reckoned Relics rules 9 and 10, C13 M3):
## `pick` modulo the list's total weight, by running weight in list order; a capped entry (bit i
## of `mask`) passes the pick to the next uncapped one in list order, wrapping to the start, and
## when every entry is capped the list's first four-digit entry. A pick below 0 (a warden_roll
## with no relic_pick) gives the list's first entry. "" for an empty list.
static func pick(list: Array, pick_value: int, mask: int) -> String:
	if list.is_empty():
		return ""
	if pick_value < 0:
		return String(list[0]["relic"])
	var total := 0
	for e: Dictionary in list:
		total += maxi(0, int(e.get("weight", 0)))
	var at := 0
	if total > 0:
		var r := pick_value % total
		var running := 0
		for i in list.size():
			running += maxi(0, int(list[i].get("weight", 0)))
			if r < running:
				at = i
				break
	for k in list.size():
		var i := (at + k) % list.size()
		if (mask >> i) & 1 == 0:
			return String(list[i]["relic"])
	for e: Dictionary in list:
		if int(Content.relic(String(e["relic"])).get("tier", 0)) == 4:
			return String(e["relic"])
	return String(list[0]["relic"])


## The total weight of a list.
static func total_weight(list: Array) -> int:
	var total := 0
	for e: Dictionary in list:
		total += maxi(0, int(e.get("weight", 0)))
	return total
