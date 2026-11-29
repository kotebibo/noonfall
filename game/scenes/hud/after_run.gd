class_name AfterRun
extends Control
## The after-run screens (T-017, Plan K8): the outcome (clear, wipe, enrage, timeout, or a run
## that stopped), the party with what each delver earned or how they fell, then the verdict
## (VERIFIED with both hashes, REJECTED or VOID, from GET /api/runs/:id, contract C5), then
## "written to your character" read back from the account (C10) with the transactions.
## A practice run says that nothing is written; OFFLINE MOCK runs write to the mock character
## and say so. A local death hands over to the epitaph on the character screen.

signal closed(target: String)       ## "again", "character", "city" or "menu"

const POLL_S := 1.0
const VERIFY_TIMEOUT_S := 60
const WRITE_TIMEOUT_S := 90

## Screenshot harness only (main's --run-fixture): a canned GET /api/runs/:id answer, so the
## verdict and write states can be looked at without a relay. Empty in every real run.
static var fixture: Dictionary = {}

## An offline run that can be played again at once: an Again button, first in line for a practice run.
var again: bool = false

var _driver: RunDriver
var _result: Dictionary = {}
var _failure: String = ""
var _online: bool = false
var _practice: bool = true
var _mock_write: bool = false
var _last_hit: Dictionary = {}
var _telegraph_at: Dictionary = {}
var _local: int = 0
var _asset: String = ""
var _local_fell: bool = false

var _verdict_box: VBoxContainer
var _written_box: VBoxContainer
var _party_box: VBoxContainer
var _haul_note: Label
var _buttons: HBoxContainer
var _primary: Button
var _city: Button
var _anims: Array[Dictionary] = []   # {rect, key, frame, time}


