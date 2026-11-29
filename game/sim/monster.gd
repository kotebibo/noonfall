class_name Monster
## A monster inside the simulation. Plain data; behaviour lives in ai.gd (Monster Behaviours).
## Every field that affects results is written in write_state(), in declaration order.

# The one state machine (Monster Behaviours, first table). Numbers 0 to 4 are kept from the
# foundation so presentation code reading WINDUP and RECOVER still works.
const ST_IDLE := 0
const ST_ENGAGE := 1
const ST_CHASE := 1              # the foundation's name for ENGAGE
const ST_WINDUP := 2
const ST_RECOVER := 3
const ST_DEAD := 4
const ST_ALERT := 5
const ST_INTENT := 6
const ST_ACTIVE := 7
const ST_STAGGER := 8
const ST_SEARCH := 9
const ST_RETURN := 10
const ST_COLLAPSED := 11         # an undead's core (Family - Undead): no threat, no attacks

const ATTACK_CUFF := -1          # attack_index for the shooter's cuff
const ATTACK_SNARE := -2         # attack_index for Lay Snare
const ATTACK_OPENING := -3       # attack_index for an ambusher's Opening Strike
## Damage types in the affinity matrix (Damage Types and Affinities).
const DAMAGE_TYPES: Array[String] = ["slashing", "blunt", "piercing", "fire", "cold", "lightning", "earth", "poison", "holy", "dark"]

const RADIUS := 8                # default body radius in pixels
const NUMB_BASE_TICKS := 45      # Numb's base length (Status Effects)

# identity (fixed at creation)
var id: int = 0
var kind: String = ""
var number: int = 0              # the monster's stable number from monsters.json
var def: Dictionary = {}
var role: String = "normal"      # normal | variant | named | warden | lord
var max_hp: int = 0
var home_x: int = 0              # the anchor
var home_y: int = 0
var pack: int = 0                # pack-mates share a pack number
var radius: int = RADIUS
var never_leash: bool = false    # arena monsters spawned engaged
var aff: Dictionary = {}         # damage type -> percent taken: family, then traits, then its own row
var traits: Array[String] = []   # the family's traits and its own
var minion: bool = false         # a copy or summon: no experience, no drops
var respawned: bool = false      # a returned room pack: drops, but no experience (Monster Drops)

