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

const ATTACK_CUFF := -1          # attack_index for the shooter's cuff
const ATTACK_SNARE := -2         # attack_index for Lay Snare

const RADIUS := 8                # default body radius in pixels
const HARD_CONTROL_IMMUNE := 90  # after a Root ends, no Root for 90 ticks (Status Effects)
const NUMB_SLOW_PCT := 20
const NUMB_BASE_TICKS := 45      # Numb's base length (Status Effects)
const SLOW_CAP_PCT := 50
const CHILL_SLOW_PCT := 30
const POISON_EVERY := 15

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

# state
var x: int = 0                   # 16.16 pixels
var y: int = 0
var aim: int = 0
var hp: int = 0
var state: int = ST_IDLE
var state_ticks: int = 0
var target: int = -1             # slot of the delver it is fighting, or -1
var threat: Array[int] = []      # one entry per party slot: damage removed
var root_ticks: int = 0          # Root: no movement; may still strike
var root_immune: int = 0         # ticks of Root immunity left
var numb_ticks: int = 0          # Numb: -20% move speed (half for wardens and lords)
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
var chill_ticks: int = 0         # Chill: -30% move speed (half for wardens and lords)
var poison_ticks: int = 0        # light poison from a delver's Tainted Shot
var poison_age: int = 0
var poison_slot: int = -1        # the delver whose poison it is: the kill is theirs
var stun_immune: int = 0         # a stun, and 90 ticks after it, admit no new stun
var pinned_ticks: int = 0        # a taunt pins the monster to its taunter (Threat rule 7)
# a warden's pattern (warden.gd)
var w_started: bool = false      # the fight clock has started
var w_phase: int = 0
var w_clock: int = 0             # tick inside the phase's cycle
var w_act: int = -1              # the rotation entry under way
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
	return m


func alive() -> bool:
	return state != ST_DEAD


func boss() -> bool:
	return role == "warden" or role == "lord"


func attacks() -> Array:
	return def.get("attacks", [])


## The attack under way (or the next one, outside an attack).
func attack() -> Dictionary:
	match attack_index:
		ATTACK_CUFF:
			return def.get("cuff", {})
		ATTACK_SNARE:
			return def.get("snare", {})
	var list := attacks()
	return list[attack_index] if attack_index >= 0 and attack_index < list.size() else {}


func next_attack() -> Dictionary:
	var list := attacks()
	return list[pattern % list.size()] if not list.is_empty() else {}


func in_table(slot: int) -> bool:
	return (table >> slot) & 1 == 1


## A status length after resistance: base x (100 - R) / 100, never below 25% of base (Status Effects).
static func status_length(base: int, resist_pct: int) -> int:
	return maxi(base * 25 / 100, base * (100 - clampi(resist_pct, 0, 100)) / 100)


## Roots for `base` ticks unless immune. Wardens and lords are immune to hard control; a variant
## or a Named takes it for half. MR resists at MR / 2 percent. True when it took hold.
func root(base: int) -> bool:
	if boss() or root_immune > 0:
		return false
	var ticks := status_length(base, int(def.get("mr", 0)) / 2)
	if role == "variant" or role == "named":
		ticks /= 2
	root_ticks = maxi(root_ticks, ticks)
	return true


## Numb for `base` ticks; a family that resists poison halves it (Family - Goblins).
func numb(base: int) -> void:
	var ticks := base / 2 if (def.get("resist", []) as Array).has("poison") else base
	numb_ticks = maxi(numb_ticks, ticks)


## Chill for `base` ticks; a family that resists cold (the rime) halves it.
func chill(base: int) -> void:
	var ticks := base / 2 if (def.get("resist", []) as Array).has("cold") else base
	chill_ticks = maxi(chill_ticks, ticks)


## Light poison for `base` ticks from a delver; a family that resists poison halves it. It
## refreshes, never stacks.
func poison(base: int, slot: int) -> void:
	var ticks := base / 2 if (def.get("resist", []) as Array).has("poison") else base
	if poison_ticks == 0:
		poison_age = 0
	poison_ticks = maxi(poison_ticks, ticks)
	poison_slot = slot


## A stun for `base` ticks (a variant or Named: `half`). Wardens and lords are immune, and no
## stun lands within 90 ticks of the last one ending. MR resists at MR / 2 percent.
func stun_length(base: int, half: int) -> int:
	if boss() or stun_immune > 0:
		return 0
	var ticks := status_length(half if role == "variant" or role == "named" else base, int(def.get("mr", 0)) / 2)
	stun_immune = ticks + HARD_CONTROL_IMMUNE
	return ticks


## Move speed after slows, in pixels per second: they add to -50%; wardens take them at half.
func move_speed() -> int:
	var slow := 0
	if numb_ticks > 0:
		slow += NUMB_SLOW_PCT / 2 if boss() else NUMB_SLOW_PCT
	if chill_ticks > 0:
		slow += CHILL_SLOW_PCT / 2 if boss() else CHILL_SLOW_PCT
	return int(def.get("speed", 48)) * (100 - mini(slow, SLOW_CAP_PCT)) / 100


## Counts statuses down by one tick; called once per tick after the monster acts.
func tick_statuses() -> void:
	if root_ticks > 0:
		root_ticks -= 1
		if root_ticks == 0:
			root_immune = HARD_CONTROL_IMMUNE
	elif root_immune > 0:
		root_immune -= 1
	if numb_ticks > 0:
		numb_ticks -= 1
	if chill_ticks > 0:
		chill_ticks -= 1
	if stun_immune > 0:
		stun_immune -= 1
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
	w.i(root_ticks)
	w.i(root_immune)
	w.i(numb_ticks)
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
	w.i(chill_ticks)
	w.i(poison_ticks)
	w.i(poison_age)
	w.i(poison_slot)
	w.i(stun_immune)
	w.i(pinned_ticks)
	w.b(w_started)
	w.i(w_phase)
	w.i(w_clock)
	w.i(w_act)
	w.i(w_roar)
	w.i(w_roar_len)
	w.i(w_daze)
	w.i(w_end_x)
	w.i(w_end_y)
	w.i(w_charge_pillar)
	w.b(w_dashing)
