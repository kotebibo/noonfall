class_name Shard
## A noonshard on the ground (Noonshards, Monster Drops): one per kill, of the monster's grade,
## worth its grade's value scaled by the party. Touching it within 24 px pays every eligible member at
## once (Loot Rules); it lasts 1,800 ticks. Every field that affects results is written in
## write_state(), in declaration order.

const LIFETIME := 1800
const PICKUP_PX := 24
## Value (shards) and weight (grams) by grade 1 to 9 (Noonshards).
const VALUE: Array[int] = [0, 500000, 150000, 50000, 15000, 5000, 1500, 400, 100, 20]
const GRAMS: Array[int] = [0, 800, 600, 500, 400, 300, 200, 100, 50, 20]

var id: int = 0
var grade: int = 9
var value: int = 0
var x: int = 0                   # 16.16 pixels
var y: int = 0
var ticks_left: int = LIFETIME
var place: int = 0               # 0 the floor, else the open rift's number
var alive: bool = true
var offering: String = ""       # a Stele monster's grade-8 shard: picked up whole as this rift's offering
var glint: int = 0               # slots holding Glint within its radius when the monster died


static func drop(entity_id: int, grade_n: int, worth: int, px: int, py: int, where: int) -> Shard:
	var s := Shard.new()
	s.id = entity_id
	s.grade = clampi(grade_n, 1, 9)
	s.value = worth
	s.x = px
	s.y = py
	s.place = where
	return s


## Grams a share of `share` shards of grade `g` weighs: value scaled by the grade's grams per value.
static func grams_of(g: int, share: int) -> int:
	var k := clampi(g, 1, 9)
	return share * GRAMS[k] / VALUE[k]


func write_state(w: StateWriter) -> void:
	w.i(id)
	w.i(grade)
	w.i(value)
	w.i(x)
	w.i(y)
	w.i(ticks_left)
	w.i(place)
	w.b(alive)
	w.i(glint)
	w.i(int(Content.table("rifts").get(offering, {}).get("number", -1)))