# state
var x: int = 0                   # 16.16 pixels
var y: int = 0
var aim: int = 0
var hp: int = 0
var state: int = ST_IDLE
var state_ticks: int = 0
var target: int = -1             # slot of the delver it is fighting, or -1
var threat: Array[int] = []      # one entry per party slot: damage removed
var summon_threat: Dictionary = {}   # a delver's summon (entity id) -> the damage it removed (C1 M3)
var target_summon: int = -1      # the summon it is fighting instead of its delver target, or -1
var st := Status.new()           # Status Effects (status.gd): the same table as a delver's
var table: int = 0               # bit per slot: delvers in its threat table
var pattern: int = 0             # index of the next attack of the pattern
var attack_index: int = 0        # the attack under way (ATTACK_CUFF, ATTACK_SNARE)
var holds_slot: int = -1         # the delver whose attack slot it holds
var hit_mask: int = 0            # delvers already hit by the attack under way
var lock_x: int = 0              # position at the first wind-up tick
var lock_y: int = 0
var stagger_len: int = 0
var last_x: int = 0              # where the target was last seen
var last_y: int = 0
var quiet_ticks: int = 0         # notices nothing while above 0
var alert_from: int = -1         # a pack-mate's alert, taken next tick: the slot to face
var alert_at: int = 0            # the tick that alert was raised
var back_off: int = 0            # ticks of backing away left (shooter)
var back_off_cd: int = 0
var snare_used: bool = false
var ring: int = -1               # the lunger's place on the ring of 8, or -1
var path: Array[int] = []        # tile keys still to walk (Grid)
var pinned_ticks: int = 0        # a taunt pins the monster to its taunter (Threat rule 7)
var life_hp: int = 0             # an undead's health for this life; a rise halves it
var last_slot: int = -1          # the last delver whose damage landed
var last_hurt: int = -100000     # the tick damage last landed
var hidden: bool = false         # an ambusher hidden while IDLE
var opening: bool = false        # an ambusher still holds its Opening Strike
var blink_at: int = -1           # Glimmer: the tick of a pending blink, or -1
var blink_x: int = 0             # away from this point (the attacker's centre)
var blink_y: int = 0
var blink_ready: int = 0         # no Glimmer before this tick
var roam: int = -1               # its roaming pack, or -1
var dark_extra: int = 0          # ticks the dark rule added to the wind-up under way
var owner: int = -1              # a summoned monster's summoner (its entity id), or -1
var burrowed: bool = false       # a Shale Wyrm underground: unseen and undamageable
var burrow_ticks: int = 0
var weak_until: int = 0          # Weak Point (Ridge Stalker Essence): +10% physical taken before this tick
var order: String = ""           # an Ossuary Knight's order (monsters.json orders), drawn at its spawn
var hp_log: Array[int] = []      # health_rewind: its health every `every` ticks, newest last
var rewound: bool = false        # health_rewind spent (once per life)
var acid_ready: int = 0          # acid_splash: no splash before this tick
var ward_ready: int = 0          # the grey order's ward: the next hit after this tick is cut
var acid_from: Array[int] = []   # per slot: no Acid Blood back to that slot's attacker before this tick
var chest: int = -1              # a Mimic's chest (its entity id), or -1
var mend_stop: int = 0           # Grave Mending is stopped until this tick (a holy hit)
var sealed_ticks: int = 0        # №9311 Rimeseal Ring: only light and heavy attacks while above 0
# a warden's pattern (warden.gd)
var w_started: bool = false      # the fight clock has started
var w_phase: int = 0
var w_clock: int = 0             # tick inside the phase's cycle
var w_act: int = -1              # the rotation entry under way
# a floor lord's fight (lord.gd, Floor Lords)
var once_done: bool = false      # a phase's once-only move (the Foreman's Shift Change) has run
var verdict_until: int = 0       # Ferrun's Verdict: every type at verdict_pct until this tick
var verdict_pct: int = 100
var fire_at: int = -100000      # the last tick fire damage landed on it (Rimeblood's Thawing)
var w_thaw: bool = false        # Rimeblood's Thawing as last told (boss_state)
var w_mist: bool = false         # Mist Step under way: untargetable (Duke Veyran)
var w_heart: int = -1            # the Duke's Heart's entity id once it has risen, else -1
var w_points: int = 0            # an Oath's break points this channel (Ser Halrec)
var w_broken: bool = false       # the Oath under way is broken
var l_writ: bool = false         # the party holds a writ: its trophies mint, else they are seized
var l_index: int = 0             # the rotation entry next
var l_rest: int = 0              # rest left before the next pattern
var l_move: String = ""          # the pattern under way ("" between patterns)
var l_tele: int = 0              # ticks of its telegraph shown
var l_target: int = -1           # the slot it locked at the telegraph's start
var l_tolls: int = 0             # tolls this fight, percent of maximum health
var l_reeling: int = 0           # Reeling left: no action, 150% damage taken
var l_outside: int = 0           # ticks with no living delver inside its arena
var l_first_hit: int = -1        # the tick of the first hit: the enrage counts from it
var l_answered: bool = false     # the pattern under way has been answered
var w_roar: int = 0              # ticks of roar left (a phase change)
var w_roar_len: int = 0
var w_daze: int = 0              # ticks of Daze left; the clock is frozen
var w_end_x: int = 0             # where the Charge's line ends
var w_end_y: int = 0
var w_charge_pillar: int = -1    # the pillar the Charge will meet, or -1
var w_dashing: bool = false


static func spawn(entity_id: int, kind_id: String, px: int, py: int, players: int, role_name: String) -> Monster:
	var m := Monster.new()
	m.id = entity_id
	m.kind = kind_id
	m.def = Content.monster(kind_id)
	m.number = int(m.def.get("number", 0))
	m.role = role_name
	m.radius = int(m.def.get("radius", RADIUS))
	m.max_hp = Combat.scaled_hp(int(m.def.get("hp", 1)), role_name, players)
	m.hp = m.max_hp
	m.x = px << 16
	m.y = py << 16
	m.home_x = m.x
	m.home_y = m.y
	m.threat.resize(players)
	m.threat.fill(0)
	m.life_hp = m.max_hp
	m.minion = int(m.def.get("minion", 0)) == 1
	m.traits = traits_of(m.def)
	m.aff = affinity_of(m.def)
	if String(m.def.get("behaviour", "")) == "ambusher":
		m.hidden = true
		m.opening = true
	if String(m.def.get("behaviour", "")) == "burrower":
		m.hidden = true            # a Shale Wyrm waits under the open ground
		m.burrowed = true
	return m


