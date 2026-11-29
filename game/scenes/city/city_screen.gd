class_name CityScreen
extends Control
## Dunmarrow between Bells (Dunmarrow, City Facilities): the ward map, one page per ward and one
## panel per facility, the next Bell always in view at the top, and the character card with its
## balance and its Tithe line on the right. Every action is a city route (C15) through CityService;
## the walkable plaza comes later. Emits `closed` with where the player goes next: "gate" (the
## party board and the lobby), "character" or "title".

signal closed(target: String)

## The wards (Dunmarrow rule 2), in the order of the map. Only three serve M3.
const WARDS: Array[Dictionary] = [
	{"id": "gatewards", "name": "The Gatewards", "line": "Portals, lodging, the temple, the Guild desk and the smithies", "open": true},
	{"id": "scales", "name": "The Scales", "line": "The Assay House, the bank, the listing board and the Guild hall", "open": true},
	{"id": "greenward", "name": "Greenward", "line": "The cheapest rations in the city, at list; the library", "open": true},
	{"id": "crownward", "name": "Crownward", "line": "Renown 650 or Dragonkin: the Blind Auction (M6)", "open": false},
	{"id": "ashlot", "name": "The Ashlot", "line": "The Lampless trade here (M6)", "open": false},
]
## Each facility: its ward, its panel script, its icon and the task that builds it.
const FACILITIES: Array[Dictionary] = [
	{"id": "stalls", "ward": "gatewards", "name": "Stalls", "icon": "icons/torch", "panel": "stall_panel", "task": "T-103"},
	{"id": "smithy", "ward": "gatewards", "name": "Smithy and forge", "icon": "icons/eq_axe_t1", "panel": "forge_panel", "task": "T-104"},
	{"id": "temple", "ward": "gatewards", "name": "Temple of the Triune Lamp", "icon": "ui/city_facility_temple", "panel": "temple_panel", "task": "T-105"},
	{"id": "guild_desk", "ward": "gatewards", "name": "Guild desk: Tether, party", "icon": "ui/city_facility_guild", "panel": "guild_desk_panel", "task": "T-105"},
	{"id": "tithe", "ward": "gatewards", "name": "Tithe desk", "icon": "ui/bell_tithe_mark", "panel": "tithe_panel", "task": "T-108"},
	{"id": "wall", "ward": "gatewards", "name": "The Noon Wall", "icon": "ui/wall_wreath", "panel": "wall_panel", "task": "T-108"},
	{"id": "training", "ward": "gatewards", "name": "Training ground", "icon": "ui/city_facility_training", "panel": "", "task": "later"},
	{"id": "mark_house", "ward": "gatewards", "name": "The Mark House", "icon": "ui/city_facility_mark_house", "panel": "race_hall_panel", "task": "T-137"},
	{"id": "pact_ring", "ward": "greenward", "name": "The Pact-ring", "icon": "ui/city_facility_pact_ring", "panel": "race_hall_panel", "task": "T-137"},
	{"id": "brood_house", "ward": "scales", "name": "The Brood-house", "icon": "ui/city_facility_brood_house", "panel": "race_hall_panel", "task": "T-137"},
	{"id": "assay", "ward": "scales", "name": "The Assay House", "icon": "ui/city_facility_assay", "panel": "assay_panel", "task": "T-103"},
	{"id": "bank", "ward": "scales", "name": "The bank", "icon": "ui/city_facility_bank", "panel": "bank_panel", "task": "T-102"},
	{"id": "market", "ward": "scales", "name": "The listing board", "icon": "ui/market_price_tag", "panel": "market_panel", "task": "T-106"},
	{"id": "guild_hall", "ward": "scales", "name": "Guild hall: grade card", "icon": "ui/guild_grade_9", "panel": "guild_hall_panel", "task": "T-105"},
	{"id": "greenstall", "ward": "greenward", "name": "Ration stall", "icon": "icons/ration", "panel": "stall_panel", "task": "T-103"},
	{"id": "library", "ward": "greenward", "name": "The library", "icon": "ui/city_facility_library", "panel": "", "task": "later"},
]
## Pages reached from the character card rather than a ward.
const CARD_PAGES: Array[Dictionary] = [
	{"id": "pack", "name": "Pack and buttons", "icon": "icons/expandable_pack", "panel": "pack_panel", "task": "T-103"},
	{"id": "gear", "name": "Equipment", "icon": "icons/eq_mail_t1", "panel": "equipment_panel", "task": "T-104"},
	{"id": "wallet", "name": "Items in the wallet", "icon": "icons/relic_9311", "panel": "wallet_panel", "task": "T-106"},
]

