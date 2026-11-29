extends CityPanel
## The race halls (C15 M4, C20, T-137): the Mark House of the Barbarians, the Pact-ring of the
## Beastfolk and the Brood-house of the Dragonkin. Each shows the character's blood (GET race: its
## hall, its C20 blood and its next step with price and needs) and sells that step: a mark (the
## branch chosen at stage 3), the pact rite, the beast's feeding, a Word. The Dragonkin's heart set
## is the owner's free choice, signed (Wallet.set_heart); the Barbarian's Last Gift desk takes the
## character's name typed and a second confirmation, then the owner signs last_gift.
## A hall for another race says so; a route not built answers "not yet available".

const HALLS := {
	"mark_house": {"race": "barbarian", "name": "The Mark House", "icon": "ui/city_facility_mark_house"},
	"pact_ring": {"race": "beastfolk", "name": "The Pact-ring", "icon": "ui/city_facility_pact_ring"},
	"brood_house": {"race": "dragonkin", "name": "The Brood-house", "icon": "ui/city_facility_brood_house"},
}
const WORDS: Array[String] = ["stay", "fall", "burn", "mend"]
const BRANCHES: Array[String] = ["ember", "iron", "feral"]
const BRANCH_LINES := {"ember": "fire in the blood: offence", "iron": "the hide: survival", "feral": "the hunt: speed and senses"}
const HEARTS := {"body": "the Body set", "mind": "the Mind set", "spirit": "the Spirit set"}
const REFUSALS := {
	"race": "This hall serves another race.",
	"raw": "The newest mark is still raw: serve it in the Hollow first.",
	"uncalled": "An Uncalled Beastfolk binds no pact.",
	"taken": "The pact is already bound.",
	"no_pact": "Bind the pact before feeding the beast.",
	"known": "That Word is known already.",
	"complete": "Nothing more to learn here.",
	"bloodline": "The bloodline account is missing: open it first (signed by you).",
	"tithe": "Settle the Tithe year first.",
	"lord": "A floor lord's essence cannot be given.",
	"gifted": "An essence that came as a gift cannot be given again.",
}

var hall: String = "mark_house"
var _race: Dictionary = {}
var _loaded: bool = false
var _unavailable: bool = false
var _name_input: LineEdit = null
var _again: CheckBox = null
var _gift_slot: int = -1


func build() -> void:
	if screen != null and HALLS.has(screen.page):
		hall = screen.page
	var h: Dictionary = HALLS[hall]
	var head := hbox()
	head.add_child(UiKit.icon(String(h["icon"]), 16))
	heading(String(h["name"]), head)
	var race := String(screen.view.get("race", ""))
	if race != String(h["race"]):
		text("%s serves %s only. %s is %s." % [String(h["name"]), String(Content.race(String(h["race"])).get("name", h["race"])) + "s",
				String(screen.view.get("name", "This character")), String(Content.race(race).get("name", race))], null, UiKit.STEEL)
		return
	if not _loaded:
		_loaded = true
		_load()
		text("Reading the bloodline...", null, UiKit.STEEL)
		return
	if _unavailable:
		unavailable("The hall's book (GET race, C15 M4):", "it waits on the server's race halls (net T-128) and the chain's Bloodline (C20).")
		return
	var blood: Dictionary = _race.get("blood", {}) if _race.get("blood") is Dictionary else {}
	match race:
		"barbarian":
			_marks(blood)
		"beastfolk":
			_pact(blood)
		"dragonkin":
			_words(blood)
	gap(4)
	_next_step(blood, race)
	if race == "barbarian":
		gap(6)
		_gift_desk()


func _load() -> void:
	var res: Dictionary = await CityService.get_route(CityService.character_path(asset(), "race"))
	if not is_inside_tree():
		return
	if bool(res["ok"]) and res["data"] is Dictionary:
		_race = res["data"]
	else:
		_unavailable = true
		if String(res.get("error", "")) != "unavailable":
			say(CityService.words(res), UiKit.SIGNAL)
	refresh()


# ---------------------------------------------------------------- the blood, by race

func _marks(b: Dictionary) -> void:
	var stage := int(b.get("marks", 0))
	var row := hbox(null, 3)
	for k in range(1, 7):
		var ic := UiKit.icon("icons/mark_stage_%d" % k, 16)
		ic.modulate = Color.WHITE if k <= stage else Color(1, 1, 1, 0.22)
		ic.tooltip_text = "Stage %d" % k
		row.add_child(ic)
	var words := "STAGE %d OF 6" % stage
	if not String(b.get("branch", "")).is_empty():
		words += "  /  THE %s BRANCH" % String(b["branch"]).to_upper()
	row.add_child(UiKit.label(words, UiKit.WHITE, true))
	var raw := int(b.get("raw", b.get("rawTicks", 0)))
	if raw > 0:
		var r := hbox(null, 3)
		r.add_child(UiKit.icon("icons/status_raw_mark", 12))
		r.add_child(UiKit.label("RAW MARK: %s STILL TO SERVE ALIVE IN THE HOLLOW" % UiKit.clock(raw), UiKit.SIGNAL, true))
	text("A mark is painted, then served: its pain is borne only in Bell descents, one tick for each tick alive. Stages above a pool's band lie dormant there.", null, UiKit.STEEL)


