class_name Hud
extends CanvasLayer
## The in-run overlay (T-017): the local delver's health, stamina, soul and XP bars, the hotbar
## (essence slots on Q, E and C, the class active on R) with costs and cooldown sweeps, the rift
## clock, the party frames, the warden's bar with its phase marks, the cold meter, the toasts of
## the character moments, the death banner, and at the end the after-run screens (AfterRun).
## In a Bell descent the clock is the floor's (BellClock): the time left until the floor closes,
## counted from the Bell, amber at two minutes and red at one, a toll each second of the last ten
## (with the face pulsing as its visual twin), the next floor's close underneath, and Noonfall's
## banner from the sim's noonfall event.
## Under it all, Feedback draws the hit flash and the low-health pulse and says why a press did
## nothing; above the hotbar, Hints explains each control the first time its moment comes.
## It reads the Sim through the RunDriver's views and events and never writes to it.

signal after_run_closed(target: String)   ## "character" or "menu"

const ESSENCE_KEYS: Array[String] = ["Q", "E", "C"]
## The actions behind the three essence places and the class slot, in hotbar order.
const ESSENCE_ACTIONS: Array[String] = Hints.ESSENCE_ACTIONS
## The presses watched for their answer: the action, and the event that shows it was taken.
const ANSWERS := {"dodge": ["dodge"], "skill_3": ["active"], "skill_1": ["active"], "skill_2": ["active"],
		"skill_4": ["active"], "item_1": ["use", "use_refused", "rummage", "phial"],
		"item_2": ["use", "use_refused", "rummage", "phial"], "heavy_guard": ["attack_start", "guard_up", "attack_strike"]}
## Every control whose first use the playtest log times.
const WATCHED: Array[String] = ["move_up", "move_left", "move_down", "move_right", "attack", "heavy_guard", "dodge",
		"interact", "skill_1", "skill_2", "skill_3", "skill_4", "skill_page", "item_1", "item_2", "ping", "map"]
const ANSWER_TICKS := 3          # a press with no answer after this many ticks did nothing
## What a refused item use means, in words.
const USE_WORDS := {"moving": "STAND STILL TO USE IT", "cooldown": "NOT READY YET", "draught_wait": "TOO SOON FOR ANOTHER DRAUGHT",
		"damage": "A HIT BROKE IT OFF", "none_left": "NONE LEFT"}
const COLD_MAX := 1200
const NOONFALL_HOLD_S := 3.5      # Noonfall's banner holds this long before the after-run screen
## The status line's words where the table's id is not the word a player reads.
const STATUS_WORDS := {"root": "rooted", "heavy_poison": "heavy poison", "paralysis": "paralysed",
		"stun": "stunned", "pin": "pinned"}

var driver: RunDriver = null
## How the run is played, for the after-run screens: online (a relay run with a run id),
## practice (nothing is written), mock_write (OFFLINE MOCK: write to the mock character).
var online: bool = false
var practice: bool = true
var mock_write: bool = false
## An offline run main.gd can start again: the after-run screen offers Again.
var again: bool = false

var _root: Control
var _party_box: Control
var _frames: Array[PartyFrame] = []
var _hp: HudBar
var _stamina: HudBar
var _soul: HudBar
var _xp: HudBar
var _hp_text: Label
var _stamina_text: Label
var _soul_text: Label
var _xp_text: Label
var _status_text: Label
var _slots: Array[HotbarSlot] = []
var _class_slot: HotbarSlot
var _boss: Control
var _boss_bar: HudBar
var _boss_name: Label
var _boss_marks: Array[TextureRect] = []
var _boss_id: int = -1
var _boss_line: Label                    # under the boss bar: tolls, Reeling, the leash, the enrage; a warden's state
var _boss_state: Dictionary = {}         # the last boss_state: {monster, state, until}
var _oath: Dictionary = {}               # the Oath's break window: {monster, points, tick}
var _rift_meters: RiftMeters = null      # the Forsworn Curse and the miner's lamp (T-135)
var _lord_banner_ms: int = -100000       # when a lord's waking took the banner
var _clock: Control
var _clock_hand: TextureRect
var _clock_text: Label
var _clock_face: TextureRect
var _next_text: Label
var _rift_line: Label           # inside an open rift: the collapse countdown, or the rift's stay
var _rift_text: Label
var _floor_name: String = ""
var _cold: Control
var _gear: Control                       # the 150-tick gear change channel (T-104)
var _hunger: Control                     # satiety and its state (T-107)
var _hunger_fill: HudBar
var _hunger_text: Label
var _items: Array[Control] = []          # ITEM_1 and ITEM_2: the button's stack, its count, the use bar
var _gear_fill: HudBar
var _gear_text: Label
var _cold_fill: HudBar
var _cold_text: Label
var _toasts: VBoxContainer
var _banner: Control
var _death: Control
var _flags: Label
var _after: AfterRun = null
var _last_hit: Dictionary = {}           # the last hit on the local delver: amount, by, hp before
var _telegraph_at: Dictionary = {}       # monster id -> tick its last telegraph started
var _moments: Array[Dictionary] = []     # WorldView moments not yet shown: {kind, info}
var _world: WorldView = null
var _minimap: Minimap = null
var _hints: Hints
var _feedback: Feedback
var _plates: Array[Panel] = []           # dark backings under the vitals and the hotbar: readable on snow
var _pending: Array[Dictionary] = []     # presses waiting for their answer: {action, tick, page}
var _keys_version: int = -1
var _tick: int = 0
var _gathering: Dictionary = {}          # this tick's horns and growing packs: kind -> [zones]


func bind(run_driver: RunDriver) -> void:
	driver = run_driver
	driver.started.connect(_on_started)
	driver.ticked.connect(_on_ticked)
	driver.ended.connect(_on_ended)
	driver.failed.connect(_on_failed)
	if driver.has_signal("desynced"):
		driver.connect("desynced", _on_desynced)
	if driver.sim != null:
		_on_started(driver.sim)


## The character moments come from the world view (WorldView.moment), which has already picked
## the ones the local slot may see; the HUD draws their toasts, so the world's own are switched off.
func bind_world(world: WorldView) -> void:
	_world = world
	world.world_toasts = false
	_minimap = Minimap.new()
	_minimap.world = world
	_minimap.local_slot = driver.local_slot if driver != null else 0
	_minimap.big = OS.get_cmdline_user_args().has("--map")     # screenshots: the whole map open
	_root.add_child(_minimap)
	_layout()
	world.moment.connect(func(kind: String, info: Dictionary) -> void: _moments.append({"kind": kind, "info": info}))


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_feedback = Feedback.new()
	_root.add_child(_feedback)
	for k in 2:
		var plate := Panel.new()
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_theme_stylebox_override("panel", UiKit.flat(Color(UiKit.INK, 0.55), Color(0, 0, 0, 0), 0, 0))
		_root.add_child(plate)
		_plates.append(plate)
	_build_party()
	_build_vitals()
	_build_hotbar()
	_build_boss()
	_build_clock()
	_build_cold()
	_build_gear()
	_build_hunger()
	_build_items()
	_rift_meters = RiftMeters.new()
	_root.add_child(_rift_meters)
	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.add_theme_constant_override("separation", 2)
	_root.add_child(_toasts)
	_flags = UiKit.hud_label("", UiKit.SIGNAL)
	_root.add_child(_flags)
	_hints = Hints.new()
	_root.add_child(_hints)
	_root.resized.connect(_layout)
	_layout()