var view: Dictionary = {}        ## the character view (C5)
var state: Dictionary = {}       ## its city state (C15 GET city)
var price_list: Dictionary = {}  ## GET /api/city/prices
var wallet: Dictionary = {}      ## the wallet view's items, owed finds and purse (C5 M3)
var assets: Dictionary = {}      ## item asset address -> its item view, from `wallet`
var ward: String = "gatewards"
var page: String = "map"

var _bell_text: Label
var _gate_text: Label
var _gate_fill: Control
var _balance_text: Label
var _year_ring: TextureRect
var _year_text: Label
var _wards: VBoxContainer
var _facilities: VBoxContainer
var _centre: PanelContainer
var _card: VBoxContainer
var _panel: Control = null
var _status: Label
var _tick: float = 0.0
var _tab_used: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiKit.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_top()
	_build_left()
	_centre = PanelContainer.new()
	_centre.add_theme_stylebox_override("panel", UiKit.nine("ui/city_panel_stone", 6))
	_centre.position = Vector2(152, 24)
	_centre.size = Vector2(314, 332)
	_centre.clip_contents = true
	add_child(_centre)
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", UiKit.nine("ui/city_panel_stone", 6))
	right.position = Vector2(470, 24)
	right.size = Vector2(166, 332)
	add_child(right)
	_card = VBoxContainer.new()
	_card.add_theme_constant_override("separation", 3)
	right.add_child(_card)
	_status = UiKit.label("", UiKit.STEEL, true)
	_status.position = Vector2(82, 349)
	add_child(_status)
	reload()


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 0.5:
		_tick = 0.0
		_show_bell()


# ---------------------------------------------------------------- loading

## Reads the character and its city state again, then redraws the bar, the card and the panel.
func reload() -> void:
	await CityService.decide()
	_mock_tag()
	var v: Dictionary = await Characters.latest_character()
	if not is_inside_tree():
		return
	view = v
	CityService.attach(view)
	await _mock_bells()
	state = {}
	if not view.is_empty() and String(view.get("state", "")) != "rolled" and view.get("class") != null:
		var res: Dictionary = await CityService.city(String(view.get("asset", "")))
		if not is_inside_tree():
			return
		if bool(res["ok"]) and res["data"] is Dictionary:
			state = res["data"]
		else:
			_status.text = "THE CITY STATE DID NOT LOAD: " + CityService.words(res).to_upper()
	wallet = await CityService.wallet_view()
	assets.clear()
	for it: Variant in wallet.get("items", []):
		if it is Dictionary:
			assets[String((it as Dictionary).get("asset", ""))] = it
	if price_list.is_empty():
		var p: Dictionary = await CityService.prices()
		if bool(p["ok"]) and p["data"] is Dictionary:
			price_list = p["data"]
	if not is_inside_tree():
		return
	_show_top()
	_show_card()
	_go(page)


## The OFFLINE MOCK label, once the probe at boot has settled live or mock: never on live data.
var _tag: Label = null


func _mock_tag() -> void:
	if _tag != null or not CityService.is_mock() or Characters.showcase:
		return
	_tag = UiKit.hud_label("OFFLINE MOCK", UiKit.LANTERN, false)
	_tag.tooltip_text = CityService.mock_label()
	_tag.mouse_filter = Control.MOUSE_FILTER_PASS
	_tag.position = Vector2(6, 347)
	add_child(_tag)


## Screenshot harness (OFFLINE MOCK only): `--mock-bells n [--mock-haul s]` plays n Bells for the
## character before the first page, each banking s shards (default 0), to show the Tithe's grace;
## `--mock-condemn` turns TITHE_CONDEMN on first.
var _bells_played: bool = false