func _pact(b: Dictionary) -> void:
	var clan := String(b.get("clan", ""))
	var row := hbox(null, 4)
	if not clan.is_empty():
		row.add_child(UiKit.icon("icons/clan_" + clan, 16))
	row.add_child(UiKit.label("%s  /  %s" % [clan.replace("_", " ").to_upper() if not clan.is_empty() else "NO CLAN DEALT",
			"CALLED" if bool(b.get("called", false)) else "UNCALLED"], UiKit.WHITE, true))
	var pact := String(b.get("pact", ""))
	if not pact.is_empty():
		var p := hbox(null, 4)
		p.add_child(UiKit.icon("icons/pact_" + pact, 16))
		p.add_child(UiKit.label("THE %s PACT  /  THE BEAST AT STAGE %d OF 5" % [pact.to_upper(), int(b.get("beast", 1))], UiKit.LANTERN, true))
	text("The pact's kind was dealt with the character (summon, empower or sense) and is read at the rite. The beast grows a stage when fed, three entered Bells after the last.", null, UiKit.STEEL)


func _words(b: Dictionary) -> void:
	var heart := String(b.get("heart", "body"))
	var row := hbox(null, 4)
	row.add_child(UiKit.icon("icons/heart_" + heart, 16))
	row.add_child(UiKit.label("THE HEART RESERVE: %s" % String(HEARTS.get(heart, heart)).to_upper(), UiKit.WHITE, true))
	var sets := hbox(null, 2)
	sets.add_child(UiKit.label("SET IT:", UiKit.ICE, true))
	for s: String in ["body", "mind", "spirit"]:
		var btn := small_button(s.to_upper(), func() -> void: _set_heart(s), sets, s != heart)
		btn.tooltip_text = "Free, signed by you; it locks at the gate of your next descent"
	var learned: Array = b.get("words", []) if b.get("words") is Array else []
	var wr := hbox(null, 3)
	wr.add_child(UiKit.label("WORDS:", UiKit.ICE, true))
	for w: String in WORDS:
		var ic := UiKit.icon("icons/word_" + w, 16)
		ic.modulate = Color.WHITE if learned.has(w) else Color(1, 1, 1, 0.22)
		ic.tooltip_text = w.capitalize()
		wr.add_child(ic)
	wr.add_child(UiKit.label("%d OF 4 LEARNED" % learned.size(), UiKit.WHITE, true))


# ---------------------------------------------------------------- the next step

func _next_step(b: Dictionary, race: String) -> void:
	var next: Variant = _race.get("next")
	if not next is Dictionary:
		text("Nothing more to learn here.", null, UiKit.VENOM)
		return
	var n: Dictionary = next
	var price := int(n.get("price", 0))
	var needs: Dictionary = n.get("needs", {}) if n.get("needs") is Dictionary else {}
	var blocks: PackedStringArray = []
	if int(needs.get("level", 0)) > int(screen.view.get("level", 1)):
		blocks.append("LEVEL %d" % int(needs["level"]))
	if int(needs.get("bells", 0)) > 0:
		blocks.append("%d MORE BELLS ENTERED" % int(needs["bells"]))
	if int(needs.get("raw", 0)) > 0:
		blocks.append("THE RAW MARK SERVED (%s)" % UiKit.clock(int(needs["raw"])))
	var can := blocks.is_empty() and balance() >= price
	heading("Next: %s for %s" % [_step_words(String(n.get("step", "")), b), CityItems.shards(price)])
	if not blocks.is_empty():
		text("NEEDS " + ", ".join(blocks), null, UiKit.FLAME)
	elif balance() < price:
		text("SHORT BY %s" % CityItems.shards(price - balance()), null, UiKit.FLAME)
	match String(n.get("step", "")):
		"mark":
			if int(b.get("marks", 0)) == 2:
				for br: String in BRANCHES:
					var r := hbox(null, 4)
					small_button("THE %s BRANCH" % br.to_upper(), func() -> void: _buy("race/mark", {"branch": br}, "The third mark is painted: the %s branch." % br), r, can)
					r.add_child(UiKit.label(String(BRANCH_LINES[br]).to_upper(), UiKit.STEEL, true))
			else:
				button("Take the mark (%s)" % CityItems.shards(price), func() -> void: _buy("race/mark", {}, "The mark is painted. Serve it alive in the Hollow."), null, can)
		"pact":
			button("Bind the pact (%s)" % CityItems.shards(price), func() -> void: _buy("race/pact", {}, "The pact is bound: your beast answers."), null, can)
		"feed":
			button("Feed the beast (%s)" % CityItems.shards(price), func() -> void: _buy("race/feed", {}, "The beast grows a stage."), null, can)
		"word":
			var learned: Array = b.get("words", []) if b.get("words") is Array else []
			var r := hbox(null, 2)
			for w: String in WORDS:
				if not learned.has(w):
					small_button(w.to_upper(), func() -> void: _buy("race/word", {"word": w}, "The Word %s is learned." % w.capitalize()), r, can)