## Esc opens sound and screen (the mixer and the shake toggle); the run goes on underneath.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE and _after == null:
		get_viewport().set_input_as_handled()
		var panel := OptionsPanel.open(_root)
		if again and practice and not online and not mock_write:
			# An offline practice run writes nothing: it can be left at any moment.
			panel.add_leave("Leave the run", func() -> void: after_run_closed.emit("menu"))
	elif event.is_action_pressed("map") and not event.is_echo() and _minimap != null and _minimap.visible and _after == null:
		# M: the whole map of the rooms seen this Bell, across the middle; M again closes it.
		get_viewport().set_input_as_handled()
		_minimap.big = not _minimap.big
		_layout()


## Every press of a control, before the run takes it: the hint waiting on it goes, the playtest log
## times its first use, and a press the run will answer with an event is watched for that answer.
func _input(event: InputEvent) -> void:
	if _after != null or driver == null or driver.sim == null or event.is_echo() or InputCapture.suspended > 0:
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton
			or event is InputEventJoypadMotion or event is InputEventAction):
		return
	for action: String in WATCHED:
		if not InputMap.has_action(action) or not event.is_action_pressed(action):
			continue
		_hints.used(action)
		PlaytestLog.control_used(action, driver.sim.tick)
		if ANSWERS.has(action):
			_pending.append({"action": action, "tick": driver.sim.tick, "page": Input.is_action_pressed("skill_page")})


# ---------------------------------------------------------------- building

func _build_party() -> void:
	_party_box = Control.new()
	_party_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party_box.position = Vector2(6, 6)
	_root.add_child(_party_box)


func _build_vitals() -> void:
	_hp = HudBar.make("ui/hud_fill_health", 128)
	_stamina = HudBar.make("ui/hud_fill_stamina", 104)
	_soul = HudBar.make("ui/hud_fill_soul", 104)
	_hp_text = UiKit.hud_label("", UiKit.WHITE)
	_stamina_text = UiKit.hud_label("", UiKit.ICE)
	_soul_text = UiKit.hud_label("", UiKit.SOUL_LIGHT)
	_status_text = UiKit.hud_label("", UiKit.LANTERN)
	for c: Control in [_hp, _stamina, _soul, _hp_text, _stamina_text, _soul_text, _status_text]:
		_root.add_child(c)


func _build_hotbar() -> void:
	for i in ESSENCE_KEYS.size():
		var s := HotbarSlot.new()
		s.key_text = ESSENCE_KEYS[i]
		_root.add_child(s)
		_slots.append(s)
	_class_slot = HotbarSlot.new()
	_class_slot.key_text = "R"
	_root.add_child(_class_slot)
	_xp = HudBar.make("ui/hud_fill_xp", 150)
	_root.add_child(_xp)
	_xp_text = UiKit.hud_label("", UiKit.RIME)
	_root.add_child(_xp_text)


func _build_boss() -> void:
	_boss = Control.new()
	_boss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss.visible = false
	_root.add_child(_boss)
	_boss_bar = HudBar.make("ui/hud_boss_fill", 240, 14)
	_boss_bar.frame_key = "ui/hud_boss_frame"
	_boss_bar.fill_margins = Vector4i(9, 4, 9, 4)
	_boss.add_child(_boss_bar)
	_boss_name = UiKit.hud_label("", UiKit.WHITE, false)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.size = Vector2(240, 10)
	_boss_name.position = Vector2(0, 16)
	_boss.add_child(_boss_name)
	_boss_line = UiKit.hud_label("", UiKit.LANTERN)
	_boss_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_line.size = Vector2(240, 8)
	_boss_line.position = Vector2(0, 28)
	_boss.add_child(_boss_line)


func _build_clock() -> void:
	_clock = Control.new()
	_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_clock)
	_clock_face = UiKit.icon("ui/hud_rift_clock", 32)
	_clock.add_child(_clock_face)
	_clock_hand = UiKit.icon("ui/hud_rift_clock_hand", 32)
	_clock_hand.pivot_offset = Vector2(16, 16)
	_clock.add_child(_clock_hand)
	_clock_text = UiKit.hud_label("00:00", UiKit.WHITE)
	_clock_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_text.size = Vector2(48, 8)
	_clock_text.position = Vector2(-8, 34)
	_clock_text.pivot_offset = Vector2(24, 4)
	_clock.add_child(_clock_text)
	_next_text = UiKit.hud_label("", UiKit.ICE)
	_next_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next_text.size = Vector2(120, 8)
	_next_text.position = Vector2(-86, 44)
	_clock.add_child(_next_text)
	_rift_line = UiKit.hud_label("", UiKit.SIGNAL)
	_rift_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rift_line.size = Vector2(160, 8)
	_rift_line.position = Vector2(-126, 54)
	_clock.add_child(_rift_line)
	_rift_text = UiKit.hud_label("", UiKit.ICE)
	_rift_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rift_text.size = Vector2(120, 8)
	_rift_text.position = Vector2(-124, 4)
	_clock.add_child(_rift_text)


func _build_cold() -> void:
	_cold = Control.new()
	_cold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cold.visible = false
	_root.add_child(_cold)
	_cold_fill = HudBar.make("ui/hud_fill_cold", 80, 12)
	_cold_fill.frame_key = "ui/hud_cold_meter"
	_cold_fill.fill_margins = Vector4i(13, 4, 3, 4)
	_cold.add_child(_cold_fill)
	_cold_text = UiKit.hud_label("WARM", UiKit.FROST)
	_cold_text.position = Vector2(14, -9)
	_cold.add_child(_cold_text)


## The gear change channel (Equipment Tiers rule 12, C1 M3 `gear_change`): changing a piece in
## the Hollow is 150 ticks standing still, broken by damage and refused if the audit would fail.
func _build_gear() -> void:
	_gear = Control.new()
	_gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gear.visible = false
	_root.add_child(_gear)
	_gear_fill = HudBar.make("ui/hud_fill_xp", 100, 8)
	_gear.add_child(_gear_fill)
	_gear_text = UiKit.hud_label("CHANGING GEAR", UiKit.LANTERN)
	_gear_text.position = Vector2(0, -9)
	_gear.add_child(_gear_text)


## Hunger (Light and Hunger): 1,000 satiety at every start, 1 less each second; Hungry at 250 or
## less, Starving at 0. The bar sits under the soul bar's words.
func _build_hunger() -> void:
	_hunger = Control.new()
	_hunger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hunger)
	var icon := UiKit.icon("icons/ration", 10)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size = Vector2(10, 10)
	icon.position = Vector2(0, -1)
	_hunger.add_child(icon)
	_hunger_fill = HudBar.make("ui/hud_fill_xp", 56, 8)
	_hunger_fill.position = Vector2(12, 0)
	_hunger.add_child(_hunger_fill)
	_hunger_text = UiKit.hud_label("FED", UiKit.VENOM)
	_hunger_text.position = Vector2(71, 0)
	_hunger.add_child(_hunger_text)