func setup(driver: RunDriver, result: Dictionary, failure: String, online: bool, practice: bool, mock_write: bool,
		last_hit: Dictionary, telegraph_at: Dictionary) -> void:
	_driver = driver
	_result = result
	_failure = failure
	_online = online
	_practice = practice
	_mock_write = mock_write
	_last_hit = last_hit
	_telegraph_at = telegraph_at
	_local = driver.local_slot if driver != null else 0
	if driver != null and driver.sim != null and _local < driver.sim.delvers.size():
		_asset = driver.sim.delvers[_local].asset
	for r: Variant in result.get("delvers", []):
		if r is Dictionary and int((r as Dictionary).get("slot", -1)) == _local:
			_local_fell = not bool((r as Dictionary).get("alive", true))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(UiKit.INK, 0.0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.create_tween().tween_property(dim, "color:a", 0.82, 0.6)
	var panel := UiKit.panel("ui/lobby_panel", 10)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 16
	panel.offset_top = 12
	panel.offset_right = -16
	panel.offset_bottom = -12
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	_build_header(col)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	col.add_child(body)
	body.add_child(_build_party())
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(236, 0)
	right.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.add_theme_constant_override("separation", 6)
	body.add_child(right)
	_verdict_box = _box(right, "THE VERDICT")
	_written_box = _box(right, "YOUR CHARACTER")
	(_written_box.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(_buttons)
	var menu := Button.new()
	menu.text = "Menu"
	menu.pressed.connect(func() -> void: closed.emit("menu"))
	_buttons.add_child(menu)
	_city = Button.new()
	_city.text = "Dunmarrow"
	_city.tooltip_text = "The city between Bells: the stalls, the Assay House, the bank, the temple and the Guild"
	_city.pressed.connect(func() -> void: closed.emit("city"))
	_buttons.add_child(_city)
	_primary = Button.new()
	_primary.text = "Character"
	_primary.pressed.connect(func() -> void: closed.emit("character"))
	_buttons.add_child(_primary)
	_primary.grab_focus()
	if again:
		var more := Button.new()
		more.text = "Again"
		more.tooltip_text = "The same kind of run, on a new floor"
		more.pressed.connect(func() -> void: closed.emit("again"))
		_buttons.add_child(more)
		if _practice and not _mock_write:
			more.grab_focus()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)
	_run_verdict()


func _process(delta: float) -> void:
	for a in _anims:
		a["time"] = float(a["time"]) + delta
		var n := UiKit.frame_count(String(a["key"]))
		var f := mini(int(float(a["time"]) * 10.0), n - 1)
		if f != int(a["frame"]):
			a["frame"] = f
			(a["rect"] as TextureRect).texture = UiKit.frame(String(a["key"]), f)


# ---------------------------------------------------------------- outcome and party

func _build_header(col: VBoxContainer) -> void:
	var outcome := String(_result.get("outcome", ""))
	var art := ""
	match outcome:
		"clear": art = "ui/end_clear"
		"wipe": art = "ui/end_wipe"
		"enrage": art = "ui/end_enrage"
	if not art.is_empty():
		var t := UiKit.icon(art, 32)
		t.custom_minimum_size = Vector2(208, 32)
		col.add_child(t)
	else:
		var title := UiKit.label(_title_for(outcome), UiKit.LANTERN if _failure.is_empty() else UiKit.SIGNAL, false, 2)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.custom_minimum_size = Vector2(0, 24)
		col.add_child(title)
	var sub := UiKit.label(_subline(outcome), UiKit.ICE, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	col.add_child(HSeparator.new())


func _title_for(outcome: String) -> String:
	if not _failure.is_empty():
		return "THE RUN STOPPED"
	match outcome:
		"timeout":
			# A Bell descent's floor closing is Noonfall (C1: the outcome keeps the name "timeout").
			var sim := _driver.sim if _driver != null else null
			return "NOONFALL" if sim != null and sim.bell_descent() else "RETURNED"
	return outcome.to_upper()


func _subline(outcome: String) -> String:
	if not _failure.is_empty():
		return _failure.to_upper()
	var sim := _driver.sim if _driver != null else null
	var rift := String(sim.rift.get("name", "")).to_upper() if sim != null else ""
	if sim != null and sim.bell_descent():
		rift = String(Content.floor_by_number(sim.floor).get("name", "")).to_upper()
	var ticks := int(_result.get("ticks", 0))
	var parts: PackedStringArray = []
	if not rift.is_empty():
		parts.append(rift)
	match outcome:
		"clear": parts.append("THE WARDEN FELL AT TICK %d" % int(_result.get("clearTick", 0)))
		"wipe": parts.append("EVERY DELVER FELL")
		"enrage": parts.append("THE WARDEN ENRAGED. NOBODY RETURNS")
		"timeout": parts.append("THE FLOOR CLOSED. THE LIVING RETURN")
	parts.append("%s  /  %d TICKS" % [UiKit.clock(ticks), ticks])
	var deaths := int(_result.get("deaths", 0))
	parts.append("%d %s" % [deaths, "DEATH" if deaths == 1 else "DEATHS"])
	return "  /  ".join(parts)


func _build_party() -> Control:
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 3)
	_party_box = VBoxContainer.new()
	_party_box.add_theme_constant_override("separation", 3)
	outer.add_child(_party_box)
	_haul_note = UiKit.label("", UiKit.STEEL, true)
	_haul_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(_haul_note)
	_fill_party(_result)
	return outer


## One row per delver from a result (the local simulation's, then the verdict's once it comes).
func _fill_party(result: Dictionary) -> void:
	for c in _party_box.get_children():
		c.queue_free()
	var sim := _driver.sim if _driver != null else null
	if sim == null:
		return
	var results := {}
	for r: Variant in result.get("delvers", []):
		if r is Dictionary:
			results[int((r as Dictionary).get("slot", -1))] = r
	for d in sim.delvers:
		_party_box.add_child(_party_row(d, results.get(d.slot, d.descent_result()), result))


## The haul as the server judged it (T-077): the verdict's result (GET /api/runs/:id `result`,
## the headless re-run's own) replaces what this screen's simulation saw, and the screen says
## whether the two agree. They always should: a difference is a desync, and the verdict stands.
func _verdict_haul(run: Dictionary) -> void:
	var judged: Variant = run.get("result")
	if not (judged is Dictionary and (judged as Dictionary).get("delvers") is Array):
		return
	var same := haul_matches(_result, judged as Dictionary)
	_result = (judged as Dictionary).duplicate(true)
	_fill_party(_result)
	_haul_note.text = "THE HAUL ABOVE IS THE VERDICT'S: THE SERVER'S RE-RUN AGREES WITH YOUR SCREEN." if same 			else "THE VERDICT'S HAUL REPLACES WHAT YOUR SCREEN SAW: THE SERVER'S RE-RUN STANDS."
	_haul_note.add_theme_color_override("font_color", UiKit.VENOM if same else UiKit.FLAME)


## The keys of the haul that must agree between two results, delver by delver (C11).
const HAUL_KEYS: Array[String] = ["alive", "shards", "xpGained", "level", "firstKills", "essences", "goods", "rites", "marks"]


static func haul_matches(a: Dictionary, b: Dictionary) -> bool:
	var da: Array = a.get("delvers", [])
	var db: Array = b.get("delvers", [])
	if da.size() != db.size():
		return false
	for i in da.size():
		for k in HAUL_KEYS:
			if JSON.stringify((da[i] as Dictionary).get(k)) != JSON.stringify((db[i] as Dictionary).get(k)):
				return false
	return true


func _party_row(d: Delver, r: Dictionary, result: Dictionary = {}) -> Control:
	var row := PanelContainer.new()
	row.theme_type_variation = "Row"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	row.add_child(h)
	var alive := bool(r.get("alive", true))
	var face := TextureRect.new()
	face.texture = UiKit.face(d.race_id, d.class_id, int(d.sheet.get("look", 0)), not alive)
	face.custom_minimum_size = Vector2(22, 22)
	face.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	h.add_child(face)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var who := UiKit.label(d.name if not d.name.is_empty() else "Slot %d" % (d.slot + 1), UiKit.WHITE if d.slot == _local else UiKit.RIME)
	top.add_child(who)
	var cls := UiKit.label("%s %s" % [String(Content.race(d.race_id).get("name", d.race_id)), String(Content.class_def(d.class_id).get("name", d.class_id))], UiKit.STEEL, true)
	cls.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(cls)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	v.add_child(line)
	if alive:
		line.add_child(UiKit.label("RETURNED" if String(_result.get("outcome", "")) != "enrage" else "STANDING", UiKit.VENOM, true))
	else:
		var death: Dictionary = r.get("death", {}) if r.get("death") is Dictionary else {}
		var cause := String(Content.monster(String(death.get("cause", ""))).get("name", death.get("cause", "?")))
		line.add_child(UiKit.label("FELL TO %s AT TICK %d" % [cause.to_upper(), int(death.get("tick", 0))], UiKit.SIGNAL, true))
		if d.slot == _local and not _last_hit.is_empty() and _driver != null and _driver.sim != null:
			# The fair-death line (Death and Inheritance): the last hit, from what health, with what warning.
			var why := Hud.death_lines(_driver.sim, death, _last_hit, _telegraph_at)
			var said := UiKit.label("  /  ".join(why), UiKit.RIME, true)
			said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(said)
	# The haul (C11 as amended for M2, T-077): Noonshards carried out; the dead's are lost.
	if r.has("shards"):
		var shards := int(r.get("shards", 0))
		if alive:
			line.add_child(UiKit.icon("icons/noonshard", 8))
			line.add_child(UiKit.label("%s SHARDS" % UiKit.num(shards), UiKit.LANTERN if shards > 0 else UiKit.STEEL, true))
		else:
			line.add_child(UiKit.label("HAUL LOST", UiKit.STEEL, true))
	var gained := int(r.get("xpGained", 0))
	line.add_child(UiKit.label("+%d XP" % gained, UiKit.LANTERN if gained > 0 else UiKit.STEEL, true))
	var lvl := int(r.get("level", d.level))
	var lvl_text := "LV %d" % lvl
	var start_level := int(d.sheet.get("level", lvl))
	if lvl > start_level:
		lvl_text = "LV %d > %d" % [start_level, lvl]
	line.add_child(UiKit.label(lvl_text, UiKit.LANTERN if lvl > start_level else UiKit.ICE, true))
	var more: PackedStringArray = []
	if int(r.get("curses", 0)) > 0:
		more.append("CURSED %d" % int(r["curses"]))
	for rift: Variant in r.get("rifts", []):
		more.append("ENTERED " + String((Content.table("rifts").get(String(rift), {}) as Dictionary).get("name", rift)).to_upper())
	if r.get("contribution") is Dictionary:
		var c: Dictionary = r["contribution"]
		more.append("DEALT %s  HEALED %s  BLOCKED %s" % [UiKit.num(int(c.get("damage", 0))), UiKit.num(int(c.get("healing", 0))), UiKit.num(int(c.get("blocked", 0)))])
	if bool(r.get("idle", false)):
		more.append("IDLE")
	if not more.is_empty():
		var said_more := UiKit.label("  /  ".join(more), UiKit.STEEL, true)
		said_more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(said_more)
	if alive:
		_carried_line(v, d.slot, r, result)
	_m4_line(v, r)
	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", 1)
	h.add_child(icons)
	for id: Variant in r.get("firstKills", []):
		var ic := UiKit.icon("icons/" + String(id), 16)
		ic.tooltip_text = "First kill: " + String(Content.monster(String(id)).get("name", id))
		icons.add_child(ic)
	for e: Variant in r.get("essences", []):
		if e is Dictionary:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(6, 6)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pip.color = UiKit.ESSENCE_COLOURS.get(String((e as Dictionary).get("colour", "")), UiKit.WHITE)
			icons.add_child(pip)
	return row


## What a living delver carries out (C11 M3): its stacks (`goods`) and the pieces, relics and
## trophies it holds at the end (`items` with its slot as `holder`); a lord's trophy taken without a
## writ is marked SEIZED: the Guild takes it at the gate (C11 M4).
func _carried_line(v: VBoxContainer, slot: int, r: Dictionary, result: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.add_child(UiKit.label("CARRIED OUT", UiKit.STEEL, true))
	var any := false
	for g: Variant in r.get("goods", []):
		if not g is Dictionary:
			continue
		var gd := g as Dictionary
		var ic := UiKit.icon(CityItems.icon_key({"id": String(gd.get("id", ""))}), 10)
		ic.tooltip_text = CityItems.name_of({"id": String(gd.get("id", ""))})
		row.add_child(ic)
		row.add_child(UiKit.label("%d" % int(gd.get("count", 1)), UiKit.ICE, true))
		any = true
	var named: PackedStringArray = []
	for it: Variant in result.get("items", []):
		if not it is Dictionary or int((it as Dictionary).get("holder", -1)) != slot:
			continue
		var item := it as Dictionary
		var words := CityItems.name_of(item).to_upper()
		if bool(item.get("seized", false)):
			words += " (SEIZED)"
		elif int(item.get("from", -1)) < 0:
			words += " (FOUND)"
		named.append(words)
	if not named.is_empty():
		var l := UiKit.label(", ".join(named), UiKit.LANTERN, true)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		any = true
	if any:
		v.add_child(row)
	else:
		row.free()


## Milestone 4's lines (C11 M4): rites taken, lasting marks earned and Raw Mark served.
func _m4_line(v: VBoxContainer, r: Dictionary) -> void:
	var said: PackedStringArray = []
	for id: Variant in r.get("rites", []):
		said.append("RITE: " + String((Content.table("rites").get(String(id), {}) as Dictionary).get("name", id)).to_upper())
	for id: Variant in r.get("marks", []):
		said.append("MARKED: " + String((Content.table("marks").get(String(id), {}) as Dictionary).get("name", id)).to_upper())
	if int(r.get("rawServed", 0)) > 0:
		said.append("RAW MARK SERVED %s" % UiKit.clock(int(r["rawServed"])))
	if not said.is_empty():
		var l := UiKit.label("  /  ".join(said), UiKit.SOUL_LIGHT, true)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)


func _box(parent: VBoxContainer, heading: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Inset"
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	v.add_child(UiKit.label(heading, UiKit.STEEL, true))
	return v


func _say(box: VBoxContainer, text: String, colour: Color = UiKit.RIME, small: bool = true) -> Label:
	var l := UiKit.label(text, colour, small)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(220, 0)
	box.add_child(l)
	return l


func _clear(box: VBoxContainer) -> void:
	for i in range(box.get_child_count() - 1, 0, -1):
		box.get_child(i).queue_free()


func _anim(box: VBoxContainer, key: String) -> void:
	var t := TextureRect.new()
	t.texture = UiKit.frame(key, 0)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(t)
	_anims.append({"rect": t, "key": key, "frame": 0, "time": 0.0})


func _link(box: VBoxContainer, text: String, url: String) -> void:
	var b := Button.new()
	b.theme_type_variation = "Ghost"
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = UiKit.tex("ui/pool_link_icon")
	b.pressed.connect(func() -> void: OS.shell_open(url))
	box.add_child(b)


# ---------------------------------------------------------------- the verdict and the write

func _run_verdict() -> void:
	if not _failure.is_empty() and _result.is_empty():
		_say(_verdict_box, "No result: the run stopped before it ended.", UiKit.SIGNAL)
		_say(_written_box, "Nothing is written. A descent the relay cannot finish is re-run from its log; if the log cannot be replayed the run is void and nothing changes.", UiKit.ICE)
		return
	if not _online:
		_say(_verdict_box, "PLAYED OFFLINE", UiKit.LANTERN, false)
		_say(_verdict_box, "Not verified: in the full game the server re-runs every online descent from its inputs." if Characters.showcase else "Not verified: only a run through the relay is re-run by the server.", UiKit.ICE)
		if _mock_write:
			await _mock_written()
		else:
			_practice_written()
		return
	await _online_verdict()


func _practice_written() -> void:
	_say(_written_box, "PRACTICE", UiKit.ICE, false)
	_say(_written_box, "Nothing is written to your character. A practice run locks nothing and records nothing.", UiKit.ICE)


func _mock_written() -> void:
	var writing := _say(_written_box, "WRITING TO YOUR CHARACTER...", UiKit.LANTERN, false)
	var mine: Dictionary = {}
	for r: Variant in _result.get("delvers", []):
		if r is Dictionary and int((r as Dictionary).get("slot", -1)) == _local:
			mine = r
	var stand_in := _driver.sim.state_hash().hex_encode() if _driver != null and _driver.sim != null else ""
	var floor := int(_driver.sim.rift.get("floor", 0)) if _driver != null and _driver.sim != null else 0
	var signature: String = await Characters.mock_record_descent(_asset, mine, stand_in, floor)
	writing.queue_free()
	if signature.is_empty():
		_say(_written_box, "Nothing was written.", UiKit.SIGNAL)
		return
	var view: Dictionary = await Characters.character(_asset)
	_anim(_written_box, "ui/end_written")
	Sound.moment("written")
	_show_written(view, mine)
	if Characters.showcase:
		_say(_written_box, "Kept on this device. In the full game this record is written on Solana.", UiKit.STEEL)
	else:
		_say(_written_box, "OFFLINE MOCK: written to the mock character, not to the chain. Mock signature %s." % UiKit.short(signature, 6), UiKit.STEEL)


func _online_verdict() -> void:
	var run_id := String(_driver.get("run_id")) if _driver != null and _driver.get("run_id") != null else ""
	if not fixture.is_empty():
		run_id = "fixture"
	if run_id.is_empty():
		_say(_verdict_box, "No run id: the relay never started this run.", UiKit.SIGNAL)
		return
	var verifying := _say(_verdict_box, "VERIFYING...", UiKit.LANTERN, false)
	var waiting := _say(_verdict_box, "The server re-runs the relay's input log headless.", UiKit.ICE)
	var view := {}
	var deadline := Time.get_ticks_msec() + VERIFY_TIMEOUT_S * 1000
	while Time.get_ticks_msec() < deadline:
		var got := await _fetch_run(run_id)
		if not got.is_empty():
			view = got
			if String(view.get("status", "pending")) != "pending":
				break
		await get_tree().create_timer(POLL_S).timeout
	verifying.queue_free()
	waiting.queue_free()
	var status := String(view.get("status", "pending"))
	match status:
		"verified":
			_anim(_verdict_box, "ui/pool_verified")
			Sound.moment("verified")
		"rejected":
			_verdict_box.add_child(UiKit.icon("ui/pool_rejected", 30))
			Sound.ui("error")
			_say(_verdict_box, String(view.get("reason", "")), UiKit.SIGNAL)
			_say(_verdict_box, "It does not rank. What happened still stands: every delver is written, deaths included.", UiKit.ICE)
		"void":
			_say(_verdict_box, "VOID", UiKit.STEEL, false)
			_say(_verdict_box, String(view.get("reason", "The re-run could not replay the log.")) + " The fault is ours: nothing changes.", UiKit.ICE)
		_:
			_say(_verdict_box, "No verdict yet after %d seconds. It will still come; the character is written when it does." % VERIFY_TIMEOUT_S, UiKit.LANTERN)
			return
	if status in ["verified", "rejected"]:
		_verdict_haul(view)
	if view.get("inputHash") is String:
		_say(_verdict_box, "INPUT  " + UiKit.short(String(view["inputHash"]), 8), UiKit.ICE)
	if view.get("stateHash") is String:
		_say(_verdict_box, "STATE  " + UiKit.short(String(view["stateHash"]), 8), UiKit.ICE)
	if bool(view.get("practice", _practice)):
		_practice_written()
		return
	if status == "void":
		_say(_written_box, "Nothing is written: the descent is abandoned and your character is unlocked as it was.", UiKit.ICE)
		return
	await _online_written(run_id, view)
	await _show_balance()


## After the verdict: the local character's credited Noonshards (C5, T-063), when the server
## has the route; a verified or rejected descent credits the living's shards once.
func _show_balance() -> void:
	var mine: Dictionary = {}
	for r: Variant in _result.get("delvers", []):
		if r is Dictionary and int((r as Dictionary).get("slot", -1)) == _local:
			mine = r
	var asset := String(mine.get("asset", ""))
	if asset.is_empty() or not mine.has("shards"):
		return
	var got: Dictionary = await Characters.shards(asset)
	if got.is_empty() or not is_inside_tree():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_written_box.add_child(row)
	row.add_child(UiKit.icon("icons/noonshard", 12))
	row.add_child(UiKit.label("NOONSHARDS  %s" % UiKit.num(int(got.get("balance", 0))), UiKit.LANTERN, false))
	if int(mine.get("shards", 0)) > 0:
		row.add_child(UiKit.label("+%s FROM THIS DESCENT" % UiKit.num(int(mine["shards"])), UiKit.ICE, true))


## GET /api/runs/:id (C5), or {} when it cannot be read.
func _fetch_run(run_id: String) -> Dictionary:
	if not fixture.is_empty():
		await get_tree().create_timer(0.8).timeout
		return fixture.duplicate(true)
	var res: Dictionary = await Api.get_json("/api/runs/" + run_id)
	if bool(res.get("ok", false)) and res.get("data") is Dictionary:
		return res["data"]
	return {}


func _online_written(run_id: String, run: Dictionary) -> void:
	var writing := _say(_written_box, "WRITING TO YOUR CHARACTER...", UiKit.LANTERN, false)
	var how := _say(_written_box, "The server sends record_descent for every delver after the verdict: XP, level, first kills, essences, or the death.", UiKit.ICE)
	var deadline := Time.get_ticks_msec() + WRITE_TIMEOUT_S * 1000
	while String(run.get("chainStatus", "")) != "written" and Time.get_ticks_msec() < deadline:
		if run.get("chainError") is String and not String(run["chainError"]).is_empty():
			writing.text = "WRITING TO YOUR CHARACTER... (RETRYING)"
		await get_tree().create_timer(POLL_S).timeout
		var got := await _fetch_run(run_id)
		if not got.is_empty():
			run = got
	writing.queue_free()
	how.queue_free()
	if String(run.get("chainStatus", "")) != "written":
		_say(_written_box, "Still writing after %d seconds. The server keeps retrying; your character shows it when it lands." % WRITE_TIMEOUT_S, UiKit.LANTERN)
		return
	var mine: Dictionary = {}
	var result: Dictionary = run.get("result", {}) if run.get("result") is Dictionary else {}
	for r: Variant in result.get("delvers", []):
		if r is Dictionary and int((r as Dictionary).get("slot", -1)) == _local:
			mine = r
	if mine.is_empty():
		for r: Variant in _result.get("delvers", []):
			if r is Dictionary and int((r as Dictionary).get("slot", -1)) == _local:
				mine = r
	var view: Dictionary = await Characters.character(_asset)
	_anim(_written_box, "ui/end_written")
	Sound.moment("written")
	_show_written(view, mine)
	for sig: Variant in run.get("records", []):
		_link(_written_box, "Transaction " + UiKit.short(String(sig), 6), UiKit.explorer("tx", String(sig)))


## What the account now holds, read back from it (Plan rule 3: the account is the truth).
func _show_written(view: Dictionary, mine: Dictionary) -> void:
	if view.is_empty():
		_say(_written_box, "Written, but the character could not be read back.", UiKit.LANTERN)
		return
	var lines: PackedStringArray = []
	lines.append("%s  /  LEVEL %d  /  %d XP" % [String(view.get("name", "")).to_upper(), int(view.get("level", 1)), int(view.get("xp", 0))])
	var kills: PackedStringArray = []
	for id: Variant in mine.get("firstKills", []):
		kills.append(String(Content.monster(String(id)).get("name", id)))
	if not kills.is_empty():
		lines.append("First kills: " + ", ".join(kills))
	var ess: PackedStringArray = []
	for e: Variant in mine.get("essences", []):
		if e is Dictionary:
			ess.append("%s (%s)" % [String(Content.essence(String((e as Dictionary)["id"])).get("name", "")), String((e as Dictionary)["colour"])])
	if not ess.is_empty():
		lines.append("Essences: " + ", ".join(ess))
	if int(view.get("trainingUnspent", 0)) > 0 and String(view.get("state", "")) != "dead":
		lines.append("%d bp of training to spend" % int(view.get("trainingUnspent", 0)))
	for l in lines:
		_say(_written_box, l, UiKit.RIME)
	if String(view.get("state", "")) == "dead":
		_say(_written_box, "Dead for ever. Its epitaph is on the character screen.", UiKit.SIGNAL)
		_primary.text = "Read the epitaph"
		_city.visible = false
		_primary.grab_focus()
	elif int(view.get("trainingUnspent", 0)) > 0:
		_primary.text = "Train"