func _step_words(step: String, b: Dictionary) -> String:
	match step:
		"mark": return "stage %d of the marks" % (int(b.get("marks", 0)) + 1)
		"pact": return "the pact rite"
		"feed": return "the beast's stage %d" % (int(b.get("beast", 1)) + 1)
		"word": return "a Word of the Old Tongue"
	return step


func _buy(sub: String, body: Dictionary, done: String) -> void:
	var res: Dictionary = await act(sub, body, done)
	if not is_inside_tree():
		return
	if not bool(res["ok"]):
		say(refusal_words(res), UiKit.SIGNAL)
	else:
		_loaded = false
		refresh()


static func refusal_words(res: Dictionary) -> String:
	var code := String(res.get("error", ""))
	var r: Dictionary = res.get("refusal", {}) if res.get("refusal") is Dictionary else {}
	match code:
		"level":
			return "Needs level %d." % int(r.get("need", 0))
		"bells":
			return "The beast grows again in %d entered Bells." % int(r.get("bellsLeft", 0))
		"raw":
			return "The newest mark is still raw: %s left to serve in the Hollow." % UiKit.clock(int(r.get("left", 0)))
	return String(REFUSALS.get(code, CityService.words(res)))


# ---------------------------------------------------------------- the heart set (C20 set_heart)

func _set_heart(heart_set: String) -> void:
	if not Wallet.has_method("set_heart"):
		say("Setting the heart waits on the chain's set_heart (C20).", UiKit.STEEL)
		return
	say("Sign the heart set in the wallet...", UiKit.LANTERN)
	var ok: bool = await Wallet.call("set_heart", asset(), heart_set)
	if not is_inside_tree():
		return
	if ok:
		say("The heart reserve is %s; it locks at your next gate." % String(HEARTS.get(heart_set, heart_set)), UiKit.VENOM)
		_loaded = false
		refresh()
	else:
		say("Not set: the wallet did not sign, or the chain has no set_heart yet (C20).", UiKit.SIGNAL)


# ---------------------------------------------------------------- the Last Gift desk (C15 M4, C20)

func _gift_desk() -> void:
	var head := hbox()
	head.add_child(UiKit.icon("icons/last_gift", 16))
	heading("The Last Gift", head, UiKit.LANTERN)
	text("A Barbarian of level 4 or more may die by choice and pass one essence to this wallet's next character, who is born holding it. The estate goes to the heir as for any death in the city. It cannot be undone.", null, UiKit.ICE)
	var essences: Array = screen.view.get("essences", []) if screen.view.get("essences") is Array else []
	var row := hbox(null, 2)
	for e: Variant in essences:
		if not e is Dictionary or String((e as Dictionary).get("id", "")).is_empty():
			continue
		var d := e as Dictionary
		var slot := int(d.get("slot", 0))
		var b := small_button(String(Content.essence(String(d["id"])).get("name", d["id"])).to_upper(), func() -> void:
			_gift_slot = slot
			refresh(), row, int(Content.essence(String(d["id"])).get("number", 0)) < 1000)
		b.toggle_mode = true
		b.set_pressed_no_signal(slot == _gift_slot)
	if essences.is_empty():
		text("No essence to give.", null, UiKit.STEEL)
		return
	var confirm := hbox(null, 4)
	_name_input = LineEdit.new()
	_name_input.placeholder_text = "TYPE %s" % String(screen.view.get("name", "")).to_upper()
	_name_input.custom_minimum_size = Vector2(120, 0)
	confirm.add_child(_name_input)
	_again = CheckBox.new()
	_again.text = "I give my life for it"
	confirm.add_child(_again)
	var level_ok := int(screen.view.get("level", 1)) >= 4
	button("Give the Last Gift", _give, null, level_ok and _gift_slot >= 0)
	if not level_ok:
		text("Needs level 4.", null, UiKit.FLAME)


func _give() -> void:
	if _name_input == null or _name_input.text.strip_edges() != String(screen.view.get("name", "")):
		say("Type the character's own name, exactly.", UiKit.SIGNAL)
		return
	if _again == null or not _again.button_pressed:
		say("Tick the second confirmation.", UiKit.SIGNAL)
		return
	var res: Dictionary = await act("race/gift", {"slot": _gift_slot, "name": _name_input.text.strip_edges(), "again": true},
			"The Last Gift is given. Its epitaph is on the character screen.")
	if is_inside_tree() and not bool(res["ok"]):
		say(refusal_words(res), UiKit.SIGNAL)