## The two item buttons (C9 M3 `button`, T-080): the stack each holds with its count, the key,
## and the draught's stagger or the ration's channel while it is used.
func _build_items() -> void:
	for b in 2:
		var slot := Control.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.custom_minimum_size = Vector2(HotbarSlot.SIZE, HotbarSlot.SIZE)
		slot.size = slot.custom_minimum_size
		var frame := Panel.new()
		frame.add_theme_stylebox_override("panel", UiKit.nine("ui/hud_hotbar_slot"))
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(frame)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		icon.position = Vector2(HotbarSlot.SIZE / 2.0 - 8.0, HotbarSlot.SIZE / 2.0 - 8.0)
		icon.size = Vector2(16, 16)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		var key := UiKit.hud_label(str(b + 1), UiKit.ICE)
		key.position = Vector2(2, 1)
		slot.add_child(key)
		var count := UiKit.hud_label("", UiKit.WHITE)
		count.name = "Count"
		count.position = Vector2(HotbarSlot.SIZE - 9, HotbarSlot.SIZE - 8)
		slot.add_child(count)
		var use := ColorRect.new()
		use.name = "Use"
		use.color = Color(UiKit.LANTERN, 0.8)
		use.position = Vector2(2, HotbarSlot.SIZE - 3)
		use.size = Vector2(0, 2)
		use.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(use)
		_root.add_child(slot)
		_items.append(slot)


func _show_items(d: Delver) -> void:
	for b in 2:
		var slot := _items[b]
		var id := d.buttons[b] if b < d.buttons.size() else ""
		var n := 0
		for st: Dictionary in d.pack:
			if String(st.get("id", "")) == id:
				n += int(st.get("count", 0))
		var icon := slot.get_node("Icon") as TextureRect
		icon.texture = UiKit.tex(CityItems.icon_key({"id": id})) if not id.is_empty() else null
		icon.modulate = Color(1, 1, 1, 1.0 if n > 0 else 0.35)
		(slot.get_node("Count") as Label).text = str(n) if not id.is_empty() else ""
		var use := slot.get_node("Use") as ColorRect
		var busy := not d.using.is_empty() and d.using == id and d.use_ticks > 0
		use.size = Vector2((HotbarSlot.SIZE - 4) * clampf(float(d.use_ticks) / 60.0, 0.0, 1.0) if busy else 0.0, 2)


func _show_hunger(d: Delver) -> void:
	_hunger_fill.set_value(d.satiety, Delver.SATIETY_MAX)
	var words: Array[String] = ["FED", "HUNGRY", "STARVING"]
	var colours: Array[Color] = [UiKit.VENOM, UiKit.FLAME, UiKit.SIGNAL]
	var h := clampi(d.hunger, 0, 2)
	_hunger_text.text = words[h]
	_hunger_text.add_theme_color_override("font_color", colours[h])
	_hunger.modulate.a = 1.0 if h == 0 else (0.6 + 0.4 * absf(sin(Time.get_ticks_msec() / 250.0)))


func _layout() -> void:
	var w := _root.size.x if _root.size.x > 0 else 640.0
	var h := _root.size.y if _root.size.y > 0 else 360.0
	_hp.position = Vector2(8, h - 42)
	_stamina.position = Vector2(8, h - 31)
	_soul.position = Vector2(8, h - 20)
	_hp_text.position = Vector2(140, h - 42)
	_stamina_text.position = Vector2(116, h - 31)
	_soul_text.position = Vector2(116, h - 20)
	_status_text.position = Vector2(8, h - 52)
	var bar_w := (ESSENCE_KEYS.size() + 1) * (HotbarSlot.SIZE + 2) + 6
	var x0 := floorf((w - bar_w) / 2.0)
	for i in _slots.size():
		_slots[i].position = Vector2(x0 + i * (HotbarSlot.SIZE + 2), h - 52)
	_class_slot.position = Vector2(x0 + _slots.size() * (HotbarSlot.SIZE + 2) + 6, h - 52)
	_xp.position = Vector2(floorf(w / 2.0 - 75), h - 12)
	_xp_text.position = Vector2(floorf(w / 2.0 + 80), h - 12)
	_boss.position = Vector2(floorf(w / 2.0 - 120), 8)
	_clock.position = Vector2(w - 38, 6)
	if _minimap != null:
		var box := _minimap.area()
		_minimap.size = box
		_minimap.position = Vector2(floorf((w - box.x) / 2.0), floorf((h - box.y) / 2.0) - 10) if _minimap.big 				else Vector2(w - box.x - 5, 62)
	_cold.position = Vector2(w - 92, h - 20)
	_gear.position = Vector2(floorf(w / 2.0 - 50), h - 74)
	_hunger.position = Vector2(8, h - 62)
	if _rift_meters != null:
		_rift_meters.position = Vector2(8, h - 82)
	var bar_end := x0 + _slots.size() * (HotbarSlot.SIZE + 2) + 6 + HotbarSlot.SIZE + 8
	for b in _items.size():
		_items[b].position = Vector2(bar_end + b * (HotbarSlot.SIZE + 2), h - 52)
	# The backings: the vitals at the left, the hotbar, items and XP in the middle.
	_plates[0].position = Vector2(4, h - 66)
	_plates[0].size = Vector2(176, 62)
	var mid_left := minf(x0, floorf(w / 2.0 - 75)) - 4.0
	var mid_right := maxf(bar_end + _items.size() * (HotbarSlot.SIZE + 2), floorf(w / 2.0 + 80) + 64.0) + 2.0
	_plates[1].position = Vector2(mid_left, h - 54)
	_plates[1].size = Vector2(mid_right - mid_left, 52)
	_toasts.position = Vector2(floorf(w / 2.0 - 70), 46)
	_toasts.size = Vector2(140, 0)
	_flags.position = Vector2(floorf(w / 2.0 - 100), h - 70)
	_hints.position = Vector2(0, h - 100)
	_hints.size = Vector2(w, 16)
	_hints._place()


# ---------------------------------------------------------------- the run

func _on_started(sim: Sim) -> void:
	for f in _frames:
		f.queue_free()
	_frames.clear()
	for d in sim.delvers:
		var f := PartyFrame.new()
		_party_box.add_child(f)
		f.position = Vector2(0, d.slot * (PartyFrame.H + 3))
		f.setup(d, d.slot == driver.local_slot)
		_frames.append(f)
	var rift_name := String(sim.rift.get("name", ""))
	if sim.bell_descent():
		rift_name = String(Content.floor_by_number(sim.floor).get("name", "Floor %d" % sim.floor))
	_floor_name = rift_name.to_upper()
	_rift_text.text = _floor_name
	_cold.visible = not sim.hypothermia().is_empty()
	if sim.bell_descent() and sim.tick == 0:
		_show_objective.call_deferred(sim)
	_on_ticked(sim)


func _on_ticked(sim: Sim) -> void:
	if driver == null:
		return
	_tick = sim.tick
	for e: Dictionary in sim.events:
		_on_event(sim, e)
	_answer_presses(sim)
	_hints.watch(sim, driver.local_slot, _world)
	if _keys_version != InputCapture.version:
		_keys_version = InputCapture.version
		_show_keys()
	# Moments after the tick's hits, so a death reads the hit that caused it whichever of the
	# world view and the HUD hears the tick first.
	var moments := _moments
	_moments = []
	for m: Dictionary in moments:
		_on_moment(sim, String(m["kind"]), m["info"])
	_show_gathering()
	for i in mini(_frames.size(), sim.delvers.size()):
		_frames[i].refresh(sim.delvers[i])
	if driver.local_slot < sim.delvers.size():
		_show_local(sim, sim.delvers[driver.local_slot])
	_show_boss(sim)
	_show_clock(sim)
	if sim.bell_descent() and BellClock.tolls(BellClock.ticks_left(sim)):
		_toll()


