class_name Delver
## A player character inside the simulation. Plain data plus its derived values.
## Every field that affects results is written in write_state(), in declaration order.

const ST_IDLE := 0
const ST_WINDUP := 1
const ST_RECOVER := 2
const ST_DODGE := 3
const ST_DEAD := 4
const ST_ACTIVE := 5             # an attack's active ticks, between wind-up and recovery
const ST_SIDESTEP := 6           # the Striker's Sidestep dash
const ST_LUNGE := 7              # the Razorhound essence's Lunge
const ST_CHARGE := 8             # the Hoarfang essence's Glacier Charge

const BASE_HP := 120
const HP_PER_BON := 3
const BASE_STAMINA := 100
const STAMINA_PER_END := 2
const BASE_SOUL := 20
const BASE_SPEED := 72           # pixels per second
const AGI_CAP := 60              # AGI moves speed and recovery by 0.5% a point: +30% and -30% at most
const SPEED_CAP_PCT := 130       # move speed +30% at most, from every source (_canon section 6)
const SOUL_PER_LEVEL_LOW := 10   # levels 2 to 5
const SOUL_PER_LEVEL_HIGH := 30  # levels 6 to 10
const DODGE_COST := 25
const DODGE_IMMUNE_UNTIL := 10   # immune on roll ticks 1..10
## The roll (Controls and Feel): 5 px on each immune tick, then 2, 2, 1 and 1 on the four
## recovery ticks: always 56 px, whatever the speed or slows. FLX shortens only the recovery
## (-1 tick per 10 points, at most -4); a new roll waits 10 ticks after immunity ends.
const ROLL_IMMUNE_PX := 5
const ROLL_RECOVERY_PX: Array[int] = [2, 2, 1, 1]
const ROLL_GAP := 10
const BUFFER_TICKS := 6          # a press during a recovery is kept 6 ticks (Controls and Feel)
const STAMINA_IDLE_TICKS := 30   # regeneration starts after 30 idle ticks...
const STAMINA_PULSE_EVERY := 3   # ...then every 3 ticks: 200 x (100 + END) / 100 hundredths
const STAMINA_PULSE := 200
const HEAVY_COST := 15
const SPRINT_PX_S := 96          # sprint (hold the roll button) against a walk of 72
const SPRINT_COST_PER_TICK := 50 # hundredths: 1 stamina every 2 ticks
const CRIT_PCT := 150
const CRIT_CAP := 15             # critical chance = LCK / 4 percent, at most 15
## Hit-stun and knockback by hit class (Damage and Armour); PAIN takes 1 tick per 10 points
## off the stun (at most 6), WGT 1% per point off the push (at most 50%). After a stun the
## delver is steady for 20 ticks: hits still hurt but neither stun nor push.
const HIT_STUN := {"light": 6, "heavy": 12, "crushing": 18}
const HIT_PUSH := {"light": 0, "heavy": 24, "crushing": 48}
const STEADY_TICKS := 20
const GUARD_SPEED_PCT := 50
const GUARD_BLOCK_COST := 10
const GUARD_RAISE_TICKS := 2     # Guard blocks once held for 2 ticks (Controls and Feel)
const GUARD_LOWER_TICKS := 4     # and takes 4 ticks to lower, in which nothing else starts
const GUARD_LINGER_TICKS := 45   # threat counts x3 for 45 ticks after Guard is lowered (Threat)
const GUARD_THREAT_MULT := 3
const GUARD_FRONT := 64          # a raised shield covers the front 180 degrees
const WINDED_BELOW_PCT := 10     # exhausted under 10% of max stamina...
const WINDED_UNTIL_PCT := 25     # ...until back to 25% (Stamina and Soul Power)
const ACTIVE_KEY := SimInput.SKILL_3   # R, the class active (Controls and Feel: bit 6)
## Cumulative XP for levels 2 to 10 (canon section 5). Level = number of essence slots.
const XP_TABLE: Array[int] = [3, 9, 22, 50, 90, 150, 240, 370, 550]
const MAX_LEVEL := 10
const ATTACK_SLOTS := 2          # at most two monsters attack one delver at once, one with a heavy
## The essence hotbar (Controls and Feel): Q, E and C on C2 bits SKILL_1, SKILL_2 and SKILL_4,
## two pages of three, the second while SKILL_PAGE is held. Actives bind in slot order, each to
## the lowest empty place; with none empty an active stays unbound.
const BAR_KEYS: Array[int] = [SimInput.SKILL_1, SimInput.SKILL_2, SimInput.SKILL_4]
const BAR_PLACES := 6
const SOUL_REGEN_EVERY := 60     # every 60 ticks: max x (100 + SRG) / 100 hundredths
const VIS_CAP := 48
const RST_CAP := 50              # Restoration: +1% healing received a point, at most +50%
const RADIUS := 6                # collision radius in pixels
const CARRY_BASE_KG := 30        # carry capacity: 30 kg + 1 kg per STR
const LIGHT_PCT := 60            # up to 60% of capacity: no effect
const LIGHT := 0
const LADEN := 1                 # speed x 90 / 100, roll recovery 6 ticks
const OVERLOADED := 2            # exhausted: no roll, no sprint
const LADEN_SPEED_PCT := 90
const LADEN_ROLL_RECOVERY := 6
const IDLE_AFTER := 900          # neutral records in a row that make a slot idle
const CARRIED_KINDS: Array[String] = ["consumable", "draught", "tool", "phial", "material", "offering"]   # stacks, weighed by count (a filled phial is an item)
const TORCH_PX := 96
const UNLIT_PX := 32
const SATIETY_MAX := 1000
const SATIETY_EVERY := 30        # 1 satiety a 30 ticks
const HUNGRY_AT := 250
const STARVING_EVERY := 90       # Starving: 1 fixed damage a 90 ticks, never below 1 HP
const DRAUGHT_WAIT := 900        # a second draught is refused for 900 ticks
const RUMMAGE_TICKS := 60
const TORCH_TICKS := 30

