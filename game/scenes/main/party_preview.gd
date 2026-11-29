class_name PartyPreview
## An offline party of chosen races for previews and the trailer (main.gd `--party
## barbarian:vanguard,beastfolk:ranger,dragonkin:caster`, T-137): each member a dealt sheet of that
## race from the offline mock's deal (MockChain.deal_from, the first seed that deals it), and with
## `--blood` a showcase of its race mechanic drawn by BloodLayer. Race mechanics reach the sim in the
## sheet's `blood` (C9 M4) once sim T-123 to T-125 accept it; until then the showcase is drawn from
## BloodLayer.preview only, and the run itself is an ordinary offline practice.

const NAMES := {"barbarian": "Hrodna", "beastfolk": "Tavik", "dragonkin": "Ysmeer", "human": "Brannoc", "dwarf": "Odo", "elf": "Liriel"}
## The showcase of each race's mechanic (C9 M4 `blood`).
const SHOWCASE := {
	"barbarian": {"marks": 4, "branch": "ember", "raw": 12600},
	"beastfolk": {"clan": "slate_wolf", "called": true, "pact": "summon", "beast": 3},
	"dragonkin": {"heart": "body", "words": ["burn", "stay"]},
}


## A sheet of `race` and `cls` (a dealt 900 bp character at level 1), or {} when no seed deals it.
static func sheet(race: String, cls: String, slot: int) -> Dictionary:
	if Content.race(race).is_empty() or Content.class_def(cls).is_empty():
		return {}
	var mock := MockChain.new()
	for n in 400:
		var seed := PackedByteArray()
		for k in 32:
			seed.append((k * 31 + n * 17 + 5) & 0xFF)
		var deal := mock.deal_from(seed)
		if String(deal.get("race", "")) != race:
			continue
		var c := {"asset": "preview_%d" % slot, "name": String(NAMES.get(race, "Delver")), "class": cls, "look": slot % 4,
			"level": 1, "xp": 0, "essences": [], "firstKills": []}
		for key: String in deal:
			c[key] = deal[key]
		return mock.sheet_of(c)
	return {}


## Parses "race:class,race:class" into sheets, skipping what cannot be dealt.
static func sheets(spec: String) -> Array:
	var out: Array = []
	for part: String in spec.split(",", false):
		var race := part.get_slice(":", 0).strip_edges()
		var cls := part.get_slice(":", 1).strip_edges() if part.contains(":") else "vanguard"
		var s := sheet(race, cls, out.size())
		if not s.is_empty():
			out.append(s)
	return out