func _show_local(sim: Sim, d: Delver) -> void:
	_hp.set_value(d.hp, d.max_hp)
	_feedback.health(d.hp, d.max_hp)
	var low := d.alive() and d.hp * 100 < d.max_hp * Feedback.LOW_PCT
	var beat := 0.65 + 0.35 * absf(sin(Time.get_ticks_msec() / 180.0))
	_hp.modulate = Color(1.0, beat, beat) if low else Color.WHITE
	_hp_text.add_theme_color_override("font_color", UiKit.SIGNAL if low else UiKit.WHITE)
	_stamina.set_value(d.stamina(), d.max_stamina)
	_stamina.modulate = Color(1.0, beat, beat) if d.winded else Color.WHITE
	_soul.set_value(d.soul, d.max_soul)
	_hp_text.text = "%d/%d" % [d.hp, d.max_hp]
	# Short of a roll's stamina before winded: said in lantern, so the empty roll is no surprise.
	var short := not d.winded and d.stamina() < sim.dodge_cost(d)
	_stamina_text.text = "%d/%d" % [d.stamina(), d.max_stamina] + ("  WINDED" if d.winded else ("  NO ROLL" if short else ""))
	_stamina_text.add_theme_color_override("font_color", UiKit.SIGNAL if d.winded else (UiKit.LANTERN if short else UiKit.ICE))
	_soul_text.text = "SOUL %d/%d" % [d.soul, d.max_soul]
	# XP towards the next level
	var lvl := d.level
	var lo := 0 if lvl <= 1 else Delver.XP_TABLE[lvl - 2]
	if lvl >= Delver.MAX_LEVEL:
		_xp.set_value(1, 1)
		_xp_text.text = "LV %d  %d XP" % [lvl, d.xp]
	else:
		var hi := Delver.XP_TABLE[lvl - 1]
		_xp.set_value(d.xp - lo, hi - lo)
		_xp_text.text = "LV %d  %d/%d XP" % [lvl, d.xp, hi]
	# statuses, from the sim's one table (Status, statuses.json) in its number order
	var tags: PackedStringArray = []
	for r: Dictionary in Status.rows():
		var id := String(r["id"])
		if not d.st.has(id):
			continue
		var word := String(STATUS_WORDS.get(id, id.replace("_", " "))).to_upper()
		var n := d.st.count(id)
		tags.append(word + (" x%d" % n if String(r.get("stack", "")) == "stacks" and n > 1 else ""))
	if d.curses > 0:
		tags.append("WITHERED %d" % d.curses if d.curses >= 15 else "CURSED %d" % d.curses)
	_status_text.text = "  ".join(tags)
	_show_hotbar(d)
	_show_cold(sim, d)
	_show_gear(d)
	_show_hunger(d)
	_show_items(d)
	_rift_meters.show_delver(sim, d)


func _show_hotbar(d: Delver) -> void:
	# The sim's bound essence actives (Delver.bar, in place order) and their cooldowns
	# (Delver.bar_cd): Q, E and C show places 1 to 3, or 4 to 6 while the page key is held.
	# Essence actives cost soul power. A place with nothing bound is shut until its slot opens.
	var page := Delver.BAR_KEYS.size() if Input.is_action_pressed("skill_page") else 0
	var colours := {}
	for e: Dictionary in d.held_essences():
		colours[String(e["id"])] = String(e["colour"])
	for i in _slots.size():
		var place := page + i
		if place >= d.bar.size():
			_slots[i].show_state("", "", 0, 0, place >= d.level, false, Color(0, 0, 0, 0))
			continue
		var bound: Dictionary = d.bar[place]
		var act: Dictionary = bound.get("active", {})
		var cost := int(act.get("cost", 0))
		var left := d.bar_cd[place] if place < d.bar_cd.size() else 0
		var colour := String(colours.get(String(bound.get("essence", "")), ""))
		_slots[i].show_state("icons/" + String(act.get("id", bound.get("essence", ""))), str(cost) if cost > 0 else "", left,
				int(act.get("cooldown", 0)), false, d.soul < cost or not d.alive(),
				UiKit.ESSENCE_COLOURS.get(colour, UiKit.WHITE))
	var a := d.active
	var acost := int(a.get("cost", 0))
	var pay := d.stamina() if String(a.get("resource", "stamina")) == "stamina" else d.soul
	_class_slot.show_state("icons/" + d.active_id(), str(acost), d.active_cd, int(a.get("cooldown", 0)), false,
			d.winded or pay < acost or not d.alive(), Color(0, 0, 0, 0))


## Hypothermia, only where the rift has a cold table (the Rimehollow): the stacks and the stage.
## The field meter (T-051's frame, fields.json): hypothermia where the place has it, its stage's word.
## The channel's progress, read from the delver once the sim has it (T-084): the ticks left of
## the 150, under whichever name T-084 gives it. Hidden while the sim has no channel.
const GEAR_TICKS := 150


func _show_gear(d: Delver) -> void:
	var left := -1
	for field: String in ["gear_ticks", "gear_change_ticks", "change_ticks"]:
		var v: Variant = d.get(field)
		if v is int:
			left = int(v)
			break
	_gear.visible = left > 0
	if left > 0:
		_gear_fill.set_value(GEAR_TICKS - left, GEAR_TICKS)
		_gear_text.text = "CHANGING GEAR: STAND STILL  %d" % ceili(left / 30.0)


func _show_cold(sim: Sim, d: Delver) -> void:
	var table: Dictionary = sim.hypothermia()
	_cold.visible = not table.is_empty()
	if table.is_empty():
		return
	_cold_fill.set_value(d.cold, int(table.get("max", COLD_MAX)))
	_cold_text.text = String(sim.cold_stage(d).get("name", "warm")).to_upper()


func _show_boss(sim: Sim) -> void:
	var boss: Monster = null
	for m in sim.monsters:
		if m.role == "warden" or m.role == "lord":
			if boss == null or m.alive():
				boss = m
	if boss == null:
		_boss.visible = false
		return
	_boss.visible = true
	_boss_bar.set_value(boss.hp, boss.max_hp)
	var line := boss_line(sim, boss, _boss_state, _oath)
	_boss_line.text = String(line["text"])
	_boss_line.add_theme_color_override("font_color", line["colour"])
	_boss_bar.modulate = Color(1.0, 0.85, 0.55) if boss.role == "lord" and boss.l_reeling > 0 else Color.WHITE
	if boss.id != _boss_id:
		_boss_id = boss.id
		_boss_name.text = String(boss.def.get("name", boss.kind)).to_upper()
		for mk in _boss_marks:
			mk.queue_free()
		_boss_marks.clear()
		# A mark at each phase's threshold (monsters.json phases[k].from_pct; the first is 100).
		var phases: Array = boss.def.get("phases", [])
		for p: Variant in phases:
			var pct := int((p as Dictionary).get("from_pct", (p as Dictionary).get("below_pct", 100))) if p is Dictionary else int(p)
			if pct >= 100 or pct <= 0:
				continue
			var mk := UiKit.icon("ui/hud_phase_mark", 5)
			mk.custom_minimum_size = Vector2(5, 14)
			mk.size = Vector2(5, 14)
			mk.position = Vector2(9 + floorf(222.0 * pct / 100.0) - 2, 0)
			_boss.add_child(mk)
			_boss_marks.append(mk)


func _show_clock(sim: Sim) -> void:
	if sim.bell_descent():
		_show_floor_clock(sim)
		return
	var total := sim.time_limit
	var left := maxi(0, sim.time_limit - sim.tick)
	if sim.spoils_end > 0:
		total = Sim.SPOILS_TICKS
		left = maxi(0, sim.spoils_end - sim.tick)
	_clock_text.text = UiKit.clock(left)
	_clock_text.add_theme_color_override("font_color", UiKit.SIGNAL if left < 900 and sim.spoils_end == 0 else UiKit.WHITE)
	_clock_hand.rotation = TAU * (1.0 - float(left) / float(maxi(1, total)))