# identity (fixed at creation, pinned by the sheet hash)
var slot: int = 0
var sheet: Dictionary = {}       # the C9 sheet as given; read-only
var asset: String = ""
var name: String = ""
var race_id: String = ""
var class_id: String = ""
var attuned: String = ""         # the attuned element (C9): a focus bolt's element, Attuned's bonus
var base_stats: Dictionary = {}  # the sheet's sub-stats: dealt plus trained
var stats: Dictionary = {}       # base_stats plus every held essence's stat line
var weapon: Dictionary = {}      # the class weapon's items.json entry
var passive: Dictionary = {}     # the class passive (classes.json)
var active: Dictionary = {}      # the class R active (classes.json)
var max_hp: int = 0
var max_stamina: int = 0
var max_soul: int = 0
var speed: int = 0               # pixels per second
var recovery: int = 0            # light attack recovery in ticks, after Agility
var heavy_recovery: int = 0      # heavy attack recovery in ticks, after Agility
var start_xp: int = 0            # the sheet's XP, so xpGained = xp - start_xp

# state
var x: int = 0                   # 16.16 pixels
var y: int = 0
var aim: int = 0                 # angle units
var hp: int = 0
var stamina100: int = 0          # stamina in hundredths (Stamina and Soul Power)
var soul100: int = 0             # soul power in hundredths, so regeneration stays whole
var soul: int:
	get:
		return soul100 / 100
