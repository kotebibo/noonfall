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
	return p


func write_state(w: StateWriter) -> void:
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