## The line under a boss's bar (T-135, T-136): a floor lord's Reeling, the leash counting down
## while the party is out of its arena, its tolls against the 40% cap and the enrage after its first
## hit; a warden's state (Exposed, Hallowed) and the Oath's break window.
static func boss_line(sim: Sim, boss: Monster, state: Dictionary, oath: Dictionary) -> Dictionary:
	var parts: PackedStringArray = []
	var colour := UiKit.LANTERN
	if boss.role == "lord":
		var meta := Content.lord(Content.lord_of_monster(boss.kind))
		if boss.l_reeling > 0:
			parts.append("REELING %dS" % ceili(boss.l_reeling / 30.0))
			colour = UiKit.VENOM
		if boss.l_outside > 0:
			var leash := int(meta.get("leash", 300))
			parts.append("LEASH %dS" % ceili(maxi(0, leash - boss.l_outside) / 30.0))
			colour = UiKit.SIGNAL
		var cap := int((meta.get("tolls", {}) as Dictionary).get("cap", 40))
		parts.append("TOLLS %d/%d%%" % [boss.l_tolls, cap])
		if boss.l_first_hit >= 0:
			var left := int(meta.get("enrage", 12600)) - (sim.tick - boss.l_first_hit)
			parts.append("ENRAGED" if left <= 0 else "ENRAGE " + UiKit.clock(left))
			if left <= 0:
				colour = UiKit.SIGNAL
		return {"text": "  /  ".join(parts), "colour": colour}
	if int(state.get("monster", -1)) == boss.id and int(state.get("until", 0)) > sim.tick:
		var word := String(state.get("state", "")).to_upper()
		parts.append("%s %ds" % [word, ceili((int(state["until"]) - sim.tick) / 30.0)])
		colour = UiKit.VENOM if word == "EXPOSED" else UiKit.LANTERN
	if int(oath.get("monster", -1)) == boss.id and sim.tick - int(oath.get("tick", 0)) < 120:
		if bool(oath.get("broken", false)):
			parts.append("THE OATH IS BROKEN")
			colour = UiKit.VENOM
		elif int(oath.get("needed", 0)) > 0:
			parts.append("BREAK THE OATH: %d OF %d BLOWS" % [int(oath.get("points", 0)), int(oath["needed"])])
		else:
			parts.append("THE OATH: %d BLOWS" % int(oath.get("points", 0)))
	return {"text": "  /  ".join(parts), "colour": colour}


## A Bell descent's clock (C1, C12): the time left on the floor, counted from the Bell; the hand
## turns with the Bell's own time since the ring.
func _show_floor_clock(sim: Sim) -> void:
	var left := BellClock.ticks_left(sim)
	_clock_text.text = UiKit.clock(left)
	var colour := UiKit.WHITE
	match BellClock.stage(left):
		"amber":
			colour = UiKit.LANTERN
		"red":
			colour = UiKit.SIGNAL
	_clock_text.add_theme_color_override("font_color", colour)
	_clock_hand.rotation = TAU * float(sim.bell_offset + sim.tick) / float(maxi(1, sim.close_tick))
	var next := BellClock.next_ticks_left(sim)
	_next_text.text = "NEXT FLOOR " + UiKit.clock(next) if next > 0 else ""
	_rift_line.text = rift_line(sim)
	if _minimap != null and not _minimap.big:
		_minimap.position.y = 62.0 + (10.0 if not _rift_line.text.is_empty() else 0.0)


## Inside an open rift (T-076): the time until the collapse begins (the room budget or the seal,
## plus the enrage time), then each pulse's fixed damage; after the clear, how long the rift stays.
static func rift_line(sim: Sim) -> String:
	if sim.rift_now == 0 or sim.rift_runs.is_empty():
		return ""
	var run: Dictionary = sim.rift_runs[sim.rift_runs.size() - 1]
	if int(run.get("clearTick", 0)) > 0:
		return "THE RIFT CLOSES IN " + UiKit.clock(int(run["clearTick"]) + Sim.RIFT_STAYS - sim.tick)
	var start := int(run.get("enterTick", 0)) + int(sim.rift.get("room_budget", 3600))
	if sim.seal_tick >= 0:
		start = mini(start, sim.seal_tick)
	var at := start + int(sim.rift.get("enrage", 10800))
	if sim.tick < at:
		return "COLLAPSE IN " + UiKit.clock(at - sim.tick)
	var c: Dictionary = sim.rift.get("collapse", {})
	var every := int(c.get("every", 30))
	var pulse := int(run.get("pulse", 0))
	var amount := int(c.get("first", 10)) + int(c.get("step", 10)) * pulse
	return "COLLAPSING: -%d IN %d" % [amount, every - ((sim.tick - at) % every)]


## One toll of the floor clock (each second of the last ten), and its visual twin: the time
## swells and the face flashes red.
func _toll() -> void:
	if _world != null and _world.sound != null:
		_world.sound.play_cue(String(Cues.clock().get("toll_sound", "bell_toll")))
	_clock_text.scale = Vector2(1.5, 1.5)
	_clock_face.modulate = Color(UiKit.SIGNAL, 1.0).lightened(0.3)
	var tw := _clock_text.create_tween()
	tw.set_parallel(true)
	tw.tween_property(_clock_text, "scale", Vector2.ONE, 0.45)
	tw.tween_property(_clock_face, "modulate", Color.WHITE, 0.6)


# ---------------------------------------------------------------- events: the character moments

## What the death banner needs from the tick's events: the telegraphs and the hits on the local delver.
func _on_event(sim: Sim, e: Dictionary) -> void:
	var local := driver.local_slot
	match String(e.get("type", "")):
		"telegraph_start":
			# Kept only while the local delver lives: its death line reads the warning before it.
			if sim.delvers[local].alive():
				_telegraph_at[int(e.get("monster", -1))] = int(e.get("tick", sim.tick))
		"gear_change":
			if int(e.get("slot", -1)) == local:
				var name := _piece_name(sim, local, int(e.get("piece", -1)))
				if bool(e.get("done", false)):
					_toast("", "%s ON" % name, UiKit.VENOM)
				elif e.get("error") != null:
					_toast("", "REFUSED: %s" % String(GearAudit.WORDS.get(String(e["error"]), String(e["error"]))).to_upper(), UiKit.SIGNAL, 3.0)
				else:
					_toast("", "GEAR CHANGE BROKEN", UiKit.FLAME)
		"wear":
			if int(e.get("slot", -1)) == local:
				var name := _piece_name(sim, local, int(e.get("piece", -1)))
				if String(e.get("state", "")) == "broken":
					_toast("", "%s BROKEN" % name, UiKit.SIGNAL, 3.0)
				else:
					_toast("", "%s FADING" % name, UiKit.FLAME)
		"hit":
			if int(e.get("target", -1)) == local:
				var me := sim.delvers[local]
				_last_hit = {"amount": int(e.get("amount", 0)), "by": int(e.get("by", -1)), "before": me.hp + int(e.get("amount", 0)),
					"tick": int(e.get("tick", sim.tick)), "fixed": bool(e.get("fixed", false))}
				if int(e.get("amount", 0)) > 0:
					_feedback.hurt(int(e.get("amount", 0)), me.max_hp)
		"use_refused":
			if int(e.get("slot", -1)) == local:
				var item := String(e.get("item", ""))
				var why := String(e.get("why", ""))
				if item.is_empty():
					var b := 1
					for p in _pending:
						if String(p["action"]) == "item_2":
							b = 2
					_refuse("NOTHING ON BUTTON %d.  HOLD %s AND PRESS %s TO RUMMAGE SOMETHING ONTO IT" % [b,
							InputCapture.key_name("skill_page"), InputCapture.key_name("item_%d" % b)])
				else:
					var item_name := String(Content.item(item).get("name", item)).to_upper()
					_refuse("%s: %s" % [item_name, String(USE_WORDS.get(why, why.replace("_", " ").to_upper()))])