var state: int = ST_IDLE
var state_ticks: int = 0         # ticks spent in the current state
var dodge_dir: int = 0
var guarding: bool = false
var idle_ticks: int = 0          # ticks since stamina was last spent
var prev_low: int = 0
var prev_high: int = 0
var level: int = 1               # rises inside the run as XP lands (T-025)
var xp: int = 0
var first_kills_run: Array[String] = []   # monster ids first killed in this run, ascending number (C11)
var absorbed: Array[Dictionary] = []      # {slot, id, colour, grade} absorbed in this run, in order (C11)
var death_tick: int = -1         # the tick it fell, -1 while standing
var death_cause: String = ""     # content id of what killed it
var active_cd: int = 0           # ticks until the class active may be used again
var guard_held: int = 0          # ticks the Guard button has been held in a row
var guard_lower: int = 0         # ticks of lowering left
var guard_linger: int = 0        # ticks of x3 threat left after lowering
var winded: bool = false         # exhausted: no roll, no Guard, no class active, half speed
var move_dir: int = 0            # the Sidestep's heading
var attackers: Array[int] = []   # ids of the monsters holding this delver's attack slots
var heavy_attacker: int = -1     # the one holding the heavy slot, or -1
var st := Status.new()           # Status Effects (status.gd, statuses.json)
var lines_due: bool = false      # an orb was absorbed: its line applies on the next tick
var bar: Array[Dictionary] = []  # {essence, active}: the hotbar's bound actives, in place order
var bar_cd: Array[int] = []      # ticks of cooldown left, one per bar place
var melee_hits: int = 0          # Numbing Edge counts every 4th melee hit, never reset
var unseen_ticks: int = 0        # Soft Step: unseen, cannot be noticed or chosen
var cloaked: bool = false        # the unseen time is a Stonecloak: moving or damage also ends it
var cloak_opener: bool = false   # and the attack that ends it is a critical hit
var opener: bool = false         # the attack under way broke a cloak: its hits are critical
var still_ticks: int = 0         # ticks without moving (Tremor Sense)
var heat_until: int = 0          # Heat Sight shows warm creatures until this tick
var last_target: int = -1        # the monster this delver last damaged (a summon's target)
var mend_target: int = -1        # the slot Mend would heal this tick, or -1 (a view, T-075)
var dash_dir: int = 0            # Lunge and Glacier Charge
var dash_from_x: int = 0
var dash_from_y: int = 0
var dash_hits: Array[int] = []   # monster ids a Glacier Charge has struck
var dash_def: Dictionary = {}    # the active under way
var snare_id: int = -1           # this delver's Snare Trap, if one is out
var cold: int = 0                # hypothermia stacks, 0 to 1,200 (the Rimehollow only)
var curses: int = 0              # curse stacks, 0 to 30; Withered from 15 (Hazards, C9, C11)
var rifts_entered: Array[String] = []   # open rifts entered in this run, in order (C11 rifts)
var portals_run: Array[int] = []        # floors whose portal it first opened in this run (C11 portals)
var shards: int = 0              # noonshards carried (C11 shards: banked only if alive at the end)
var shard_grams: int = 0         # their weight
var dealt: int = 0               # C11 contribution: HP of damage dealt,
var healed_given: int = 0        # of healing given,
var blocked_hp: int = 0          # and of damage blocked under Guard
var satiety: int = 1000          # Light and Hunger: 1,000 at every start, 1 less every 30 ticks
var hunger: int = 0              # 0 fed, 1 hungry (250 or less), 2 starving (0)
var pack: Array[Dictionary] = [] # carried stacks {id, count}, in the sheet's order
var worn: Array[Dictionary] = [] # worn pieces {id, slot, pattern, tier} (Budget.worn_pieces)
var gear_ticks: int = 0          # a gear change's channel left (150 standing still)
var gear_piece: int = -1         # the sheet index of the piece going on
# Reckoned relics (Relic Catalogue): an active relic sits on a button
var relic_cd: Array[int] = [0, 0]    # each button's relic cooldown left
var seal_window: int = 0         # №9311: the next landed hit within these ticks seals
var brace_ticks: int = 0         # №8142: PR and MR +40, half speed, no roll
var steady_relic_ticks: int = 0  # №2907: no knockback and no new statuses
var quicken_ticks: int = 0       # №1648: essence cooldowns -30%; Lethargy when it ends
var reprieve_spent: bool = false # the one reprieve of the descent, from all sources
var take_remains: int = -1       # the remains being taken from (its entity id), or -1
var take_ticks: int = 0
var weapon_base: int = 0         # a tiered weapon's base before breaking (half when broken)
var wears: Dictionary = {}       # sheet index -> durability left, for every piece and relic that wears
var wear_start: Dictionary = {}  # sheet index -> durability at the start (C11 wearSpent)
var _relics: Dictionary = {}     # effect -> the worn relic's entry, faded, none broken (recompute)
var open_chest: int = -1         # the chest being opened (its entity id), or -1
var open_ticks: int = 0          # Interact held still on it so far
var pierce_until: int = 0        # Skewer Shot: the next ranged shot before this tick pierces
var rooted_ticks: int = 0        # Rooted Stance: no knockback, pull or throw while above 0
var fangs_ticks: int = 0         # Frost Fangs (Rimefox Essence): melee hits Chill while above 0
var frenzy_ticks: int = 0        # Frenzy (Troll Essence): +15% dealt and taken, -20% recovery, no Guard
var knit_ticks: int = 0          # Knit Flesh: healing left on its target
var blood_mark: int = -1         # Blood Mark (Vampire Essence): the marked monster's id
var blood_until: int = 0         # and the tick it fades
var thirst_until: int = 0        # Red Thirst: its last pulse's tick
var thirst_next: int = 0         # and its next pulse
var undying_until: int = 0       # Undying Heart: no fall below 1 HP before this tick
var knit_target: int = -1        # the slot it heals
var regen_stop: int = 0          # Trollblood: no regeneration (Knit Flesh included) before this tick
var gear_log: Array[Dictionary] = []   # Rewind (Hollow Mail Essence): {wears, relic_cd} every 300 ticks, the last 4
var leech_ticks: int = 0         # Leech Strike left
var leech_left: int = 0          # its healing left this cast
var ward_until: int = 0          # Bone Ward: the next hit before this tick is cut by 30%
var lamp_oil: int = -1           # a miner's lamp's oil (Rift - The Verdigris Shaft); -1: no lamp
var lamp_open: bool = true       # unshuttered
var lamp_out: int = 0            # put out by Blackdamp: relit after 30 ticks outside every cloud
var shutter_ticks: int = 0       # Interact held still to shutter or open it (10)
var keg_ticks: int = 0           # Interact held still at a keg (30 refill it)
var rites_run: Array[String] = []    # rites taken in this run (C11 M4 rites)
var rite_visit: bool = false     # a rite taken on this visit: the other is closed until the delver leaves
var basin_ticks: int = 0         # Interact held still at the basin
var forsworn: int = 0            # the Forsworn Curse's stacks (Rift - Sanguine Bastion), 0 to 15
var fonts_drunk: int = 0         # bit k: the rift's k-th font served this delver
var font_ticks: int = 0          # Interact held still at a font
var marks_run: Array[String] = []    # lasting marks earned in this run (C11 M4 marks)
var stele_ticks: int = 0        # Interact held still at the Stele with an offering (30 lay it)
var key_ticks: int = 0          # Interact held still at a rift anchor with a lordstone (30 open it)
var found_grams: int = 0         # the weight of the pieces and filled phials carried as items
var use_orb: int = -1            # the orb a phial is bottling (its entity id), or -1
var absorb_orb: int = -1         # the orb Interact is held on to absorb it (its entity id), or -1
var absorb_ticks: int = 0        # ticks of that hold so far (Orb.HOLD_TICKS absorb it)
var raw_left: int = 0            # Raw Mark (Barbarians): ticks of the newest stage still to serve
var raw_served: int = 0          # served in this run (C11 rawServed)
var kindled_hits: int = 0        # Kindled: landed melee hits counted towards the next fire hit
var blooded_until: int = 0       # Blooded: the kill's speed lasts until this tick
var stash: Array[Dictionary] = []    # Hidden Hold (Mimic Essence): stacks that weigh nothing, {id, count}
var stash_ticks: int = 0         # its channel left
var stash_def: Dictionary = {}   # the active being channelled
var buttons: Array[String] = ["", ""]   # the stacks on ITEM_1 and ITEM_2 (C9 button)
var torch_lit: bool = false
var torch_burning: bool = false  # a torch has been lit this run (it burns for the Bell)
var torch_hold: int = 0          # ticks of Interact held towards lighting or dousing it
var using: String = ""           # the item being used, or ""
var use_ticks: int = 0           # its channel or stagger left
var use_button: int = 0
var draught_ready: int = 0       # no draught before this tick (900 after the last)
var rummage_button: int = 0      # the button a rummage fills, or 0
var rummage_ticks: int = 0
var neutral_ticks: int = 0       # consecutive neutral records while alive
var idle: bool = false           # 900 of them in a row (Anti-bot and Anti-collusion)
var frozen_ticks: int = 0        # ticks spent Frozen: 3 fixed damage every 30
var hit_tick: int = -1           # the last tick a hit landed on it (breaks a brazier channel)
var heavy: bool = false          # the attack under way is a heavy attack
var roll_ticks: int = 14         # the length of the roll under way
var roll_ready: int = 0          # the first tick a new roll may start
var roll_buffer: int = -1        # a roll pressed during a swing's active or recovery ticks fires by this tick (Controls and Feel), -1 none
var hitstun_ticks: int = 0       # cannot act
var steady_ticks: int = 0        # after a hit-stun: no stun and no push
var sprinting: bool = false
var absent: bool = false          # stamped absent (C13): earns no XP, takes no shard share


