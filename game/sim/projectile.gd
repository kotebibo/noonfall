class_name Projectile
## A flying shot: an arrow loosed by a delver (contract C1 lists `projectiles` as a read-only view).
## It moves `speed` pixels a tick along `dir` and hits the first living monster whose body it
## enters, or falls after `range_px` pixels. Every field that affects results is written in
## write_state(), in declaration order.

const SUBSTEP_PX := 2            # collision is checked every 2 px along the path

var id: int = 0
var slot: int = 0                # the delver who loosed it
var x: int = 0                   # 16.16 pixels
var y: int = 0
var dir: int = 0                 # angle units
var speed: int = 8               # pixels per tick
var travelled: int = 0           # pixels
var range_px: int = 160
var skill_pct: int = 100         # step 1 of a hit: weapon base x skill% / 100
var pin: bool = false            # Pinning Shot: roots a normal monster, Numbs anything else
var alive: bool = true
var monster: int = -1            # the monster that shot it, or -1 for a delver's arrow
var damage: int = 0              # a monster's shot: the hit's listed damage
var damage_type: String = ""
var rider: String = ""           # a status the shot carries, if any
var rider_ticks: int = 0
var kind: String = ""            # the shooter's content id, the cause if it kills
var hit_class: String = "light"  # a monster's shot: light or heavy (hit-stun and knockback)
var heavy: bool = false          # a delver's heavy arrow
var pierce: int = 0              # Skewer Shot: more enemies it passes through after the first
var pierced: Array[int] = []     # the monsters it has struck
var opener: bool = false         # loosed from a Stonecloak: critical
var element: String = ""         # a magic bolt's element (the caster's attuned element), else ""
var riders: Dictionary = {}      # a skill shot's statuses by the target's role (normal, other)


static func loose(entity_id: int, d: Delver, aim: int, skill: int, pins: bool) -> Projectile:
	var p := Projectile.new()
	p.id = entity_id
	p.slot = d.slot
	p.x = d.x
	p.y = d.y
	p.dir = aim
	p.speed = int(d.weapon.get("speed", 8))
	p.range_px = int(d.weapon.get("range", 160))
	p.skill_pct = skill
	p.pin = pins
	if int(d.weapon.get("type", 0)) == Combat.TYPE_MAGIC:
		p.element = d.attuned     # the focus: magic in the attuned element (C7)
	return p


## A monster's shot: it leaves on the first active tick along the aim locked at the wind-up.
static func shot(entity_id: int, m: Monster, atk: Dictionary) -> Projectile:
	var p := Projectile.new()
	p.id = entity_id
	p.slot = -1
	p.monster = m.id
	p.kind = m.kind
	p.x = m.x
	p.y = m.y
	p.dir = m.aim
	p.speed = int(atk.get("speed", 5))
	p.range_px = int(atk.get("range", 176))
	p.damage = int(atk.get("damage", 10))
	p.damage_type = String(atk.get("type", "piercing"))
	p.hit_class = String(atk.get("hit", "light"))
	var rider_def: Dictionary = atk.get("rider", {})
	p.rider = String(rider_def.get("status", ""))
	p.rider_ticks = int(rider_def.get("ticks", 0))
	return p


func write_state(w: StateWriter) -> void:
	w.i(pierce)
	w.i(pierced.size())
	w.i(id)
	w.i(slot)
	w.i(x)
	w.i(y)
	w.i(dir)
	w.i(speed)
	w.i(travelled)
	w.i(range_px)
	w.i(skill_pct)
	w.b(pin)
	w.b(alive)
	w.i(monster)
	w.i(damage)
	w.i(rider_ticks)
	w.i(Monster.DAMAGE_TYPES.find(element))
	w.b(opener)
	w.b(heavy)