## A worn piece's name from the delver's sheet (C9 M3 `items`, by index), for the wear toasts.
func _piece_name(sim: Sim, slot: int, index: int) -> String:
	var d := sim.delvers[slot]
	var items: Variant = d.get("items")
	if items is Array and index >= 0 and index < (items as Array).size() and (items as Array)[index] is Dictionary:
		return CityItems.name_of((items as Array)[index]).to_upper()
	return "A PIECE"


## A character moment from the world view: kind is the event type and e the event.
func _on_moment(sim: Sim, kind: String, e: Dictionary) -> void:
	var local := driver.local_slot
	match kind:
		"portal_ring":
			_show_banner("", "THE WHOLE PARTY HOLDS THE RING: %d S TO THE DESCENT" % ceili(int(e.get("ticks", 90)) / 30.0), 3.0, "THE PORTAL")
		"descend":
			var f := Content.floor_by_number(int(e.get("floor", sim.floor)))
			_show_banner("", "FLOOR %d" % int(e.get("floor", sim.floor)) + ("  /  A FIRST OPENING: +XP" if (e.get("first", []) as Array).has(local) else ""), 4.0, String(f.get("name", "")).to_upper())
		"hunger":
			if int(e.get("slot", -1)) == local and String(e.get("state", "")) != "fed":
				_toast("icons/ration", String(e.get("state", "")).to_upper() + (": EAT A RATION" if String(e.get("state", "")) == "hungry" else ": EAT NOW"), UiKit.SIGNAL if String(e.get("state", "")) == "starving" else UiKit.FLAME, 3.0)
		"first_kill":
			if int(e.get("slot", -1)) == local:
				var monster_name := String(Content.monster(String(e.get("monster", ""))).get("name", "")).to_upper()
				_toast("ui/hud_first_kill", monster_name, UiKit.LANTERN)
		"xp":
			if int(e.get("slot", -1)) == local:
				_toast("", "+%d XP  %s" % [int(e.get("amount", 0)), String(e.get("why", "")).replace("_", " ").to_upper()], UiKit.RIME)
		"level":
			if int(e.get("slot", -1)) == local:
				_toast("", "LEVEL %d  A NEW ESSENCE SLOT OPENS" % int(e.get("level", 0)), UiKit.LANTERN, 3.5)
		"absorb":
			if int(e.get("slot", -1)) == local:
				var ess := String(Content.essence(String(e.get("essence", ""))).get("name", "Essence")).to_upper()
				_toast("", "%s  SLOT %s" % [ess, ESSENCE_KEYS[int(e.get("index", 0))] if int(e.get("index", 0)) < 3 else str(int(e.get("index", 0)) + 1)],
						UiKit.ESSENCE_COLOURS.get(String(e.get("colour", "")), UiKit.WHITE))
		"orb":
			if int(e.get("owner", -2)) == local:
				_toast("", "AN ORB FOR YOU ALONE", UiKit.SOUL_LIGHT)
		"spoils":
			_show_banner("ui/end_spoils", "NOTHING ATTACKS. TAKE WHAT IS YOURS.", 4.0)
		"noonfall":
			var living: Array = e.get("slots", [])
			_show_banner("", "THE FLOOR CLOSES. %d OF %d RETURN WITH WHAT THEY CARRY." % [living.size(), sim.delvers.size()], 6.0, "NOONFALL")
		"quake":
			_toast("", "THE GROUND SHAKES: A RIFT IS OPENING", UiKit.LANTERN, 3.0)
		"rift_enter":
			var rid := String(e.get("rift", ""))
			var rdef: Dictionary = Content.table("rifts").get(rid, {})
			_rift_text.text = String(rdef.get("name", rid)).to_upper()
		"rift_leave":
			_rift_text.text = _floor_name
		"collapse":
			_toast("", "THE RIFT COLLAPSES: %d TO EVERYONE INSIDE" % int(e.get("amount", 0)), UiKit.SIGNAL, 2.0)
		"channel_refused":
			var barred: PackedStringArray = []
			for slot: int in e.get("slots", []):
				if slot >= 0 and slot < sim.delvers.size():
					barred.append(sim.delvers[slot].name.to_upper())
			_toast("", "THE MOUTH REFUSES: %s ENTERED THIS RIFT TOO RECENTLY" % ", ".join(barred), UiKit.SIGNAL, 4.0)
		"warden_roll":
			_show_rolls(e)
		"horn", "roam_join":
			# Every zone's horn sounds on the same tick: one toast names them all (_show_gathering).
			var zones: Array = _gathering.get(kind, [])
			zones.append(String(e.get("zone", "")).to_upper())
			_gathering[kind] = zones
		"alarm":
			_toast("ui/bell_bell", "AN ALARM: THE %s PACK IS COMING" % String(e.get("zone", "")).to_upper(), UiKit.SIGNAL, 3.0)
		"curse":
			if int(e.get("slot", -1)) == local:
				var stacks := int(e.get("stacks", 0))
				_toast("", "CURSED: %d STACKS%s" % [stacks, "  WITHERED" if stacks >= 15 else ""], UiKit.SOUL_LIGHT, 3.0)
		"heal":
			var target := int(e.get("slot", -1))
			if target >= 0 and target < _frames.size():
				_frames[target].healed(int(e.get("amount", 0)))
		"death":
			if int(e.get("target", -1)) == local and not e.has("by"):
				_show_death(sim, e)
		_:
			_on_m4_moment(sim, kind, e)