## A delver from a C9 sheet that Sheet.check has passed. Stats come from the sheet;
## weapon, passive and active come from the class (classes.json).
static func from_sheet(slot_index: int, s: Dictionary) -> Delver:
	var d := Delver.new()
	var cls := Content.class_def(String(s["class"]))
	d.slot = slot_index
	d.sheet = s
	d.raw_left = int((s.get("blood", {}) as Dictionary).get("raw", 0))
	d.asset = String(s["asset"])
	d.name = String(s["name"])
	d.race_id = String(s["race"])
	d.attuned = String(s.get("attuned", ""))
	d.class_id = String(s["class"])
	d.base_stats = s["stats"]
	d.weapon = Content.item(String(cls.get("weapon", "")))
	d.passive = cls.get("passive", {})
	d.active = cls.get("active", {})
	d.level = int(s["level"])
	d.xp = int(s["xp"])
	d.start_xp = d.xp
	d.curses = int(s.get("curses", 0))   # C9: persistent stacks, 15 to 30, or absent
	# Worn pieces (C9 M3): a tiered weapon's base is its tier's (bands.json gear) times its family's
	# share; the pack: every entry not worn, and the two buttons as the sheet sets them.
	# Wear (C9 M3 wear, Wear and Repair): the sheet's, or full for a new piece, for everything that wears.
	var sheet_items: Array = s.get("items", [])
	for k in sheet_items.size():
		var entry: Dictionary = sheet_items[k]
		var most := Budget.wear_max(entry)
		if most > 0:
			d.wears[k] = int(entry.get("wear", most))
			d.wear_start[k] = int(d.wears[k])
	d.set_worn(Budget.worn_pieces(s))
	for piece in d.worn:
		if String(piece["slot"]) == "weapon" and int(piece["tier"]) > 0:
			var tier_base := int((Content.table("bands").get(str(int(piece["tier"])), {}).get("gear", {}) as Dictionary).get("base", 10))
			d.weapon = d.weapon.duplicate()
			d.weapon_base = tier_base * int(d.weapon.get("share", 100)) / 100
			d.weapon["base"] = d.weapon_base
	var worn_ids := {}
	for piece in d.worn:
		worn_ids[String(piece["id"]) + ":" + String(piece["slot"])] = true
	for it: Dictionary in s.get("items", []):
		var id := String(it["id"])
		if it.has("slot") and it.has("button"):
			d.buttons[int(it["button"]) - 1] = id     # an active relic on its button (C9 M3)
		if it.has("slot") or ((id == String(cls.get("weapon", "")) and worn_ids.has(id + ":weapon")) or (id == "plain_clothes" and worn_ids.has(id + ":body"))):
			continue
		if it.has("essence"):
			d.found_grams += int(Content.item(id).get("weight", 0))   # a filled phial is an item, not a stack
			continue
		d.pack.append({"id": id, "count": int(it["count"])})
		if it.has("button"):
			d.buttons[int(it["button"]) - 1] = id
	d.recompute()
	d.hp = d.max_hp
	d.stamina100 = d.max_stamina * 100
	d.soul100 = d.max_soul * 100
	d.rebind()
	return d


## Every held essence in slot order: the sheet's, then this run's absorbed ones; an upgrade absorbed
## into a slot the sheet fills replaces that slot's entry (Warden and Floor-Lord Essences).
func held_essences() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var upgraded := {}
	for e in absorbed:
		upgraded[int(e["slot"])] = true
	for e: Dictionary in sheet.get("essences", []):
		if not upgraded.has(int(e["slot"])):
			out.append(e)
	for e in absorbed:
		out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
	return out


## Sub-stats are the sheet's plus every held essence's line (Stat Budget, Essence Rules), then
## the derived values. Maximum values follow; current values stay, clamped to the new maximum.
func recompute() -> void:
	stats = base_stats.duplicate()
	for e in held_essences():
		var line := Content.essence_line(String(e["id"]), String(e["colour"]))
		for code: String in line:
			stats[code] = int(stats.get(code, 0)) + int(line[code])
	# Rites (C9 M4): each held rite's packet adds, outside the race ceilings, the sheet's and this run's.
	var rites: Array = (sheet.get("rites", []) as Array).duplicate()
	for rt in rites_run:
		if not rites.has(rt):
			rites.append(rt)
	for rt: Variant in rites:
		var rp: Dictionary = Content.table("rites").get(String(rt), {}).get("stats", {})
		for code: String in rp:
			stats[code] = int(stats.get(code, 0)) + int(rp[code])
	# Lasting marks (C9 M4): each held mark's packet applies, the sheet's and this run's.
	var marks: Array = (sheet.get("marks", []) as Array).duplicate()
	for mk in marks_run:
		if not marks.has(mk):
			marks.append(mk)
	for mk: Variant in marks:
		var packet: Dictionary = Content.table("marks").get(String(mk), {}).get("stats", {})
		for code: String in packet:
			stats[code] = int(stats.get(code, 0)) + int(packet[code])
	# Ancestor-marks (Barbarians, C9 M4 blood): every set stage's packet, a branch step from stage 3;
	# a stage still raw gives nothing yet.
	var marks_packet := blood_packet()
	for code: String in marks_packet:
		stats[code] = int(stats.get(code, 0)) + int(marks_packet[code])
	# Worn gear (Equipment Tiers): each piece's pattern line at its tier; below 30% of its durability
	# each positive counts at its fade (never below 1), and a broken piece has no line (Wear and Repair).
	_relics = {}
	if weapon_base > 0:
		weapon["base"] = weapon_base
	for piece in worn:
		var pct := Budget.fade_pct(piece_wear(piece), int(piece.get("max", 0)))
		var relic := Content.relic(String(piece["id"]))
		if not relic.is_empty():
			if pct > 0:
				_relics[String(relic.get("effect", ""))] = _faded(relic, pct)
			continue
		if pct == 0:
			if String(piece["slot"]) == "weapon" and weapon_base > 0:
				weapon["base"] = weapon_base / 2     # a broken weapon strikes for half its base
			continue
		var gl := Budget.piece_line(piece)
		for code: String in gl:
			var v := int(gl[code])
			stats[code] = int(stats.get(code, 0)) + (maxi(1, v * pct / 100) if v > 0 else v)
	# Withered (Hazards): from 15 curse stacks every Body sub-stat counts as 90%, rounded down.
	var curse := Status.row("curse")
	if curses >= int(curse.get("withered_at", 15)):
		for row: Dictionary in Content.table("stats")["stats"]:
			var code := String(row["code"])
			if String(row.get("group", "")) == "body" and stats.has(code):
				stats[code] = int(stats[code]) * int(curse.get("body_pct", 90)) / 100
	# A relic's drawback (Relic Catalogue): its sub-stat terms while worn (№9311's fire resistance);
	# a broken relic has none.
	var codes := Content.stat_order()
	for piece in worn:
		if Budget.fade_pct(piece_wear(piece), int(piece.get("max", 0))) == 0:
			continue
		var drawback: Dictionary = Content.relic(String(piece["id"])).get("drawback", {})
		for code: String in drawback:
			if codes.has(code):
				stats[code] = int(stats.get(code, 0)) + int(drawback[code])
	var agi := clampi(stat("AGI"), 0, AGI_CAP)
	max_hp = BASE_HP + HP_PER_BON * maxi(0, stat("BON"))
	max_stamina = BASE_STAMINA + STAMINA_PER_END * maxi(0, stat("END"))
	for piece in worn:
		if Budget.fade_pct(piece_wear(piece), int(piece.get("max", 0))) == 0:
			continue
		var drawback: Dictionary = Content.relic(String(piece["id"])).get("drawback", {})
		max_hp = max_hp * int(drawback.get("max_hp_pct", 100)) / 100          # №7350
		max_stamina = maxi(1, max_stamina + int(drawback.get("max_stamina", 0)))   # №2907
	if raw_left > 0:
		max_stamina = max_stamina * int(Status.row("raw_mark").get("max_stamina_pct", 85)) / 100   # Raw Mark
	max_soul = BASE_SOUL + maxi(0, stat("SOUL")) + level_soul(level)
	speed = BASE_SPEED * (200 + agi) / 200
	recovery = int(weapon.get("recovery", 10)) * (200 - agi) / 200
	heavy_recovery = int(weapon.get("heavy_recovery", 2 * int(weapon.get("recovery", 10)))) * (200 - agi) / 200
	hp = mini(hp, max_hp)
	stamina100 = mini(stamina100, max_stamina * 100)
	soul100 = mini(soul100, max_soul * 100)