func _mock_bells() -> void:
	if _bells_played or not CityService.is_mock() or view.is_empty():
		return
	_bells_played = true
	var args := OS.get_cmdline_user_args()
	var at := args.find("--mock-bells")
	if at < 0 or at + 1 >= args.size():
		return
	if args.has("--mock-condemn"):
		CityService.mock_condemn_switch(true)
	var haul := args.find("--mock-haul")
	var shards := int(args[haul + 1]) if haul >= 0 and haul + 1 < args.size() else 0
	for i in int(args[at + 1]):
		await CityService.mock_bell(String(view.get("asset", "")), shards)
	view = await Characters.latest_character()


func living() -> bool:
	return String(view.get("state", "")) == "alive" and not state.is_empty()


# ---------------------------------------------------------------- the top bar: the Bell, the balance, the year

func _build_top() -> void:
	var bar := PanelContainer.new()
	var sb := UiKit.nine("ui/city_panel_stone", 2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	bar.add_theme_stylebox_override("panel", sb)
	bar.position = Vector2(0, 0)
	bar.size = Vector2(640, 22)
	add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	bar.add_child(h)
	var bell := TextureRect.new()
	bell.texture = UiKit.frame("ui/bell_bell", 0)
	bell.custom_minimum_size = Vector2(16, 16)
	bell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bell.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(bell)
	_bell_text = UiKit.label("BELL", UiKit.WHITE)
	h.add_child(_bell_text)
	var gate := Control.new()
	gate.custom_minimum_size = Vector2(64, 10)
	gate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(gate)
	_gate_fill = GateBar.new()
	_gate_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gate.add_child(_gate_fill)
	_gate_text = UiKit.label("", UiKit.ICE, true)
	h.add_child(_gate_text)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(gap)
	h.add_child(UiKit.icon("icons/noonshard", 12))
	_balance_text = UiKit.label("", UiKit.LANTERN)
	h.add_child(_balance_text)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(8, 0)
	h.add_child(gap2)
	_year_ring = TextureRect.new()
	_year_ring.custom_minimum_size = Vector2(18, 18)
	_year_ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_year_ring.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(_year_ring)
	_year_text = UiKit.label("", UiKit.ICE, true)
	h.add_child(_year_text)
	var right_pad := Control.new()
	right_pad.custom_minimum_size = Vector2(4, 0)
	h.add_child(right_pad)


## C12: Bell b rings at b x 1,800 s; the gate is open for its first 300 s.
func _show_bell() -> void:
	if _bell_text == null:
		return
	var s := CityItems.bell_seconds()
	_bell_text.text = "BELL %d" % CityItems.bell_now()
	var gate := _gate_fill as GateBar
	if s < 300:
		_gate_text.text = "GATE OPEN %d:%02d" % [(300 - s) / 60, (300 - s) % 60]
		_gate_text.add_theme_color_override("font_color", UiKit.VENOM)
		gate.fraction = float(300 - s) / 300.0
		gate.fill = "ui/bell_fill_open"
	else:
		var left := 1800 - s
		_gate_text.text = "NEXT BELL %d:%02d" % [left / 60, left % 60]
		_gate_text.add_theme_color_override("font_color", UiKit.ICE)
		gate.fraction = 1.0 - float(left) / 1500.0
		gate.fill = "ui/bell_fill_last" if left < 120 else "ui/bell_fill_closing"
	gate.queue_redraw()


func _show_top() -> void:
	_show_bell()
	_balance_text.text = CityItems.shards(int(state.get("balance", 0))) if not state.is_empty() else "-"
	var tithe: Dictionary = state.get("tithe", {}) if state.get("tithe") is Dictionary else {}
	if tithe.is_empty():
		_year_text.text = ""
		_year_ring.texture = null
		return
	var bells := int(tithe.get("bellsEntered", 0))
	var month := bells % 12
	_year_ring.texture = UiKit.frame("ui/bell_year_ring", clampi(month, 0, UiKit.frame_count("ui/bell_year_ring") - 1))
	_year_text.text = "YEAR %d, MONTH %d  /  %s" % [int(tithe.get("year", 1)), month + 1, tithe_words(tithe)]
	_year_text.add_theme_color_override("font_color", UiKit.SIGNAL if tithe.get("debt") is Dictionary else UiKit.ICE)


## The Tithe in a few words for the bar and the card (C18).
static func tithe_words(tithe: Dictionary) -> String:
	if bool(tithe.get("barred", false)):
		return "BARRED: THE TITHE IS UNPAID"
	if tithe.get("debt") is Dictionary:
		var d: Dictionary = tithe["debt"]
		return "TITHE OWED %s, GRACE %d OF 2" % [CityItems.shards(int(d.get("amount", 0))), int(d.get("grace", 0))]
	if int(tithe.get("rate", 100)) == 0:
		return "NO TITHE: DRAGONKIN"
	var left := int(tithe.get("bellsLeft", 12))
	if CityService.truthy(tithe.get("deferring")):
		return "YEAR %d DEFERRED AT ITS BELL" % int(tithe.get("year", 1))
	return "TITHE IN %d BELL%s" % [left, "" if left == 1 else "S"]


# ---------------------------------------------------------------- the left column: wards and facilities

func _build_left() -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.nine("ui/city_panel_stone", 5))
	p.position = Vector2(4, 24)
	p.size = Vector2(144, 322)
	add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	p.add_child(col)
	var map := _row("DUNMARROW", "ui/city_ward_gatewards", false, func() -> void: _go("map"))
	col.add_child(map)
	col.add_child(UiKit.label("WARDS", UiKit.STEEL, true))
	_wards = VBoxContainer.new()
	_wards.add_theme_constant_override("separation", 1)
	col.add_child(_wards)
	col.add_child(UiKit.label("FACILITIES", UiKit.STEEL, true))
	_facilities = VBoxContainer.new()
	_facilities.add_theme_constant_override("separation", 1)
	col.add_child(_facilities)