## Milestone 4's moments in words (C1 M4): the lords' waking, tolls and Reeling (T-136); the rifts'
## fonts, rites, marks, lamps and the Stele (T-135); the bloods' marks, Words and beasts (T-137).
func _on_m4_moment(sim: Sim, kind: String, e: Dictionary) -> void:
	var local := driver.local_slot
	var mine := int(e.get("slot", -2)) == local
	match kind:
		"lord_wake":
			var lord := Content.lord(String(e.get("lord", "")))
			var writ := bool(e.get("writ", false))
			_lord_banner_ms = Time.get_ticks_msec()
			_show_banner("", ("THE PARTY HOLDS ITS WRIT: WHAT IT DROPS IS YOURS" if writ else "NO WRIT: THE GUILD SEIZES WHAT IT DROPS AT THE GATE"),
					4.5, "%s WAKES" % String(lord.get("name", e.get("lord", "A LORD"))).to_upper())
			if sim.tick < 90:
				# The floor's objective, after the waking.
				get_tree().create_timer(5.2).timeout.connect(func() -> void:
					if is_inside_tree() and driver != null and driver.sim != null:
						_show_objective(driver.sim, true))
		"lord_leave":
			var name := String(Content.lord(String(e.get("lord", ""))).get("name", "THE LORD")).to_upper()
			match String(e.get("why", "")):
				"leash":
					_toast("", "%s RETURNS TO ITS PLACE: FULL HEALTH" % name, UiKit.SIGNAL, 3.5)
				"noonfall":
					_toast("", "%s SINKS BACK AT NOONFALL" % name, UiKit.ICE, 3.0)
				_:
					_toast("", "%s LEAVES" % name, UiKit.ICE, 3.0)
		"toll":
			_toast("", "A TOLL: -%s  /  %d%% OF ITS HEALTH SO FAR" % [UiKit.num(int(e.get("amount", 0))), int(e.get("pct", 0))], UiKit.VENOM, 2.5)
		"reeling":
			_toast("", "REELING: STRIKE NOW", UiKit.VENOM, 2.5)
		"curse_stage":
			if mine:
				var stage := int(e.get("stage", 0))
				var names: Array = ["CLEAN", "MARKED", "BOUND", "FORSWORN"]
				_toast("icons/status_forsworn", "THE FORSWORN CURSE: %s" % String(names[clampi(stage, 0, 3)]), UiKit.SIGNAL if stage > 0 else UiKit.VENOM, 3.0)
		"device":
			if mine and String(e.get("kind", "")) == "font":
				_toast("", "THE FONT LIFTS THE CURSE: FORSWORN %d" % int(e.get("stacks", 0)), UiKit.RIME, 2.5)
			elif String(e.get("kind", "")) == "anvil" and String(e.get("state", "")) == "open":
				_toast("", "THE DROP-HAMMER RISES: STAND CLEAR OR TAKE THE RITE", UiKit.FLAME, 2.0)
		"lasting_mark":
			if mine:
				var mark: Dictionary = Content.table("marks").get(String(e.get("mark", "")), {})
				_show_banner("", "A LASTING MARK, UNTIL THE TEMPLE LIFTS IT", 4.0, String(mark.get("name", e.get("mark", ""))).to_upper())
		"rite":
			if mine:
				var rite: Dictionary = Content.table("rites").get(String(e.get("rite", "")), {})
				_show_banner("", "A RITE, FOR LIFE", 4.0, String(rite.get("name", e.get("rite", ""))).to_upper())
		"rite_refused":
			if mine:
				var words := {"sealed": "NO RITE IN A SEALED RIFT", "held": "YOU HOLD THIS RITE ALREADY", "visit": "ONE RITE A VISIT",
					"cap": "YOUR RITES ARE AT THEIR CAP"}
				_toast("", "THE RITE REFUSES: " + String(words.get(String(e.get("why", "")), String(e.get("why", "")).to_upper())), UiKit.SIGNAL, 3.0)
		"stele":
			var rdef: Dictionary = Content.table("rifts").get(String(e.get("favours", e.get("rift", ""))), {})
			_show_banner("", "THE OFFERING IS TAKEN: THE RIFT THAT OPENS FAVOURS %s" % String(rdef.get("name", e.get("favours", ""))).to_upper(), 4.0, "THE STELE")
		"stele_refused":
			if mine:
				var why := {"late": "TOO LATE: THE GROUND HAS SHAKEN", "offered": "THIS FLOOR HAS TAKEN ONE OFFERING", "ineligible": "THAT RIFT CANNOT OPEN THIS BELL"}
				_toast("", "THE STELE REFUSES: " + String(why.get(String(e.get("why", "")), String(e.get("why", "")).to_upper())), UiKit.SIGNAL, 3.0)
		"lamp":
			if mine:
				match String(e.get("what", "")):
					"out":
						_toast("", "YOUR LAMP IS OUT" + (": NO OIL" if int(e.get("oil", 0)) <= 0 else ": BLACKDAMP"), UiKit.SIGNAL, 3.0)
					"filled":
						_toast("", "LAMP FILLED", UiKit.LANTERN, 2.0)
		"firedamp":
			_toast("", "FIREDAMP: THE HALL BURNS BRIGHT", UiKit.FLAME, 2.0)
		"boss_state":
			_boss_state = {"monster": int(e.get("monster", -1)), "state": String(e.get("state", "")), "until": sim.tick + int(e.get("ticks", 0))}
		"break":
			_oath = {"monster": int(e.get("monster", -1)), "points": int(e.get("points", 0)), "needed": int(e.get("needed", 0)),
				"broken": bool(e.get("broken", false)), "tick": sim.tick}
			if bool(e.get("broken", false)):
				_toast("", "THE OATH IS BROKEN", UiKit.VENOM, 2.5)
		"keyed":
			if mine:
				_toast("icons/lordstone", "THE LORDSTONE OPENS A RIFT", UiKit.SOUL_LIGHT, 3.0)
		"raw_mark":
			if mine:
				var left := int(e.get("left", 0))
				_toast("icons/status_raw_mark", "THE MARK HAS SET" if left <= 0 else "RAW MARK: %s TO SERVE" % UiKit.clock(left), UiKit.SIGNAL if left > 0 else UiKit.VENOM, 3.0)
		"word":
			if mine:
				_toast("icons/word_" + String(e.get("word", "")), "THE WORD: %s" % String(e.get("word", "")).to_upper(), UiKit.FLAME, 2.5)
		"beast":
			if mine:
				var what := {"call": "YOUR BEAST ANSWERS", "death": "YOUR BEAST FALLS", "empower": "THE BEAST'S STRENGTH IS YOURS", "sense": "THE BEAST'S SENSES ARE YOURS"}
				_toast("", String(what.get(String(e.get("what", "")), String(e.get("what", "")).to_upper())), UiKit.LANTERN, 2.5)
		"drum":
			_toast("", "A WAR DRUM FALLS: %d STAND  /  %s" % [int(e.get("left", 0)), UiKit.clock(int(e.get("window", 0)))], UiKit.FLAME, 3.0)
		"upgrade":
			if mine:
				_toast("", "A RAINBOW ORB: THE ESSENCE IN SLOT %d RISES" % (int(e.get("index", 0)) + 1), UiKit.SOUL_LIGHT, 3.0)


## The hotbar's key letters, read again after a rebind.
func _show_keys() -> void:
	for i in _slots.size():
		_slots[i].key_text = InputCapture.key_name(ESSENCE_ACTIONS[i])
		_slots[i].queue_redraw()
	_class_slot.key_text = InputCapture.key_name("skill_3")
	_class_slot.queue_redraw()
	for b in _items.size():
		var key := _items[b].get_node_or_null("Key") as Label
		if key != null:
			key.text = InputCapture.key_name("item_%d" % (b + 1))


# ---------------------------------------------------------------- presses that did nothing

## Each watched press either shows its answer among the tick's events (a roll, an active, an item's
## use) within ANSWER_TICKS, or did nothing: then the line over the hotbar says why, read from the
## local delver as it stands (cooling down, winded, short of stamina or soul, nothing bound).
func _answer_presses(sim: Sim) -> void:
	if _pending.is_empty():
		return
	var local := driver.local_slot
	if local < 0 or local >= sim.delvers.size():
		_pending.clear()
		return
	var d := sim.delvers[local]
	var keep: Array[Dictionary] = []
	for p in _pending:
		var action := String(p["action"])
		var answered := false
		for e: Dictionary in sim.events:
			if int(e.get("slot", -1)) == local and String(e.get("type", "")) in (ANSWERS[action] as Array):
				answered = true
				break
		if answered:
			continue
		if sim.tick - int(p["tick"]) < ANSWER_TICKS:
			keep.append(p)
			continue
		var why := Feedback.why_nothing(sim, d, action, bool(p["page"]))
		if not why.is_empty():
			_refuse(why)
			PlaytestLog.press_refused(action, why, sim.tick)
			var i := ESSENCE_ACTIONS.find(action)
			if i >= 0:
				_slots[i].deny()
			elif action == "skill_3":
				_class_slot.deny()
	_pending = keep


func _refuse(text: String) -> void:
	_feedback.refuse(text)