## Binds every held essence's actives of its colour (a rainbow essence: all of them) to the bar,
## in slot order, each to the lowest empty place; cooldowns already running are kept.
func rebind() -> void:
	var old_cd := {}
	for k in bar.size():
		old_cd[String(bar[k]["active"]["id"])] = bar_cd[k]
	bar.clear()
	bar_cd.clear()
	# The sheet's own arrangement first (CR-002: essence slots in place order), then every other
	# held essence in slot order, each to the lowest empty place.
	var order: Array[Dictionary] = []
	var held := held_essences()
	for s: Variant in sheet.get("bar", []):
		for e in held:
			if int(e["slot"]) == int(s):
				order.append(e)
	for e in held:
		if not order.has(e):
			order.append(e)
	for e in order:
		var def := Content.essence(String(e["id"]))
		var actives: Dictionary = def.get("actives", {})
		for colour: String in actives:
			if colour != String(e["colour"]) and String(e["colour"]) != "rainbow":
				continue
			for a: Dictionary in actives[colour]:
				if bar.size() < BAR_PLACES:
					bar.append({"essence": String(e["id"]), "active": a})
					bar_cd.append(int(old_cd.get(String(a["id"]), 0)))


## Every passive this delver has: its class's, then each held essence's in slot order, then a
## Barbarian's branch passive once stage 3 has set.
func passives() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not passive.is_empty():
		out.append(passive)
	for e in held_essences():
		var p: Dictionary = Content.essence(String(e["id"])).get("passive", {})
		if not p.is_empty():
			out.append(p)
	if set_marks() >= 3:
		var bp: Dictionary = (Content.race(race_id).get("branches", {}) as Dictionary).get(String(blood().get("branch", "")), {}).get("passive", {})
		if not bp.is_empty():
			out.append(bp)
	return out


## The sheet's race mechanic (C9 M4 blood), or {}.
func blood() -> Dictionary:
	return sheet.get("blood", {})


## A Barbarian's set mark stages: its stage, less the newest while it is still raw.
func set_marks() -> int:
	var stage := int(blood().get("marks", 0))
	return stage - 1 if raw_left > 0 and stage > 0 else stage


## The sub-stat points of the set mark stages (Barbarians, ancestor-marks): each stage's packet,
## and from stage 3 one step of the branch.
func blood_packet() -> Dictionary:
	var out := {}
	var n := set_marks()
	if n <= 0:
		return out
	var race := Content.race(race_id)
	var stages: Array = race.get("marks", [])
	var step: Dictionary = (race.get("branches", {}) as Dictionary).get(String(blood().get("branch", "")), {}).get("step", {})
	for k in mini(n, stages.size()):
		var st: Dictionary = stages[k]
		var packet: Dictionary = st.get("stats", {})
		if int(st.get("branch_step", 0)) > 0:
			packet = step
		for code: String in packet:
			out[code] = int(out.get(code, 0)) + int(packet[code])
	return out