func _show_wards() -> void:
	for c in _wards.get_children():
		c.queue_free()
	for w: Dictionary in WARDS:
		var id := String(w["id"])
		if Characters.showcase and not bool(w["open"]):
			continue
		var b := _row(String(w["name"]).to_upper(), "ui/city_ward_" + id, ward == id and page != "map",
			func() -> void: _choose_ward(id), bool(w["open"]))
		b.tooltip_text = String(w["line"])
		_wards.add_child(b)
	_show_facilities()


func _show_facilities() -> void:
	for c in _facilities.get_children():
		c.queue_free()
	for f: Dictionary in FACILITIES:
		if String(f["ward"]) != ward:
			continue
		if Characters.showcase and String(f["panel"]).is_empty():
			continue
		var id := String(f["id"])
		var b := _row(String(f["name"]).to_upper(), String(f["icon"]), page == id, func() -> void: _go(id), not String(f["panel"]).is_empty())
		if String(f["panel"]).is_empty():
			b.tooltip_text = "Opens in a later milestone"
		_facilities.add_child(b)


func _choose_ward(id: String) -> void:
	ward = id
	_go("ward")


## A row button on city_row / city_row_selected with a 16 px icon.
func _row(words: String, icon_key: String, selected: bool, on_press: Callable, enabled: bool = true) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(134, 15)
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	for s: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var key := "ui/city_row_selected" if selected or s == "hover" or s == "pressed" or s == "hover_pressed" else "ui/city_row"
		var sb := UiKit.nine(key)
		sb.content_margin_left = 20
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		if s == "disabled":
			sb.modulate_color = Color(0.6, 0.6, 0.6)
		b.add_theme_stylebox_override(s, sb)
	b.add_theme_font_override("font", UiKit.font_small())
	b.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = words
	b.pressed.connect(on_press)
	var ic := UiKit.icon(icon_key, 12)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(4, 1)
	ic.size = Vector2(12, 12)
	ic.modulate = Color(1, 1, 1, 1.0 if enabled else 0.4)
	b.add_child(ic)
	return b


# ---------------------------------------------------------------- the centre: the map, a ward page, a panel

## Opens a page: "map", "ward", a facility id or a card page id.
func open_page(id: String) -> void:
	_go(id)


func _go(id: String) -> void:
	for f: Dictionary in FACILITIES:
		if String(f["id"]) == id:
			ward = String(f["ward"])
	page = id
	_show_wards()
	_show_page()