## The tick's horns and growing packs, one toast each kind: "HORNS IN THE NORTH, EAST AND WEST".
func _show_gathering() -> void:
	for kind: String in _gathering:
		var zones: Array = _gathering[kind]
		var where := String(zones[0]) if zones.size() == 1 else ", ".join(PackedStringArray(zones.slice(0, zones.size() - 1))) + " AND " + String(zones[zones.size() - 1])
		if kind == "horn":
			_toast("", ("A HORN IN THE %s: A PACK GATHERS" if zones.size() == 1 else "HORNS IN THE %s: PACKS GATHER") % where, UiKit.LANTERN, 3.0)
		else:
			_toast("", ("THE %s PACK GROWS" if zones.size() == 1 else "THE PACKS GROW IN THE %s") % where, UiKit.LANTERN, 2.5)
	_gathering.clear()


## A Bell descent's first moment: the floor's name and what to do on it, for every player, every time.
func _show_objective(sim: Sim, force: bool = false) -> void:
	if not force and Time.get_ticks_msec() - _lord_banner_ms < 5000:
		return             # a lord's waking has the screen; the objective follows it
	var portal: Variant = sim.layout.get("portal")
	var line := "SURVIVE UNTIL THE FLOOR CLOSES AT NOONFALL"
	if portal is Dictionary and bool((portal as Dictionary).get("open", false)):
		line = "FIND THE PORTAL AND GO DOWN BEFORE NOONFALL CLOSES THE FLOOR (%s)" % UiKit.clock(BellClock.ticks_left(sim))
	_show_banner("", line, 5.0, _floor_name)


func _toast(art: String, text: String, colour: Color, seconds: float = 2.5) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 1)
	if not art.is_empty():
		var t := UiKit.icon(art, 20)
		t.custom_minimum_size = Vector2(112, 20)
		box.add_child(t)
	var l := UiKit.hud_label(text, colour)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(140, 8)
	box.add_child(l)
	_toasts.add_child(box)
	while _toasts.get_child_count() > 4:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := box.create_tween()
	tw.tween_interval(seconds)
	tw.tween_property(box, "modulate:a", 0.0, 0.5)
	tw.tween_callback(box.queue_free)


## The warden's three rolls (C13 warden_roll, T-076): the essence, the relic and the riftkey, lit
## when they came up and dimmed when not. Relic and riftkey become items in M3 (C16).
func _show_rolls(e: Dictionary) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	var head := UiKit.hud_label("THE WARDEN'S ROLLS", UiKit.LANTERN)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.custom_minimum_size = Vector2(140, 8)
	box.add_child(head)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for roll: Array in [["essence", "icons/roll_essence", "ESSENCE"], ["relic", "icons/relic_unknown", "RELIC"],
			["riftkey", "icons/riftkey", "RIFTKEY"]]:
		var got := bool(e.get(String(roll[0]), false))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		row.add_child(col)
		var ic := UiKit.icon(String(roll[1]), 16)
		ic.modulate = Color.WHITE if got else Color(0.4, 0.4, 0.45, 0.8)
		col.add_child(ic)
		col.add_child(UiKit.hud_label(String(roll[2]) if got else "NO " + String(roll[2]), UiKit.VENOM if got else UiKit.STEEL))
	_toasts.add_child(box)
	var tw := box.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(box, "modulate:a", 0.0, 0.6)
	tw.tween_callback(box.queue_free)


## A banner across the middle: its art, or a title in words when there is no art for it.
func _show_banner(art: String, line: String, seconds: float, title: String = "") -> void:
	if _banner != null:
		_banner.queue_free()
	_banner = VBoxContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The whole width, so a long line stays centred under its title.
	_banner.position = Vector2(0, 96)
	_banner.size = Vector2(_root.size.x, 0)
	_root.add_child(_banner)
	if not art.is_empty():
		var t := UiKit.icon(art, 32)
		t.custom_minimum_size = Vector2(208, 32)
		_banner.add_child(t)
	else:
		var head := UiKit.hud_label(title, UiKit.LANTERN, false, 2)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_banner.add_child(head)
	var l := UiKit.hud_label(line, UiKit.RIME)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(l)
	var tw := _banner.create_tween()
	tw.tween_interval(seconds)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)


## The local delver fell while the party fights on: what hit, for how much, from what HP, with
## how many ticks of warning (Death and Inheritance, "a fair death"); then watch the party.
func _show_death(sim: Sim, e: Dictionary) -> void:
	if _death != null:
		return
	_death = VBoxContainer.new()
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.position = Vector2(0, 110)
	_death.size = Vector2(_root.size.x, 0)
	_root.add_child(_death)
	var t := UiKit.icon("ui/end_death", 32)
	t.custom_minimum_size = Vector2(208, 32)
	_death.add_child(t)
	for line in death_lines(sim, e, _last_hit, _telegraph_at):
		var l := UiKit.hud_label(line, UiKit.RIME)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_death.add_child(l)
	var watch := UiKit.hud_label("WATCHING THE PARTY", UiKit.STEEL)
	watch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death.add_child(watch)
	if again and practice and not online and not mock_write:
		# An offline practice run writes nothing: the fallen need not watch to the end.
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		_death.add_child(row)
		for pair: Array in [["Play again", "again"], ["Menu", "menu"]]:
			var target := String(pair[1])
			var b := Button.new()
			b.text = String(pair[0])
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(func() -> void: after_run_closed.emit(target))
			row.add_child(b)
	var tw := _death.create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(_death, "position:y", 60.0, 0.6)
	tw.parallel().tween_property(_death, "modulate:a", 0.6, 0.6)


static func death_lines(sim: Sim, e: Dictionary, last_hit: Dictionary, telegraph_at: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	var cause := String(e.get("cause", ""))
	var cause_name := String(Content.monster(cause).get("name", cause if not cause.is_empty() else "the Hollow"))
	if not last_hit.is_empty():
		out.append("%s HIT FOR %d FROM %d HP" % [cause_name.to_upper(), int(last_hit["amount"]), int(last_hit["before"])])
		var by := int(last_hit["by"])
		if telegraph_at.has(by) and not bool(last_hit.get("fixed", false)):
			out.append("WARNED %d TICKS BEFORE  /  TICK %d" % [int(last_hit["tick"]) - int(telegraph_at[by]), int(e.get("tick", sim.tick))])
		else:
			out.append("TICK %d" % int(e.get("tick", sim.tick)))
	else:
		out.append("FELL TO %s  /  TICK %d" % [cause_name.to_upper(), int(e.get("tick", sim.tick))])
	return out


func _on_desynced(tick: int) -> void:
	_flags.text = "DESYNC AT TICK %d: THIS RUN WILL NOT VERIFY" % tick


func _on_failed(reason: String) -> void:
	_open_after_run({}, reason)


func _on_ended(result: Dictionary) -> void:
	if driver != null and driver.sim != null and driver.sim.bell_descent() and String(result.get("outcome", "")) == "timeout":
		# Noonfall's moment first: its banner and stinger over the closing floor, then the haul.
		await get_tree().create_timer(NOONFALL_HOLD_S).timeout
		if not is_inside_tree():
			return
	_open_after_run(result, "")


func _open_after_run(result: Dictionary, failure: String) -> void:
	if _after != null:
		return
	if _death != null:
		_death.visible = false
	if _minimap != null:
		_minimap.queue_free()
		_minimap = null
	_after = AfterRun.new()
	_after.again = again
	_after.setup(driver, result, failure, online, practice, mock_write, _last_hit, _telegraph_at)
	_after.closed.connect(func(target: String) -> void: after_run_closed.emit(target))
	_root.add_child(_after)