## The passives of one kind (bonus_damage, on_hit, resist, reveal, guard ...).
func passives_of(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in passives():
		if String(p.get("kind", "")) == kind:
			out.append(p)
	return out


## Max soul power a level adds: +10 for each of levels 2 to 5, +30 for each of 6 to 10.
static func level_soul(lvl: int) -> int:
	var bonus := 0
	for l in range(2, lvl + 1):
		bonus += SOUL_PER_LEVEL_LOW if l <= 5 else SOUL_PER_LEVEL_HIGH
	return bonus


## The level reached with `total` XP: 1 plus every threshold met, at most 10.
static func level_for(total: int) -> int:
	var lvl := 1
	for need in XP_TABLE:
		if total >= need:
			lvl += 1
	return mini(lvl, MAX_LEVEL)


## Max HP of a sheet's own sub-stats, before any essence line.
static func base_hp(sheet_stats: Dictionary) -> int:
	return BASE_HP + HP_PER_BON * int(sheet_stats.get("BON", 0))


## True when this delver has killed a monster of `kind` before, on any descent or in this run.
func has_killed(kind: String) -> bool:
	return (sheet.get("firstKills", []) as Array).has(kind) or first_kills_run.has(kind)


func stat(code: String) -> int:
	var v := int(stats.get(code, 0))
	if brace_ticks > 0 and (code == "PR" or code == "MR"):
		# №8142 Bulwark Greaves: PR +40 and MR +40, each capped at 100.
		var brace := relic_def("brace")
		v = mini(int(brace.get("cap", 100)), v + int(brace.get(code.to_lower(), 0)))
	return v


## True while the delver's lamp gives light: carried, open, oiled and not put out.
func lamp_lit() -> bool:
	return lamp_oil > 0 and lamp_open and lamp_out == 0


## The worn relic whose effect is `effect` (relics.json), its primary number faded, or {} when
## none is worn or it is broken (Wear and Repair).
func relic_def(effect: String) -> Dictionary:
	return _relics.get(effect, {})


## A relic's entry with its primary number at a fade percentage (rounded down, never below 1).
static func _faded(relic: Dictionary, pct: int) -> Dictionary:
	var key := String(relic.get("primary", ""))
	if pct >= 100 or key.is_empty() or not relic.get(key) is int or int(relic[key]) <= 0:
		return relic
	var out := relic.duplicate()
	out[key] = maxi(1, int(relic[key]) * pct / 100)
	return out


## True while the delver holds an unspent reprieve (Reckoned Relics rule 7): a reprieve relic worn
## with a charge left, or Undying Heart (Vampire Essence), and none spent this descent: one a
## descent from all sources, so they never stack.
func reprieve_ready() -> bool:
	return not reprieve_spent and (not relic_def("cheat_death").is_empty() or not passives_of("undying").is_empty())


## The charges of a worn reprieve relic (its wear), or 0.
func charges() -> int:
	for piece in worn:
		if int(Content.relic(String(piece["id"])).get("reprieve", 0)) == 1:
			return piece_wear(piece)
	return 0


## The worn list, each piece with its maximum durability.
func set_worn(list: Array[Dictionary]) -> void:
	worn = list
	for piece in worn:
		piece["max"] = Budget.wear_max(piece)


## A worn piece's durability left (its sheet index's), or 0 for what never wears.
func piece_wear(piece: Dictionary) -> int:
	return int(wears.get(int(piece.get("index", -1)), 0))


func alive() -> bool:
	return state != ST_DEAD


func stamina() -> int:
	return stamina100 / 100


## The roll's length: 10 immune ticks and 4 recovery ticks, less 1 per 10 FLX (at most 4).
func roll_length() -> int:
	var recovery := LADEN_ROLL_RECOVERY if load_state() >= LADEN else ROLL_RECOVERY_PX.size()
	return DODGE_IMMUNE_UNTIL + recovery - mini(maxi(0, stat("FLX")) / 10, ROLL_RECOVERY_PX.size())


## How many of `id` the pack holds.
func held_count(id: String) -> int:
	for it in pack:
		if String(it["id"]) == id:
			return int(it["count"])
	return 0


## Spends one of `id` from the pack; an emptied stack leaves its button empty-handed but named.
## A good into the pack: onto its stack, or a new stack at the end.
func add_item(id: String, n: int) -> void:
	for it in pack:
		if String(it["id"]) == id:
			it["count"] = int(it["count"]) + n
			return
	pack.append({"id": id, "count": n})


func spend_item(id: String) -> void:
	for it in pack:
		if String(it["id"]) == id:
			it["count"] = maxi(0, int(it["count"]) - 1)
			return


## The radius this delver sees by (Light and Hunger): 96 px with a lit torch, 32 without, plus VIS
## to +48.
func light_px() -> int:
	if lamp_lit():
		return TORCH_PX + clampi(stat("VIS"), 0, VIS_CAP)   # a lit lamp lights as a torch (96 px)
	if not torch_lit:
		return UNLIT_PX + clampi(stat("VIS"), 0, VIS_CAP)
	# №4471 Moth-Glass Lantern: the torch lights farther, counted with Vision inside the cap.
	return TORCH_PX + clampi(stat("VIS") + int(relic_def("far_light").get("light", 0)), 0, VIS_CAP)


## Load (Equipment Tiers, Noonshards): everything carried, in grams rounded down to kilograms,
## against 30 kg + 1 kg per STR. LIGHT up to 60%, LADEN to 100%, OVERLOADED beyond.
func load_state() -> int:
	# Everything carried: every piece of equipment on the sheet, worn or packed, at its pattern's
	# weight; the pack's consumables and tools as many as are left; and the shards.
	# №6120 Lodestone Charm: shards carried weigh 25% more.
	var grams := shard_grams * int((relic_def("draw_in").get("drawback", {}) as Dictionary).get("shard_weight_pct", 100)) / 100 + found_grams
	for it: Dictionary in sheet.get("items", []):
		if not CARRIED_KINDS.has(String(Content.item(String(it["id"])).get("kind", ""))):
			grams += Budget.piece_grams(it) * int(it.get("count", 1))
	for it in pack:
		if CARRIED_KINDS.has(String(Content.item(String(it["id"])).get("kind", ""))):
			grams += int(Content.item(String(it["id"])).get("weight", 0)) * int(it["count"])
	var cap := CARRY_BASE_KG + maxi(0, stat("STR"))
	var kg := grams / 1000
	if kg * 100 > cap * 100:
		return OVERLOADED
	if kg * 100 > cap * LIGHT_PCT:
		return LADEN
	return LIGHT


## Pixels the roll covers on its tick k of n: 5 on each immune tick; the 6 px of the recovery
## spread over the recovery ticks left (2, 2, 1, 1 at full length), so a roll is always 56 px.
func roll_px(k: int, n: int) -> int:
	if k <= DODGE_IMMUNE_UNTIL:
		var px := ROLL_IMMUNE_PX
		if k == DODGE_IMMUNE_UNTIL and n == DODGE_IMMUNE_UNTIL:
			px += 6
		return px
	var r := n - DODGE_IMMUNE_UNTIL
	var i := k - DODGE_IMMUNE_UNTIL - 1
	if r == ROLL_RECOVERY_PX.size():
		return ROLL_RECOVERY_PX[i]
	return 6 / r + (1 if i < 6 % r else 0)


## The attack under way's wind-up, active ticks and reach: the weapon's light attack, or its
## heavy (base, wind-up and recovery doubled unless the weapon lists its own).
func attack_windup() -> int:
	return int(weapon.get("heavy_windup", 2 * int(weapon.get("windup", 4)))) if heavy else int(weapon.get("windup", 4))


func attack_active() -> int:
	return int(weapon.get("heavy_active", int(weapon.get("active", 1)))) if heavy else int(weapon.get("active", 1))


func attack_recovery() -> int:
	var r := heavy_recovery if heavy else recovery
	if frenzy_ticks > 0:
		for e in bar:
			if String((e["active"] as Dictionary).get("kind", "")) == "rage_buff":
				r = r * int(e["active"].get("recovery_pct", 80)) / 100   # Frenzy: -20% recovery
	return r


func attack_range() -> int:
	return int(weapon.get("heavy_range", int(weapon.get("range", 24)))) if heavy else int(weapon.get("range", 24))


## Critical chance in percent: LCK / 4, at most 15.
func crit_chance() -> int:
	return clampi(stat("LCK") / 4, 0, CRIT_CAP)


## True while a dodge roll or a Sidestep makes the delver immune to hits.
func immune() -> bool:
	if state == ST_DODGE:
		return state_ticks >= 1 and state_ticks <= DODGE_IMMUNE_UNTIL
	if state == ST_SIDESTEP:
		return state_ticks >= int(dash_def.get("immune_from", 1)) and state_ticks <= int(dash_def.get("immune_to", 0))
	return false


func passive_id() -> String:
	return String(passive.get("id", ""))


func active_id() -> String:
	return String(active.get("id", ""))


func write_state(w: StateWriter) -> void:
	w.i(slot)
	w.i(x)
	w.i(y)
	w.i(aim)
	w.i(hp)
	w.i(stamina100)
	w.i(soul100)
	w.i(state)
	w.i(state_ticks)
	w.i(dodge_dir)
	w.b(guarding)
	w.i(idle_ticks)
	w.i(prev_low)
	w.i(prev_high)
	w.i(level)
	w.i(xp)
	w.i(first_kills_run.size())
	for id in first_kills_run:
		w.i(int(Content.monster(id).get("number", 0)))
	w.i(absorbed.size())
	for e in absorbed:
		w.i(int(e["slot"]))
		w.i(int(Content.essence(String(e["id"])).get("number", 0)))
		w.i(Sheet.COLOURS.find(String(e["colour"])) + 1)
		w.i(int(e["grade"]))
	w.i(death_tick)
	w.i(int(Content.monster(death_cause).get("number", 0)) if not death_cause.is_empty() else 0)
	w.i(active_cd)
	w.i(guard_held)
	w.i(guard_lower)
	w.i(guard_linger)
	w.b(winded)
	w.i(move_dir)
	w.i(attackers.size())
	for a in attackers:
		w.i(a)
	w.i(heavy_attacker)
	st.write_state(w)
	w.b(lines_due)
	w.i(bar.size())
	for k in bar.size():
		w.i(int(Content.essence(String(bar[k]["essence"])).get("number", 0)))
		w.i(bar_cd[k])
	w.i(melee_hits)
	w.i(unseen_ticks)
	w.b(cloaked)
	w.b(cloak_opener)
	w.b(opener)
	w.i(still_ticks)
	w.i(heat_until)
	w.i(last_target)
	w.i(dash_dir)
	w.i(dash_from_x)
	w.i(dash_from_y)
	w.i(dash_hits.size())
	for id in dash_hits:
		w.i(id)
	w.i(snare_id)
	w.i(cold)
	w.i(curses)
	w.i(shards)
	w.i(shard_grams)
	w.i(dealt)
	w.i(healed_given)
	w.i(blocked_hp)
	w.i(neutral_ticks)
	w.i(satiety)
	w.i(hunger)
	w.i(pack.size())
	for it in pack:
		w.i(Content.code(String(it["id"])))
		w.i(int(it["count"]))
	for b in buttons:
		w.i(Content.code(b))
	w.b(torch_lit)
	w.b(torch_burning)
	w.i(torch_hold)
	w.i(Content.code(using))
	w.i(use_ticks)
	w.i(use_button)
	w.i(draught_ready)
	w.i(rummage_button)
	w.i(rummage_ticks)
	w.i(gear_ticks)
	w.i(gear_piece)
	for cd in relic_cd:
		w.i(cd)
	w.i(seal_window)
	w.i(brace_ticks)
	w.i(steady_relic_ticks)
	w.i(quicken_ticks)
	w.b(reprieve_spent)
	w.i(take_remains)
	w.i(take_ticks)
	w.i(open_chest)
	w.i(open_ticks)
	w.i(found_grams)
	w.i(key_ticks)
	w.i(stele_ticks)
	w.i(forsworn)
	w.i(rites_run.size())
	w.i(lamp_oil)
	w.b(lamp_open)
	w.i(lamp_out)
	w.i(shutter_ticks)
	w.i(keg_ticks)
	w.b(rite_visit)
	w.i(basin_ticks)
	w.i(gear_log.size())
	w.i(fangs_ticks)
	w.i(pierce_until)
	w.i(rooted_ticks)
	w.i(frenzy_ticks)
	w.i(knit_ticks)
	w.i(blood_mark)
	w.i(blood_until)
	w.i(thirst_until)
	w.i(thirst_next)
	w.i(undying_until)
	w.i(knit_target)
	w.i(regen_stop)
	w.i(leech_ticks)
	w.i(leech_left)
	w.i(ward_until)
	w.i(fonts_drunk)
	w.i(font_ticks)
	w.i(marks_run.size())
	for mk in marks_run:
		w.i(int(Content.table("marks").get(mk, {}).get("number", 0)))
	w.i(use_orb)
	w.i(absorb_orb)
	w.i(absorb_ticks)
	w.i(raw_left)
	w.i(raw_served)
	w.i(kindled_hits)
	w.i(blooded_until)
	w.i(stash_ticks)
	w.i(stash.size())
	for g in stash:
		w.i(Content.code(String(g["id"])))
		w.i(int(g["count"]))
	w.i(worn.size())
	for piece in worn:
		w.i(Content.code(String(piece["id"])))
		w.i(Sheet.SLOTS.find(String(piece["slot"])))
		w.i(int(piece["tier"]))
		w.i(int(piece.get("index", -1)))
	var keys := wears.keys()
	keys.sort()
	for k: int in keys:
		w.i(k)
		w.i(int(wears[k]))
	w.b(idle)
	w.i(portals_run.size())
	for n in portals_run:
		w.i(n)
	w.i(rifts_entered.size())
	for id in rifts_entered:
		w.i(int(Content.table("rifts").get(id, {}).get("number", 0)))
	w.i(frozen_ticks)
	w.i(hit_tick)
	w.b(heavy)
	w.i(roll_ticks)
	w.i(roll_ready)
	w.i(roll_buffer)
	w.i(hitstun_ticks)
	w.i(steady_ticks)
	w.b(sprinting)
	w.b(absent)
	for code in Content.stat_order():
		w.i(stat(code))


## A status on this delver (Status Effects) from `base` ticks, by `by` (content id). Returns
## [the status that took hold, its ticks], or ["", 0].
func afflict(status: String, base: int, by: String) -> Array:
	if steady_relic_ticks > 0:
		return ["", 0]               # №2907 Warder's Vambrace: no new status effects
	return st.afflict(self, status, base, by, -1)


## A status's length on this delver: its resisting stat (Status Effects), and none at all when
## a threshold makes it immune (Pin at MR 80).
func length_of(r: Dictionary, base: int) -> int:
	var at: Dictionary = r.get("immune_at", {})
	if not at.is_empty() and stat(String(at["stat"])) >= int(at["at"]):
		return 0
	var spec: Dictionary = r.get("resist", {})
	return Status.resisted(r, base, stat(String(spec["stat"])) if not spec.is_empty() else 0)


func status_stat(code: String) -> int:
	return stat(code)


## Walking speed after slows (Status Effects): they add, after Adaptability, to -50% at most.
## `extra` is a ground slow that adds with them (a slime trail, Hazards).
func slowed(speed_px_s: int, extra: int = 0) -> int:
	return speed_px_s * (100 - mini(st.slow_pct(stat("ADP"), false) + extra, Status.SLOW_CAP_PCT)) / 100


## Armour after Corroded stacks (Family - Aberrations): PR minus 2 a stack, never below 0.
func armour_pr() -> int:
	var pr := maxi(0, stat("PR") - st.count("corroded") * int(Status.row("corroded").get("pr_minus", 2)))
	if st.has("warded"):
		# The Orc Shaman Essence's Warding Chant: PR x 3, at least +15, never above 100.
		var w := Status.row("warded")
		pr = mini(int(w.get("pr_cap", 100)), maxi(pr * int(w.get("pr_mult", 3)), pr + int(w.get("pr_min_gain", 15))))
	return pr


## This delver's C11 descent result at the end of the run.
func descent_result() -> Dictionary:
	var essences: Array = []
	for e in absorbed:
		essences.append({"slot": int(e["slot"]), "id": String(e["id"]), "colour": String(e["colour"]), "grade": int(e["grade"])})
	return {
		"slot": slot, "asset": asset, "xpGained": xp - start_xp, "xp": xp, "level": level,
		"firstKills": first_kills_run.duplicate(), "essences": essences,
		"alive": alive(), "death": null if alive() else {"tick": death_tick, "cause": death_cause},
		"curses": persistent_curses(),
		"rifts": rifts_entered.duplicate(),
		"shards": shards if alive() else 0,
		"portals": portals_run.duplicate(),
		"contribution": {"damage": dealt, "healing": healed_given, "blocked": blocked_hp},
		"idle": idle,
		"goods": goods() if alive() else [],
		"marks": marks_run.duplicate(),
		"rites": rites_run.duplicate(),
		"rawServed": raw_served,
	}


## C11 M3 goods: the stacks carried out (consumables, tools; the Hidden Hold's with them), by
## ascending id, none empty.
func goods() -> Array:
	var by := {}
	for it in pack + stash:
		if int(it["count"]) > 0:
			by[String(it["id"])] = int(by.get(String(it["id"]), 0)) + int(it["count"])
	var out: Array = []
	for id: String in by:
		out.append({"id": id, "count": int(by[id])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) < String(b["id"]))
	return out


## C11 `curses`: the living keep their stacks only from 15 (the rest fade at Noonfall); the dead
## report the stacks they died with.
func persistent_curses() -> int:
	if not alive():
		return curses
	return curses if curses >= int(Status.row("curse").get("fade_below", 15)) else 0