func _show_page() -> void:
	# The same panel again (after an action or a reload): rebuild it in place, keeping its tab.
	if _panel != null and is_instance_valid(_panel) and _panel is CityPanel and String(_panel.get_meta("page", "")) == page 			and String(view.get("state", "")) == "alive":
		(_panel as CityPanel).refresh()
		return
	if _panel != null:
		_panel.queue_free()
		_panel = null
	if view.is_empty() or view.get("class") == null:
		_panel = _notice("NO CHARACTER", "Dunmarrow is for a delver whose class is chosen. Roll one on the character screen.")
		return
	if String(view.get("state", "")) == "dead" and page != "wall":
		page = "wall" if _panel_script("wall_panel") != null else page
		if page != "wall":
			_panel = _notice("FALLEN", "This character is dead. Its estate waits for the heir's next character at the bank.")
			return
	if page == "map":
		_panel = WardMap.new()
		(_panel as WardMap).screen = self
		_centre.add_child(_panel)
		return
	if page == "ward":
		_panel = _ward_page()
		return
	var def := _page_def(page)
	var script := _panel_script(String(def.get("panel", "")))
	if script == null:
		_panel = _notice(String(def.get("name", page)).to_upper(), "This panel comes with %s." % String(def.get("task", "a later task")))
		return
	if String(view.get("state", "")) == "descent" and page != "wall":
		_panel = _notice("IN THE HOLLOW", "The character is in a descent. The city serves it again after Noonfall (C15: 409 in_descent).")
		return
	var panel := script.new() as CityPanel
	panel.screen = self
	var args := OS.get_cmdline_user_args()
	var at := args.find("--city-tab")
	if at >= 0 and at + 1 < args.size() and not _tab_used:
		panel.tab = int(args[at + 1])
		_tab_used = true
	panel.set_meta("page", page)
	_centre.add_child(panel)
	_panel = panel
	panel.refresh()


func _page_def(id: String) -> Dictionary:
	for f: Dictionary in FACILITIES + CARD_PAGES:
		if String(f["id"]) == id:
			return f
	return {}


func _panel_script(name: String) -> Script:
	if name.is_empty():
		return null
	var path := "res://scenes/city/%s.gd" % name
	return load(path) as Script if ResourceLoader.exists(path) else null