## A monster's traits: its family's (families.json), then its own (traits.json ids).
static func traits_of(def: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var fam: Dictionary = Content.table("families").get(String(def.get("family", "")), {})
	for t: String in fam.get("traits", []):
		if not out.has(t) and not (def.get("without", []) as Array).has(t):
			out.append(t)               # `without`: a family trait this kind lacks (Ser Halrec: no core)
	for t: String in def.get("traits", []):
		if not out.has(t):
			out.append(t)
	return out


## Percent of each damage type a monster takes: 100, then its family's row, then each trait's,
## then its own `affinity` (C7). 150 weak, 50 resistant, 0 immune.
static func affinity_of(def: Dictionary) -> Dictionary:
	var out := {}
	for t in DAMAGE_TYPES:
		out[t] = 100
	var fam: Dictionary = Content.table("families").get(String(def.get("family", "")), {})
	out.merge(fam.get("affinity", {}), true)
	for t: String in traits_of(def):
		out.merge((Content.table("traits").get(t, {}) as Dictionary).get("affinity", {}), true)
	out.merge(def.get("affinity", {}), true)
	return out


func affinity(damage_type: String) -> int:
	return int(aff.get(damage_type, 100))


func has_trait(id: String) -> bool:
	return traits.has(id)


func trait_def(id: String) -> Dictionary:
	return Content.table("traits").get(id, {}) if traits.has(id) else {}


## Armour after Corroded stacks (Family - Aberrations): PR minus 2 a stack, never below 0.
func armour_pr() -> int:
	return maxi(0, int(def.get("pr", 0)) - st.count("corroded") * int(Status.row("corroded").get("pr_minus", 2)))


func alive() -> bool:
	return state != ST_DEAD


func boss() -> bool:
	return role == "warden" or role == "lord"


func attacks() -> Array:
	return def.get("attacks", [])


## The attack under way (or the next one, outside an attack).
func attack() -> Dictionary:
	match attack_index:
		ATTACK_OPENING:
			return def.get("opening", {})
		ATTACK_CUFF:
			return def.get("cuff", {})
		ATTACK_SNARE:
			return def.get("snare", {})
	var list := attacks()
	return list[attack_index] if attack_index >= 0 and attack_index < list.size() else {}


func next_attack() -> Dictionary:
	var k := next_index()
	return attacks()[k] if k >= 0 else {}


## The index of the next attack in its pattern: a sealed monster passes over every attack but
## light and heavy ones (Relic Catalogue №9311), and has none (-1) when nothing else is left.
func next_index() -> int:
	var list := attacks()
	if list.is_empty():
		return -1
	if sealed_ticks <= 0:
		return pattern % list.size()
	for step in list.size():
		var k := (pattern + step) % list.size()
		if ["light", "heavy"].has(String(list[k].get("hit", "light"))):
			return k
	return -1


func in_table(slot: int) -> bool:
	return (table >> slot) & 1 == 1


## A status from a delver (`slot`) for `base` ticks. Returns [the status that took hold, its
## ticks], or ["", 0].
func afflict(status: String, base: int, slot: int) -> Array:
	return st.afflict(self, status, base, "", slot)


## A status's length on this monster (Status Effects): MR or PR from monsters.json; a warden or
## lord is immune to hard control; a variant or Named takes hard control for half; a monster that
## resists the status's element halves it and one immune to it never receives it (its affinity).
func length_of(r: Dictionary, base: int) -> int:
	var hard := int(r.get("hard", 0)) == 1
	var element := String(r.get("element", ""))
	if (hard and boss()) or (not element.is_empty() and affinity(element) == 0):
		return 0
	if (trait_def("immovable").get("immune", []) as Array).has(String(r.get("id", ""))):
		return 0                     # the Ramhorn: never Pinned
	var at: Dictionary = r.get("immune_at", {})
	if not at.is_empty() and status_stat(String(at["stat"])) >= int(at["at"]):
		return 0
	var spec: Dictionary = r.get("resist", {})
	var n := Status.resisted(r, base, status_stat(String(spec["stat"])) if not spec.is_empty() else 0)
	if hard and (role == "variant" or role == "named"):
		n /= 2
	if not element.is_empty() and affinity(element) < 100:
		n /= 2
	return n


## A monster's resisting stats: MR and PR from its row; element resistance is its family's.
func status_stat(code: String) -> int:
	match code:
		"MR":
			return int(def.get("mr", 0))
		"PR":
			return int(def.get("pr", 0))
	return 0


func rooted() -> bool:
	return st.stops("move")


## Move speed after slows, in pixels per second: they add to -50%; wardens and lords take them
## at half strength.
func move_speed() -> int:
	return int(def.get("speed", 48)) * (100 - mini(st.slow_pct(0, boss()), Status.SLOW_CAP_PCT)) / 100


## Counts statuses other than damage over time down by one tick; called once per tick after
## the monster acts. Pulses tick at the start of the step (Sim._monster_pulses).
func tick_statuses() -> void:
	st.tick(Status.OTHERS, 1, 0)
	if pinned_ticks > 0:
		pinned_ticks -= 1


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(number)
	w.i(x)
	w.i(y)
	w.i(aim)
	w.i(hp)
	w.i(state)
	w.i(state_ticks)
	w.i(target)
	for t in threat:
		w.i(t)
	w.i(target_summon)
	var ids := summon_threat.keys()
	ids.sort()
	for k: int in ids:
		w.i(k)
		w.i(int(summon_threat[k]))
	st.write_state(w)
	w.i(table)
	w.i(pattern)
	w.i(attack_index)
	w.i(holds_slot)
	w.i(hit_mask)
	w.i(lock_x)
	w.i(lock_y)
	w.i(stagger_len)
	w.i(last_x)
	w.i(last_y)
	w.i(quiet_ticks)
	w.i(alert_from)
	w.i(alert_at)
	w.i(back_off)
	w.i(back_off_cd)
	w.b(snare_used)
	w.i(ring)
	w.i(path.size())
	for k in path:
		w.i(k)
	w.i(pinned_ticks)
	w.b(w_started)
	w.i(w_phase)
	w.i(w_clock)
	w.i(w_act)
	w.i(fire_at)
	w.b(w_thaw)
	w.b(w_mist)
	w.i(w_heart)
	w.i(verdict_until)
	w.b(once_done)
	w.i(verdict_pct)
	w.i(w_points)
	w.b(w_broken)
	w.b(l_writ)
	w.i(l_index)
	w.i(l_rest)
	w.i(Content.lord_move_code(def, l_move))
	w.i(l_tele)
	w.i(l_target)
	w.i(l_tolls)
	w.i(l_reeling)
	w.i(l_outside)
	w.i(l_first_hit)
	w.b(l_answered)
	w.i(w_roar)
	w.i(w_roar_len)
	w.i(w_daze)
	w.i(w_end_x)
	w.i(w_end_y)
	w.i(w_charge_pillar)
	w.b(w_dashing)
	w.i(life_hp)
	w.i(last_slot)
	w.i(last_hurt)
	w.b(hidden)
	w.b(opening)
	w.i(blink_at)
	w.i(blink_x)
	w.i(blink_y)
	w.i(blink_ready)
	w.i(roam)
	w.i(dark_extra)
	w.i(owner)
	w.b(burrowed)
	w.i(burrow_ticks)
	w.i(chest)
	w.i(weak_until)
	w.i(["", "red", "white", "grey"].find(order))
	w.i(hp_log.size())
	for v in hp_log:
		w.i(v)
	w.b(rewound)
	w.i(acid_ready)
	w.i(ward_ready)
	for v in acid_from:
		w.i(v)
	w.i(mend_stop)
	w.i(sealed_ticks)
	w.b(minion)
	w.b(respawned)