func _notice(head: String, line: String) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_centre.add_child(col)
	col.add_child(UiKit.label(head, UiKit.WHITE))
	var l := UiKit.label(line, UiKit.ICE, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(290, 0)
	col.add_child(l)
	return col


func _ward_page() -> Control:
	var w: Dictionary = {}
	for x: Dictionary in WARDS:
		if String(x["id"]) == ward:
			w = x
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_centre.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	head.add_child(UiKit.icon("ui/city_ward_" + ward, 16))
	head.add_child(UiKit.label(String(w.get("name", "")).to_upper(), UiKit.WHITE))
	var line := UiKit.label(String(w.get("line", "")), UiKit.ICE, true)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(290, 0)
	col.add_child(line)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	col.add_child(grid)
	for f: Dictionary in FACILITIES:
		if String(f["ward"]) != ward:
			continue
		if Characters.showcase and String(f["panel"]).is_empty():
			continue
		var id := String(f["id"])
		var card := Button.new()
		card.custom_minimum_size = Vector2(146, 34)
		card.disabled = String(f["panel"]).is_empty()
		card.text = ""
		card.pressed.connect(func() -> void: _go(id))
		grid.add_child(card)
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 6
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(h)
		h.add_child(UiKit.icon(String(f["icon"]), 16))
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", 0)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(words)
		words.add_child(UiKit.label(String(f["name"]).to_upper(), UiKit.WHITE if not card.disabled else UiKit.STEEL, true))
		if not Characters.showcase:
			words.add_child(UiKit.label("LATER" if card.disabled else String(f["task"]), UiKit.STEEL, true))
	if not living():
		col.add_child(UiKit.label("THE SERVICES NEED A LIVING CHARACTER OUT OF THE HOLLOW.", UiKit.FLAME, true))
	return col


# ---------------------------------------------------------------- the right: the character card

func _show_card() -> void:
	for c in _card.get_children():
		c.queue_free()
	if view.is_empty() or view.get("class") == null:
		_card.add_child(UiKit.label("NO CHARACTER", UiKit.WHITE))
		_card_button("Character screen", func() -> void: closed.emit("character"))
		_card_button("Title", func() -> void: closed.emit("title"))
		return
	var race := String(view.get("race", ""))
	var cls := String(view.get("class", ""))
	var dead := String(view.get("state", "")) == "dead"
	var top := HBoxContainer.new()
	_card.add_child(top)
	var face := TextureRect.new()
	face.texture = UiKit.face(race, cls, int(view.get("look", 0)), dead)
	face.custom_minimum_size = Vector2(22, 22)
	top.add_child(face)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	top.add_child(names)
	names.add_child(UiKit.label(String(view.get("name", "")), UiKit.WHITE))
	names.add_child(UiKit.label("%s %s  L%d" % [String(Content.race(race).get("name", race)).to_upper(),
		String(Content.class_def(cls).get("name", cls)).to_upper(), int(view.get("level", 1))], UiKit.ICE, true))
	if dead:
		_card.add_child(UiKit.label("FALLEN", UiKit.SIGNAL))
	elif String(view.get("state", "")) == "descent":
		_card.add_child(UiKit.label("IN THE HOLLOW", UiKit.FLAME, true))
	var bal := HBoxContainer.new()
	_card.add_child(bal)
	bal.add_child(UiKit.icon("icons/noonshard", 12))
	bal.add_child(UiKit.label(CityItems.shards(int(state.get("balance", 0))), UiKit.LANTERN))
	_card.add_child(UiKit.label("EARNED %s  /  MARKED %s" % [CityItems.shards(int(state.get("earned", 0))),
		CityItems.shards(int(state.get("marked", 0)))], UiKit.STEEL, true))
	var tithe: Dictionary = state.get("tithe", {}) if state.get("tithe") is Dictionary else {}
	if not tithe.is_empty():
		var t := UiKit.label("YEAR %d  /  BELL %d OF %d" % [int(tithe.get("year", 1)), int(tithe.get("bellsEntered", 0)),
			int(tithe.get("dueAt", 12))], UiKit.ICE, true)
		_card.add_child(t)
		var tl := UiKit.label(tithe_words(tithe), UiKit.SIGNAL if tithe.get("debt") is Dictionary or bool(tithe.get("barred", false)) else UiKit.LANTERN, true)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.custom_minimum_size = Vector2(150, 0)
		_card.add_child(tl)
	var heir := String(state.get("heir", ""))
	if not heir.is_empty():
		var own := heir == Characters.public_key or (CityService.is_mock() and heir == CityService.mock.wallet)
		_card.add_child(UiKit.label("HEIR  " + ("THIS WALLET" if own else UiKit.short(heir)), UiKit.ICE, true))
	_card.add_child(UiKit.label("BOARD %s A BELL, TAKEN AT NOONFALL" % CityItems.shards(int(state.get("board", 400))), UiKit.STEEL, true))
	var sep := HSeparator.new()
	_card.add_child(sep)
	for p: Dictionary in CARD_PAGES:
		var id := String(p["id"])
		var b := _row(String(p["name"]).to_upper(), String(p["icon"]), page == id, func() -> void: _go(id), living())
		b.custom_minimum_size = Vector2(154, 15)
		_card.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card.add_child(spacer)
	if Characters.showcase and living():
		var down := _card_button("Descend: the Lantern Caves", func() -> void: closed.emit("gate"))
		down.tooltip_text = "Floor 1 with a party of bot delvers, as this character's class"
		down.add_theme_color_override("font_color", UiKit.LANTERN)
		var pass_bell := _card_button("Let a Bell pass", _mock_bell)
		pass_bell.tooltip_text = "One Bell's settlement: a 4,500-shard haul, the board and the Tithe at its Bell"
	elif CityService.is_mock() and living():
		var bell := _card_button("Mock: play a Bell", _mock_bell)
		bell.tooltip_text = "OFFLINE MOCK: one Bell's settlement (a 4,500-shard haul, board, the Tithe at its Bell)"
		bell.add_theme_color_override("font_color", UiKit.LANTERN)
	if not Characters.showcase:
		_card_button("To the gate: party board", func() -> void: closed.emit("gate"))
	var row := HBoxContainer.new()
	_card.add_child(row)
	for pair: Array in [["Sheet", "character"], ["Title", "title"]]:
		var target := String(pair[1])
		var b := Button.new()
		b.text = String(pair[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: closed.emit(target))
		row.add_child(b)


func _card_button(words: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.pressed.connect(on_press)
	_card.add_child(b)
	return b


func _mock_bell() -> void:
	_status.text = "A BELL PASSES..." if Characters.showcase else "OFFLINE MOCK: SETTLING A BELL..."
	var res: Dictionary = await CityService.mock_bell(String(view.get("asset", "")), 4500)
	if not is_inside_tree():
		return
	_status.text = ("THE BELL HAS PASSED: THE HAUL IS IN, THE BOARD IS PAID" if Characters.showcase else "OFFLINE MOCK: BELL ENTERED AND SETTLED") if bool(res["ok"]) else CityService.words(res).to_upper()
	await reload()


# ---------------------------------------------------------------- pieces

## The gate bar on bell_gate_frame with one of the three fills.
class GateBar:
	extends Control
	var fraction: float = 0.0
	var fill: String = "ui/bell_fill_closing"

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(UiKit.nine("ui/bell_gate_frame"), r)
		var inner := r.grow(-2)
		var t := UiKit.tex(fill)
		if t != null:
			draw_texture_rect(t, Rect2(inner.position, Vector2(floorf(inner.size.x * clampf(fraction, 0.0, 1.0)), inner.size.y)), true)


## The Dunmarrow overview: the wards as a map, as tools/art/sheets/ui_mock_city.png draws it.
class WardMap:
	extends VBoxContainer
	var screen: CityScreen = null

	func _ready() -> void:
		add_theme_constant_override("separation", 4)
		var paper := PanelContainer.new()
		paper.add_theme_stylebox_override("panel", UiKit.nine("ui/city_panel_paper", 6))
		paper.custom_minimum_size = Vector2(300, 250)
		add_child(paper)
		var board := Control.new()
		paper.add_child(board)
		var head := UiKit.label("DUNMARROW", UiKit.BARK)
		head.position = Vector2(2, 0)
		board.add_child(head)
		_ward(board, "crownward", "CROWNWARD", Vector2(100, 16), Vector2(88, 20))
		for i in 4:
			_ward(board, "scales", "SCALE %d" % (i + 1), Vector2(2 + 72 * i, 52), Vector2(66, 20))
		_ward(board, "greenward", "GREENWARD", Vector2(2, 90), Vector2(88, 20))
		_ward(board, "ashlot", "ASHLOT", Vector2(198, 90), Vector2(88, 20))
		for i in 7:
			_ward(board, "gatewards", str(i + 1), Vector2(2 + 41 * i, 132), Vector2(36, 28), "ui/bell_gate_shut" if CityItems.bell_seconds() >= 300 else "ui/bell_gate_open")
		var lines := [
			"THE GATEWARDS: THE GATE, THE TEMPLE, THE GUILD DESK, SMITHIES",
			"THE SCALES: THE ASSAY HOUSE, THE BANK, THE BOARD, THE GUILD",
			"ACCESS: CROWNWARD NEEDS RENOWN 650 OR DRAGONKIN BLOOD",
			"YOU ARE IN THE FIRST GATEWARD. WARD TO WARD TAKES NO TIME.",
		]
		for i in lines.size():
			var l := UiKit.label(String(lines[i]), UiKit.INK, true)
			l.position = Vector2(2, 172 + 9 * i)
			board.add_child(l)
		var note := UiKit.label("Every minute here is a minute before the next Bell: choose, then go to the gate.", UiKit.ICE, true)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(296, 0)
		add_child(note)

	func _ward(board: Control, id: String, words: String, at: Vector2, size_px: Vector2, icon_key: String = "") -> void:
		var open := id in ["gatewards", "scales", "greenward"]
		var b := Button.new()
		b.position = at
		b.size = size_px
		b.disabled = not open
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", UiKit.font_small())
		b.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
		b.text = ("    " if icon_key.is_empty() else "") + words
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if not icon_key.is_empty():
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.icon = UiKit.tex(icon_key)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			var ic := UiKit.icon("ui/city_ward_" + id, 12)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.position = Vector2(4, 4)
			ic.size = Vector2(12, 12)
			b.add_child(ic)
		b.tooltip_text = "Renown 650 or Dragonkin blood" if id == "crownward" else ("The Lampless trade here" if id == "ashlot" else "")
		b.pressed.connect(func() -> void: screen._choose_ward(id))
		board.add_child(b)
