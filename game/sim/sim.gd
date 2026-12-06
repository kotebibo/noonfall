class_name Sim
## One run of one party: the whole world, stepped one tick at a time from input records.
## Pure: no nodes, no floats, no clocks. The same script runs in the browser and, headless,
## on the server, which is what makes a run verifiable. Contract C1 in docs/CONTRACTS.md.

const SIM_VERSION := 57          # bump on ANY change that alters results (2 sheets, 3 classes, 4 XP, 5 orbs, 6 monsters, 7 essences, 8 rooms, 9 rimehollow, 10 hoarfang, 11 combat canon, 12 healing and taunts, 13 the status table, 14 the Bell, 15 Floor 1 whole, 16 Floor 1 monsters, 17 Floor 1 essences, 18 the Caster, 19 hazards and curses, 20 open rifts, 21 the haul, 22 light and hunger, 23 portals and Floor 2, 24 Floor 2 monsters, 25 summons, burrows and wards, 26 Floor 2 essences, 27 equipment, 28 relic picks and finds, 29 the relic rules and the reprieve, 30 chests and the Mimic, 31 wear and remains, 32 essence phials, 33 summons in the threat table, 34 the Mimic Essence, 35 Hidden Hold, 36 the floor-lord frame, 37 keyed openings, 38 materials, 39 the Stele, 40 the Forsworn Curse and marks, 41 the keep's monsters and essences, 42 Ser Halrec and Sanguine Bastion, 43 Grusk, the Rimefox and the Troll, 44 the lordstone's floor, 45 bigger bosses, 46 the Iron Barrow's beasts, 47 the Iron Barrow and Ferrun, 48 the Verdigris Shaft and the Foreman, 49 the side tunnel, the seam chest and the warden Burrow Gnome, 50 idle outside the spoils window, 51 the roll buffer and the wind-up cancel, 52 Thawing in the state, 53 Duke Veyran, 54 the Vampire essence, 55 rift threat tables by slot, 56 the absorb hold, 57 Barbarians: marks, Raw Mark and the branches)
const SPOILS_TICKS := 900        # the spoils window of a sealed rift
const CONFIG_KEYS: Array[String] = ["party", "rift", "seed"]   # a rift run
## A Bell descent (C1 as amended for M2, C12) has "floor" in place of "rift" and all of these.
const BELL_KEYS: Array[String] = ["bell", "bell_offset", "floor", "next_seeds", "party_seed", "rift_cooldown", "tether"]
## Stamp kinds (C13) and their payload sizes.
const STAMP_SALT := 1
const STAMP_WARDEN_ROLL := 2
const STAMP_ABSENT := 3
const STAMP_RELIC_PICK := 4
const STAMP_LORD_WAKE := 5
const STAMP_SIZES := {1: 4, 2: 6, 3: 2, 4: 6, 5: 2}
const MEMBER_KEYS: Array[String] = ["sheet", "slot"]
const MAX_PARTY := 5

const OUT_RUNNING := 0
const OUT_CLEAR := 1
const OUT_WIPE := 2
const OUT_ENRAGE := 3
const OUT_TIMEOUT := 4
const OUTCOME_NAMES: Array[String] = ["running", "clear", "wipe", "enrage", "timeout"]

const FIRST_ENTITY_ID := 16      # ids 0..4 are the delvers' slots
const XP_RANGE_PX := 240         # party members this close to a kill share its XP
const WARDEN_XP := 3
const WARDEN_XP_DEEP := 5        # floors 8 and deeper
const DEEP_FLOOR := 8
const LORD_XP := 15
const FIRST_LESSON_GRADE := 9    # a first kill of a grade-9 type drops its orb for that delver alone
const RIFT_DROP_MULT := 10       # essence drops are ten times likelier inside a rift
const SPOILS_OFFSET_PX := 16     # held orbs appear this far east of their owner
const PACK_K := 50               # pack size: base x (100 + 50 x (players - 1)) / 100 (Party Scaling)
const PACK_RING_PX := 20         # extra pack members stand on a ring of 8 this far from the spawn point
const SLIME_SLOW_PCT := 20       # a slime tile: -20% move speed while on it (Hazards)
const CRACK_ID := "cracked_wall"   # the Shaft's crack: its door and its device kind
const BACK_DOOR_ID := "back_door"   # the drift's door into the lift hall, shut by the seal
const SHARD_K := 60              # shard row: 100 + 60 x (players - 1) percent (Party Scaling)
const SHARD_MULT := {"variant": 150, "named": 300, "warden": 3000, "lord": 10000}   # percent of the grade value

# read-only views for presentation
var tick: int = 0
var delvers: Array[Delver] = []
var monsters: Array[Monster] = []
var projectiles: Array[Projectile] = []
var orbs: Array[Orb] = []        # read through orbs_for(slot): an owned orb is its owner's alone
var snares: Array[Snare] = []
var grid: Grid = null
var layout: Dictionary = {}      # read-only view of a built floor: rooms (px), roles, corridors, rift mouth
var braziers: Array[Brazier] = []
var doors: Array[Dictionary] = []   # the Rimehollow's doors: {id, x, y, w, h (tiles), opens, open}
var first_in: int = -1           # the tick the first delver stepped into the arena
var seal_tick: int = -1          # the tick the arena sealed
var first_fire: int = -1         # the arena brazier lit at the seal, by the seed
var crack: Dictionary = {}       # the Shaft's cracked wall: {side, x, y, w, h (tiles), cx, cy (the cache), mimic, seen, damage}
var pillars: Array[Dictionary] = []   # {tx, ty, standing}: 2 x 2 tiles each
var clouds: Array[Dictionary] = []    # Blackdamp's clouds: {id, x, y, radius, until}
var lit_until: int = 0                # Firedamp lights the whole hall until this tick
var marks: Array[Dictionary] = []     # a warden's ground circles: {x, y, radius, land, damage, type, snuff, by, kind}
var items: Array[ItemDrop] = []       # dropped items, kept for C11 once picked up
var trails: Dictionary = {}           # slime tiles (Hazards): tile key -> the tick they dry
var roams: Array[Dictionary] = []     # a Bell floor's roaming packs, one a zone
var room_packs: Array[Dictionary] = []   # a Bell floor's room packs, for respawn (Monster Drops)
var zones: Array[Dictionary] = []     # ground zones: {id, x, y, radius, until, status, slot} (Mire)
var traps: Array[Trap] = []           # a Bell floor's traps (Hazards, traps.json)
var shards: Array[Shard] = []         # noonshards on the ground
var chests: Array[Chest] = []         # a Bell floor's chests (floors.json chest)
var remains: Array[Remains] = []      # the party's dead, where they fell (Ghosts and Remains)
var flares: Array[Dictionary] = []    # thrown flares: {id, slot, x, y, lands, until}
var summons: Array[Dictionary] = []   # delvers' summons: {id, owner, kind, x, y, hp, until, next, speed, damage, every, reach}
var shard_rest: int = 0               # the party remainder of the split (Loot Rules)
# open rifts in a Bell descent (Rift Rules, C1, C12, C13)
var opening: Dictionary = {}          # the floor's scheduled opening: {rift, number, quake (Bell tick), x, y}, or {}
var mouth_open: bool = false          # the mouth stands at the anchor, until the floor closes
var channel_ticks: int = 0            # the leader's channel at the mouth: 90 ticks take the party in
var mouth: Dictionary = {}            # {rift, x, y} while a mouth stands on this floor (a view)
var collapse_next: int = 0            # the tick of the next collapse pulse inside an open rift, 0 when none (a view)
var rift_runs: Array[Dictionary] = []    # {rift, number, opening, enterTick, clearTick, rolls, wx, wy}
var lord_runs: Array[Dictionary] = []    # each lord that rose in this copy: {lord, riseTick, killTick, writ, id}
var keyed: int = 0                       # keyed openings of this run so far (C12 M4: they count from 1)
var stele: Dictionary = {}               # the run's offering: {slot, tick, favours} (C1 M4 result stele)
var drawn_opening: Dictionary = {}       # the floor's opening as this copy drew it (the result's opening)
var _lords_due: Array = []               # [number, writ] of lords woken for a floor below, risen on arrival
var _saved: Dictionary = {}           # the floor's place while the party is inside a rift
var _left_floor_at: Array[int] = []   # [x, y] of the mouth, where the party comes back
var telegraphs: Array[Dictionary] = []
var events: Array[Dictionary] = []

var rift: Dictionary = {}
var rift_number: int = 0
var seed: PackedByteArray = PackedByteArray()
var outcome: int = OUT_RUNNING
var over: bool = false           # the run has ended; with a sealed clear, once the spoils window closed
var clear_tick: int = 0          # the tick the warden fell, 0 if it did not
var spoils_end: int = 0          # a sealed rift's spoils window closes on this tick, 0 when none is open
var deaths: int = 0
var arena_w: int = 0             # pixels
var arena_h: int = 0
var time_limit: int = 0          # ticks
# a Bell descent (C1, C12); zeros in a rift run
var bell: int = 0                # bell_id
var bell_offset: int = 0         # the Bell tick of sim tick 0
var floor: int = 0               # the floor's number (floors.json); 0 in a rift run
var close_tick: int = 0          # the Bell tick at which the floor closes: Noonfall
var next_close_tick: int = 0     # that of the floor its portal leads to, 0 if none
var rift_now: int = 0            # the open rift the party is inside, 0 on the floor (T-052)
var tether: bool = false
var rift_cooldown: int = 0       # bit r set: rift r may not open this Bell
var party_seed: PackedByteArray = PackedByteArray()
var next_seeds: Array[PackedByteArray] = []   # the seeds of the floors below, in order (C12 M3)
var ring_ticks: int = 0          # every living member in the portal's ring, ticks in a row
var _party_config: Array = []    # the config's party, for a descent's new floor
var ignored_stamps: int = 0

var _rng: Array[Rng] = []        # index = stream id
var _crit: Array[Rng] = []       # one critical-hit stream per party slot (Damage and Armour)
var _next_id: int = FIRST_ENTITY_ID
var _party_floor: PackedByteArray = PackedByteArray()   # child(party seed, "floor:<n>")
var _floor_built: Dictionary = {}                      # Floorgen.build of a Bell descent's floor
var _arriving: String = ""                             # the party id while a descent builds the new floor
var _salt: PackedByteArray = PackedByteArray()         # this step's salt, empty when unsalted
var _loot_salted: bool = false   # the loot stream was re-seeded in this salted step
var _crit_salted: Array[bool] = []
var _relic_due: Dictionary = {}  # this step's rift run whose warden_roll dropped a relic not yet picked


## The run of `config` (contract C1), or null when config_error() finds anything wrong with it.
static func create(config: Dictionary) -> Sim:
	if not config_error(config).is_empty():
		return null
	var s := Sim.new()
	s.seed = config["seed"]
	var party: Array = config.get("party", [])
	s._rng.resize(Rng.STREAM_NAMES.size())
	if config.has("floor"):
		s._open_bell(config)
	else:
		s.rift_number = config["rift"]
		s.rift = Content.rift_by_number(s.rift_number)
		s.time_limit = int(s.rift.get("time_limit", 10800))
		for stream_id in range(1, Rng.STREAM_NAMES.size()):
			s._rng[stream_id] = Rng.stream(s.seed, stream_id)
		for slot in party.size():
			s._crit.append(Rng.slot_stream(s.seed, Rng.STREAM_CRIT, slot))
	s._crit_salted.resize(party.size())
	s._crit_salted.fill(false)
	s._carry_in(party)
	var arena: Dictionary = s.rift.get("arena", {})
	s.arena_w = int(arena.get("w", 480))
	s.arena_h = int(arena.get("h", 288))
	s.grid = Grid.from_rift(s.rift, s.arena_w, s.arena_h)
	var starts: Array = s.rift.get("starts", [])
	if s.bell_descent():
		starts = s._build_compass(party)
	elif s.rift.has("layout"):
		starts = s._build_floor(party.size())
	elif s.rift.has("map"):
		starts = s._build_map(party.size())
	for member: Dictionary in party:
		var slot: int = member["slot"]
		var d := Delver.from_sheet(slot, Content.ints(member["sheet"]))
		var start: Dictionary = starts[slot] if slot < starts.size() else {"x": 40 + 20 * slot, "y": 40}
		d.x = int(start.get("x", 40)) << 16
		d.y = int(start.get("y", 40)) << 16
		s.delvers.append(d)
	var players := s.delvers.size()
	if s.bell_descent():
		s._fill_compass(players)
	elif s.rift.has("layout"):
		s._fill_rooms(players)
	elif s.rift.has("map"):
		s._fill_map(players)
		s._issue_lamps()
	# A test arena lists its spawns as monsters; a rift sheet's monsters are ids (C7 M4) and its map spawns.
	var spawns: Array = s.rift.get("monsters", []) if not s.rift.has("map") else []
	for index in spawns.size():
		var spawn: Dictionary = spawns[index]
		var role := String(spawn.get("role", "normal"))
		var count := pack_size(int(spawn.get("count", 1)), players) if role == "normal" else 1
		for k in count:
			var px := int(spawn.get("x", 0))
			var py := int(spawn.get("y", 0))
			if k > 0:
				var units := (k - 1) * 32
				px += Fx.mul(Geo.cos_u(units), PACK_RING_PX << 16) >> 16
				py += Fx.mul(Geo.sin_u(units), PACK_RING_PX << 16) >> 16
			var m := Monster.spawn(s._next_id, String(spawn.get("kind", "")), px, py, players, role)
			s._next_id += 1
			m.pack = int(spawn.get("pack", index))
			s.monsters.append(m)
			if bool(spawn.get("engaged", false)):
				m.never_leash = true
				m.table = (1 << players) - 1
				m.target = s._nearest_delver(m)
				m.state = Monster.ST_ENGAGE
	return s


## A Bell descent (C1, C12). Sim tick k is Bell tick bell_offset + k, and the floor closes at
## its close_tick. Layout and spawns come from the floor seed's children (Floorgen), so every party
## of the Bell walks the same rooms and meets the same packs; loot, crit:<slot> and ai come from
## the party's own child(party seed, "floor:<n>").
func _open_bell(config: Dictionary) -> void:
	floor = config["floor"]
	bell = config["bell"]
	bell_offset = config["bell_offset"]
	tether = config["tether"]
	rift_cooldown = config["rift_cooldown"]
	party_seed = config["party_seed"]
	for ns: PackedByteArray in config["next_seeds"]:
		next_seeds.append(ns)
	_party_config = config["party"]
	var f := Content.floor_by_number(floor)
	close_tick = int(f["close_tick"])
	next_close_tick = int(Content.floor_by_number(int(f.get("next", 0))).get("close_tick", 0))
	rift = {"kind": "floor", "floor": floor, "band": int(f.get("band", 1)), "number": 0}
	rift_number = 0
	time_limit = close_tick - bell_offset
	for stream_id: int in [Rng.STREAM_LAYOUT, Rng.STREAM_SPAWNS]:
		_rng[stream_id] = Rng.stream(seed, stream_id)
	_party_floor = Seeds.party_floor_seed(party_seed, floor)
	for stream_id: int in [Rng.STREAM_LOOT, Rng.STREAM_CRIT, Rng.STREAM_AI]:
		_rng[stream_id] = Rng.stream(_party_floor, stream_id)
	for slot in (config["party"] as Array).size():
		_crit.append(Rng.slot_stream(_party_floor, Rng.STREAM_CRIT, slot))


## The whole floor (Floorgen): the grid, the read-only layout view and the party's starts.
func _build_compass(party: Array) -> Array:
	var f := Content.floor_by_number(floor)
	_floor_built = Floorgen.build(f, seed)
	var w_tiles := int(_floor_built["w"])
	var h_tiles := int(_floor_built["h"])
	arena_w = w_tiles * Grid.TILE
	arena_h = h_tiles * Grid.TILE
	var open: Array = []
	var rooms_view: Array = []
	for r: Dictionary in _floor_built["rooms"]:
		open.append([int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])])
		rooms_view.append({"id": int(r["id"]), "zone": String(r["zone"]), "cell": r["cell"], "role": String(r["role"]),
				"lit": bool(r["lit"]), "x": int(r["x"]) * Grid.TILE, "y": int(r["y"]) * Grid.TILE,
				"w": int(r["w"]) * Grid.TILE, "h": int(r["h"]) * Grid.TILE})
	var corridors_view: Array = []
	for k: Array in _floor_built["corridors"]:
		open.append(k)
		corridors_view.append([int(k[0]) * Grid.TILE, int(k[1]) * Grid.TILE, int(k[2]) * Grid.TILE, int(k[3]) * Grid.TILE])
	grid = Grid.from_open(w_tiles, h_tiles, open)
	var portal: Dictionary = _floor_built["portal"]
	var zones_view := {}
	for z: String in Floorgen.ZONES:
		var info: Dictionary = _floor_built["zones"][z]
		zones_view[z] = {"rooms": info["rooms"], "edge": info["edge"], "far": info["far"],
				"crystal_points": 5 if z == String(portal["zone"]) else 3}
	var anchors: Array = []
	for id: int in _floor_built["anchors"]:
		var at := Floorgen.room_centre(_floor_built["rooms"][id])
		anchors.append({"room": id, "x": at[0], "y": at[1]})
	var pat := Floorgen.room_centre(_floor_built["rooms"][int(portal["room"])])
	var sat := Floorgen.room_centre(_floor_built["rooms"][maxi(0, int(_floor_built["stele"]))])
	for r: Dictionary in rooms_view:
		# The star pool (Floor 2 - The False Sky): its brightest star faces the portal, one of 8 ways.
		var c := [int(r["x"]) + int(r["w"]) / 2, int(r["y"]) + int(r["h"]) / 2]
		r["star"] = ((Geo.heading(c[0] << 16, c[1] << 16, pat[0] << 16, pat[1] << 16) + 16) / 32) % 8
	layout = {"rooms": rooms_view, "corridors": corridors_view, "zones": zones_view, "anchors": anchors, "bogs": _bogs(f),
			"portal": {"zone": String(portal["zone"]), "room": int(portal["room"]), "x": pat[0], "y": pat[1], "open": int(f.get("portal_open", 0)) == 1},
			"stele": {"room": int(_floor_built["stele"]), "x": sat[0], "y": sat[1]}, "light": int(f.get("light", 160))}
	var zones_of: Array = []
	for member: Dictionary in party:
		zones_of.append(String((member["sheet"] as Dictionary).get("zone", "north")))
	if not _arriving.is_empty():
		var at := Floorgen.room_centre(_floor_built["rooms"][Floorgen.arrival(_floor_built, seed, _arriving)])
		var out: Array = []
		for slot in party.size():
			out.append({"x": at[0] + int(Floorgen.CLUSTER[slot][0]), "y": at[1] + int(Floorgen.CLUSTER[slot][1])})
		return out
	var party_id := String((party[0]["sheet"] as Dictionary).get("asset", ""))
	return Floorgen.starts(_floor_built, seed, party_id, zones_of, tether)


## The floor's packs (Floorgen.packs), in room order; its scheduled rift opening (C12).
func _fill_compass(players: int) -> void:
	var f := Content.floor_by_number(floor)
	var o := Seeds.opening(seed, f, rift_cooldown)
	var anchors: Array = layout.get("anchors", [])
	if not String(o["rift"]).is_empty() and not anchors.is_empty() and Content.table("rifts").has(String(o["rift"])):
		var a: Dictionary = anchors[int(o["anchor_draw"]) % anchors.size()]
		opening = {"rift": String(o["rift"]), "number": int(o["number"]), "quake": int(o["quake_tick"]), "x": int(a["x"]), "y": int(a["y"])}
		drawn_opening = opening.duplicate()
	var by_pack := {}
	for p: Dictionary in Floorgen.packs(_floor_built, f, seed, players):
		var m := Monster.spawn(_next_id, String(p["kind"]), int(p["x"]), int(p["y"]), players, "normal")
		_next_id += 1
		m.pack = int(p["pack"])
		if m.hidden and not Ai.can_hide(self, m):
			m.hidden = false               # a Sabre Cat in a lit room stands in plain sight
			m.opening = false
		monsters.append(m)
		if not by_pack.has(m.pack):
			by_pack[m.pack] = room_packs.size()
			var anchor: Array[int] = [int(p["x"]), int(p["y"])]
			if m.pack < Floorgen.SINGLE_PACK:
				anchor = Floorgen.room_centre(_floor_built["rooms"][m.pack])
			room_packs.append({"pack": m.pack, "x": anchor[0], "y": anchor[1], "makeup": [], "members": [], "next": -1})
		var entry: Dictionary = room_packs[by_pack[m.pack]]
		(entry["makeup"] as Array).append([String(p["kind"]), int(p["x"]), int(p["y"])])
		(entry["members"] as Array).append(m)
	_place_chests(f, players)
	for p: Dictionary in Floorgen.traps(_floor_built, f, seed):
		var t := Trap.place(_next_id, String(p["kind"]), int(p["tx"]), int(p["ty"]))
		_next_id += 1
		var room: Dictionary = _floor_built["rooms"][int(p["room"])]
		t.lane_x0 = int(room["x"])
		t.lane_x1 = int(room["x"]) + int(room["w"]) - 1
		traps.append(t)
	var spec: Dictionary = f.get("roaming", {})
	if spec.is_empty():
		return
	for k in Floorgen.ZONES.size():
		var z: String = Floorgen.ZONES[k]
		var kinds: Array = (f["zones"][z] as Dictionary).get("monsters", [])
		if kinds.is_empty():
			continue
		var made := Floorgen.roam_route(_floor_built, seed, z)
		var r := {"zone": z, "route": made[0], "rng": made[1], "kinds": kinds, "at": 0, "pause": 0, "members": [],
				"dead_at": -1, "pack": Floorgen.ROAM_PACK + k}
		roams.append(r)
		_roam_join(r, roams.size() - 1)


## Roaming members wanted now (Hazards): min(base + 3, base + Bell ticks / G), G = close / 6, by the
## party's pack scaling, at most 20.
func roam_size() -> int:
	var spec: Dictionary = Content.floor_by_number(floor).get("roaming", {})
	var base := int(spec.get("base", 2))
	var g := maxi(1, close_tick / 6)
	var n := mini(base + int(spec.get("most", 3)), base + (bell_offset + tick) / g)
	return mini(int(spec.get("cap", 20)), pack_size(n, delvers.size()))


## New members join the pack at its waypoint, each kind drawn from the route's stream.
func _roam_join(r: Dictionary, index: int) -> void:
	var living := _living(r["members"])
	var want := roam_size() - living.size()
	if want <= 0:
		return
	var at := Floorgen.room_centre(_floor_built["rooms"][int((r["route"] as Array)[int(r["at"])])])
	var rng: Rng = r["rng"]
	var kinds: Array = r["kinds"]
	for _k in want:
		var units := ((r["members"] as Array).size() % RING_PLACES) * 32
		var px := at[0] + (Fx.mul(Geo.cos_u(units), PACK_RING_PX << 16) >> 16)
		var py := at[1] + (Fx.mul(Geo.sin_u(units), PACK_RING_PX << 16) >> 16)
		var m := Monster.spawn(_next_id, String(kinds[rng.below(kinds.size())]), px, py, delvers.size(), "normal")
		_next_id += 1
		m.pack = int(r["pack"])
		m.roam = index
		m.hidden = false
		m.opening = false
		m.home_x = at[0] << 16
		m.home_y = at[1] << 16
		monsters.append(m)
		(r["members"] as Array).append(m)
	emit({"type": "roam_join", "zone": String(r["zone"]), "members": _living(r["members"]).size()})


static func _living(list: Array) -> Array:
	return list.filter(func(m: Monster) -> bool: return m.alive())


## A roaming pack's current waypoint: the centre of its route's room, in pixels.
func roam_waypoint(index: int) -> Array[int]:
	var r: Dictionary = roams[index]
	return Floorgen.room_centre(_floor_built["rooms"][int((r["route"] as Array)[int(r["at"])])])


## The living member just ahead of `m` in id order, or null for the leader.
func roam_ahead(m: Monster) -> Monster:
	var living := _living(roams[m.roam]["members"])
	var k := living.find(m)
	return living[k - 1] if k > 0 else null


## True for a roaming pack's leader, its lowest living id.
func roam_leads(m: Monster) -> bool:
	var living := _living(roams[m.roam]["members"])
	return not living.is_empty() and living[0] == m


const ROAM_FOLLOW_PX := 24
const ROAM_AT_PX := 8
const RING_PLACES := 8


## Roaming packs (Monster Behaviours, Hazards): the leader pauses 90 ticks at each waypoint, then
## the pack moves on; new members join at a waypoint with no delver within 320 px; a horn sounds
## 90 ticks before each growth step; a pack wiped out returns at its route's start 5,400 ticks later.
func _step_roams() -> void:
	var spec: Dictionary = Content.floor_by_number(floor).get("roaming", {})
	var g := maxi(1, close_tick / 6)
	var bell_now := bell_offset + tick
	for index in roams.size():
		var r: Dictionary = roams[index]
		var horn := bell_now + int(spec.get("horn", 90))
		if horn % g == 0 and horn / g >= 1 and horn / g <= int(spec.get("most", 3)):
			emit({"type": "horn", "zone": String(r["zone"])})
		var living := _living(r["members"])
		if living.is_empty():
			if int(r["dead_at"]) == -1:
				r["dead_at"] = tick
			elif tick - int(r["dead_at"]) >= int(spec.get("respawn", 5400)):
				r["dead_at"] = -1
				r["at"] = 0
				r["pause"] = 0
				r["members"] = []
				_roam_join(r, index)
			continue
		var route: Array = r["route"]
		if int(r["pause"]) > 0:
			r["pause"] = int(r["pause"]) - 1
			if int(r["pause"]) == 0:
				r["at"] = (int(r["at"]) + 1) % route.size()
				var at := Floorgen.room_centre(_floor_built["rooms"][int(route[int(r["at"])])])
				for m: Monster in living:
					m.home_x = at[0] << 16
					m.home_y = at[1] << 16
					m.path.clear()
			continue
		var leader: Monster = living[0]
		var goal := Floorgen.room_centre(_floor_built["rooms"][int(route[int(r["at"])])])
		if leader.state == Monster.ST_IDLE and Geo.dist2_px(leader.x, leader.y, goal[0] << 16, goal[1] << 16) <= ROAM_AT_PX * ROAM_AT_PX:
			r["pause"] = int(spec.get("pause", 90))
			if not _delver_within(goal[0] << 16, goal[1] << 16, int(spec.get("join_clear", 320))):
				_roam_join(r, index)


func _delver_within(x: int, y: int, px: int) -> bool:
	for d in delvers:
		if d.alive() and Geo.dist2_px(d.x, d.y, x, y) <= px * px:
			return true
	return false


## Room packs return (Monster Drops): 3,600 ticks after the last member died, if no living delver
## is within 480 px of its anchor, else checked again every 150 ticks; as normal monsters of its
## original make-up, paying drops but no experience.
func _step_respawns() -> void:
	var spec: Dictionary = Content.floor_by_number(floor).get("respawn", {})
	for p in room_packs:
		if int(p["next"]) < 0:
			if _living(p["members"]).is_empty():
				p["next"] = tick + int(spec.get("after", 3600))
			continue
		if tick < int(p["next"]):
			continue
		if _delver_within(int(p["x"]) << 16, int(p["y"]) << 16, int(spec.get("clear", 480))):
			p["next"] = tick + int(spec.get("every", 150))
			continue
		var members: Array = []
		for entry: Array in p["makeup"]:
			var m := Monster.spawn(_next_id, String(entry[0]), int(entry[1]), int(entry[2]), delvers.size(), "normal")
			_next_id += 1
			m.pack = int(p["pack"])
			m.respawned = true
			monsters.append(m)
			members.append(m)
		p["members"] = members
		p["next"] = -1
		emit({"type": "respawn", "pack": int(p["pack"]), "members": members.size()})


## The portal down (Noonfall and Extraction rule 3): it opens when every living member stands in its
## 48 px ring for 90 ticks without a break; then the whole party descends.
func _step_portal() -> void:
	var f := Content.floor_by_number(floor)
	if int(f.get("portal_open", 0)) != 1 or next_seeds.is_empty():
		return
	var ring: Dictionary = f.get("portal_ring", {})
	var r := int(ring.get("radius", 48))
	var px := int(layout["portal"]["x"]) << 16
	var py := int(layout["portal"]["y"]) << 16
	var all_in := false
	for d in delvers:
		if not d.alive():
			continue
		all_in = Geo.dist2_px(d.x, d.y, px, py) <= r * r
		if not all_in:
			break
	if not all_in:
		ring_ticks = 0
		return
	if ring_ticks == 0:
		emit({"type": "portal_ring", "floor": floor, "ticks": int(ring.get("ticks", 90))})
	ring_ticks += 1
	if ring_ticks >= int(ring.get("ticks", 90)):
		ring_ticks = 0
		_descend(f)


## The party descends (C1, C12 M3): the first opening of this floor's portal pays +2 XP to each member
## within 240 px for whom it is the first; then this floor is gone (one floor at a time) and the next
## is built from its seed, with the party's own streams from child(party seed, "floor:<n>"), party
## scaling counted again, the next close tick, and the party at its arrival room.
func _descend(f: Dictionary) -> void:
	var ring: Dictionary = f.get("portal_ring", {})
	var px := int(layout["portal"]["x"]) << 16
	var py := int(layout["portal"]["y"]) << 16
	var reach := int(ring.get("xp_px", 240))
	var first: Array[int] = []
	for d in delvers:
		if d.alive() and Geo.dist2_px(d.x, d.y, px, py) <= reach * reach and not (d.sheet.get("portals", []) as Array).has(floor) \
				and not d.portals_run.has(floor):
			d.portals_run.append(floor)
			first.append(d.slot)
			_gain_xp(d, int(ring.get("xp", 2)), "portal")
	var n := int(f["next"])
	seed = next_seeds.pop_front()
	floor = n
	var g := Content.floor_by_number(n)
	close_tick = int(g["close_tick"])
	next_close_tick = int(Content.floor_by_number(int(g.get("next", 0))).get("close_tick", 0))
	time_limit = close_tick - bell_offset
	rift = {"kind": "floor", "floor": floor, "band": int(g.get("band", 1)), "number": 0}
	# Everything on this floor's ground is lost with it; what the party carries goes down.
	monsters = []
	projectiles = []
	snares = []
	braziers = []
	traps = []
	roams = []
	room_packs = []
	trails = {}
	zones = []
	flares = []
	marks = []
	telegraphs = []
	shards = []
	chests = []
	remains = []                     # remains left on the floor above are lost with it
	orbs = orbs.filter(func(o: Orb) -> bool: return o.held)
	items = items.filter(func(it: ItemDrop) -> bool: return not it.on_ground)
	opening = {}
	mouth_open = false
	mouth = {}
	channel_ticks = 0
	for stream_id: int in [Rng.STREAM_LAYOUT, Rng.STREAM_SPAWNS]:
		_rng[stream_id] = Rng.stream(seed, stream_id)
	_party_floor = Seeds.party_floor_seed(party_seed, floor)
	for stream_id: int in [Rng.STREAM_LOOT, Rng.STREAM_CRIT, Rng.STREAM_AI]:
		_rng[stream_id] = Rng.stream(_party_floor, stream_id)
	for slot in _crit.size():
		_crit[slot] = Rng.slot_stream(_party_floor, Rng.STREAM_CRIT, slot)
	_arriving = String((_party_config[0]["sheet"] as Dictionary).get("asset", ""))
	var starts := _build_compass(_party_config)
	_arriving = ""
	var living := 0
	var k := 0
	for d in delvers:
		if not d.alive():
			continue
		d.x = int(starts[k]["x"]) << 16
		d.y = int(starts[k]["y"]) << 16
		d.cold = 0
		living += 1
		k += 1
	_fill_compass(living)
	var due := _lords_due.duplicate()
	_lords_due.clear()
	for entry: Array in due:
		var meta := Content.lord_by_number(int(entry[0]))
		if int(meta.get("floor", 0)) == floor:
			_rise_lord(meta, int(entry[1]) == 1)
		else:
			_lords_due.append(entry)
	emit({"type": "descend", "floor": floor, "close_tick": close_tick, "first": first})


## Bog patches (Floor 2's Sump, Hazards): half of each glade of a zone marked `bog`, at an offset from
## child(zone seed, "room:<i>")'s layout stream. Tiles [x, y, w, h].
func _bogs(f: Dictionary) -> Array:
	var out: Array = []
	for z: String in Floorgen.ZONES:
		if int(((f.get("zones", {}) as Dictionary).get(z, {}) as Dictionary).get("bog", 0)) != 1:
			continue
		for id: int in _floor_built["zones"][z]["rooms"]:
			var r: Dictionary = _floor_built["rooms"][id]
			var rng := Rng.stream(Seeds.child(Seeds.child(seed, "zone:" + z), "room:%d" % int(r["local"])), Rng.STREAM_LAYOUT)
			var w := int(r["w"]) / 2
			var h := int(r["h"]) / 2
			out.append([int(r["x"]) + rng.below(int(r["w"]) - w + 1), int(r["y"]) + rng.below(int(r["h"]) - h + 1), w, h])
	return out


## True when a point (16.16) stands on a bog tile.
func on_bog(x: int, y: int) -> bool:
	var tx := Grid.tile_of(x)
	var ty := Grid.tile_of(y)
	for b: Array in layout.get("bogs", []):
		if tx >= int(b[0]) and tx < int(b[0]) + int(b[2]) and ty >= int(b[1]) and ty < int(b[1]) + int(b[3]):
			return true
	return false


## The floor's opening (Rift Rules, C12): at the quake's Bell tick the floor shakes for 90 ticks,
## then a mouth stands at the anchor until the floor closes. A party that passed the gate after the
## quake finds it standing. On the floor, the leader (the lowest living slot) holding Interact within
## 24 px for 90 ticks takes every living member in, unless one is barred by their riftBells.
func _step_opening(inputs: PackedByteArray) -> void:
	var now := bell_offset + tick
	var quake := int(opening["quake"])
	if not mouth_open:
		if now == quake:
			emit({"type": "quake", "rift": String(opening["rift"]), "ticks": QUAKE_TICKS})
		if now >= quake + QUAKE_TICKS:
			mouth_open = true
			mouth = {"rift": String(opening["rift"]), "x": int(opening["x"]), "y": int(opening["y"])}
			_draw_variant()
			emit({"type": "mouth", "rift": String(opening["rift"]), "x": int(opening["x"]), "y": int(opening["y"]), "tell": _tell()})
		return
	var by_key := int(opening.get("opening", 0)) > 0
	if rift_now != 0 or (_entered(String(opening["rift"])) and not by_key):
		return
	var leader := -1
	for d in delvers:
		if d.alive():
			leader = d.slot
			break
	if leader < 0:
		return
	var d := delvers[leader]
	var at := leader * SimInput.SIZE
	var interact := at + SimInput.SIZE <= inputs.size() and (inputs[at + 2] & SimInput.INTERACT) != 0
	var near := Geo.dist2_px(d.x, d.y, int(opening["x"]) << 16, int(opening["y"]) << 16) <= MOUTH_PX * MOUTH_PX
	if not interact or not near:
		channel_ticks = 0
		return
	if channel_ticks == 0 and not by_key:      # a keyed opening ignores riftBells (C12 M4)
		var barred: Array[int] = []
		for m in delvers:
			if m.alive() and _barred(m, String(opening["rift"])):
				barred.append(m.slot)
		if not barred.is_empty():
			emit({"type": "channel_refused", "rift": String(opening["rift"]), "slots": barred})
			return
	if channel_ticks == 0:
		var going: Array[int] = []
		for m in delvers:
			if m.alive():
				going.append(m.slot)
		emit({"type": "channel", "rift": String(opening["rift"]), "slots": going, "ticks": CHANNEL_TICKS})
	channel_ticks += 1
	if channel_ticks >= CHANNEL_TICKS:
		channel_ticks = 0
		_enter_rift()


## Rift Rules rule 3: a character enters rift r again only from Bell riftBells[r] + 4 (C9).
func _barred(d: Delver, rift_id: String) -> bool:
	var bells: Dictionary = d.sheet.get("riftBells", {})
	return bells.has(rift_id) and bell < int(bells[rift_id]) + RIFT_BELLS


func _entered(rift_id: String) -> bool:
	for r in rift_runs:
		if String(r["rift"]) == rift_id:
			return true
	return false


## The party goes in whole (Rift Rules): the floor's place is kept as it stands, its clock runs, and
## the rift is built in this party's own copy from child(floor seed, "rift:<number>:<opening>"),
## scaled for the members who enter.
func _enter_rift() -> void:
	_saved = {}
	for name in PLACE_FIELDS:
		_saved[name] = get(name)
	_saved["_layout_rng"] = _rng[Rng.STREAM_LAYOUT]
	_saved["_spawns_rng"] = _rng[Rng.STREAM_SPAWNS]
	_left_floor_at = [int(opening["x"]), int(opening["y"])]
	var def: Dictionary = (Content.table("rifts")[String(opening["rift"])] as Dictionary).duplicate(true)
	def["kind"] = "open"
	if not String(opening.get("variant", "")).is_empty():
		def["warden"] = {"kind": String(opening["variant"]), "x": int(def["warden"]["x"]), "y": int(def["warden"]["y"])}
	monsters = []
	projectiles = []
	snares = []
	braziers = []
	doors = []
	pillars = []
	marks = []
	telegraphs = []
	trails = {}
	zones = []
	traps = []
	roams = []
	room_packs = []
	chests = []
	_floor_built = {}
	first_in = -1
	seal_tick = -1
	first_fire = -1
	crack = {}
	rift = def
	var rift_seed := Seeds.child(seed, "rift:%d:%d" % [int(opening["number"]), int(opening.get("opening", 0))])
	_rng[Rng.STREAM_LAYOUT] = Rng.stream(rift_seed, Rng.STREAM_LAYOUT)
	_rng[Rng.STREAM_SPAWNS] = Rng.stream(rift_seed, Rng.STREAM_SPAWNS)
	var entering := 0
	for d in delvers:
		if d.alive():
			entering += 1
	var starts := _build_map(entering)
	var k := 0
	for d in delvers:
		if not d.alive():
			continue
		var start: Dictionary = starts[k] if k < starts.size() else {"x": 40, "y": 40}
		d.x = int(start.get("x", 40)) << 16
		d.y = int(start.get("y", 40)) << 16
		d.rifts_entered.append(String(opening["rift"]))
		k += 1
	_fill_map(entering)
	_issue_lamps()
	rift_now = int(opening["number"])
	rift_runs.append({"rift": String(opening["rift"]), "number": rift_now, "opening": int(opening.get("opening", 0)),
			"keyed": "lordstone" if int(opening.get("opening", 0)) > 0 else null, "enterTick": tick, "clearTick": 0,
			"rolls": null, "wx": 0, "wy": 0, "pulse": 0})
	emit({"type": "rift_enter", "rift": String(opening["rift"])})


## Inside an open rift (Rift Rules): the warden's death is the clear (a claim for the relay to
## stamp its rolls); the rift stays 1,800 ticks, then returns the party to the mouth. From
## min(seal, entry + room budget) + enrage time the rift collapses: every 30 ticks each living
## delver takes fixed 10, 20, 30 ... until the clear.
func _step_open_rift() -> void:
	var run: Dictionary = rift_runs[rift_runs.size() - 1]
	if int(run["clearTick"]) == 0:
		var had := false
		var alive := false
		for m in monsters:
			if _is_boss(m):
				had = true
				alive = alive or m.alive()
				if not m.alive():
					run["wx"] = m.x
					run["wy"] = m.y
		if had and not alive:
			run["clearTick"] = tick
			collapse_next = 0
			emit({"type": "claim", "kind": "warden", "rift": rift_now, "opening": int(run["opening"])})
			return
		var start := int(run["enterTick"]) + int(rift.get("room_budget", 3600))
		if seal_tick >= 0:
			start = mini(start, seal_tick)
		var at := start + int(rift.get("enrage", 10800))
		var c: Dictionary = rift.get("collapse", {})
		var every := int(c.get("every", 30))
		collapse_next = at if tick < at else tick + (every - (tick - at) % every) % every
		if tick >= at and (tick - at) % every == 0:
			run["pulse"] = int(run["pulse"]) + 1
			var amount := int(c.get("first", 10)) + int(c.get("step", 10)) * (int(run["pulse"]) - 1)
			emit({"type": "collapse", "pulse": int(run["pulse"]), "amount": amount})
			for d in delvers:
				if d.alive():
					_lose_hp(d, amount, -1, String(run["rift"]), true)
		return
	if tick >= int(run["clearTick"]) + RIFT_STAYS:
		_leave_rift()


## Back through the mouth: the floor's place as the party left it, everyone living at the anchor.
func _leave_rift() -> void:
	var left := String(rift_runs[rift_runs.size() - 1]["rift"])
	for d in delvers:
		_forsworn_leave(d)
		d.rite_visit = false
		d.lamp_oil = -1                    # the lamp stays at the rack
	clouds = []
	for it in items:
		if it.on_ground and not it.held and it.place == rift_now:
			it.on_ground = false             # what is left in the rift is gone (Rift Loot Rolls)
			emit({"type": "vanish", "id": it.id, "item": it.item})
	for name in PLACE_FIELDS:
		set(name, _saved[name])
	_rng[Rng.STREAM_LAYOUT] = _saved["_layout_rng"]
	_rng[Rng.STREAM_SPAWNS] = _saved["_spawns_rng"]
	_saved = {}
	rift_now = 0
	collapse_next = 0
	var k := 0
	for d in delvers:
		if not d.alive():
			continue
		d.cold = 0                 # the Rimehollow's stacks clear on leaving the rift
		d.frozen_ticks = 0
		d.x = (int(_left_floor_at[0]) + int(Floorgen.CLUSTER[k % Floorgen.CLUSTER.size()][0])) << 16
		d.y = (int(_left_floor_at[1]) + int(Floorgen.CLUSTER[k % Floorgen.CLUSTER.size()][1])) << 16
		k += 1
	emit({"type": "rift_leave", "rift": left})


## A warden's rolls arrive stamped (C13): applied only if this rift's warden is dead in this copy,
## its rolls are not yet made and the party is still inside. The essence drops below 33, the relic
## below 33, the riftkey below 66; the essence drops its orb where the warden fell (relics and
## riftkeys become items in M3, C16).
func _warden_roll(payload: PackedByteArray) -> void:
	var number := payload.decode_u16(0)
	var opened := payload[2]
	var run: Dictionary = rift_runs[rift_runs.size() - 1] if not rift_runs.is_empty() else {}
	if run.is_empty() or rift_now != number or int(run["number"]) != number or opened != int(run["opening"]) \
			or int(run["clearTick"]) == 0 or run["rolls"] != null:
		_ignore_stamp(STAMP_WARDEN_ROLL)
		return
	var rolls := {"essence": payload[3] < Seeds.ESSENCE_BELOW, "relic": payload[4] < Seeds.RELIC_BELOW, "riftkey": payload[5] < Seeds.RIFTKEY_BELOW}
	run["rolls"] = rolls
	emit({"type": "warden_roll", "rift": String(run["rift"]), "essence": rolls["essence"], "relic": rolls["relic"], "riftkey": rolls["riftkey"]})
	if bool(rolls["essence"]):
		for m in monsters:
			if _is_boss(m) and not m.alive() and m.def.has("essence"):
				_drop_orb(m, -1)
				break
	if bool(rolls["relic"]) or bool(rolls["riftkey"]):
		_relic_due = run


## The finds of a warden_roll (C13 M3), in draw order: the relic, the entry `pick` selects from the
## rift's list with a capped entry (bit i of `mask`) passing it on (Relics.pick; pick -1 when no
## relic_pick came gives the list's first entry), then the riftkey. Both lie where the warden fell,
## anyone's to take.
func _settle_roll(run: Dictionary, pick_value: int, mask: int) -> void:
	var rolls: Dictionary = run["rolls"]
	if bool(rolls["relic"]):
		var relic := Relics.pick(Content.table("rifts").get(String(run["rift"]), {}).get("relics", []), pick_value, mask)
		if not relic.is_empty():
			_drop_item(relic, int(run["wx"]), int(run["wy"]), -1, "")
	if bool(rolls["riftkey"]):
		_drop_item("riftkey", int(run["wx"]), int(run["wy"]), -1, String(run["rift"]))


## A find set on the ground (or held for the spoils window in a sealed rift) at 16.16 x, y.
func _drop_item(item: String, x: int, y: int, owner: int, rift_id: String, pattern: String = "", tier: int = 0) -> ItemDrop:
	var drop := ItemDrop.new()
	drop.id = _next_id
	_next_id += 1
	drop.item = item
	drop.owner = owner
	drop.x = x
	drop.y = y
	drop.place = rift_now
	drop.rift = rift_id
	drop.pattern = pattern
	drop.tier = tier
	var most := Budget.wear_max({"id": item, "pattern": pattern, "tier": tier})
	drop.wear = most if most > 0 else -1     # a find comes new
	drop.wear_start = drop.wear
	drop.held = sealed() and spoils_end == 0
	items.append(drop)
	if not drop.held:
		emit({"type": "drop", "id": drop.id, "item": item, "x": x >> 16, "y": y >> 16})
	return drop


func _rift_results() -> Array:
	var out: Array = []
	for r in rift_runs:
		out.append({"rift": String(r["rift"]), "opening": int(r["opening"]), "enterTick": int(r["enterTick"]),
				"clearTick": int(r["clearTick"]), "rolls": r["rolls"], "keyed": r.get("keyed")})
	return out


## One tick of a field counter (Hazards: one stack frame for every field): exposed, it rises by
## `gain` every `gain_every` ticks to the field's max; sheltered, it falls by its loss every
## `loss_every` ticks to 0. Returns the new count.
func field_step(field: Dictionary, count: int, exposed: bool, gain: int) -> int:
	if exposed:
		if tick % maxi(1, int(field.get("gain_every", 1))) == 0:
			count = mini(int(field.get("max", 0)), count + gain)
	elif tick % maxi(1, int(field.get("loss_every", 1))) == 0:
		count = maxi(0, count - int(field.get("loss", 1)))
	return count


## Curse stacks (Status Effects, Hazards): n x (100 - MR / 2) / 100, at least 1, to 30. At 15 or
## more the delver is Withered (Delver.recompute). Returns the stacks added.
func add_curse(d: Delver, n: int) -> int:
	var row := Status.row("curse")
	var added := maxi(1, n * (100 - clampi(d.stat("MR") / 2, 0, 100)) / 100)
	var before := d.curses
	d.curses = mini(int(row.get("limit", 30)), d.curses + added)
	if (before >= int(row.get("withered_at", 15))) != (d.curses >= int(row.get("withered_at", 15))):
		d.recompute()
	emit({"type": "curse", "slot": d.slot, "added": d.curses - before, "stacks": d.curses})
	return d.curses - before


## The floor's traps (Hazards): a delver within 24 + 2 x SIX px draws one for the party; one who
## steps on it starts its telegraph; at its end it fires on whoever stands in its area; held
## Interact beside a drawn trap for its disarm ticks removes it (moving off or letting go restarts).
func _step_traps(inputs: PackedByteArray) -> void:
	var band := int(rift.get("band", 1))
	for t in traps:
		if t.state == Trap.SPENT or t.state == Trap.DISARMED:
			continue
		if not t.seen:
			for d in delvers:
				var sight := 24 + 2 * maxi(0, d.stat("SIX"))
				if d.alive() and Geo.dist2_px(d.x, d.y, t.x(), t.y()) <= sight * sight:
					t.seen = true
					emit({"type": "trap_seen", "id": t.id, "kind": t.kind, "x": t.x() >> 16, "y": t.y() >> 16, "slot": d.slot})
					break
		if t.state == Trap.CLICKED:
			t.spring_left -= 1
			if t.spring_left <= 0:
				_fire_trap(t, band)
			continue
		var r := int(t.def.get("radius", 8))
		for d in delvers:
			if d.alive() and Geo.dist2_px(d.x, d.y, t.x(), t.y()) <= r * r:
				t.state = Trap.CLICKED
				t.by_slot = d.slot
				t.spring_left = int(t.def.get("telegraph", 15))
				emit({"type": "telegraph_start", "trap": t.id, "kind": t.kind, "shape": "trap", "ticks": t.spring_left,
						"x": t.x() >> 16, "y": t.y() >> 16, "radius": int(t.def.get("area", r))})
				break
		if t.state != Trap.ARMED or int(t.def.get("disarm", 0)) <= 0 or not t.seen:
			continue
		var holder := -1
		for d in delvers:
			var at := d.slot * SimInput.SIZE
			var interact := at + SimInput.SIZE <= inputs.size() and (inputs[at + 2] & SimInput.INTERACT) != 0
			if d.alive() and interact and Geo.dist2_px(d.x, d.y, t.x(), t.y()) <= Trap.BESIDE_PX * Trap.BESIDE_PX:
				holder = d.slot
				break
		if holder >= 0 and holder == t.disarm_slot:
			t.disarm_ticks += 1
		else:
			t.disarm_slot = holder
			t.disarm_ticks = 1 if holder >= 0 else 0
		if t.disarm_ticks >= int(t.def.get("disarm", 45)):
			t.state = Trap.DISARMED
			emit({"type": "trap_disarmed", "id": t.id, "slot": holder})


## A trap fires (Hazards, traps.json): its effect on everyone standing in its area now.
func _fire_trap(t: Trap, band: int) -> void:
	t.state = Trap.SPENT
	emit({"type": "trap_fired", "id": t.id, "kind": t.kind})
	var dmg := t.damage(band)
	var tile_hit := func(d: Delver) -> bool:
		return Grid.tile_of(d.x) == t.tx and Grid.tile_of(d.y) == t.ty
	match String(t.def.get("effect", "")):
		"root":
			for d in delvers:
				if d.alive() and Geo.dist2_px(d.x, d.y, t.x(), t.y()) <= int(t.def.get("radius", 16)) * int(t.def.get("radius", 16)):
					_afflict(d, "root", int(t.def.get("root", 60)), t.kind)
		"spikes":
			# The plate's tile and the four beside it.
			for d in delvers:
				var dx := absi(Grid.tile_of(d.x) - t.tx)
				var dy := absi(Grid.tile_of(d.y) - t.ty)
				if d.alive() and dx + dy <= 1:
					_hurt(d, dmg, -1, t.kind, t.x(), t.y(), String(t.def.get("type", "piercing")), "light")
		"darts":
			# Along the room's row: each delver in the lane takes a dart and its light poison.
			for d in delvers:
				if d.alive() and absi(Grid.tile_of(d.y) - t.ty) <= int(t.def.get("lane", 3)) / 2 \
						and Grid.tile_of(d.x) >= t.lane_x0 and Grid.tile_of(d.x) <= t.lane_x1:
					if _hurt(d, dmg, -1, t.kind, t.x(), t.y(), String(t.def.get("type", "piercing")), "light") and d.alive():
						_afflict(d, "poison", int(t.def.get("poison", 150)), t.kind)
		"pit":
			for d in delvers:
				if d.alive() and tile_hit.call(d):
					_lose_hp(d, dmg, -1, t.kind, true)
					if d.alive():
						_afflict(d, "fallen", int(t.def.get("hold", 90)), t.kind)
		"alarm":
			var best := -1
			var best_d2 := 0
			for k in roams.size():
				var living := _living(roams[k]["members"])
				if living.is_empty():
					continue
				var lead: Monster = living[0]
				var d2 := Geo.dist2_px(lead.x, lead.y, t.x(), t.y())
				if best < 0 or d2 < best_d2:
					best = k
					best_d2 = d2
			if best >= 0 and t.by_slot >= 0:
				for m: Monster in _living(roams[best]["members"]):
					if m.state == Monster.ST_IDLE:
						Ai.alert(self, m, t.by_slot)
					else:
						m.table |= 1 << t.by_slot
				emit({"type": "alarm", "id": t.id, "zone": String(roams[best]["zone"])})
		"rune":
			var area := int(t.def.get("area", 32))
			for d in delvers:
				if d.alive() and Geo.dist2_px(d.x, d.y, t.x(), t.y()) <= area * area:
					add_curse(d, int(t.def.get("curse", 3)))


## Spirit Drum (Orc Shaman Essence): stamina comes back 10% faster for a holder and allies within
## 96 px of one; two drums do not stack.
func drum_pct(d: Delver) -> int:
	for o in delvers:
		if not o.alive():
			continue
		for p in o.passives_of("drum"):
			var r := int(p.get("range", 96))
			if o == d or Geo.dist2_px(o.x, o.y, d.x, d.y) <= r * r:
				return int(p.get("stamina_pct", 110))
	return 100


## Grave Mending (Gravefiend Essence): +1 HP every 240 ticks, in or out of a fight; RST does not scale it.
func _step_mending(d: Delver) -> void:
	for p in d.passives_of("mending"):
		if tick > 0 and tick % int(p.get("every", 240)) == 0 and d.hp < d.max_hp:
			d.hp = mini(d.max_hp, d.hp + int(p.get("hp", 1)))


## Raise Ghouls (Gravefiend Essence): two ghouls beside the caster for 300 ticks, 40 HP each, walking at
## 72 px a second; each hits the caster's current target for 4 physical every 30 ticks, as the caster's
## own damage (threat, kills and orbs are the owner's, C1 M3). A new cast replaces the old pair.
## Each summon is its own entry in the threat tables of the monsters it hurts (C1 M3).
func _raise(d: Delver, a: Dictionary) -> void:
	for z in summons:
		if int(z["owner"]) == d.slot:
			emit({"type": "unsummon", "id": int(z["id"]), "owner": d.slot, "kind": String(z["kind"])})
	summons = summons.filter(func(z: Dictionary) -> bool: return int(z["owner"]) != d.slot)
	for k in int(a.get("count", 2)):
		var side := -12 if k == 0 else 12
		summons.append({"id": _next_id, "owner": d.slot, "kind": String(a.get("kind_id", "raised_ghoul")), "x": d.x + (side << 16), "y": d.y,
				"hp": int(a.get("hp", 40)), "until": tick + int(a.get("ticks", 300)), "next": tick + int(a.get("every", 30)),
				"speed": int(a.get("speed", 72)), "damage": int(a.get("damage", 4)), "every": int(a.get("every", 30)), "reach": int(a.get("reach", 160))})
		emit({"type": "summon", "id": _next_id, "owner": d.slot, "kind": String(a.get("kind_id", "raised_ghoul"))})
		_next_id += 1


func _step_summons() -> void:
	var kept: Array[Dictionary] = []
	for z in summons:
		var owner := delvers[int(z["owner"])]
		if tick >= int(z["until"]) or int(z["hp"]) <= 0 or not owner.alive():
			emit({"type": "unsummon", "id": int(z["id"]), "owner": int(z["owner"]), "kind": String(z["kind"])})
			for m in monsters:
				m.summon_threat.erase(int(z["id"]))    # its death removes its entry
				if m.target_summon == int(z["id"]):
					m.target_summon = -1
			continue
		kept.append(z)
		var target: Monster = null
		for m in monsters:
			if m.alive() and m.id == owner.last_target:
				target = m
		if target == null:
			var best_d2 := 0
			for m in monsters:
				var d2 := Geo.dist2_px(int(z["x"]), int(z["y"]), m.x, m.y)
				if m.alive() and m.in_table(owner.slot) and d2 <= int(z["reach"]) * int(z["reach"]) and (target == null or d2 < best_d2):
					target = m
					best_d2 = d2
		if target == null:
			continue
		var d2t := Geo.dist2_px(int(z["x"]), int(z["y"]), target.x, target.y)
		if d2t > 20 * 20:
			var h := Geo.heading(int(z["x"]), int(z["y"]), target.x, target.y)
			var step := (int(z["speed"]) << 16) / Fx.TICKS
			var nx := int(z["x"]) + Fx.mul(Geo.cos_u(h), step)
			var ny := int(z["y"]) + Fx.mul(Geo.sin_u(h), step)
			if body_fits(nx, ny, Monster.RADIUS):
				z["x"] = nx
				z["y"] = ny
		if tick >= int(z["next"]):
			z["next"] = tick + int(z["every"])
			if d2t <= 24 * 24:
				var amount := _affine(target, Combat.armoured(int(z["damage"]), target.armour_pr()), "slashing")
				var removed := mini(amount, target.hp)
				target.hp -= amount
				target.summon_threat[int(z["id"])] = int(target.summon_threat.get(int(z["id"]), 0)) + removed
				owner.dealt += removed
				target.last_slot = owner.slot
				target.last_hurt = tick
				_damage_lands(target.st, target.id)
				emit({"type": "hit", "target": target.id, "by": owner.slot, "amount": amount, "summon": int(z["id"])})
				if target.hp <= 0:
					_monster_downed(target, owner.slot, "slashing")
				else:
					Ai.on_damaged(self, target, owner.slot)
	summons = kept


## A delver's summon by entity id, or {} once it is gone.
func summon_by_id(id: int) -> Dictionary:
	for z in summons:
		if int(z["id"]) == id and int(z["hp"]) > 0:
			return z
	return {}


## A monster's attack also strikes any summon standing in its shape.
func monster_hits_summons(m: Monster, atk: Dictionary) -> void:
	for z in summons:
		if int(z["hp"]) > 0 and Ai.in_shape(m, atk, int(z["x"]), int(z["y"])):
			z["hp"] = int(z["hp"]) - int(atk.get("damage", 10))


## Heat Sight (Saurian Scout Essence): true while a delver's sight shows `m` as an outline: within
## 192 px, a clear line (not through walls), and warm (undead and constructs never show).
func heat_seen(m: Monster) -> bool:
	if not m.alive() or ["undead", "constructs"].has(String(m.def.get("family", ""))):
		return false
	for d in delvers:
		if d.alive() and tick < d.heat_until and Geo.dist2_px(d.x, d.y, m.x, m.y) <= 192 * 192 and grid.clear_line(d.x, d.y, m.x, m.y):
			return true
	return false


## Ground zones (Slime Essence's Mire): each tick, every enemy inside takes the zone's status
## for 2 ticks, so it lasts exactly while it stands inside; the zone ends at its tick.
func _step_zones() -> void:
	var kept: Array[Dictionary] = []
	for z in zones:
		if tick >= int(z["until"]):
			emit({"type": "zone_end", "id": int(z["id"])})
			continue
		kept.append(z)
		var r := int(z["radius"])
		for m in monsters:
			if m.alive() and Geo.dist2_px(m.x, m.y, int(z["x"]) << 16, int(z["y"]) << 16) <= r * r:
				m.afflict(String(z["status"]), int(Status.row(String(z["status"])).get("base", 2)), int(z["slot"]))
	zones = kept


## True when `d` is drawn a monster through walls by Tremor Sense (Burrow Gnome Essence): it has
## stood still 30 ticks and the monster, within 96 px, is moving. For presentation.
func tremor_sees(d: Delver, m: Monster) -> bool:
	for t in d.passives_of("tremor"):
		if d.still_ticks >= int(t.get("still", 30)) and Geo.dist2_px(d.x, d.y, m.x, m.y) <= int(t.get("range", 96)) * int(t.get("range", 96)):
			return m.alive() and m.state != Monster.ST_COLLAPSED and (m.state != Monster.ST_IDLE or m.roam >= 0)
	return false


## Slime tiles (Hazards): each tile a slime stands on stays slick for 300 ticks.
func _step_trails() -> void:
	for key: int in trails.keys():
		if int(trails[key]) <= tick:
			trails.erase(key)
	for m in monsters:
		var life := int(m.def.get("trail", 0))
		if life > 0 and m.alive() and m.state != Monster.ST_COLLAPSED:
			trails[grid.key(Grid.tile_of(m.x), Grid.tile_of(m.y))] = tick + 1 + life


## A kill's experience (Levelling and Experience).

const PLACE_FIELDS: Array[String] = ["grid", "layout", "arena_w", "arena_h", "monsters", "projectiles", "snares", "braziers",
		"doors", "first_in", "seal_tick", "first_fire", "crack", "pillars", "marks", "telegraphs", "trails", "zones", "traps", "roams",
		"room_packs", "rift", "_floor_built", "chests"]
const CHANNEL_TICKS := 90
const QUAKE_TICKS := 90
const MOUTH_PX := 24              # the leader channels within 24 px of the two-tile mouth
const RIFT_STAYS := 1800          # after the clear the rift stays open, then returns the party
const RIFT_BELLS := 4             # rift r is entered again only from Bell riftBells[r] + 4


## True for a Bell descent (C1), false for a rift run.
func bell_descent() -> bool:
	return floor > 0


## A floor built by the room walk (Seeded Generation) on the layout stream: the arena is the
## cell grid, open only in rooms and corridors. Returns the party's start points in the Entry room.
func _build_floor(players: int) -> Array:
	var spec: Dictionary = rift["layout"]
	var built := Rooms.build(spec, rng(Rng.STREAM_LAYOUT))
	var roles := Rooms.roles(built)
	var w_tiles := int(built["cols"]) * int(built["cell_w"])
	var h_tiles := int(built["rows"]) * int(built["cell_h"])
	arena_w = w_tiles * Grid.TILE
	arena_h = h_tiles * Grid.TILE
	var open: Array = []
	var rooms_view: Array = []
	var cells: Array = (built["rooms"] as Dictionary).keys()
	cells.sort()
	for c: int in cells:
		var r: Dictionary = built["rooms"][c]
		open.append([int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])])
		rooms_view.append({"cell": c, "role": String(roles[c]), "depth": int(r["depth"]), "joins": r["joins"],
				"x": int(r["x"]) * Grid.TILE, "y": int(r["y"]) * Grid.TILE, "w": int(r["w"]) * Grid.TILE, "h": int(r["h"]) * Grid.TILE})
	var corridors_view: Array = []
	for k: Array in built["corridors"]:
		open.append(k)
		corridors_view.append([int(k[0]) * Grid.TILE, int(k[1]) * Grid.TILE, int(k[2]) * Grid.TILE, int(k[3]) * Grid.TILE])
	grid = Grid.from_open(w_tiles, h_tiles, open)
	var far: Dictionary = built["rooms"][built["far"]]
	layout = {"rooms": rooms_view, "corridors": corridors_view, "order": built["order"], "entry": built["entry"],
			"far": built["far"], "roles": roles,
			"rift_mouth": {"x": (int(far["x"]) + int(far["w"]) / 2) * Grid.TILE, "y": (int(far["y"]) + int(far["h"]) / 2) * Grid.TILE,
					"rift": int((rift["roles"] as Dictionary).get("rift_chamber", {}).get("rift", 0))}}
	var entry: Dictionary = built["rooms"][built["entry"]]
	var cx := (int(entry["x"]) + int(entry["w"]) / 2) * Grid.TILE
	var cy := (int(entry["y"]) + int(entry["h"]) / 2) * Grid.TILE
	var starts: Array = []
	for slot in players:
		starts.append({"x": cx + (slot - players / 2) * 16, "y": cy})
	return starts


## Each room's packs and traps, in cell-index order, from the spawns stream: each monster on a
## tile at least 2 tiles inside its room. A room's monsters are one pack.
func _fill_rooms(players: int) -> void:
	var defs: Dictionary = rift.get("roles", {})
	var spawns := rng(Rng.STREAM_SPAWNS)
	for room: Dictionary in layout["rooms"]:
		var def: Dictionary = defs.get(String(room["role"]), {})
		var tx := int(room["x"]) / Grid.TILE
		var ty := int(room["y"]) / Grid.TILE
		var tw := int(room["w"]) / Grid.TILE
		var th := int(room["h"]) / Grid.TILE
		for pack: Dictionary in def.get("packs", []):
			for _k in pack_size(int(pack.get("count", 1)), players):
				var px := (tx + 2 + spawns.below(tw - 4)) * Grid.TILE + Grid.TILE / 2
				var py := (ty + 2 + spawns.below(th - 4)) * Grid.TILE + Grid.TILE / 2
				var m := Monster.spawn(_next_id, String(pack.get("kind", "")), px, py, players, "normal")
				_next_id += 1
				m.pack = int(room["cell"])
				monsters.append(m)
		for laid: Dictionary in def.get("snares", []):
			for _k in int(laid.get("count", 1)):
				_lay_room_snare(laid, tx, ty, tw, th, spawns)


## A snare already laid in a room at a seeded tile, armed, for the whole floor; its numbers are
## its maker's ("by": a monster whose monsters.json entry has a "snare").
func _lay_room_snare(laid: Dictionary, tx: int, ty: int, tw: int, th: int, spawns: Rng) -> void:
	var maker := String(laid.get("by", ""))
	var s := Snare.lay(_next_id, Monster.spawn(0, maker, 0, 0, 1, "normal"), Content.monster(maker).get("snare", {}))
	_next_id += 1
	s.x = ((tx + 2 + spawns.below(tw - 4)) * Grid.TILE + Grid.TILE / 2) << 16
	s.y = ((ty + 2 + spawns.below(th - 4)) * Grid.TILE + Grid.TILE / 2) << 16
	s.arm_left = 0
	s.life_left = time_limit + 1   # a laid room snare waits for the whole floor
	s.laid_at = -1
	snares.append(s)


## A sealed rift's enrage tick (Sealed Rifts): the 10,800-tick clock starts at the seal or at
## tick 3,600, whichever comes first, so no attempt passes 14,400 ticks. Without a room budget
## the enrage is the time limit.
func enrage_tick() -> int:
	if not rift.has("room_budget"):
		return time_limit
	var start := int(rift["room_budget"])
	if seal_tick >= 0:
		start = mini(start, seal_tick)
	return mini(start + int(rift.get("enrage", 10800)), time_limit)


## The delver's hypothermia stage (the Rimehollow's cold table), or {} where there is no cold.
## The hypothermia field's row (fields.json) when this place has it, else {}.
func hypothermia() -> Dictionary:
	return Content.table("fields").get("hypothermia", {}) if (rift.get("fields", []) as Array).has("hypothermia") else {}


func cold_stage(d: Delver) -> Dictionary:
	var cold := hypothermia()
	var stage := {}
	for s: Dictionary in cold.get("stages", []):
		if d.cold >= int(s["from"]):
			stage = s
	return stage


func dodge_cost(d: Delver) -> int:
	return int(cold_stage(d).get("dodge", Delver.DODGE_COST))


## The Rimehollow's hand-built map (Rift - The Rimehollow): rooms are open floor, doors are wall
## until their rule opens them, braziers and pillars are solid tiles. The first lit arena
## brazier is a layout draw mod 4. Returns the party's start points on the spawn row.
func _build_map(players: int) -> Array:
	var map: Dictionary = rift["map"]
	var w := int(map["w"])
	var h := int(map["h"])
	arena_w = w * Grid.TILE
	arena_h = h * Grid.TILE
	var open: Array = []
	var rooms_view: Array = []
	for r: Dictionary in map["rooms"]:
		open.append([int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])])
		rooms_view.append({"id": String(r["id"]), "x": int(r["x"]) * Grid.TILE, "y": int(r["y"]) * Grid.TILE,
				"w": int(r["w"]) * Grid.TILE, "h": int(r["h"]) * Grid.TILE})
	# The Shaft's side tunnel (Rift - The Verdigris Shaft): one of the map's cracked walls, a layout
	# draw mod its count (west, north, east); its tunnel, seam chamber and drift are open floor
	# behind the wall, and the cache is a Mimic when a second draw mod 4 is 0.
	var hidden_view: Array = []
	var cracks: Array = map.get("cracks", [])
	var cracked := {}
	if not cracks.is_empty():
		var lay := rng(Rng.STREAM_LAYOUT)
		var side := lay.below(cracks.size())
		cracked = cracks[side]
		var cr: Array = cracked["crack"]
		var cache: Dictionary = rift.get("cache", {})
		crack = {"side": side, "x": int(cr[0]), "y": int(cr[1]), "w": int(cr[2]), "h": int(cr[3]),
				"cx": int(cracked["chest"][0]), "cy": int(cracked["chest"][1]),
				"mimic": lay.below(maxi(1, int(cache.get("mimic", 4)))) == 0, "seen": false, "damage": 0}
		for o: Array in cracked["open"]:
			open.append([int(o[0]), int(o[1]), int(o[2]), int(o[3])])
			hidden_view.append({"x": int(o[0]) * Grid.TILE, "y": int(o[1]) * Grid.TILE, "w": int(o[2]) * Grid.TILE, "h": int(o[3]) * Grid.TILE})
	grid = Grid.from_open(w, h, open)
	var map_doors: Array = (map["doors"] as Array).duplicate()
	if not cracked.is_empty():
		var cr: Array = cracked["crack"]
		var bk: Array = cracked["back"]
		map_doors.append({"id": CRACK_ID, "x": int(cr[0]), "y": int(cr[1]), "w": int(cr[2]), "h": int(cr[3]),
				"opens": {"broken": int(device(CRACK_ID).get("hp", 60))}})
		map_doors.append({"id": BACK_DOOR_ID, "x": int(bk[0]), "y": int(bk[1]), "w": int(bk[2]), "h": int(bk[3]), "opens": "always"})
	for door: Dictionary in map_doors:
		var d := door.duplicate()
		d["open"] = false
		doors.append(d)
		if typeof(d["opens"]) == TYPE_STRING and String(d["opens"]) == "always":
			_set_door(doors.size() - 1, true)
	for b: Dictionary in map["braziers"]:
		var z := Brazier.new()
		z.id = _next_id
		_next_id += 1
		z.name = String(b["id"])
		z.room = String(b["room"])
		z.tx = int(b["x"])
		z.ty = int(b["y"])
		braziers.append(z)
		grid.set_wall(z.tx, z.ty, true)
	for sol: Array in map.get("solids", []):
		for ty in range(int(sol[1]), int(sol[1]) + int(sol[3])):
			for tx in range(int(sol[0]), int(sol[0]) + int(sol[2])):
				grid.set_wall(tx, ty, true)        # a solid device (the rivet vault's anvil)
	for p: Array in map["pillars"]:
		pillars.append({"tx": int(p[0]), "ty": int(p[1]), "standing": true})
		for dy in 2:
			for dx in 2:
				grid.set_wall(int(p[0]) + dx, int(p[1]) + dy, true)
	var arena_fires: Array[int] = []
	for k in braziers.size():
		if braziers[k].room == String((rift.get("seal", {}) as Dictionary).get("room", "")):
			arena_fires.append(k)
	first_fire = arena_fires[rng(Rng.STREAM_LAYOUT).below(arena_fires.size())] if not arena_fires.is_empty() else -1
	layout = {"rooms": rooms_view, "doors": doors, "pillars": map["pillars"]}
	if not hidden_view.is_empty():
		layout["hidden"] = hidden_view       # the side tunnel's floor: drawn once the wall breaks
	var row := int(map["spawn_row"])
	var tunnel: Dictionary = map["rooms"][0]
	var starts: Array = []
	for slot in players:
		starts.append({"x": (int(tunnel["x"]) + 1 + slot) * Grid.TILE, "y": row * Grid.TILE + Grid.TILE / 2})
	return starts


## The Yetis on the room's seeded points (each room's list shuffled by the spawns stream, the
## first points used) and the warden at its start. A room's monsters are one pack.
func _fill_map(players: int) -> void:
	var map: Dictionary = rift["map"]
	var spawns := rng(Rng.STREAM_SPAWNS)
	var packs: Dictionary = map.get("packs", {})
	var room_ids: Array = []
	for r: Dictionary in map["rooms"]:          # the map's own order: tunnel, hall, den, arena
		if (map["points"] as Dictionary).has(String(r["id"])):
			room_ids.append(String(r["id"]))
	for k in room_ids.size():
		var room := String(room_ids[k])
		var points: Array = (map["points"][room] as Array).duplicate()
		for i in range(points.size() - 1, 0, -1):     # Fisher-Yates on the spawns stream
			var j := spawns.below(i + 1)
			var tmp: Variant = points[i]
			points[i] = points[j]
			points[j] = tmp
		var used := 0
		for pack: Dictionary in packs.get(room, []):
			for _n in mini(pack_size(int(pack.get("count", 1)), players), points.size() - used):
				var pt: Array = points[used]
				used += 1
				var m := Monster.spawn(_next_id, String(pack["kind"]), int(pt[0]) * Grid.TILE + Grid.TILE / 2,
						int(pt[1]) * Grid.TILE + Grid.TILE / 2, players, "normal")
				_next_id += 1
				m.pack = k + 1
				_slot_threat(m)
				m.def = m.def.duplicate()
				m.def["room"] = room
				if pack.has("hide_in"):
					m.def["hide_in"] = String(pack["hide_in"])   # the Shaft's gnomes blend outside lamp light
				var orders: Dictionary = m.def.get("orders", {})
				if not orders.is_empty():
					var names := orders.keys()
					names.sort()
					m.order = String(names[spawns.below(names.size())])   # an Ossuary Knight's order, seeded
					var o: Dictionary = orders[m.order]
					if o.has("attacks"):
						m.def["attacks"] = o["attacks"]
				monsters.append(m)
	var warden: Dictionary = rift.get("warden", map.get("warden", {}))
	var boss := Monster.spawn(_next_id, String(warden["kind"]), int(warden["x"]), int(warden["y"]), players, "warden")
	_next_id += 1
	boss.pack = 0
	_slot_threat(boss)
	monsters.append(boss)
	_place_cache()


## A rift's monsters are sized for the members who entered, but their threat table is indexed by
## slot: it holds every slot of the party, the fallen too (the client's report of 2026-11-28).
func _slot_threat(m: Monster) -> void:
	if m.threat.size() < delvers.size():
		m.threat.resize(delvers.size())
		m.threat.fill(0)


## The seam chamber's cache (Rift - The Verdigris Shaft): one chest, a Mimic on the seeded 1 in 4,
## else 600 shards by the party's shard row.
func _place_cache() -> void:
	var cache: Dictionary = rift.get("cache", {})
	if crack.is_empty() or cache.is_empty():
		return
	var px := int(crack["cx"]) * Grid.TILE + Grid.TILE / 2
	var py := int(crack["cy"]) * Grid.TILE + Grid.TILE / 2
	var c := Chest.new()
	c.id = _next_id
	_next_id += 1
	c.x = px << 16
	c.y = py << 16
	c.cache = int(cache.get("shards", 600)) * (100 + SHARD_K * (delvers.size() - 1)) / 100
	chests.append(c)
	if bool(crack["mimic"]):
		c.cache = 0                  # the Mimic is the cache: its own kill is the reward
		var m := Monster.spawn(_next_id, String(cache.get("strain", "")), px, py, delvers.size(), "normal")
		_next_id += 1
		m.pack = Floorgen.CHEST_PACK
		m.chest = c.id
		c.mimic = m.id
		monsters.append(m)


## The cracked wall's nearest point to a 16.16 position, 16.16.
func _crack_nearest(x: int, y: int) -> Array[int]:
	var x0 := (int(crack["x"]) * Grid.TILE) << 16
	var y0 := (int(crack["y"]) * Grid.TILE) << 16
	var x1 := ((int(crack["x"]) + int(crack["w"])) * Grid.TILE << 16) - 1
	var y1 := ((int(crack["y"]) + int(crack["h"])) * Grid.TILE << 16) - 1
	return [clampi(x, x0, x1), clampi(y, y0, y1)]


## Noticing the crack: a delver within 24 px + 2 px per point of Sixth sense of the wall sees it,
## and then the whole party does (the lowest slot is named).
func _step_crack() -> void:
	if bool(crack["seen"]):
		return
	var conf := device(CRACK_ID)
	for d in delvers:
		if not d.alive():
			continue
		var r := int(conf.get("notice", 24)) + int(conf.get("per_six", 2)) * maxi(0, d.stat("SIX"))
		var p := _crack_nearest(d.x, d.y)
		if Geo.dist2_px(d.x, d.y, p[0], p[1]) <= r * r:
			crack["seen"] = true
			emit({"type": "device", "id": CRACK_ID, "kind": CRACK_ID, "state": "shut", "slot": d.slot})
			return


## A melee strike that reaches the cracked wall: the weapon's hit with the stat step (no critical,
## no armour), blunt counting double; the wall breaks at 60 and its door opens.
func _strike_crack(d: Delver, pct: int, range_px: int, arc: int, line: bool) -> void:
	if crack.is_empty():
		return
	var conf := device(CRACK_ID)
	var hp := int(conf.get("hp", 60))
	if int(crack["damage"]) >= hp:
		return
	var p := _crack_nearest(d.x, d.y)
	var hit := false
	if line:
		hit = Ai.in_shape(_line_probe(d), {"shape": "line", "length": range_px, "width": int(d.weapon.get("heavy_width", 12))}, p[0], p[1])
	else:
		hit = Geo.in_arc(d.x, d.y, d.aim, p[0], p[1], range_px, arc)
	if not hit:
		return
	var weapon_type := int(d.weapon.get("type", Combat.TYPE_SLASHING))
	var amount := int(d.weapon.get("base", 10)) * pct / 100 * (100 + d.stat("STR") + Combat.type_bonus(weapon_type, d.stats)) / 100
	if weapon_type == Combat.TYPE_BLUNT:
		amount = amount * int(conf.get("blunt_pct", 200)) / 100
	crack["damage"] = mini(hp, int(crack["damage"]) + maxi(Combat.MIN_DAMAGE, amount))
	if int(crack["damage"]) >= hp:
		emit({"type": "device", "id": CRACK_ID, "kind": CRACK_ID, "state": "broken", "slot": d.slot})


## True when the arena seal shuts this door (its `shuts`: one door id, or a list).
static func _seal_shuts(seal: Dictionary, id: String) -> bool:
	var shuts: Variant = seal.get("shuts", "")
	if shuts is Array:
		return (shuts as Array).has(id)
	return String(shuts) == id


func _set_door(index: int, open: bool) -> void:
	var door := doors[index]
	door["open"] = open
	for ty in range(int(door["y"]), int(door["y"]) + int(door["h"])):
		for tx in range(int(door["x"]), int(door["x"]) + int(door["w"])):
			grid.set_wall(tx, ty, not open)


func _in_room(fx: int, fy: int, room_id: String) -> bool:
	for r: Dictionary in rift["map"]["rooms"]:
		if String(r["id"]) == room_id:
			var tx := Grid.tile_of(fx)
			var ty := Grid.tile_of(fy)
			return tx >= int(r["x"]) and tx < int(r["x"]) + int(r["w"]) and ty >= int(r["y"]) and ty < int(r["y"]) + int(r["h"])
	return false


func _room_clear(room_id: String) -> bool:
	for m in monsters:
		if m.alive() and String(m.def.get("room", "")) == room_id:
			return false
	return true


## The Rimehollow each tick: braziers (channels, burning, rest), the cold, the doors, the seal.
func _step_rift(inputs: PackedByteArray) -> void:
	var conf := device("brazier")
	var reach := int(conf.get("light_px", 24))
	for z in braziers:
		if z.state == Brazier.LIT:
			z.ticks_left -= 1
			if z.ticks_left <= 0:
				z.state = Brazier.SPENT
				z.ticks_left = int(conf.get("spent", 900))
				emit({"type": "brazier_out", "id": z.id, "name": z.name})
		elif z.state == Brazier.SPENT:
			z.ticks_left -= 1
			if z.ticks_left <= 0:
				z.state = Brazier.UNLIT
	# Lighting: Interact held beside an unlit brazier, standing still, not rolling, not hit.
	for z in braziers:
		var keeps := false
		for d in delvers:
			var at := d.slot * SimInput.SIZE
			if at + SimInput.SIZE > inputs.size() or not d.alive() or z.state != Brazier.UNLIT:
				continue
			var still := inputs[at] == 0 and d.state == Delver.ST_IDLE and d.hit_tick != tick
			var interact := (inputs[at + 2] & SimInput.INTERACT) != 0
			if not (still and interact and Geo.dist2_px(d.x, d.y, z.x(), z.y()) <= reach * reach):
				continue
			if z.channel_slot == d.slot or z.channel_slot < 0:
				if z.channel_slot < 0:
					z.channel_slot = d.slot
					z.channel_ticks = 0
				z.channel_ticks += 1
				keeps = true
				if z.channel_ticks >= int(conf.get("channel", 24)):
					z.light(int(conf.get("burn", 1800)))
					emit({"type": "brazier_lit", "id": z.id, "name": z.name, "slot": d.slot})
				break
		if not keeps:
			z.channel_slot = -1
			z.channel_ticks = 0
	# The cold on the field frame (Hazards, fields.json): sheltered within 64 px of a lit brazier
	# -6 a tick, exposed anywhere else +2 (+1 with Thick Pelt).
	var cold := hypothermia()
	var heat := int(cold.get("shelter_px", 64))
	for d in delvers:
		if not d.alive() or cold.is_empty():
			continue
		var warm := false
		for z in braziers:
			if z.lit() and Geo.dist2_px(d.x, d.y, z.x(), z.y()) <= heat * heat:
				warm = true
				break
		var before := String(cold_stage(d).get("name", ""))
		var gain := int(cold.get("gain", 2))
		for p in d.passives_of("resist"):
			var field: Dictionary = p.get("field_gain", {})
			if field.has("cold"):
				gain = gain * int(field["cold"]) / 100
		d.cold = field_step(cold, d.cold, not warm, gain)
		var stage := cold_stage(d)
		if String(stage.get("name", "")) != before:
			emit({"type": "cold", "slot": d.slot, "stage": String(stage.get("name", "")), "stacks": d.cold})
		if stage.has("fixed"):
			d.frozen_ticks += 1
			if d.frozen_ticks % int(stage.get("every", 30)) == 0:
				_lose_hp(d, int(stage["fixed"]), -1, "hypothermia", true)
		else:
			d.frozen_ticks = 0
	# Doors open on their conditions (a room's monsters all dead, its braziers all burning on one
	# tick); the door the seal shuts never reopens. The seal: "after" ticks once the first delver
	# stands in its room, it shuts its door and lights the seeded brazier of that room.
	var seal: Dictionary = rift.get("seal", {})
	for k in doors.size():
		var door := doors[k]
		if bool(door["open"]) or typeof(door["opens"]) != TYPE_DICTIONARY:
			continue
		if _seal_shuts(seal, String(door["id"])) and seal_tick >= 0:
			continue
		var rule: Dictionary = door["opens"]
		var opens := true
		if rule.has("clear"):
			opens = opens and _room_clear(String(rule["clear"]))
		if rule.has("broken"):
			opens = opens and not crack.is_empty() and int(crack["damage"]) >= int(rule["broken"])
		if rule.has("lit"):
			for z in braziers:
				if z.room == String(rule["lit"]) and not z.lit():
					opens = false
		if opens:
			_set_door(k, true)
			emit({"type": "door_open", "door": String(door["id"])})
	if seal.is_empty():
		return
	if first_in < 0:
		for d in delvers:
			if d.alive() and _in_room(d.x, d.y, String(seal["room"])):
				first_in = tick
				break
	if seal_tick < 0 and first_in >= 0 and tick >= first_in + int(seal.get("after", 90)):
		seal_tick = tick
		for k in doors.size():
			if _seal_shuts(seal, String(doors[k]["id"])):
				_set_door(k, false)
		if first_fire >= 0:
			braziers[first_fire].light(int(conf.get("burn", 1800)))
		emit({"type": "sealed", "tick_enrage": enrage_tick(), "brazier": braziers[first_fire].name if first_fire >= 0 else ""})


# ------------------------------------------------------------------ wardens

## The pixel origin of a warden's hall (its note's arena-local coordinates).
func hall_origin(m: Monster) -> Array[int]:
	var hall: Dictionary = m.def.get("hall", {})
	return [int(hall.get("x", 0)), int(hall.get("y", 0))]


## Where a Charge along the warden's locked aim stops: the last point its body fits before a wall
## or a pillar. Returns [x, y, pillar index or -1].
func charge_end(m: Monster, max_px: int = 4000) -> Array[int]:
	var step := 4 << 16
	var x := m.x
	var y := m.y
	for _k in maxi(1, max_px / 4):
		var nx := x + Fx.mul(Geo.cos_u(m.aim), step)
		var ny := y + Fx.mul(Geo.sin_u(m.aim), step)
		if not body_fits(nx, ny, m.radius):
			var r := m.radius << 16
			for pt: Array in [[nx + r, ny], [nx - r, ny], [nx, ny + r], [nx, ny - r]]:
				var hit := _pillar_at(int(pt[0]), int(pt[1]))
				if hit >= 0:
					return [x, y, hit]
			return [x, y, -1]
		x = nx
		y = ny
	return [x, y, -1]


## The standing pillar covering a 16.16 point, or -1.
func _pillar_at(fx: int, fy: int) -> int:
	var tx := Grid.tile_of(fx)
	var ty := Grid.tile_of(fy)
	for k in pillars.size():
		var p := pillars[k]
		if bool(p["standing"]) and tx >= int(p["tx"]) and tx < int(p["tx"]) + 2 and ty >= int(p["ty"]) and ty < int(p["ty"]) + 2:
			return k
	return -1


func _pillar_centre(k: int) -> Array[int]:
	return [(int(pillars[k]["tx"]) * Grid.TILE + Grid.TILE) << 16, (int(pillars[k]["ty"]) * Grid.TILE + Grid.TILE) << 16]


## Pillar shards: a circle on the pillar the Charge will break, landing as the dash begins.
func pillar_shards(m: Monster, k: int, def: Dictionary) -> void:
	var c := _pillar_centre(k)
	var r := int(def.get("radius", 40))
	for d in delvers:
		if d.alive() and Geo.dist2_px(d.x, d.y, c[0], c[1]) <= r * r:
			_hurt(d, int(def.get("damage", 16)), m.id, m.kind, c[0], c[1], String(def.get("type", "cold")), "light")


## A Charge meets a pillar: it shatters for the rest of the attempt; its tiles become floor.
func shatter_pillar(k: int) -> void:
	var p := pillars[k]
	p["standing"] = false
	for dy in 2:
		for dx in 2:
			grid.set_wall(int(p["tx"]) + dx, int(p["ty"]) + dy, false)
	emit({"type": "pillar_shattered", "pillar": k})


## True when the segment between two 16.16 points crosses a standing pillar (sampled every 4 px).
func pillar_between(ax: int, ay: int, bx: int, by: int) -> bool:
	var steps := maxi(1, Fx.isqrt(Geo.dist2_px(ax, ay, bx, by)) / 4)
	for k in range(1, steps):
		if _pillar_at(ax + (bx - ax) / steps * k, ay + (by - ay) / steps * k) >= 0:
			return true
	return false


## A volley: one circle on each standing delver's position, landing `telegraph` ticks later.
func mark_volley(m: Monster, mv: Dictionary) -> void:
	for d in delvers:
		if not d.alive():
			continue
		marks.append({"x": d.x, "y": d.y, "radius": int(mv.get("radius", 32)), "land": tick + int(mv.get("telegraph", 36)),
				"total": int(mv.get("telegraph", 36)), "damage": int(mv.get("damage", 52)), "type": String(mv.get("type", "cold")),
				"snuff": int(mv.get("snuff", 0)), "by": m.id, "kind": m.kind})
		emit({"type": "telegraph_start", "monster": m.id, "shape": "circle", "ticks": int(mv.get("telegraph", 36)), "attack": "volley",
				"x": d.x, "y": d.y, "radius": int(mv.get("radius", 32))})


## Ground circles land: every delver whose centre is inside takes the hit; a burning brazier
## whose centre is inside goes out, spent for the snuff time instead of its usual rest.
func _step_marks() -> void:
	var kept: Array[Dictionary] = []
	for mk in marks:
		if int(mk["land"]) != tick:
			kept.append(mk)
			continue
		var r := int(mk["radius"])
		for d in delvers:
			if d.alive() and Geo.dist2_px(d.x, d.y, int(mk["x"]), int(mk["y"])) <= r * r:
				_hurt(d, int(mk["damage"]), int(mk["by"]), String(mk["kind"]), int(mk["x"]), int(mk["y"]), String(mk["type"]), "heavy")
		if int(mk["snuff"]) > 0:
			for z in braziers:
				if z.lit() and Geo.dist2_px(z.x(), z.y(), int(mk["x"]), int(mk["y"])) <= r * r:
					z.state = Brazier.SPENT
					z.ticks_left = int(mk["snuff"])
					emit({"type": "brazier_out", "id": z.id, "name": z.name, "snuffed": true})
	marks = kept


## A howl over the whole hall: every delver whose segment to the warden's centre crosses no
## standing pillar is stunned (MR resists at MR / 2 percent; 90 ticks of immunity after).
func howl(m: Monster, mv: Dictionary) -> void:
	for d in delvers:
		if not d.alive() or pillar_between(m.x, m.y, d.x, d.y):
			continue
		_afflict(d, "stun", int(mv.get("ticks", 60)), m.kind)


## A warden's hit on a delver; true when it landed.
func warden_hits(d: Delver, m: Monster, mv: Dictionary) -> bool:
	var landed := _hurt(d, int(mv.get("damage", 52)), m.id, m.kind, m.x, m.y, String(mv.get("type", "slashing")),
			String(mv.get("hit", "heavy")), int(mv.get("knockback", -1)))
	var rider: Dictionary = mv.get("rider", {})
	if landed and d.alive() and not rider.is_empty():
		_afflict(d, String(rider.get("status", "")), int(rider.get("ticks", 0)), m.kind)
	return landed


## Knockback along a heading, less 1% per point of Weight (at most 50% less).
func knock_back(d: Delver, heading: int, px: int) -> void:
	if d.rooted_ticks > 0:
		return                       # Rooted Stance: no knockback
	var cut := clampi(d.stat("WGT"), 0, 50)
	for sj in d.passives_of("set_jaw"):
		cut = mini(50, cut + int(sj.get("knockback_pct", 10)))    # Set Jaw, inside the 50% cap
	var left := px * (100 - cut) / 100
	while left > 0 and d.alive():
		var step := mini(4, left)
		left -= step
		_shift(d, Fx.mul(Geo.cos_u(heading), step << 16), Fx.mul(Geo.sin_u(heading), step << 16))


## A phase's adds burst from the walls at their points in order, a pack by Party Scaling; they
## are engaged at once, never leash, and die with their warden.
func spawn_adds(m: Monster, adds: Dictionary) -> void:
	var origin := hall_origin(m)
	var points: Array = adds.get("points", [])
	var n := mini(pack_size(int(adds.get("count", 1)), delvers.size()), points.size())
	for k in n:
		var pt: Array = points[k]
		var add := Monster.spawn(_next_id, String(adds.get("kind", "")), origin[0] + int(pt[0]), origin[1] + int(pt[1]), delvers.size(), "normal")
		_next_id += 1
		add.def = add.def.duplicate()
		add.def["room"] = String((rift.get("seal", {}) as Dictionary).get("room", ""))
		add.def["add_of"] = m.id
		add.pack = -m.id
		add.never_leash = true
		add.table = (1 << delvers.size()) - 1
		add.target = _nearest_delver(add)
		add.state = Monster.ST_ENGAGE
		monsters.append(add)
		emit({"type": "add", "monster": add.id, "kind": add.kind, "by": m.id, "x": add.x, "y": add.y})


## The Duke's Heart (Boss - Duke Veyran): it hangs over the altar with 5% of his maximum, does not
## attack, and takes holy and blunt at 150% (the undead row).
func raise_heart(m: Monster, mv: Dictionary) -> void:
	if m.w_heart >= 0:
		return
	var origin := hall_origin(m)
	var at: Array = mv.get("at", [224, 40])
	var h := Monster.spawn(_next_id, String(mv.get("monster", "")), origin[0] + int(at[0]), origin[1] + int(at[1]), delvers.size(), "normal")
	_next_id += 1
	h.max_hp = maxi(1, m.max_hp * int(mv.get("pct", 5)) / 100)
	h.hp = h.max_hp
	h.def = h.def.duplicate()
	h.def["add_of"] = m.id
	h.pack = -m.id
	h.never_leash = true
	monsters.append(h)
	m.w_heart = h.id
	emit({"type": "add", "monster": h.id, "kind": h.kind, "by": m.id, "x": h.x, "y": h.y})
	emit({"type": "boss_state", "monster": m.id, "state": "heart", "ticks": 0})


## True while the monster's Heart has risen and lives.
func heart_beats(m: Monster) -> bool:
	if m.w_heart < 0:
		return false
	for o in monsters:
		if o.id == m.w_heart:
			return o.alive()
	return false


## The Feast (Boss - Duke Veyran): every living Thrall of his dies and he regains three times its
## remaining health, at most 480 each. Killing them first returns nothing.
func feast(m: Monster, mv: Dictionary) -> void:
	var healed := 0
	for o in monsters:
		if o.alive() and o.kind == String(mv.get("monster", "")) and int(o.def.get("add_of", -1)) == m.id:
			healed += mini(int(mv.get("cap", 480)), o.hp * int(mv.get("times", 3)))
			o.hp = 0
			o.state = Monster.ST_DEAD
			free_slot_of(o)
			emit({"type": "death", "target": o.id, "by": -1})
	m.hp = mini(m.max_hp, m.hp + healed)
	emit({"type": "feast", "monster": m.id, "healed": healed})


## Warden loot (Rift Loot Rolls): three draws from 0 to 99 in fixed order on the loot stream,
## essence, relic, riftkey. In a sealed rift every drop is held for the killing blow.
func _warden_loot(m: Monster, killer: Delver) -> void:
	var loot: Dictionary = m.def["loot"]
	var rolls: Array[int] = []
	for _k in 3:
		rolls.append(rng(Rng.STREAM_LOOT).below(100))
	var relic: Dictionary = loot.get("relic", {})
	var got := {"essence": rolls[0] < int(loot.get("essence", 0)), "relic": rolls[1] < int(relic.get("chance", 0)),
			"riftkey": rolls[2] < int(loot.get("riftkey", 0))}
	emit({"type": "loot", "monster": m.id, "slot": killer.slot, "essence": got["essence"], "relic": got["relic"], "riftkey": got["riftkey"]})
	if got["essence"]:
		_drop_orb(m, killer.slot)
	if got["relic"]:
		# A sealed pool attempt picks from the loot stream and ignores supply (C13 M3).
		var list: Array = rift.get("relics", [])
		if not list.is_empty():
			var total := Relics.total_weight(list)
			var pick_value := 0 if list.size() == 1 or total <= 0 else rng(Rng.STREAM_LOOT).below(total)
			_drop_item(Relics.pick(list, pick_value, 0), m.x, m.y, killer.slot if sealed() else -1, "")
	if got["riftkey"]:
		_drop_item("riftkey", m.x, m.y, killer.slot if sealed() else -1, _rift_id())


## Items on the ground are picked up by touch, by their owner (anyone if unowned); one left lies
## 1,800 ticks and is gone (Monster Drops: loot vanishes).
func _step_items() -> void:
	var touch := (ItemDrop.RADIUS + Delver.RADIUS) * (ItemDrop.RADIUS + Delver.RADIUS)
	for it in items:
		if it.held or not it.on_ground:
			continue
		it.ticks_left -= 1
		if it.ticks_left <= 0:
			it.on_ground = false
			emit({"type": "vanish", "id": it.id, "item": it.item})
			continue
		if it.place != rift_now:
			continue
		for d in delvers:
			if d.alive() and not d.absent and (it.owner < 0 or it.owner == d.slot) and Geo.dist2_px(d.x, d.y, it.x, it.y) <= touch \
					and _can_take(d, it.item):
				it.on_ground = false
				it.holder = d.slot
				if Delver.CARRIED_KINDS.has(String(Content.item(it.item).get("kind", ""))):
					d.add_item(it.item, 1)       # a good goes into the pack
				elif not it.pattern.is_empty():
					d.found_grams += Budget.piece_grams({"id": it.item, "pattern": it.pattern})
				emit({"type": "pickup", "slot": d.slot, "item": it.item, "id": it.id, "x": it.x >> 16, "y": it.y >> 16})
				break


## A good is taken only under its carry limit (items.json carry; the draughts share theirs, limit).
func _can_take(d: Delver, id: String) -> bool:
	var def := Content.item(id)
	var carry := int(def.get("carry", 0))
	if not Delver.CARRIED_KINDS.has(String(def.get("kind", ""))) or carry <= 0:
		return true
	var shared := String(def.get("limit", ""))
	var held := 0
	for it in d.pack:
		var other := Content.item(String(it["id"]))
		if String(it["id"]) == id or (not shared.is_empty() and String(other.get("limit", "")) == shared):
			held += int(it["count"])
	return held < carry


## C11 items: every mintable item of the run, in entity id order, with the slot carrying it at
## the end (-1 in remains: never picked up, or its holder fell).
func _item_results() -> Array:
	var out: Array = []
	for it in items:
		# C11 M3: pieces, relics, riftkeys and filled phials; goods go to the pack (C11 goods).
		var kind := String(Content.item(it.item).get("kind", ""))
		if (it.pattern.is_empty() and not Sheet.ASSET_KINDS.has(kind)) or (it.spent and kind != "lordstone"):
			continue                     # a phial opened is not carried out; a spent lordstone is, at -1
		if it.holder >= 0 and it.holder == it.from:
			_sync_wear(it)
		var holder := it.holder if it.holder >= 0 and delvers[it.holder].alive() and not it.spent else -1
		var e := {"id": it.item}
		if not it.pattern.is_empty():
			e["pattern"] = it.pattern
			e["tier"] = it.tier
		if not it.rift.is_empty():
			e["rift"] = it.rift
		if not it.essence.is_empty():
			e["essence"] = it.essence
			e["colour"] = it.colour
		e["asset"] = it.asset if not it.asset.is_empty() else null
		if ["regalia", "lordstone"].has(String(Content.item(it.item).get("kind", ""))):
			e["seized"] = it.seized
		e["from"] = it.from
		e["index"] = it.index
		e["holder"] = holder
		e["taken"] = it.taken
		if it.wear >= 0:
			e["wear"] = it.wear
			e["wearSpent"] = it.wear_start - it.wear
		out.append(e)
	return out


## A pack's size for the party (Party Scaling, k = 50): base x (100 + 50 x (players - 1)) / 100.
static func pack_size(base: int, players: int) -> int:
	return base * (100 + PACK_K * (players - 1)) / 100


func _nearest_delver(m: Monster) -> int:
	var best := -1
	var best_d2 := 0
	for d in delvers:
		var d2 := Geo.dist2_px(m.x, m.y, d.x, d.y)
		if d.alive() and (best < 0 or d2 < best_d2):
			best = d.slot
			best_d2 = d2
	return best


## Advances exactly one tick. `inputs` holds 4 bytes per party member in slot order.
## One tick. `stamps` holds this tick's stamp records (C13), the salt first; without them a step
## is the step of M1. Stamps act at the start of the step, before anything moves. In a Bell
## descent the step of the floor's closing tick is Noonfall and nothing else.
func step(inputs: PackedByteArray, stamps: PackedByteArray = PackedByteArray()) -> void:
	events.clear()
	if over:
		return
	_apply_stamps(stamps)
	if bell_descent() and bell_offset + tick + 1 >= close_tick:
		_noonfall()
		return
	if not opening.is_empty():
		_step_opening(inputs)
	if bell_descent() and rift_now == 0 and not layout.get("portal", {}).is_empty():
		_step_portal()
	for d in delvers:
		var at := d.slot * SimInput.SIZE
		if at + SimInput.SIZE <= inputs.size() and SimInput.valid(inputs, at):
			_step_delver(d, inputs[at], inputs[at + 1], inputs[at + 2], inputs[at + 3])
		else:
			_step_delver(d, 0, d.aim, 0, 0)
	_step_projectiles()
	_step_zones()
	_monster_pulses()
	if spoils_end == 0:
		for m in monsters:
			Ai.step(self, m)
	if not summons.is_empty():
		_step_summons()
	_step_trails()
	if bell_descent() and rift_now == 0:
		_step_roams()
		_step_respawns()
	if rift_now > 0:
		_step_open_rift()
	_step_marks()
	_step_orbs(inputs)
	_step_shards()
	_step_flares()
	_step_items()
	_step_snares(inputs)
	if not traps.is_empty():
		_step_traps(inputs)
	if rift.has("map"):
		_step_rift(inputs)
		_step_barrow(inputs)
	_build_telegraphs()
	tick += 1
	_salt = PackedByteArray()
	_check_outcome()


## The stamp records of this tick, then a relic a warden_roll dropped with no relic_pick: the list's
## first entry (C13 M3).
func _apply_stamps(stamps: PackedByteArray) -> void:
	_read_stamps(stamps)
	if not _relic_due.is_empty():
		_settle_roll(_relic_due, -1, 0)
		_relic_due = {}


## The stamp records of this tick (C13): [kind u8][len u8][payload]. The salt re-seeds loot and
## crit on their first draw; `absent` marks a slot; a warden's rolls wait for open rifts
## (T-052). A stamp the state does not allow changes nothing but ignored_stamps.
func _read_stamps(stamps: PackedByteArray) -> void:
	_salt = PackedByteArray()
	_loot_salted = false
	_crit_salted.fill(false)
	var at := 0
	while at < stamps.size():
		if at + 2 > stamps.size():
			_ignore_stamp(-1)
			return
		var kind := stamps[at]
		var size := stamps[at + 1]
		if at + 2 + size > stamps.size():
			_ignore_stamp(kind)
			return
		var payload := stamps.slice(at + 2, at + 2 + size)
		at += 2 + size
		if int(STAMP_SIZES.get(kind, -1)) != size:
			_ignore_stamp(kind)
			continue
		match kind:
			STAMP_SALT:
				if bell_descent():
					_salt = payload
				else:
					_ignore_stamp(kind)
			STAMP_WARDEN_ROLL:
				_warden_roll(payload)
			STAMP_LORD_WAKE:
				if tick != 0 or not bell_descent() or not _lord_wake(payload[0], payload[1]):
					_ignore_stamp(kind)
			STAMP_RELIC_PICK:
				if _relic_due.is_empty() or not bool(_relic_due["rolls"]["relic"]):
					_ignore_stamp(kind)
				else:
					_settle_roll(_relic_due, payload.decode_u32(0), payload.decode_u16(4))
					_relic_due = {}
			STAMP_ABSENT:
				var slot := payload[0]
				if slot < delvers.size() and payload[1] <= 1:
					delvers[slot].absent = payload[1] == 1
				else:
					_ignore_stamp(kind)
			_:
				_ignore_stamp(kind)


func _ignore_stamp(kind: int) -> void:
	ignored_stamps += 1
	emit({"type": "stamp_ignored", "kind": kind})


## Noonfall (Noonfall and Extraction rule 4): at the start of the floor's closing tick, before
## movement and damage, every delver with 1 HP or more returns alive with what it carries. No hit
## due on this tick lands. The outcome is "timeout".
func _noonfall() -> void:
	var living: Array[int] = []
	for d in delvers:
		if d.alive():
			living.append(d.slot)
	emit({"type": "noonfall", "slots": living})
	for m in monsters:
		if m.role == "lord" and m.alive():
			emit({"type": "lord_leave", "lord": Content.lord_of_monster(m.kind), "why": "noonfall"})
	tick += 1
	_salt = PackedByteArray()
	outcome = OUT_TIMEOUT
	_end()


## A stream. In a salted tick the loot stream is re-seeded on its first draw (C12).
func rng(stream_id: int) -> Rng:
	if stream_id == Rng.STREAM_LOOT and not _salt.is_empty() and not _loot_salted:
		_loot_salted = true
		_rng[stream_id] = Seeds.salted(_party_floor, "loot", tick + 1, _salt, stream_id)
	return _rng[stream_id]


## A slot's critical-hit stream, re-seeded on its first draw in a salted tick (C12).
func crit_rng(slot: int) -> Rng:
	if not _salt.is_empty() and not _crit_salted[slot]:
		_crit_salted[slot] = true
		_crit[slot] = Seeds.salted(_party_floor, "crit:%d" % slot, tick + 1, _salt, Rng.STREAM_CRIT)
	return _crit[slot]


func emit(event: Dictionary) -> void:
	event["tick"] = tick
	events.append(event)


## True once the run has ended (a sealed rift: when the spoils window closes).
func is_over() -> bool:
	return over


## The run's result (contracts C1 and C11). `ticks` is the end tick, or the current tick while running.
func result() -> Dictionary:
	var boss_hp := 0
	for m in monsters:
		if m.alive() and _is_boss(m):
			boss_hp += m.hp
	var per_delver: Array = []
	for d in delvers:
		per_delver.append(d.descent_result())
	return {
		"outcome": OUTCOME_NAMES[outcome], "ticks": tick, "clearTick": clear_tick, "deaths": deaths,
		"bossHp": boss_hp, "delvers": per_delver, "items": _item_results(),
		"bell": bell, "floor": floor, "opening": null if drawn_opening.is_empty() else {"rift": String(drawn_opening["rift"]), "quakeTick": int(drawn_opening["quake"])},
		"rifts": _rift_results(), "lords": _lord_results(), "stele": null if stele.is_empty() else stele.duplicate(), "idle": delvers.any(func(d: Delver) -> bool: return d.idle), "ignoredStamps": ignored_stamps,
	}


## The rifts.json id of the rift the party is in (the open rift of a Bell descent, or a rift run's).
func _rift_id() -> String:
	var number := rift_now if rift_now > 0 else rift_number
	var rifts := Content.table("rifts")
	var keys := rifts.keys()
	keys.sort()
	for key: String in keys:
		var r: Dictionary = rifts[key]
		if int(r.get("number", -1)) == number and String(r.get("kind", "")) != "floor":
			return key
	return ""


## A device kind's integers (devices.json), with the rift sheet's own overrides (C7 M4 devices).
func device(kind: String) -> Dictionary:
	var out: Dictionary = (Content.table("devices").get(kind, {}) as Dictionary).duplicate()
	out.merge((rift.get("devices", {}) as Dictionary).get(kind, {}), true)
	return out


## True when the rift is sealed (C7 kind "sealed").
func sealed() -> bool:
	return String(rift.get("kind", "")) == "sealed"


static func _is_boss(m: Monster) -> bool:
	return m.role == "warden" or m.role == "lord"


## "" when `config` is a valid C1 config, else the reason. Exactly the keys seed (32 bytes),
## rift (a rift in rifts.json) and party (1 to 5 members, slots 0, 1, 2 ... in order), and each
## member exactly slot and sheet, the sheet in C9 form (Sheet.check). Whole-number floats from
## parsed JSON are accepted in a sheet; anything else of the wrong type is refused.
static func config_error(config: Dictionary) -> String:
	var bell_run := config.has("floor")
	for key: Variant in config:
		if not key is String or not (CONFIG_KEYS.has(key) or BELL_KEYS.has(key)):
			return "config has an unknown key " + str(key)
	if config.has("rift") == bell_run:
		return "config has exactly one of rift and floor"
	for key in CONFIG_KEYS:
		if key != "rift" and not config.has(key):
			return "config has no " + key
	for key in BELL_KEYS:
		if config.has(key) != bell_run:
			return ("config has no " + key) if bell_run else ("a rift run has no " + key)
	if not config["seed"] is PackedByteArray or (config["seed"] as PackedByteArray).size() != 32:
		return "seed is not 32 bytes"
	if bell_run:
		var why := _bell_error(config)
		if not why.is_empty():
			return why
	elif not config["rift"] is int or Content.rift_by_number(config["rift"]).is_empty():
		return "unknown rift " + str(config["rift"])
	if not config["party"] is Array:
		return "party is not an array"
	var party: Array = config["party"]
	if party.is_empty() or party.size() > MAX_PARTY:
		return "a party has 1 to 5 members"
	for index in party.size():
		if not party[index] is Dictionary:
			return "a member is not an object"
		var member: Dictionary = party[index]
		for key: Variant in member:
			if not key is String or not MEMBER_KEYS.has(key):
				return "member %d has an unknown key %s" % [index, str(key)]
		if not member.get("slot") is int or int(member["slot"]) != index:
			return "member %d is not in slot %d" % [index, index]
		if not member.get("sheet") is Dictionary:
			return "member %d has no sheet" % index
		var why := Sheet.check(Content.ints(member["sheet"]))
		if not why.is_empty():
			return "slot %d: %s" % [index, why]
		var sealed_rift := not bell_run and String(Content.rift_by_number(int(config.get("rift", 0))).get("kind", "")) == "sealed"
		var audit := Budget.audit(Content.ints(member["sheet"]), _config_band(config), sealed_rift)
		if not audit.is_empty():
			return "slot %d: %s" % [index, audit]
		if not bell_run and String(Content.rift_by_number(int(config["rift"])).get("kind", "")) == "sealed" \
				and not RiftSheet.complete(Content.rift_by_number(int(config["rift"]))):
			return "the rift's sheet is a draft"
		if not bell_run and String(Content.rift_by_number(int(config["rift"])).get("kind", "")) == "sealed":
			var staked := _staked_error(Content.ints(member["sheet"]), Content.rift_by_number(int(config["rift"])))
			if not staked.is_empty():
				return "slot %d: %s" % [index, staked]
	return ""


## A pool attempt (a sealed rift run) is a staked event: no relic that carries a reprieve is worn
## (Reckoned Relics rule 7), and the pack holds exactly the rift's `issue` (C7 M3, C9 M3: nothing
## from the delver's own pack).
static func _staked_error(sheet: Dictionary, rift_def: Dictionary) -> String:
	for piece: Dictionary in Budget.worn_pieces(sheet):
		if int(Content.relic(String(piece["id"])).get("reprieve", 0)) == 1:
			return "a reprieve relic in a staked event"
	if not rift_def.has("issue"):
		return ""
	var want := {}
	for e: Dictionary in rift_def["issue"]:
		want[String(e["id"])] = int(want.get(String(e["id"]), 0)) + int(e["count"])
	var have := {}
	for it: Dictionary in sheet.get("items", []):
		if Delver.CARRIED_KINDS.has(String(Content.item(String(it["id"])).get("kind", ""))):
			have[String(it["id"])] = int(have.get(String(it["id"]), 0)) + int(it.get("count", 1))
	if have != want:
		return "a staked event's pack is its rift's issue"
	return ""


## The Bell keys of a descent (C1, C12): a 32-byte party seed, a floor of floors.json, a bell id
## and a rift cooldown that fit a u32, an offset before the floor's close tick, and a Tethered
## party flag (every party is Tethered in M2; an untethered party scatters to its own zones).
static func _bell_error(config: Dictionary) -> String:
	if not config["party_seed"] is PackedByteArray or (config["party_seed"] as PackedByteArray).size() != 32:
		return "party_seed is not 32 bytes"
	if not config["floor"] is int or Content.floor_by_number(config["floor"]).is_empty():
		return "unknown floor " + str(config["floor"])
	var f := Content.floor_by_number(config["floor"])
	if String(f.get("generator", "")) != "compass_rose":
		return "floor %d cannot be played yet" % int(config["floor"])
	for key: String in ["bell", "rift_cooldown"]:
		if not config[key] is int or int(config[key]) < 0 or int(config[key]) > 0xFFFFFFFF:
			return key + " is not a u32"
	if not config["bell_offset"] is int or int(config["bell_offset"]) < 0 or int(config["bell_offset"]) >= int(f["close_tick"]):
		return "bell_offset is not before the floor's close tick"
	if not config["tether"] is bool:
		return "tether is not a boolean"
	if not config["next_seeds"] is Array:
		return "next_seeds is not an array"
	if (config["next_seeds"] as Array).size() != floors_below(int(config["floor"])).size():
		return "next_seeds holds one seed for each floor below whose portal is open"
	for ns: Variant in config["next_seeds"]:
		if not ns is PackedByteArray or (ns as PackedByteArray).size() != 32:
			return "a next seed is not 32 bytes"
	return ""


## The floors below `n` a party can reach in one Bell (C12 M3): floors.json next, while each
## floor's portal is open.
static func floors_below(n: int) -> Array[int]:
	var out: Array[int] = []
	var f := Content.floor_by_number(n)
	while int(f.get("portal_open", 0)) == 1 and int(f.get("next", 0)) > 0:
		var nxt := int(f["next"])
		var g := Content.floor_by_number(nxt)
		if g.is_empty():
			break
		out.append(nxt)
		f = g
	return out


## The band a config's sheets are audited against: the floor's, or the rift's (the training yard, band
## 0, counts as band I).
static func _config_band(config: Dictionary) -> int:
	if config.has("floor"):
		return maxi(1, int(Content.floor_by_number(int(config["floor"])).get("band", 1)))
	return maxi(1, int(Content.rift_by_number(int(config.get("rift", 0))).get("band", 1)))


## One sheet hash per slot (contract C9), for the log header.
func sheet_hashes() -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	for d in delvers:
		out.append(Content.sheet_hash(d.sheet, SIM_VERSION))
	return out


## SHA-256 of the canonical state: sim version, tick, generator states, next id, outcome,
## then delvers in slot order and monsters in id order.
func state_hash() -> PackedByteArray:
	var w := StateWriter.new()
	w.i(SIM_VERSION)
	w.i(tick)
	w.i(bell)
	w.i(bell_offset)
	w.i(floor)
	w.b(tether)
	w.i(rift_cooldown)
	for ns in next_seeds:
		for k in 4:
			w.i(ns.decode_s64(8 * k))
	w.i(ring_ticks)
	w.i(ignored_stamps)
	w.i(keyed)
	w.i(int(stele.get("tick", -1)))
	for r in lord_runs:
		w.i(int(r["riseTick"]))
		w.i(int(r["killTick"]))
	for entry: Array in _lords_due:
		w.i(int(entry[0]))
		w.i(int(entry[1]))
	for stream_id in range(1, _rng.size()):
		w.i(_rng[stream_id].state)
		w.i(_rng[stream_id].inc)
	for r in _crit:
		w.i(r.state)
		w.i(r.inc)
	w.i(_next_id)
	w.i(outcome)
	w.b(over)
	w.i(clear_tick)
	w.i(spoils_end)
	w.i(deaths)
	var trail_keys := trails.keys()
	trail_keys.sort()
	w.i(trail_keys.size())
	for key: int in trail_keys:
		w.i(key)
		w.i(int(trails[key]))
	for r in roams:
		w.i(int(r["at"]))
		w.i(int(r["pause"]))
		w.i(int(r["dead_at"]))
		w.i((r["rng"] as Rng).state)
		w.i((r["members"] as Array).size())
		for m: Monster in r["members"]:
			w.i(m.id)
	w.i(traps.size())
	for t in traps:
		t.write_state(w)
	w.i(zones.size())
	for z in zones:
		w.i(int(z["id"]))
		w.i(int(z["x"]))
		w.i(int(z["y"]))
		w.i(int(z["radius"]))
		w.i(int(z["until"]))
		w.i(Status.index(String(z["status"])))
		w.i(int(z["slot"]))
	for p in room_packs:
		w.i(int(p["next"]))
		w.i((p["members"] as Array).size())
		for m: Monster in p["members"]:
			w.i(m.id)
	for door in doors:
		w.b(bool(door["open"]))
	w.i(first_in)
	w.i(seal_tick)
	w.i(first_fire)
	if not crack.is_empty():
		w.i(int(crack["side"]))
		w.b(bool(crack["mimic"]))
		w.b(bool(crack["seen"]))
		w.i(int(crack["damage"]))
	for p in pillars:
		w.b(bool(p["standing"]))
	w.i(marks.size())
	for mk in marks:
		w.i(int(mk["x"]))
		w.i(int(mk["y"]))
		w.i(int(mk["land"]))
		w.i(int(mk["by"]))
	w.i(shard_rest)
	w.i(summons.size())
	for z in summons:
		for key: String in ["id", "owner", "x", "y", "hp", "until", "next"]:
			w.i(int(z[key]))
	w.i(flares.size())
	for f in flares:
		w.i(int(f["id"]))
		w.i(int(f["x"]))
		w.i(int(f["y"]))
		w.i(int(f["lands"]))
		w.i(int(f["until"]))
	w.b(mouth_open)
	w.i(channel_ticks)
	w.i(rift_now)
	w.i(rift_runs.size())
	for r in rift_runs:
		w.i(int(r["number"]))
		w.i(int(r["enterTick"]))
		w.i(int(r["clearTick"]))
		w.i(int(r["pulse"]))
		var rolls: Variant = r["rolls"]
		w.i(-1 if rolls == null else (1 if bool(rolls["essence"]) else 0) + (2 if bool(rolls["relic"]) else 0) + (4 if bool(rolls["riftkey"]) else 0))
	if not _saved.is_empty():
		# The floor kept aside while the party is inside: it still decides what comes after.
		for m: Monster in _saved["monsters"]:
			m.write_state(w)
		for t: Trap in _saved["traps"]:
			t.write_state(w)
		for r in _saved["roams"]:
			w.i(int(r["at"]))
			w.i(int(r["dead_at"]))
		for p in _saved["room_packs"]:
			w.i(int(p["next"]))
	for d in delvers:
		d.write_state(w)
	# every other entity in id order: each list is in id order, so merge them
	var lists: Array = [monsters, projectiles, orbs, snares, braziers, items, shards, chests, remains]
	var at: Array[int] = []
	at.resize(lists.size())
	at.fill(0)
	while true:
		var pick := -1
		for k in lists.size():
			var list: Array = lists[k]
			if at[k] < list.size() and (pick < 0 or list[at[k]].id < (lists[pick] as Array)[at[pick]].id):
				pick = k
		if pick < 0:
			break
		(lists[pick] as Array)[at[pick]].write_state(w)
		at[pick] += 1
	return w.sha256()


## The orbs `slot` can see: those on the ground that are open to anyone or owned by that slot.
func orbs_for(slot: int) -> Array[Orb]:
	var out: Array[Orb] = []
	for o in orbs:
		if o.open_to(slot) and o.place == rift_now:
			out.append(o)
	return out


# ------------------------------------------------------------------ delvers

func _step_delver(d: Delver, move: int, aim: int, low: int, high: int) -> void:
	if not d.alive():
		return
	if d.raw_left > 0 and bell_descent():
		_serve_raw(d)
	_step_hunger(d)
	_step_mending(d)
	if not d.alive():
		return
	if d.using != "" or d.rummage_ticks > 0:
		if _step_use(d, move):
			move = 0                 # a draught's stagger: no action, no roll, no walking
			low = 0
			high = high & SimInput.SKILL_PAGE
	var pressed_high := high & ~d.prev_high
	if (pressed_high & (SimInput.ITEM_1 | SimInput.ITEM_2)) != 0 and d.using == "" and d.rummage_ticks == 0:
		var b := 1 if (pressed_high & SimInput.ITEM_1) != 0 else 2
		if (high & SimInput.SKILL_PAGE) != 0:
			d.rummage_button = b
			d.rummage_ticks = Delver.RUMMAGE_TICKS
		else:
			_start_use(d, b, move, aim)
	if d.gear_ticks > 0:
		_step_gear(d, move)
	elif (low & SimInput.INTERACT) != 0 and (d.prev_low & SimInput.INTERACT) == 0 and (high & SimInput.SKILL_PAGE) != 0:
		_start_gear(d)
	_step_chest(d, move, low)
	_step_take(d, move, low)
	_step_key(d, move, low)
	_step_stele(d, move, low)
	_step_font(d, move, low)
	_step_torch(d, move, low)
	d.mend_target = _heal_target(d, d.active, aim) if String(d.active.get("kind", "")) == "heal" else -1
	# The idle rule (Anti-bot and Anti-collusion): 900 neutral records in a row. Ticks inside a
	# spoils window never count, and the run starts again after it (C11, amended 2026-11-29).
	d.neutral_ticks = d.neutral_ticks + 1 if move == 0 and low == 0 and high == 0 and spoils_end == 0 else 0
	if d.neutral_ticks >= Delver.IDLE_AFTER and not d.idle:
		d.idle = true
		emit({"type": "idle", "slot": d.slot})
	var pressed_low := low & ~d.prev_low
	d.prev_low = low
	d.prev_high = high
	if d.active_cd > 0:
		d.active_cd -= 1
	if d.lines_due:
		d.lines_due = false
		d.recompute()
		d.rebind()
	for k in d.bar_cd.size():
		if d.bar_cd[k] > 0:
			d.bar_cd[k] -= 1
	_step_relics(d)
	_step_wear(d)
	_record_gear(d)
	if d.leech_ticks > 0:
		d.leech_ticks -= 1
	if d.fangs_ticks > 0:
		d.fangs_ticks -= 1
	if d.rooted_ticks > 0:
		d.rooted_ticks -= 1
	if d.frenzy_ticks > 0:
		d.frenzy_ticks -= 1
	if d.thirst_until > 0 and tick == d.thirst_next and tick <= d.thirst_until:
		# Red Thirst: 1 HP a pulse, +1 per full 20% of maximum missing, 5 at most, in combat too.
		var rt := _active_of(d, "thirst_regen")
		var missing := (d.max_hp - d.hp) * 100 / maxi(1, d.max_hp)
		var pulse := mini(int(rt.get("most", 5)), int(rt.get("hp", 1)) + missing / maxi(1, int(rt.get("step_pct", 20))))
		if d.alive():
			heal(d, pulse, d, String(rt.get("id", "")))
		d.thirst_next = tick + int(rt.get("every", 30))
	if d.knit_ticks > 0:
		d.knit_ticks -= 1
		var kn := _active_of(d, "knit")
		var who := delvers[d.knit_target]
		if d.knit_ticks % int(kn.get("every", 30)) == 0 and who.alive() and tick >= who.regen_stop:
			who.hp = mini(who.max_hp, who.hp + int(kn.get("hp", 8)))
	if d.stash_ticks > 0:
		d.stash_ticks -= 1
		if d.stash_ticks == 0:
			_swap_stash(d)
	if tick > 0 and tick % Delver.SOUL_REGEN_EVERY == 0 and not d.st.stops("soul_regen"):
		d.soul100 = mini(d.max_soul * 100, d.soul100 + d.max_soul * (100 + maxi(0, d.stat("SRG"))) / 100)
	if d.unseen_ticks > 0:
		d.unseen_ticks -= 1
	d.still_ticks = d.still_ticks + 1 if move == 0 else 0
	var held_fast := d.st.stops("input")   # sampled before the count: a 60-tick stun holds 60 ticks
	_tick_statuses(d)
	if not d.alive():
		return
	if held_fast:
		# Stunned or pinned: no input is accepted.
		move = 0
		low = 0
		high = 0
		aim = d.aim
	if d.hitstun_ticks > 0:
		d.hitstun_ticks -= 1
		if d.hitstun_ticks == 0:
			d.steady_ticks = Delver.STEADY_TICKS
		move = 0
		low = 0
		high = 0
		aim = d.aim
	elif d.steady_ticks > 0:
		d.steady_ticks -= 1
	if d.guard_linger > 0 and not d.guarding:
		d.guard_linger -= 1
	# A tick is idle for stamina when nothing was spent, Guard is down and nobody is sprinting.
	d.idle_ticks = 0 if d.guarding or d.sprinting else d.idle_ticks + 1
	d.sprinting = false
	var past := d.idle_ticks - Delver.STAMINA_IDLE_TICKS
	if past > 0 and past % Delver.STAMINA_PULSE_EVERY == 0:
		var pulse := Delver.STAMINA_PULSE * (100 + maxi(0, d.stat("END"))) / 100 * hunger_pct(d) / 100 * drum_pct(d) / 100
		d.stamina100 = mini(d.max_stamina * 100, d.stamina100 + pulse)
	_update_winded(d)
	var was_raised := d.guarding
	d.guarding = false
	match d.state:
		Delver.ST_IDLE:
			d.aim = aim
			var holding := int(d.weapon.get("guard", 0)) == 1 and (low & SimInput.HEAVY_GUARD) != 0 and not d.winded \
					and not d.st.stops("raise_guard") and d.frenzy_ticks == 0
			if holding and d.guard_lower == 0:
				# Heavy attack from Guard: attack pressed while the shield is up is the heavy, and
				# lowers the shield for its whole length (Damage and Armour, decision).
				if was_raised and (pressed_low & SimInput.ATTACK) != 0 and _start_attack(d, true):
					d.guard_held = 0
					emit({"type": "guard_down", "slot": d.slot})
					return
				d.guard_held += 1
				d.guarding = d.guard_held >= Delver.GUARD_RAISE_TICKS
				if d.guarding:
					d.guard_linger = Delver.GUARD_LINGER_TICKS
					if not was_raised:
						emit({"type": "guard_up", "slot": d.slot})
				_walk(d, move, Delver.GUARD_SPEED_PCT)
				return
			if was_raised:
				d.guard_lower = Delver.GUARD_LOWER_TICKS
				emit({"type": "guard_down", "slot": d.slot})
			d.guard_held = 0
			if d.guard_lower > 0:
				d.guard_lower -= 1
				_walk(d, move, 100)
			elif ((pressed_low & SimInput.DODGE) != 0 or d.roll_buffer >= tick) and _can_roll(d):
				_start_roll(d, move, aim)    # a press now, or one buffered during the swing
			elif (pressed_low & Delver.ACTIVE_KEY) != 0 and not d.st.stops("skill") and _use_active(d, move, aim):
				pass
			elif _bar_pressed(d, pressed_low, high) >= 0 and not d.st.stops("skill") \
					and _use_essence_active(d, _bar_pressed(d, pressed_low, high), aim):
				pass
			elif int(d.weapon.get("guard", 0)) != 1 and (pressed_low & SimInput.HEAVY_GUARD) != 0 and _start_attack(d, true):
				pass
			elif (low & SimInput.ATTACK) != 0 and _start_attack(d, false):
				pass
			elif (low & SimInput.DODGE) != 0 and move != 0 and not d.winded and not d.st.stops("move") and d.stamina100 > 0:
				# Sprint: the roll button held while moving; 96 px a second for 1 stamina a 2 ticks.
				d.sprinting = true
				d.stamina100 = maxi(0, d.stamina100 - Delver.SPRINT_COST_PER_TICK)
				d.idle_ticks = 0
				_walk(d, move, 100, Delver.SPRINT_PX_S * (200 + clampi(d.stat("AGI"), 0, Delver.AGI_CAP)) / 200)
				_update_winded(d)
			else:
				_walk(d, move, 100)
		Delver.ST_WINDUP:
			# A roll cancels an attack's wind-up (Controls and Feel, Cancels).
			if (pressed_low & SimInput.DODGE) != 0 and _can_roll(d):
				d.heavy = false
				_start_roll(d, move, aim)
				return
			d.state_ticks += 1
			if d.state_ticks >= d.attack_windup():
				_delver_strike(d)
				d.state = Delver.ST_ACTIVE
				d.state_ticks = 1
				if d.state_ticks >= d.attack_active():
					d.state = Delver.ST_RECOVER
					d.state_ticks = 0
		Delver.ST_ACTIVE:
			if (pressed_low & SimInput.DODGE) != 0:
				d.roll_buffer = tick + Delver.BUFFER_TICKS   # kept, never cancels the strike
			d.state_ticks += 1
			if d.state_ticks >= d.attack_active():
				d.state = Delver.ST_RECOVER
				d.state_ticks = 0
		Delver.ST_RECOVER:
			if (pressed_low & SimInput.DODGE) != 0:
				d.roll_buffer = tick + Delver.BUFFER_TICKS   # fires on the first free tick
			d.state_ticks += 1
			if d.state_ticks >= d.attack_recovery() + int(cold_stage(d).get("recovery", 0)):
				d.state = Delver.ST_IDLE
				d.state_ticks = 0
				d.heavy = false
		Delver.ST_DODGE:
			d.state_ticks += 1
			var px := d.roll_px(d.state_ticks, d.roll_ticks)
			if not layout.get("bogs", []).is_empty() and on_bog(d.x, d.y):
				px = px * int((Content.floor_by_number(floor).get("bog", {}) as Dictionary).get("roll_pct", 50)) / 100
			_shift(d, Fx.mul(Geo.cos_u(d.dodge_dir), px << 16), Fx.mul(Geo.sin_u(d.dodge_dir), px << 16))
			if d.state_ticks >= d.roll_ticks:
				d.state = Delver.ST_IDLE
				d.state_ticks = 0
		Delver.ST_LUNGE:
			d.state_ticks += 1
			_dash_tick(d, false)
		Delver.ST_CHARGE:
			d.state_ticks += 1
			_dash_tick(d, true)
		Delver.ST_SIDESTEP:
			d.state_ticks += 1
			var n := int(d.dash_def.get("ticks", 12))
			_dash(d, d.move_dir, int(d.dash_def.get("distance", 40)), d.state_ticks, n)
			if d.state_ticks >= n:
				d.state = Delver.ST_IDLE
				d.state_ticks = 0


## True when a roll may start now: not exhausted, not stopped by a status or a brace, past the gap
## after the last roll, and with the stamina for it.
func _can_roll(d: Delver) -> bool:
	return not d.winded and not d.st.stops("roll") and d.brace_ticks == 0 and tick >= d.roll_ready \
			and d.stamina100 >= dodge_cost(d) * 100


## Starts a roll toward the movement, or the aim when standing.
func _start_roll(d: Delver, move: int, aim: int) -> void:
	_spend(d, dodge_cost(d))
	d.roll_buffer = -1
	d.rooted_ticks = 0               # a roll lifts the feet: Rooted Stance ends
	d.state = Delver.ST_DODGE
	d.state_ticks = 0
	d.roll_ticks = d.roll_length()
	d.roll_ready = tick + Delver.DODGE_IMMUNE_UNTIL + Delver.ROLL_GAP + 1
	d.dodge_dir = SimInput.move_units(move) if move != 0 else aim
	emit({"type": "dodge", "slot": d.slot})


## Starts a light or heavy attack. A heavy costs 15 stamina and needs a delver who is not
## exhausted; false when it cannot start.
func _start_attack(d: Delver, heavy: bool) -> bool:
	if d.st.stops("attack"):
		return false
	if heavy and (d.winded or d.stamina100 < Delver.HEAVY_COST * 100):
		return false
	if heavy:
		_spend(d, Delver.HEAVY_COST)
	d.heavy = heavy
	d.state = Delver.ST_WINDUP
	d.state_ticks = 0
	_end_unseen(d, true)
	emit({"type": "attack_start", "slot": d.slot, "heavy": heavy})
	return true


## The hunger percentage H of stamina regeneration: 100 until hunger exists (Light and Hunger),
## and always 100 in a sealed rift.
func hunger_pct(d: Delver) -> int:
	var pct: int = [100, 75, 50][d.hunger]   # 20, 15 and 10 a second (Light and Hunger)
	return pct


## Exhausted under 10% of max stamina, and stays so until back to 25% (Stamina and Soul Power).
func _update_winded(d: Delver) -> void:
	if d.load_state() == Delver.OVERLOADED:
		d.winded = true            # Overloaded: exhausted (Equipment Tiers)
		return
	var full := d.max_stamina * 100
	if d.winded and d.stamina100 * 100 >= full * Delver.WINDED_UNTIL_PCT:
		d.winded = false
	elif not d.winded and d.stamina100 * 100 < full * Delver.WINDED_BELOW_PCT:
		d.winded = true


func _spend(d: Delver, stamina: int) -> void:
	d.stamina100 = maxi(0, d.stamina100 - stamina * 100)
	d.idle_ticks = 0
	_update_winded(d)


## Walks in the move direction at pct% of speed, after slows; half speed again while
## exhausted; not at all while rooted.
func _walk(d: Delver, move: int, pct: int, speed_px_s: int = -1) -> void:
	if move != 0 and d.cloaked:
		_end_unseen(d)
	if move == 0 or d.st.stops("move"):
		return
	var base := (d.speed if speed_px_s < 0 else speed_px_s) * pct / 100
	if d.blooded_until > tick and speed_px_s < 0:
		for bl in d.passives_of("blooded"):
			var fast := mini(d.speed * (100 + int(bl.get("speed_pct", 5))) / 100, Delver.BASE_SPEED * Delver.SPEED_CAP_PCT / 100)
			base = maxi(base, fast * pct / 100)        # Blooded: +5% after a kill, inside the +30% cap
	# Rimehollow rule 5: hypothermia's slow and other slows do not add; the larger applies.
	var ground := SLIME_SLOW_PCT if int(trails.get(grid.key(Grid.tile_of(d.x), Grid.tile_of(d.y)), 0)) > tick else 0
	if not layout.get("bogs", []).is_empty() and on_bog(d.x, d.y):
		ground += int((Content.floor_by_number(floor).get("bog", {}) as Dictionary).get("slow", 30))
	for t in d.passives_of("terrain"):
		ground = ground * int(t.get("slow_pct", 50)) / 100    # Marshfoot: terrain slows halved
	var speed := mini(d.slowed(base, ground), base * int(cold_stage(d).get("speed", 100)) / 100)
	if d.load_state() == Delver.LADEN:
		speed = speed * Delver.LADEN_SPEED_PCT / 100
	if d.winded:
		speed /= 2
	if d.brace_ticks > 0:
		speed = speed * int((d.relic_def("brace").get("drawback", {}) as Dictionary).get("speed_pct", 100)) / 100   # №8142
	_move(d, SimInput.move_units(move), speed)


func _move(d: Delver, units: int, speed_px_s: int) -> void:
	var step := (speed_px_s << 16) / Fx.TICKS
	_shift(d, Fx.mul(Geo.cos_u(units), step), Fx.mul(Geo.sin_u(units), step))


## Tick k of n of a dash covering exactly total_px pixels.
func _dash(d: Delver, units: int, total_px: int, k: int, n: int) -> void:
	var step := (total_px << 16) * k / n - (total_px << 16) * (k - 1) / n
	_shift(d, Fx.mul(Geo.cos_u(units), step), Fx.mul(Geo.sin_u(units), step))


## Moves a delver by (dx, dy) inside the arena, sliding along walls: the whole step if its body
## fits, else the step along x alone, else along y alone.
func _shift(d: Delver, dx: int, dy: int) -> void:
	var r := Delver.RADIUS << 16
	var nx := clampi(d.x + dx, r, (arena_w << 16) - r)
	var ny := clampi(d.y + dy, r, (arena_h << 16) - r)
	if body_fits(nx, ny, Delver.RADIUS):
		d.x = nx
		d.y = ny
	elif body_fits(nx, d.y, Delver.RADIUS):
		d.x = nx
	elif body_fits(d.x, ny, Delver.RADIUS):
		d.y = ny


## True when a body of `radius` px centred at a 16.16 point touches no wall tile.
func body_fits(fx: int, fy: int, radius: int) -> bool:
	var r := radius << 16
	return grid.open_at(fx - r, fy) and grid.open_at(fx + r, fy) and grid.open_at(fx, fy - r) and grid.open_at(fx, fy + r)


## The class active on R (classes.json, canon section 5). It needs its full cost, a finished
## cooldown and a delver who is not exhausted; the cost is paid and the cooldown starts at once.
## False when it cannot be used, so the press does nothing.
func _use_active(d: Delver, move: int, aim: int) -> bool:
	if d.active_cd > 0 or d.winded:
		return false
	var cost := int(d.active.get("cost", 0))
	var soul := String(d.active.get("resource", "stamina")) == "soul"
	if (soul and d.soul100 < cost * 100) or (not soul and d.stamina100 < cost * 100):
		return false
	if not _cast(d, d.active, move, aim):
		return false
	if soul:
		d.soul100 -= cost * 100
	else:
		_spend(d, cost)
	d.active_cd = int(d.active.get("cooldown", 0))
	emit({"type": "active", "slot": d.slot, "id": d.active_id(), "aim": d.aim})
	return true


## An active by its kind (classes.json, essences.json). False when it cannot be used now, which
## leaves its cost unpaid and its cooldown unstarted. Every kind but stealth and an evasive dash
## ends being unseen.
##   cone_strike: weapon damage in a cone; "interrupts": the role whose telegraph it cancels
##   dash: an evasive dash (no damage: immune ticks, along the move) or a striking one
##         (damage_pct, along the aim; "stop": "first" ends at the first enemy, "through" hits each)
##   shot: one arrow for damage_pct with "riders" by the target's role (normal or other)
##   trap: a snare at the caster's feet, one out at a time
##   stealth: unseen for "ticks", threat cleared
##   burst: damage_pct in a radius, as an element, with a status
##   howl: a status in a radius on non-bosses (half on variants and the Named); bosses interrupted
func _cast(d: Delver, a: Dictionary, move: int, aim: int) -> bool:
	var kind := String(a.get("kind", ""))
	var striking_dash := kind == "dash" and a.has("damage_pct")
	if striking_dash and d.st.stops("move"):
		return false
	if kind != "stealth" and (kind != "dash" or striking_dash):
		_end_unseen(d)
	match kind:
		"cone_strike":
			_cone_strike(d, a)
		"dash":
			if d.st.stops("move"):
				return false
			d.state_ticks = 0
			d.dash_def = a
			if striking_dash:
				d.state = Delver.ST_LUNGE if String(a.get("stop", "first")) == "first" else Delver.ST_CHARGE
				d.dash_dir = aim
				d.dash_from_x = d.x
				d.dash_from_y = d.y
				d.dash_hits.clear()
			else:
				d.state = Delver.ST_SIDESTEP
				d.move_dir = SimInput.move_units(move) if move != 0 and String(a.get("heading", "aim")) == "move" else aim
		"bolt":
			# Spark (Classes): a bolt of damage_pct of the weapon base as the attuned element.
			var b := Projectile.loose(_next_id, d, aim, int(a.get("damage_pct", 100)), false)
			b.range_px = int(a.get("range", 120))
			b.element = d.attuned
			projectiles.append(b)
			_next_id += 1
		"shot":
			var p := Projectile.loose(_next_id, d, d.aim, int(a.get("damage_pct", 100)), true)
			p.riders = a.get("riders", {})
			projectiles.append(p)
			_next_id += 1
		"trap":
			for s in snares:
				if s.owner_slot == d.slot:
					s.alive = false     # one trap out at a time: a new one replaces the old
			var s := Snare.trap(_next_id, d, a)
			s.laid_at = tick
			_next_id += 1
			snares.append(s)
			d.snare_id = s.id
		"stealth":
			if not _stealth(d, a):
				return false
		"hold":
			# Pin (Cairn Golem Essence): the nearest enemy along the aim within 96 px takes its status.
			var best: Monster = null
			var best_d2 := 0
			for m in monsters:
				if m.alive() and Geo.in_arc(d.x, d.y, aim, m.x, m.y, int(a.get("range", 96)), int(a.get("arc", 21))):
					var d2 := Geo.dist2_px(d.x, d.y, m.x, m.y)
					if best == null or d2 < best_d2:
						best = m
						best_d2 = d2
			if best == null:
				return false
			_monster_status(best, String(a.get("status", "")), int(a.get("ticks", 150)), d.slot)
		"ward":
			# Warding Chant (Orc Shaman Essence): the ally nearest the aim within 128 px, else oneself.
			var target := d
			var r := int(a.get("range", 128))
			for o in delvers:
				if o != d and o.alive() and Geo.in_arc(d.x, d.y, aim, o.x, o.y, r, 32):
					target = o
					break
			_afflict(target, String(a.get("status", "warded")), int(a.get("ticks", 150)), "")
		"sense":
			d.heat_until = tick + int(a.get("ticks", 180))
		"summon":
			_raise(d, a)
		"ground_zone":
			zones.append({"id": _next_id, "x": d.x >> 16, "y": d.y >> 16, "radius": int(a.get("radius", 32)),
					"until": tick + int(a.get("ticks", 150)), "status": String(a.get("status", "")), "slot": d.slot})
			emit({"type": "zone", "id": _next_id, "slot": d.slot, "x": d.x >> 16, "y": d.y >> 16,
					"radius": int(a.get("radius", 32)), "ticks": int(a.get("ticks", 150)), "skill": String(a.get("id", ""))})
			_next_id += 1
		"burst":
			var r := int(a.get("radius", 40))
			for m in monsters:
				if m.alive() and Geo.dist2_px(d.x, d.y, m.x, m.y) <= r * r:
					_hit_monster(d, m, int(a.get("damage_pct", 100)), true, true, String(a.get("element", "")), false)
					if m.alive() and a.has("status"):
						_monster_status(m, String(a["status"]), int(a.get("ticks", 0)), d.slot)
		"howl":
			var r := int(a.get("radius", 48))
			for m in monsters:
				if not m.alive() or Geo.dist2_px(d.x, d.y, m.x, m.y) > r * r:
					continue
				if m.boss():
					if String(m.def.get("behaviour", "")) == "warden":
						Warden.interrupt(self, m)
					elif m.state == Monster.ST_INTENT or m.state == Monster.ST_WINDUP:
						free_slot_of(m)
						m.state = Monster.ST_ENGAGE
						m.state_ticks = 0
						emit({"type": "interrupt", "monster": m.id, "by": d.slot})
				else:
					_monster_status(m, String(a.get("status", "stun")), int(a.get("ticks", 60)), d.slot)
		"stash":
			d.stash_ticks = int(a.get("channel", 30))
			d.stash_def = a
		"rewind_gear":
			if d.gear_log.is_empty():
				return false
			var rec: Dictionary = d.gear_log[0]
			for k: int in rec["wears"]:
				d.wears[k] = int(rec["wears"][k])
			d.relic_cd = (rec["relic_cd"] as Array[int]).duplicate()
			var hp := d.hp
			d.recompute()
			d.hp = mini(hp, d.max_hp)
		"burst_self":
			# Flesh Burst: 10% of max HP spent (never at or below it), 150% weapon damage as blunt to
			# every enemy within 48 px, threat twice the damage.
			var cost := d.max_hp * int(a.get("hp_pct", 10)) / 100
			if d.hp <= cost:
				return false
			d.hp -= cost
			var r := int(a.get("radius", 48))
			for m in monsters:
				if m.alive() and Geo.dist2_px(d.x, d.y, m.x, m.y) <= r * r:
					var dealt := _hit_monster(d, m, int(a.get("damage_pct", 150)), true, true, "", false, false, Combat.TYPE_BLUNT)
					if m.alive():
						m.threat[d.slot] += dealt * (int(a.get("threat_mult", 2)) - 1)
		"leech":
			d.leech_ticks = int(a.get("ticks", 240))
			d.leech_left = int(a.get("cap", 20))
		"lance":
			var lance := {"shape": "line", "length": int(a.get("length", 80)), "width": int(a.get("width", 12))}
			for m in monsters:
				if m.alive() and _in_line(d, aim, lance, m.x, m.y):
					_hit_monster(d, m, int(a.get("damage_pct", 160)), true, true, "", true, false, Combat.TYPE_PIERCING)
		"ward_next":
			d.ward_until = tick + int(a.get("ticks", 150))
		"chill_hits":
			d.fangs_ticks = int(a.get("ticks", 180))
		"pierce_shot":
			if int(d.weapon.get("speed", 0)) == 0:
				return false             # it needs a ranged weapon
			d.pierce_until = tick + int(a.get("within", 90))
		"scree":
			# Scree Burst: a 32 px burst at the aim point within 96 px, 100% as earth, and rubble that
			# slows enemies by 30% for 90 ticks.
			var reach := int(a.get("reach", 96))
			var px := (d.x >> 16) + (Fx.mul(Geo.cos_u(aim), reach << 16) >> 16)
			var py := (d.y >> 16) + (Fx.mul(Geo.sin_u(aim), reach << 16) >> 16)
			var r := int(a.get("radius", 32))
			for m in monsters:
				if m.alive() and Geo.dist2_px(px << 16, py << 16, m.x, m.y) <= r * r:
					_hit_monster(d, m, int(a.get("damage_pct", 100)), true, true, String(a.get("element", "earth")), false)
			zones.append({"id": _next_id, "x": px, "y": py, "radius": r, "until": tick + int(a.get("ticks", 90)), "status": String(a.get("status", "mired")), "slot": d.slot})
			emit({"type": "zone", "id": _next_id, "slot": d.slot, "x": px, "y": py, "radius": r, "ticks": int(a.get("ticks", 90)), "skill": String(a.get("id", ""))})
			_next_id += 1
		"life_mark":
			# Blood Mark: the enemy nearest the aim within range, for 300 ticks; the holder heals 10% of
			# the damage dealt to it, 6 a hit at most.
			var mark := _aimed_monster(d, aim, int(a.get("range", 160)))
			if mark == null:
				return false
			d.blood_mark = mark.id
			d.blood_until = tick + int(a.get("ticks", 300))
			emit({"type": "status", "target": mark.id, "status": String(a.get("id", "")), "ticks": int(a.get("ticks", 300))})
		"thirst_regen":
			d.thirst_until = tick + int(a.get("ticks", 300))
			d.thirst_next = tick + int(a.get("every", 30))
		"skill_theft":
			# Borrowed Blood: only on a Blood-Marked variant or Named that carries a borrowed skill; the
			# catalogue has none yet, so the cast is refused (no soul spent) until one does.
			var held: Monster = null
			for m in monsters:
				if m.alive() and m.id == d.blood_mark and d.blood_until > tick:
					held = m
			if held == null or not (held.role == "variant" or held.role == "named") or (held.def.get("borrowed", {}) as Dictionary).is_empty():
				return false
			return false                 # the theft itself lands with the first variant that has a borrowed skill
		"mark_weak":
			var best: Monster = null
			var best_diff := 0
			var rr := int(a.get("range", 160))
			for m in monsters:
				if not m.alive() or Geo.dist2_px(d.x, d.y, m.x, m.y) > rr * rr:
					continue
				if int(m.def.get("stonecloak", 0)) == 1 and not is_lit(m.x, m.y):
					continue                 # Stonecloak: unseen outside every light, not a target
				var diff := Geo.angle_diff(aim, Geo.heading(d.x, d.y, m.x, m.y))
				if best == null or diff < best_diff:
					best = m
					best_diff = diff
			if best == null:
				return false
			best.weak_until = tick + int(a.get("ticks", 150))
			emit({"type": "status", "target": best.id, "status": String(a.get("id", "")), "ticks": int(a.get("ticks", 150))})
		"rooted":
			d.rooted_ticks = int(a.get("ticks", 240))
		"rage_buff":
			d.frenzy_ticks = int(a.get("ticks", 300))
			d.guarding = false
		"knit":
			# Knit Flesh: the holder or one ally within 64 px nearest the aim.
			var who := _heal_target(d, a, aim)
			d.knit_target = who if who >= 0 else d.slot
			d.knit_ticks = int(a.get("ticks", 240))
		"heal":
			var who := _heal_target(d, a, aim)
			if who < 0:
				return false
			heal(delvers[who], int(a.get("heal", 0)), d, String(a.get("id", "")))
		_:
			return false              # a kind not built yet (the Caster's bolt: T-054)
	return true


## The ally a heal lands on: a living party member other than the healer within the active's
## range, the one nearest the aim (ties: lowest slot); -1 when there is none.
func _heal_target(d: Delver, a: Dictionary, aim: int) -> int:
	var r := int(a.get("range", 64))
	var best := -1
	var best_diff := 0
	for o in delvers:
		if o == d or not o.alive() or Geo.dist2_px(d.x, d.y, o.x, o.y) > r * r:
			continue
		var diff := Geo.angle_diff(aim, Geo.heading(d.x, d.y, o.x, o.y))
		if best < 0 or diff < best_diff:
			best = o.slot
			best_diff = diff
	return best


## Healing (Non-essence Powers, Threat rule 3): the amount, raised by the healer's
## healing_given passives (Lampbearer +20%), then by the receiver's RST (+1% a point, at most
## +50%), up to the receiver's maximum. Healing another delver adds healed / 2 / engaged threat
## for the healer on every engaged monster (one whose table holds anyone), in that order.
func heal(target: Delver, amount: int, healer: Delver, skill: String = "") -> int:
	if not target.alive():
		return 0
	for p in healer.passives_of("healing_given"):
		amount = amount * int(p.get("heal_pct", 100)) / 100
	amount = amount * (100 + clampi(target.stat("RST"), 0, Delver.RST_CAP)) / 100
	amount = amount * target.st.healing_pct() / 100     # heavy poison: healing received -50%
	var healed := mini(amount, target.max_hp - target.hp)
	target.hp += healed
	if healer != target:
		healer.healed_given += healed
	emit({"type": "heal", "slot": target.slot, "by": healer.slot, "amount": healed, "skill": skill})
	if healer != target and healed > 0:
		var engaged: Array[Monster] = []
		for m in monsters:
			if m.alive() and m.table != 0:
				engaged.append(m)
		for m in engaged:
			m.threat[healer.slot] += healed / 2 / engaged.size()
	return healed


## A status on a monster from a delver, with its event (Status Effects). A stun that takes
## hold staggers the monster for its length.
func _monster_status(m: Monster, status: String, ticks: int, slot: int) -> void:
	var got := m.afflict(status, ticks, slot)
	var n := int(got[1])
	if n <= 0:
		return
	if String(got[0]) == "stun":
		free_slot_of(m)
		m.state = Monster.ST_STAGGER
		m.state_ticks = 0
		m.stagger_len = n
	emit({"type": "status", "target": m.id, "status": String(got[0]), "ticks": n})


## A cone strike (Shield Bash): every monster in the cone takes damage_pct of the weapon; a
## monster of the role it "interrupts" has its telegraph cancelled (a 10-tick stagger).
func _cone_strike(d: Delver, a: Dictionary) -> void:
	var range_px := int(a.get("range", 24))
	var arc := int(a.get("arc", 32))
	for m in monsters:
		if not m.alive() or not Geo.in_arc(d.x, d.y, d.aim, m.x, m.y, range_px, arc):
			continue
		var telegraphing := m.state == Monster.ST_INTENT or m.state == Monster.ST_WINDUP
		_hit_monster(d, m, int(a.get("damage_pct", 100)), false, false)
		if m.alive() and m.role == String(a.get("interrupts", "")) and telegraphing and Ai.stagger(self, m, true):
			emit({"type": "interrupt", "monster": m.id, "by": d.slot})


## The first active tick of a light attack: a melee weapon hits every monster in its arc, a
## bow looses an arrow.
func _delver_strike(d: Delver) -> void:
	emit({"type": "attack_strike", "slot": d.slot, "heavy": d.heavy, "aim": d.aim})
	var pct := 200 if d.heavy else 100       # a heavy attack doubles the weapon base
	if int(d.weapon.get("speed", 0)) > 0:
		var p := Projectile.loose(_next_id, d, d.aim, pct, false)
		p.heavy = d.heavy
		if d.pierce_until > tick:
			# Skewer Shot: 160 px through up to 3 enemies at 120% weapon damage each.
			var sk := _active_of(d, "pierce_shot")
			d.pierce_until = 0
			p.pierce = int(sk.get("through", 3)) - 1
			p.range_px = int(sk.get("range", 160))
			p.skill_pct = p.skill_pct * int(sk.get("damage_pct", 120)) / 100
		p.opener = d.opener
		d.opener = false
		projectiles.append(p)
		_next_id += 1
		return
	var range_px := d.attack_range()
	var arc: int = int(d.weapon.get("arc", 32))
	var line := d.heavy and String(d.weapon.get("heavy_shape", "")) == "line"
	for m in monsters:
		if not m.alive():
			continue
		var hit := false
		if line:
			hit = Ai.in_shape(_line_probe(d), {"shape": "line", "length": range_px, "width": int(d.weapon.get("heavy_width", 12))}, m.x, m.y)
		else:
			hit = Geo.in_arc(d.x, d.y, d.aim, m.x, m.y, range_px, arc)
		if hit:
			_hit_monster(d, m, pct, d.heavy, true, "", true, d.opener)
	_strike_crack(d, pct, range_px, arc, line)
	d.opener = false


## A stand-in for a line test from a delver: Ai.in_shape reads a monster's lock and aim.
func _line_probe(d: Delver) -> Monster:
	var m := Monster.new()
	m.lock_x = d.x
	m.lock_y = d.y
	m.aim = d.aim
	return m


## The living monster nearest the delver's aim within range px (Stonecloak's unseen excepted), or null.
func _aimed_monster(d: Delver, aim: int, range_px: int) -> Monster:
	var best: Monster = null
	var best_diff := 0
	for m in monsters:
		if not m.alive() or Geo.dist2_px(d.x, d.y, m.x, m.y) > range_px * range_px:
			continue
		if int(m.def.get("stonecloak", 0)) == 1 and not is_lit(m.x, m.y):
			continue
		var diff := Geo.angle_diff(aim, Geo.heading(d.x, d.y, m.x, m.y))
		if best == null or diff < best_diff:
			best = m
			best_diff = diff
	return best


## A delver's hit on a monster, by the steps of Damage and Armour: base x skill%, the stat step,
## the class passive (Rear Arc or Steady Aim), then armour. Threat gains the damage removed.
## `skill` marks a skill's hit (it staggers for 10 ticks); `staggers` false leaves staggering to
## the caller (Shield Bash has its own rule).
func _hit_monster(d: Delver, m: Monster, skill_pct: int, skill: bool = false, staggers: bool = true,
		element: String = "", melee: bool = true, force_crit: bool = false, phys_type: int = -1) -> int:
	if m.burrowed or m.w_mist:
		return 0                   # a burrowed Shale Wyrm, or the Duke as mist, cannot be struck
	# Damage and Armour, a delver hits a monster: base x skill%; the stat step; the class passive;
	# a critical (one draw from the slot's own stream for every hit, LCK / 4 percent); armour.
	var base := int(d.weapon.get("base", 10)) * skill_pct / 100
	var crit := crit_rng(d.slot).below(100) < d.crit_chance() or force_crit
	var amount := 0
	if element.is_empty():
		var weapon_type: int = int(d.weapon.get("type", Combat.TYPE_SLASHING)) if phys_type < 0 else phys_type
		amount = base * (100 + d.stat("STR") + Combat.type_bonus(weapon_type, d.stats)) / 100
		amount = amount * _passive_pct(d, m) / 100
		if crit:
			amount = amount * Delver.CRIT_PCT / 100
		amount = maxi(Combat.MIN_DAMAGE, amount * 100 / (100 + clampi(m.armour_pr(), 0, Combat.RESIST_CAP)))
		amount = _affine(m, amount, Combat.type_name(weapon_type))
		var hide: Dictionary = m.def.get("passive", {})
		var taken: Dictionary = hide.get("taken", {})
		if String(hide.get("kind", "")) == "resist" and taken.has("physical") and m.hp * 100 > m.max_hp * int(hide.get("above_pct", 0)):
			amount = maxi(Combat.MIN_DAMAGE, amount * maxi(int(taken["physical"]), 50) / 100)
	else:
		# An elemental skill: sensitivity, never STR; then MR; then the family's affinity.
		amount = base * (100 + d.stat("SEN_" + element.to_upper())) / 100
		amount = amount * _passive_pct(d, m) / 100
		for bonus in d.passives_of("element_bonus"):
			if element == d.attuned:
				amount = amount * int(bonus.get("damage_pct", 100)) / 100
		if crit:
			amount = amount * Delver.CRIT_PCT / 100
		amount = amount * 100 / (100 + clampi(int(m.def.get("mr", 0)), 0, Combat.RESIST_CAP))
		amount = _affine(m, maxi(Combat.MIN_DAMAGE, amount), element)
	if melee and element.is_empty():
		for edge in d.passives_of("on_hit"):
			if String(edge.get("hits", "")) != "melee":
				continue
			d.melee_hits += 1
			if d.melee_hits % maxi(1, int(edge.get("every", 1))) == 0 and amount < m.hp:
				_monster_status(m, String(edge.get("status", "")), int(edge.get("ticks", 0)), d.slot)
	if element == "holy" and m.def.has("mending"):
		m.mend_stop = tick + int((m.def["mending"] as Dictionary).get("holy_stop", 150))
	if m.l_reeling > 0:
		amount = amount * Lord.REELING_TAKEN_PCT / 100   # Reeling: 150% damage taken
	var ward: Dictionary = (m.def.get("orders", {}) as Dictionary).get(m.order, {})
	if ward.has("ward_pct") and amount > 0 and tick >= m.ward_ready:
		amount = maxi(1, amount * (100 - int(ward["ward_pct"])) / 100)   # the grey order's ward
		m.ward_ready = tick + int(ward.get("ward_every", 150))
	if melee and element.is_empty() and m.st.has("chill"):
		for hb in d.passives_of("chill_bonus"):
			amount = amount * int(hb.get("damage_pct", 115)) / 100   # Hoarfrost Bite
	if d.frenzy_ticks > 0:
		amount = amount * int(_active_of(d, "rage_buff").get("dealt_pct", 115)) / 100
	if m.target < 0 and not m.boss():
		for ae in d.passives_of("edge_untargeted"):
			amount = amount * int(ae.get("damage_pct", 125)) / 100   # Ambusher's Edge
	if element.is_empty() and m.weak_until > tick:
		amount = amount * WEAK_TAKEN_PCT / 100                       # Weak Point
	var dealt := forsworn_dealt(d)
	if dealt != 100 and amount > 0:
		amount = maxi(1, amount * dealt / 100)       # the Forsworn Curse's stage
	var removed := mini(amount, m.hp)
	var core := m.state == Monster.ST_COLLAPSED
	d.dealt += maxi(0, removed)
	if d.blood_until > tick and d.blood_mark == m.id and removed > 0 and d.alive():
		var bm := _active_of(d, "life_mark")
		var back := mini(int(bm.get("cap", 6)), removed * int(bm.get("pct", 10)) / 100)
		if back > 0:
			heal(d, back, d, String(bm.get("id", "")))    # Blood Mark: 10% of the damage, 6 a hit at most
	m.hp -= amount
	if not core:
		m.threat[d.slot] += removed
	if amount > 0:
		m.last_slot = d.slot
		m.last_hurt = tick
		d.last_target = m.id
	_damage_lands(m.st, m.id)
	var hit := {"type": "hit", "target": m.id, "by": d.slot, "amount": amount, "class": "heavy" if skill else "light"}
	var dtype := Combat.type_name(int(d.weapon.get("type", 0))) if element.is_empty() else element
	if not dtype.is_empty():
		var pct := m.affinity(dtype)
		hit["dtype"] = dtype
		hit["eff"] = "immune" if pct == 0 else ("resist" if pct < 100 else ("weak" if pct > 100 else ""))
	if crit:
		hit["crit"] = true
	emit(hit)
	if amount > 0 and m.role == "lord" and m.hp > 0:
		Lord.on_hit(self, m, d.slot)
	if amount > 0 and m.role == "warden" and m.hp > 0:
		Warden.on_hit(self, m, d, skill)
	if amount > 0 and (element == "fire" or (element.is_empty() and d.attuned == "fire" and int(d.weapon.get("type", 0)) == Combat.TYPE_MAGIC)):
		m.fire_at = tick                          # fire taken: Rimeblood's Thawing
	var kindle := false
	if amount > 0 and melee and element.is_empty():
		for kd in d.passives_of("kindled"):
			d.kindled_hits += 1
			kindle = d.kindled_hits % maxi(1, int(kd.get("every", 5))) == 0
	if amount > 0:
		_after_monster_hit(d, m, amount, melee and element.is_empty())
		if melee and d.fangs_ticks > 0 and m.alive():
			var ff := _active_of(d, "chill_hits")
			_monster_status(m, String(ff.get("status", "chill")), int(ff.get("status_ticks", 45)), d.slot)   # Frost Fangs
	if amount > 0 and d.seal_window > 0:
		# №9311 Rimeseal Ring: the next landed hit seals a normal monster or a variant; wardens,
		# floor lords and the Named are immune, and the window is spent either way.
		d.seal_window = 0
		if (m.role == "normal" or m.role == "variant") and m.hp > 0:
			m.sealed_ticks = int(d.relic_def("seal_next_hit").get("seal_ticks", 300))
			emit({"type": "monster_sealed", "monster": m.id, "slot": d.slot, "ticks": m.sealed_ticks})
	if m.hp <= 0:
		_monster_downed(m, d.slot, Combat.type_name(int(d.weapon.get("type", 0))) if element.is_empty() else element)
		return amount
	if core:
		return amount
	if amount > 0:
		_glimmer_from(m, d.x, d.y)
		for edge in d.passives_of("on_hit"):
			if String(edge.get("hits", "")) == "any":
				_monster_status(m, String(edge.get("status", "")), int(edge.get("ticks", 0)), d.slot)
	if staggers:
		Ai.stagger(self, m, skill)
	Ai.on_damaged(self, m, d.slot)
	if kindle and m.alive():
		# Kindled (ember, Barbarians): every 5th landed melee hit adds a fire hit of 20% of the
		# weapon's base, through fire sensitivity, MR and the family's affinity.
		_hit_monster(d, m, int(d.passives_of("kindled")[0].get("fire_pct", 20)), false, false, "fire", false)
	return amount


## A hit after the target's affinity for its damage type (Damage Types and Affinities): 0 is
## nothing at all, anything else at least 1. A collapsed undead's core takes its trait's own
## percentages (fire x150).
func _affine(m: Monster, amount: int, damage_type: String) -> int:
	if damage_type.is_empty():
		return amount
	var pct := m.affinity(damage_type) if m.verdict_until <= tick else m.verdict_pct   # Exposed or Hallowed
	if m.state == Monster.ST_COLLAPSED:
		pct = int((m.trait_def("undead_core").get("core_affinity", {}) as Dictionary).get(damage_type, pct))
	if pct == 0:
		return 0
	amount = maxi(Combat.MIN_DAMAGE, amount * pct / 100)
	# Blood-up (Family - Orcs): 10% less at or below half health, 20% less at or below a fifth.
	amount = warded(m, amount)
	var keep := 100
	for step: Array in m.trait_def("blood_up").get("steps", []):
		if m.hp * 100 <= m.max_hp * int(step[0]):
			keep = mini(keep, int(step[1]))      # the strongest step that applies
	if keep < 100:
		amount = maxi(Combat.MIN_DAMAGE, amount * keep / 100)
	return amount


## The Warding Chant (Family - Orcs): while an Orc Shaman channels it, every other orc within its
## 96 px takes 30% less damage; a stun, a stagger or her death ends it. It multiplies with Blood-up.
func warded(m: Monster, amount: int) -> int:
	if String(m.def.get("family", "")) == "":
		return amount
	for o in monsters:
		if o == m or not o.alive() or o.state != Monster.ST_ACTIVE or String(o.def.get("family", "")) != String(m.def.get("family", "")):
			continue
		var atk := o.attack()
		if String(atk.get("shape", "")) == "ward":
			var r := int(atk.get("radius", 96))
			if Geo.dist2_px(o.x, o.y, m.x, m.y) <= r * r:
				return maxi(Combat.MIN_DAMAGE, amount * int(atk.get("taken_pct", 70)) / 100)
	return amount


## A summoner calls its minions (Monster Behaviours, Family - Undead): `count` by the pack row,
## beside it, engaged on its own targets; it keeps at most `calls_kept` calls' worth; they die with it
## and give no drops, shards or XP (C1 M3).
func summon(m: Monster, spec: Dictionary) -> void:
	var players := delvers.size()
	var per := pack_size(int(spec.get("count", 2)), players)
	var cap := per * int(spec.get("calls_kept", 2))
	var living := monsters.filter(func(o: Monster) -> bool: return o.alive() and o.owner == m.id).size()
	var n := mini(per, cap - living)
	for k in n:
		var units := (k % 8) * 32
		var px := (m.x >> 16) + (Fx.mul(Geo.cos_u(units), PACK_RING_PX << 16) >> 16)
		var py := (m.y >> 16) + (Fx.mul(Geo.sin_u(units), PACK_RING_PX << 16) >> 16)
		if not body_fits(px << 16, py << 16, Monster.RADIUS):
			px = m.x >> 16
			py = m.y >> 16
		var c := Monster.spawn(_next_id, String(spec.get("kind", "")), px, py, players, "normal")
		_next_id += 1
		c.minion = true
		c.owner = m.id
		c.pack = m.pack
		c.table = m.table
		c.target = m.target
		c.state = Monster.ST_ENGAGE if c.target >= 0 else Monster.ST_IDLE
		monsters.append(c)
		emit({"type": "summon", "id": c.id, "owner": m.id, "kind": c.kind})


## A monster's health reached 0 (Family - Undead). An undead collapses into its core unless the
## blow was holy or it is already a core; anything else dies.
func _monster_downed(m: Monster, slot: int, damage_type: String) -> void:
	if heart_beats(m):
		m.hp = 1                   # while his Heart beats the Duke cannot fall below 1 HP
		return
	var core := m.trait_def("undead_core")
	if not core.is_empty() and m.state != Monster.ST_COLLAPSED and damage_type != String(core.get("skipped_by", "holy")):
		m.state = Monster.ST_COLLAPSED
		m.state_ticks = 0
		m.hp = maxi(1, m.max_hp * int(core.get("core_pct", 20)) / 100)
		free_slot_of(m)
		m.table = 0
		m.target = -1
		m.threat.fill(0)
		m.blink_at = -1
		emit({"type": "collapsed", "monster": m.id, "ticks": int(core.get("collapse", 90)), "core": m.hp})
		return
	kill_monster(m, slot)


## True death: the kill, its experience and drops, and a Slime's Split.
func kill_monster(m: Monster, slot: int) -> void:
	m.hp = 0
	m.state = Monster.ST_DEAD
	free_slot_of(m)
	emit({"type": "death", "target": m.id, "by": slot})
	_monster_fell(m, delvers[slot] if slot >= 0 and slot < delvers.size() else null)
	if m.chest >= 0:
		for c in chests:
			if c.id == m.chest:
				_spill_chest(c, m.x, m.y, null)   # a Mimic drops its chest's contents
	var split := m.trait_def("split")
	if not split.is_empty() and not m.minion:
		_split(m, split)
	# A summoner's minions die with it.
	for o in monsters:
		if o.alive() and o.owner == m.id:
			o.hp = 0
			o.state = Monster.ST_DEAD
			free_slot_of(o)
			emit({"type": "unsummon", "id": o.id, "owner": m.id, "kind": o.kind})


## Split (Family - Aberrations): two copies with 25% of its maximum health, engaged on the
## delvers it was fighting; they do not split or drop.
func _split(m: Monster, split: Dictionary) -> void:
	var players := delvers.size()
	var copies: Array[int] = []
	for k in int(split.get("count", 2)):
		var side := -6 if k == 0 else 6
		var px := (m.x >> 16) + side
		var py := m.y >> 16
		if not body_fits(px << 16, py << 16, Monster.RADIUS):
			px = m.x >> 16
		var c := Monster.spawn(_next_id, String(split.get("into", "")), px, py, players, "normal")
		_next_id += 1
		c.max_hp = maxi(1, m.max_hp * int(split.get("hp_pct", 25)) / 100)
		c.hp = c.max_hp
		c.life_hp = c.max_hp
		c.minion = true
		c.pack = m.pack
		c.table = (1 << players) - 1
		c.target = _nearest_delver(c)
		c.state = Monster.ST_ENGAGE if c.target >= 0 else Monster.ST_IDLE
		monsters.append(c)
		copies.append(c.id)
	emit({"type": "split", "monster": m.id, "into": copies})


## Glimmer (Family - Fey): a fey that can move blinks 48 px away from the attacker's centre on
## the tick after a damaging hit, at most once per 150 ticks.
func _glimmer_from(m: Monster, ax: int, ay: int) -> void:
	var g := m.trait_def("glimmer")
	if g.is_empty() or tick < m.blink_ready or m.rooted() or int(m.def.get("speed", 0)) == 0:
		return
	m.blink_at = tick + 1
	m.blink_x = ax
	m.blink_y = ay
	m.blink_ready = tick + int(g.get("every", 150))


## The blink itself: up to 48 px straight away, stopping 8 px short of a wall. It cancels nothing.
func blink(m: Monster) -> void:
	var g := m.trait_def("glimmer")
	m.blink_at = -1
	var dir := Geo.heading(m.blink_x, m.blink_y, m.x, m.y)
	var gap := int(g.get("wall_gap", 8))
	var cx := Geo.cos_u(dir)
	var cy := Geo.sin_u(dir)
	var moved := 0
	for k in range(1, int(g.get("blink", 48)) + 1):
		var nx := m.x + Fx.mul(cx, k << 16)
		var ny := m.y + Fx.mul(cy, k << 16)
		if not body_fits(nx + Fx.mul(cx, gap << 16), ny + Fx.mul(cy, gap << 16), m.radius) or not body_fits(nx, ny, m.radius):
			break
		moved = k
	m.x += Fx.mul(cx, moved << 16)
	m.y += Fx.mul(cy, moved << 16)
	emit({"type": "blink", "monster": m.id, "px": moved})


## A collapsed undead's 90 ticks end: it rises with half the health of its last life, or stays
## down for good when that half would be 0 (the last delver to hurt it has the kill).
func rise(m: Monster) -> void:
	var core := m.trait_def("undead_core")
	var life := m.life_hp * int(core.get("rise_pct", 50)) / 100
	if life <= 0:
		kill_monster(m, m.last_slot)
		return
	m.life_hp = life
	m.hp = life
	m.state = Monster.ST_IDLE
	m.state_ticks = 0
	emit({"type": "rise", "monster": m.id, "hp": life})


## A kill's experience (Levelling and Experience). Every living delver within 240 px of the
## monster is credited on their own record, whoever struck the blow. A warden pays 3 (5 on
## floors 8 and deeper) and a floor lord 15 on every kill; any other monster pays its grade's
## value (grade 9: 1 ... grade 1: 9) on each delver's first kill of its type, ever.
func _monster_fell(m: Monster, killer: Delver) -> void:
	if killer != null and killer.alive():
		for bl in killer.passives_of("blooded"):
			killer.blooded_until = tick + int(bl.get("ticks", 90))     # Blooded (feral, Barbarians)
	if m.minion:
		return
	for d in delvers:
		if m.respawned or not d.alive() or Geo.dist2_px(d.x, d.y, m.x, m.y) > XP_RANGE_PX * XP_RANGE_PX:
			continue
		if m.role == "warden":
			_gain_xp(d, WARDEN_XP_DEEP if int(rift.get("floor", 0)) >= DEEP_FLOOR else WARDEN_XP, "warden")
		elif m.role == "lord":
			if not d.has_killed(m.kind):
				# A lord's first kill is a first-kill bit and +15, no other first-kill XP (C11 M4).
				d.first_kills_run.append(m.kind)
				d.first_kills_run.sort_custom(func(a: String, b: String) -> bool:
					return int(Content.monster(a).get("number", 0)) < int(Content.monster(b).get("number", 0)))
				emit({"type": "first_kill", "slot": d.slot, "monster": m.kind})
				_gain_xp(d, LORD_XP, "lord")
		elif not d.has_killed(m.kind):
			d.first_kills_run.append(m.kind)
			d.first_kills_run.sort_custom(func(a: String, b: String) -> bool:
				return int(Content.monster(a).get("number", 0)) < int(Content.monster(b).get("number", 0)))
			emit({"type": "first_kill", "slot": d.slot, "monster": m.kind})
			_gain_xp(d, 10 - int(m.def.get("grade", 9)), "first_kill")
			if int(m.def.get("grade", 9)) == FIRST_LESSON_GRADE:
				_drop_orb(m, d.slot)
	_drop_shard(m)
	if not m.boss():
		_essence_roll(m, killer)
	else:
		for add in monsters:
			if add.alive() and int(add.def.get("add_of", -1)) == m.id:
				add.hp = 0
				add.state = Monster.ST_DEAD
				free_slot_of(add)
				emit({"type": "death", "target": add.id, "by": -1})
		if m.def.has("loot") and rift_now == 0:
			_warden_loot(m, killer)
		if m.role == "lord":
			_lord_trophies(m)


## Changing gear in the Hollow (Equipment Tiers): Skill page + Interact puts the first carried piece of
## equipment (a sheet entry with a pattern and no slot) on in its slot over 150 ticks standing still,
## broken by damage or moving, and refused at once if the set it makes would fail the audit.
const GEAR_TICKS := 150


func _start_gear(d: Delver) -> void:
	var items: Array = d.sheet.get("items", [])
	for k in items.size():
		var it: Dictionary = items[k]
		if it.has("slot") or not it.has("pattern") or _worn_index(d, k):
			continue
		var why := Budget.audit(_sheet_with(d, k), _config_band({"floor": floor} if bell_descent() else {"rift": rift_number}), sealed())
		if not why.is_empty():
			emit({"type": "gear_change", "slot": d.slot, "piece": k, "done": false, "error": why})
			return
		d.gear_piece = k
		d.gear_ticks = GEAR_TICKS
		return


func _step_gear(d: Delver, move: int) -> void:
	if move != 0:
		emit({"type": "gear_change", "slot": d.slot, "piece": d.gear_piece, "done": false, "error": null})
		d.gear_ticks = 0
		d.gear_piece = -1
		return
	d.gear_ticks -= 1
	if d.gear_ticks > 0:
		return
	var put := _sheet_with(d, d.gear_piece)
	d.set_worn(Budget.worn_pieces(put))
	d.recompute()
	emit({"type": "gear_change", "slot": d.slot, "piece": d.gear_piece, "done": true, "error": null})
	d.gear_piece = -1


## True when sheet entry k is already worn (a piece put on in this run).
func _worn_index(d: Delver, k: int) -> bool:
	var it: Dictionary = d.sheet["items"][k]
	for piece in d.worn:
		if String(piece["id"]) == String(it["id"]) and String(piece.get("pattern", "")) == String(it.get("pattern", "")) \
				and int(piece.get("tier", 0)) == int(it.get("tier", 0)):
			return true
	return false


## The delver's sheet as it would stand with entry k worn in its item's slot (a trinket in the first free
## trinket slot), replacing what that slot held.
func _sheet_with(d: Delver, k: int) -> Dictionary:
	var sh: Dictionary = d.sheet.duplicate(true)
	var items: Array = sh["items"]
	var it: Dictionary = items[k]
	var slot := String(Content.item(String(it["id"])).get("slot", ""))
	if slot == "trinket":
		var used := {}
		for piece in d.worn:
			used[String(piece["slot"])] = true
		slot = "trinket2" if used.has("trinket1") else "trinket1"
	for piece in d.worn:
		for e: Dictionary in items:
			if String(e["id"]) == String(piece["id"]) and not e.has("slot") and e != it:
				e["slot"] = String(piece["slot"])
				break
	for e: Dictionary in items:
		if String(e.get("slot", "")) == slot:
			e.erase("slot")
	it["slot"] = slot
	return sh


## Reckoned relics on a button (Relic Catalogue): a press uses the button's active relic once its
## cooldown has run, and starts the cooldown.
func _use_relic(d: Delver, b: int) -> void:
	var id := d.buttons[b - 1]
	var r := Content.relic(id)
	if int(r.get("active", 0)) != 1 or not d.worn.any(func(p: Dictionary) -> bool: return String(p["id"]) == id):
		emit({"type": "use_refused", "slot": d.slot, "item": id, "why": "none_left"})
		return
	if d.relic_cd[b - 1] > 0:
		emit({"type": "use_refused", "slot": d.slot, "item": id, "why": "cooldown"})
		return
	match String(r.get("effect", "")):
		"seal_next_hit":
			d.seal_window = int(r.get("within", 150))
		"brace":
			d.brace_ticks = int(r.get("ticks", 90))
		"steady":
			d.steady_relic_ticks = int(r.get("ticks", 60))
		"quicken":
			d.quicken_ticks = int(r.get("ticks", 600))
	d.relic_cd[b - 1] = int(r.get("cooldown", 0))
	emit({"type": "use", "slot": d.slot, "item": id, "button": b})
	for piece in d.worn:
		if String(piece["id"]) == id:
			# One use per activation; a relic with a life and an active loses 10 minutes (Wear and Repair).
			_wear(d, int(piece["index"]), 1 if r.has("uses") else USE_MINUTES)


## A relic's windows count down each tick; when №1648's ends, Lethargy follows.
func _step_relics(d: Delver) -> void:
	for k in d.relic_cd.size():
		if d.relic_cd[k] > 0:
			d.relic_cd[k] -= 1
	if d.seal_window > 0:
		d.seal_window -= 1
	if d.brace_ticks > 0:
		d.brace_ticks -= 1
	if d.steady_relic_ticks > 0:
		d.steady_relic_ticks -= 1
	if d.quicken_ticks > 0:
		d.quicken_ticks -= 1
		if d.quicken_ticks == 0:
			var after: Dictionary = d.relic_def("quicken").get("drawback", {})
			if not after.is_empty():
				_afflict(d, String(after.get("status", "")), int(after.get("ticks", 300)), "")


## Cooldown reduction on essence actives, every source together, at most 30% (canon caps):
## №1648 Quickening Glass while it lasts.
func cooldown_cut(d: Delver) -> int:
	var cut := 0
	if d.quicken_ticks > 0:
		cut += int(d.relic_def("quicken").get("cdr", 0))
	return mini(cut, COOLDOWN_CUT_CAP)


const COOLDOWN_CUT_CAP := 30
const WEAK_TAKEN_PCT := 110


## The reprieve (Reckoned Relics rule 7, Death and Inheritance): the hit that would kill leaves the
## delver at №7350's 10% of max HP (at least 1) and spends a charge and the descent's one reprieve.
## The third charge spent, the relic crumbles: it is no longer worn and its drawback lifts.
func _reprieve(d: Delver, by_kind: String) -> void:
	var r := d.relic_def("cheat_death")
	if r.is_empty():
		# Undying Heart (Vampire Essence): the lethal hit leaves 1 HP, held for 30 ticks.
		var u: Dictionary = d.passives_of("undying")[0]
		d.hp = 1
		d.reprieve_spent = true
		d.undying_until = tick + int(u.get("ticks", 30)) + 1
		emit({"type": "reprieve", "slot": d.slot, "by": by_kind, "hp": d.hp, "charges": 0})
		return
	d.hp = maxi(1, d.max_hp * int(r.get("hp_pct", 10)) / 100)
	d.reprieve_spent = true
	for piece in d.worn:
		if int(Content.relic(String(piece["id"])).get("reprieve", 0)) == 1:
			_wear(d, int(piece["index"]), 1)      # a charge is its wear; at 0 it crumbles
			break
	emit({"type": "reprieve", "slot": d.slot, "by": by_kind, "hp": d.hp, "charges": d.charges()})


## №7007 Gambler's Torc's drawback: each heavy- or crushing-class hit destroys 10% of the shards
## carried, at least 1, with their weight.
func _burn_shards(d: Delver, hit_class: String) -> void:
	if hit_class == "light" or d.shards <= 0:
		return
	var r := d.relic_def("shard_bet")
	if r.is_empty():
		return
	var lost := mini(d.shards, maxi(1, d.shards * int((r.get("drawback", {}) as Dictionary).get("burn_pct", 10)) / 100))
	d.shard_grams -= d.shard_grams * lost / d.shards
	d.shards -= lost
	emit({"type": "shards_lost", "slot": d.slot, "amount": lost})


## №6120 Lodestone Charm: a shard within its reach of a living wearer flies 4 px a tick toward the
## nearest one (the lower slot on a tie).
func _draw_in(sh: Shard) -> void:
	var best: Delver = null
	var best_d2 := 0
	for d in delvers:
		if not d.alive() or d.absent:
			continue
		var r := d.relic_def("draw_in")
		if r.is_empty():
			continue
		var d2 := Geo.dist2_px(d.x, d.y, sh.x, sh.y)
		if d2 <= int(r.get("reach", 64)) * int(r.get("reach", 64)) and (best == null or d2 < best_d2):
			best = d
			best_d2 = d2
	if best == null:
		return
	var dx := best.x - sh.x
	var dy := best.y - sh.y
	var len := Fx.length(dx, dy)
	var step := int(best.relic_def("draw_in").get("fly", 4)) << 16
	if len <= step:
		sh.x = best.x
		sh.y = best.y
	else:
		sh.x += dx * step / len
		sh.y += dy * step / len


## Chests (floors.json chest): each in a zone's Cache room, a Mimic hidden on some (Floorgen.chests).
func _place_chests(f: Dictionary, players: int) -> void:
	var k := 0
	for p: Dictionary in Floorgen.chests(_floor_built, f, seed):
		var c := Chest.new()
		c.id = _next_id
		_next_id += 1
		c.x = int(p["x"]) << 16
		c.y = int(p["y"]) << 16
		c.zone = Floorgen.ZONES.find(String(p["zone"]))
		c.cursed = bool(p["cursed"])
		chests.append(c)
		if bool(p["mimic"]):
			var m := Monster.spawn(_next_id, String(f.get("chest", {}).get("strain", "")), int(p["x"]), int(p["y"]), players, "normal")
			_next_id += 1
			m.pack = Floorgen.CHEST_PACK + k
			m.chest = c.id
			c.mimic = m.id
			monsters.append(m)
		k += 1


## The unopened chest within reach of a delver (the lowest id), or null.
func _chest_beside(d: Delver) -> Chest:
	var reach := int(Content.floor_by_number(floor).get("chest", {}).get("reach", 16)) if bell_descent() else 16
	for c in chests:
		if not c.opened and Geo.dist2_px(d.x, d.y, c.x, c.y) <= reach * reach:
			return c
	return null


## Opening a chest: Interact held still beside it for its open ticks, broken by moving, letting go or
## damage. The first tick of an opening wakes a Mimic, which goes straight into its Opening Strike.
func _step_chest(d: Delver, move: int, low: int) -> void:
	var holding := (low & SimInput.INTERACT) != 0 and move == 0
	if not holding:
		d.open_chest = -1
		d.open_ticks = 0
		return
	var c := _chest_beside(d)
	if c == null:
		d.open_chest = -1
		d.open_ticks = 0
		return
	if c.mimic >= 0:
		for m in monsters:
			if m.id == c.mimic and m.alive():
				c.opened = true
				emit({"type": "chest", "id": c.id, "x": c.x >> 16, "y": c.y >> 16, "mimic": true})
				if m.hidden:
					Ai._ambush(self, m, d.slot)
				return
	if d.open_chest != c.id:
		d.open_chest = c.id
		d.open_ticks = 0
	d.open_ticks += 1
	if d.open_ticks >= int(Content.floor_by_number(floor).get("chest", {}).get("open_ticks", 30)):
		d.open_chest = -1
		d.open_ticks = 0
		_spill_chest(c, c.x, c.y, d)


## A chest's contents on the ground at x, y, from the loot stream (the party's luck): its shards (a
## cursed chest's doubled, with its curse stacks on the opener), its goods, one good drawn from its
## draws, and a piece at its chance, one tier higher at `higher`: an entry of `from` and one of its
## patterns, both drawn.
func _spill_chest(c: Chest, x: int, y: int, opener: Delver) -> void:
	c.opened = true
	if c.cache >= 0:
		# A rift's cache (the Shaft's seam chest): its shards only; a Mimic's cache holds nothing.
		emit({"type": "chest", "id": c.id, "x": c.x >> 16, "y": c.y >> 16, "mimic": c.mimic >= 0})
		if c.cache > 0:
			var grade := int((rift.get("cache", {}) as Dictionary).get("grade", 9))
			shards.append(Shard.drop(_next_id, grade, c.cache, x, y, rift_now))
			emit({"type": "shard", "id": _next_id, "grade": grade, "value": c.cache, "x": x >> 16, "y": y >> 16})
			_next_id += 1
		return
	var f := Content.floor_by_number(floor)
	var spec: Dictionary = f.get("chest", {})
	var zone_def: Dictionary = (f.get("zones", {}) as Dictionary).get(Floorgen.ZONES[c.zone], {})
	var cursed: Dictionary = zone_def.get("cursed_chest", {}) if c.cursed else {}
	emit({"type": "chest", "id": c.id, "x": c.x >> 16, "y": c.y >> 16, "mimic": c.mimic >= 0})
	var worth := int(spec.get("shards", 0)) * int(cursed.get("shards_pct", 100)) / 100
	if worth > 0:
		shards.append(Shard.drop(_next_id, int(spec.get("grade", 9)), worth, x, y, rift_now))
		emit({"type": "shard", "id": _next_id, "grade": int(spec.get("grade", 9)), "value": worth, "x": x >> 16, "y": y >> 16})
		_next_id += 1
	for g: Dictionary in spec.get("goods", []):
		for _n in int(g.get("count", 1)):
			_drop_item(String(g["id"]), x, y, -1, "")
	var draws: Array = spec.get("draws", [])
	if not draws.is_empty():
		_drop_item(String(draws[rng(Rng.STREAM_LOOT).below(draws.size())]), x, y, -1, "")
	var piece: Dictionary = spec.get("piece", {})
	var from: Array = piece.get("from", [])
	if not from.is_empty() and rng(Rng.STREAM_LOOT).below(100) < int(piece.get("chance", 0)):
		var tier := int(piece.get("tier", 1)) + (1 if rng(Rng.STREAM_LOOT).below(100) < int(piece.get("higher", 0)) else 0)
		var id := String(from[rng(Rng.STREAM_LOOT).below(from.size())])
		var patterns: Array = (Content.item(id).get("patterns", {}) as Dictionary).keys()
		patterns.sort()
		if not patterns.is_empty():
			_drop_item(id, x, y, -1, "", String(patterns[rng(Rng.STREAM_LOOT).below(patterns.size())]), tier)
	if opener != null and not cursed.is_empty():
		add_curse(opener, int(cursed.get("curse", 5)))


## A tongue's pull (Family - Constructs, the Mimic): the struck delver is drawn up to `px` toward the
## monster, stopping at its reach.
func _pull(d: Delver, m: Monster, px: int) -> void:
	if d.rooted_ticks > 0:
		return
	var heading := Geo.heading(d.x, d.y, m.x, m.y)
	var stop := (m.radius + Delver.RADIUS) * (m.radius + Delver.RADIUS)
	var left := px
	while left > 0 and d.alive() and Geo.dist2_px(d.x, d.y, m.x, m.y) > stop:
		var step := mini(4, left)
		left -= step
		_shift(d, Fx.mul(Geo.cos_u(heading), step << 16), Fx.mul(Geo.sin_u(heading), step << 16))


## Read-only views (C1 M3): the items lying where the party is, and the chests not yet opened (a
## Mimic's among them: its tell is the client's to draw).
func ground() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in items:
		if it.on_ground and not it.held and it.place == rift_now:
			out.append({"id": it.id, "item": it.item, "x": it.x >> 16, "y": it.y >> 16})
	return out


func chest_view() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in chests:
		if not c.opened:
			out.append({"id": c.id, "x": c.x >> 16, "y": c.y >> 16, "cursed": c.cursed})
	return out


## Wear (Wear and Repair): it counts inside the Hollow, rifts and pool attempts included, never in
## the training yard.
func wears_here() -> bool:
	return bell_descent() or sealed()


const WEAR_TICKS := 1800         # one point of durability is one minute
const USE_MINUTES := 10          # a relic with a life loses 10 minutes per activation
const ARMOUR_SLOTS: Array[String] = ["body", "head", "hands", "feet"]


## Every worn piece and every relic with a life loses 1 a 1,800 ticks worn (on the run's 1,800th tick,
## 3,600th and so on).
func _step_wear(d: Delver) -> void:
	if (tick + 1) % WEAR_TICKS != 0 or not wears_here():
		return
	for piece in d.worn:
		var relic := Content.relic(String(piece["id"]))
		if int(piece.get("max", 0)) > 0 and (relic.is_empty() or relic.has("life")):
			_wear(d, int(piece["index"]), 1)


## Worn pieces in these slots lose 1.
func _wear_slots(d: Delver, slots: Array[String]) -> void:
	if not wears_here():
		return
	for piece in d.worn:
		if slots.has(String(piece["slot"])) and int(piece.get("max", 0)) > 0:
			_wear(d, int(piece["index"]), 1)


## Sheet entry `index` loses n points: it fades below 30% of its maximum and breaks at 0, each with
## a wear event (C1 M3), and the delver's lines follow.
func _wear(d: Delver, index: int, n: int) -> void:
	if not d.wears.has(index) or n <= 0:
		return
	var before := int(d.wears[index])
	var after := maxi(0, before - n)
	if after == before:
		return
	d.wears[index] = after
	var most := Budget.wear_max(d.sheet["items"][index])
	var f := most * 30 / 100
	if after == 0:
		emit({"type": "wear", "slot": d.slot, "piece": index, "state": "broken"})
	elif before >= f and after < f:
		emit({"type": "wear", "slot": d.slot, "piece": index, "state": "fade"})
	if after < f or after == 0:
		var hp := d.hp
		d.recompute()
		d.hp = mini(hp, d.max_hp)


## The items carried in (C11 M3): every piece other than the bound kit, relic, riftkey and filled
## phial of each sheet, by slot and then in sheet order, take the first entity ids, held by their
## carrier.
func _carry_in(party: Array) -> void:
	for member: Dictionary in party:
		var sheet: Dictionary = Content.ints(member["sheet"])
		var list: Array = sheet.get("items", [])
		for k in list.size():
			var e: Dictionary = list[k]
			var kind := String(Content.item(String(e["id"])).get("kind", ""))
			if not ((e.has("pattern") and int(e.get("tier", 0)) >= 1) or (Sheet.ASSET_KINDS.has(kind) and (kind != "phial" or e.has("essence")))):
				continue
			var it := ItemDrop.new()
			it.id = _next_id
			_next_id += 1
			it.item = String(e["id"])
			it.pattern = String(e.get("pattern", ""))
			it.tier = int(e.get("tier", 0))
			it.rift = String(e.get("rift", ""))
			it.asset = String(e.get("asset", ""))
			it.from = int(member["slot"])
			it.index = k
			it.holder = it.from
			it.on_ground = false
			var most := Budget.wear_max(e)
			it.wear = int(e.get("wear", most)) if most > 0 else -1
			it.wear_start = it.wear
			it.essence = String(e.get("essence", ""))
			it.colour = String(e.get("colour", ""))
			items.append(it)


## A carried-in item's wear as its carrier's sheet holds it now.
func _sync_wear(it: ItemDrop) -> void:
	if it.from >= 0 and it.wear >= 0 and it.taken < 0:
		it.wear = int(delvers[it.from].wears.get(it.index, it.wear))


## Hidden Hold (Mimic Essence): the channel done, an empty Hold takes the pack's stacks in pack
## order while they fit its 8 slots and 10 kg; a Hold with stacks returns them to the pack in the same
## order as far as carry allows, and keeps the rest. What it holds weighs nothing.
func _swap_stash(d: Delver) -> void:
	var a := d.stash_def
	var moved: Array = []
	if d.stash.is_empty():
		var grams := 0
		var keep: Array[Dictionary] = []
		var full := false
		for it in d.pack:
			var w := int(Content.item(String(it["id"])).get("weight", 0)) * int(it["count"])
			if full or int(it["count"]) <= 0 or d.stash.size() >= int(a.get("slots", 8)) or grams + w > int(a.get("kg", 10)) * 1000:
				full = full or (int(it["count"]) > 0)
				keep.append(it)
				continue
			grams += w
			d.stash.append({"id": String(it["id"]), "count": int(it["count"])})
			moved.append(String(it["id"]))
		d.pack = keep
		emit({"type": "stash", "slot": d.slot, "what": "in", "items": moved})
		return
	var left: Array[Dictionary] = []
	for g in d.stash:
		var n := int(g["count"])
		while n > 0 and _can_take(d, String(g["id"])):
			d.add_item(String(g["id"]), 1)
			n -= 1
		if n < int(g["count"]):
			moved.append(String(g["id"]))
		if n > 0:
			left.append({"id": String(g["id"]), "count": n})
	d.stash = left
	emit({"type": "stash", "slot": d.slot, "what": "out", "items": moved})


## A death leaves remains (Ghosts and Remains) holding the purse, every item the delver carried and
## its goods, where it fell, for its own party to take. A pool attempt leaves none (its goods go to
## the Guild, C11) and the training yard none.
func _leave_remains(d: Delver) -> void:
	for it in items:
		if it.holder == d.slot and not it.on_ground:
			if it.from == d.slot:
				_sync_wear(it)
	if sealed() or not wears_here():
		return
	var r := Remains.new()
	r.id = _next_id
	_next_id += 1
	r.slot = d.slot
	r.x = d.x
	r.y = d.y
	r.place = rift_now
	r.shards = d.shards
	r.grams = d.shard_grams
	for g: Dictionary in d.goods():
		r.goods.append(g)
	d.shards = 0
	d.shard_grams = 0
	d.pack = []
	d.stash = []                     # the Hidden Hold spills into the remains
	for it in items:
		if it.holder == d.slot and not it.on_ground:
			it.holder = -1
			it.remains = r.id
	remains.append(r)
	emit({"type": "remains", "id": r.id, "slot": d.slot, "x": r.x >> 16, "y": r.y >> 16})


## Remains within reach of a delver with something left to take (the lowest id), or null.
func _remains_beside(d: Delver) -> Remains:
	for r in remains:
		if r.place == rift_now and r.slot != d.slot and _has_left(r) \
				and Geo.dist2_px(d.x, d.y, r.x, r.y) <= Remains.REACH_PX * Remains.REACH_PX:
			return r
	return null


func _has_left(r: Remains) -> bool:
	return r.shards > 0 or not r.goods.is_empty() or items.any(func(it: ItemDrop) -> bool: return it.remains == r.id)


## Taking from remains: Interact held still beside them for 60 ticks takes one thing, broken by
## moving, letting go or damage.
func _step_take(d: Delver, move: int, low: int) -> void:
	var r: Remains = _remains_beside(d) if (low & SimInput.INTERACT) != 0 and move == 0 else null
	if r == null:
		d.take_remains = -1
		d.take_ticks = 0
		return
	if d.take_remains != r.id:
		d.take_remains = r.id
		d.take_ticks = 0
	d.take_ticks += 1
	if d.take_ticks < Remains.TAKE_TICKS:
		return
	d.take_remains = -1
	d.take_ticks = 0
	_take_one(d, r)


## One thing from remains: the purse (80% to the taker, the rest destroyed), else the first item by
## entity id, else the first good the taker can carry.
func _take_one(d: Delver, r: Remains) -> void:
	if r.shards > 0:
		var got := r.shards * Remains.PURSE_PCT / 100
		d.shards += got
		d.shard_grams += r.grams * Remains.PURSE_PCT / 100
		r.shards = 0
		r.grams = 0
		emit({"type": "take", "slot": d.slot, "remains": r.id, "item": "", "shards": got})
		return
	for it in items:
		if it.remains == r.id:
			it.remains = -1
			it.holder = d.slot
			it.taken = r.slot
			if not it.pattern.is_empty():
				d.found_grams += Budget.piece_grams({"id": it.item, "pattern": it.pattern})
			emit({"type": "take", "slot": d.slot, "remains": r.id, "item": it.item, "id": it.id})
			return
	for k in r.goods.size():
		var g: Dictionary = r.goods[k]
		if _can_take(d, String(g["id"])):
			d.add_item(String(g["id"]), int(g["count"]))
			r.goods.remove_at(k)
			emit({"type": "take", "slot": d.slot, "remains": r.id, "item": String(g["id"]), "count": int(g["count"])})
			return


## The remains view (C1 M3): {id, slot, x, y} where the party is.
func remains_view() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in remains:
		if r.place == rift_now:
			out.append({"id": r.id, "slot": r.slot, "x": r.x >> 16, "y": r.y >> 16})
	return out


## Essence phials (Essence Deletion and Exchange, Consumables and Tools): a press of the button
## holding phials bottles the nearest orb the delver may take within 24 px over a 30-tick still
## channel (a first-lesson orb only by its owner), spending an empty phial; with no orb in reach it
## opens the first filled phial carried, and the orb appears at the delver with a fresh 1,800 ticks,
## the opener's alone.
func _use_phial(d: Delver, b: int, move: int) -> void:
	var def := Content.item(d.buttons[b - 1])
	var reach := int(def.get("reach", 24))
	var near: Orb = null
	var near_d2 := 0
	for o in orbs:
		if o.place == rift_now and o.open_to(d.slot):
			var d2 := Geo.dist2_px(d.x, d.y, o.x, o.y)
			if d2 <= reach * reach and (near == null or d2 < near_d2):
				near = o
				near_d2 = d2
	if near != null and d.held_count(d.buttons[b - 1]) > 0:
		if move != 0:
			emit({"type": "use_refused", "slot": d.slot, "item": d.buttons[b - 1], "why": "moving"})
			return
		d.using = d.buttons[b - 1]
		d.use_button = b
		d.use_ticks = int(def.get("use_ticks", 30))
		d.use_orb = near.id
		return
	var filled := _filled_phial(d)
	if filled == null:
		emit({"type": "use_refused", "slot": d.slot, "item": d.buttons[b - 1], "why": "none_left"})
		return
	filled.spent = true
	var o := Orb.drop(_next_id, filled.essence, filled.colour, d.slot, d.x, d.y)
	_next_id += 1
	o.place = rift_now
	orbs.append(o)
	d.found_grams -= int(Content.item(filled.item).get("weight", 0))
	emit({"type": "phial", "slot": d.slot, "what": "open", "essence": filled.essence, "colour": filled.colour})
	_emit_orb(o)


## The first filled phial a delver carries (lowest entity id), or null.
func _filled_phial(d: Delver) -> ItemDrop:
	for it in items:
		if it.holder == d.slot and not it.on_ground and not it.spent and not it.essence.is_empty() and it.remains < 0:
			return it
	return null


## A phial's channel ends: the orb, if still there and within reach, is bottled with its colour and
## its timer stopped; the phial is a find (C11), the empty one spent.
func _fill_phial(d: Delver) -> void:
	var def := Content.item(d.buttons[d.use_button - 1])
	var target: Orb = null
	for o in orbs:
		if o.id == d.use_orb:
			target = o
	d.use_orb = -1
	var reach := int(def.get("reach", 24))
	if target == null or not target.open_to(d.slot) or target.place != rift_now or Geo.dist2_px(d.x, d.y, target.x, target.y) > reach * reach:
		emit({"type": "use_refused", "slot": d.slot, "item": d.buttons[d.use_button - 1], "why": "none_left"})
		return
	var id := d.buttons[d.use_button - 1]
	d.spend_item(id)
	target.alive = false
	var it := ItemDrop.new()
	it.id = _next_id
	_next_id += 1
	it.item = id
	it.x = d.x
	it.y = d.y
	it.place = rift_now
	it.on_ground = false
	it.holder = d.slot
	it.essence = target.essence
	it.colour = target.colour
	items.append(it)
	d.found_grams += int(Content.item(id).get("weight", 0))
	emit({"type": "phial", "slot": d.slot, "what": "fill", "essence": target.essence, "colour": target.colour})


## lord_wake (C13 M4), on the run's first tick: a lord of this floor rises in its place; one of a
## floor below waits for the party's arrival. False when the stamp names no lord the sim can field.
func _lord_wake(number: int, writ: int) -> bool:
	var meta := Content.lord_by_number(number)
	if meta.is_empty() or Content.monster(String(meta.get("monster", ""))).is_empty() or writ > 1:
		return false
	emit({"type": "lord_wake", "lord": Content.lord_of_monster(String(meta["monster"])), "writ": writ == 1})
	if int(meta.get("floor", 0)) == floor:
		_rise_lord(meta, writ == 1)
	elif floors_below(floor).has(int(meta.get("floor", 0))):
		_lords_due.append([number, writ])
	else:
		return false
	return true


## A lord in its place (its monsters.json `place`, else the floor's Stele chamber): health on the
## warden row, fixed now.
func _rise_lord(meta: Dictionary, writ: bool) -> void:
	var kind := String(meta["monster"])
	var place: Dictionary = Content.monster(kind).get("place", {})
	var sx := int(place.get("x", layout.get("stele", {}).get("x", arena_w / 2)))
	var sy := int(place.get("y", layout.get("stele", {}).get("y", arena_h / 2)))
	var m := Monster.spawn(_next_id, kind, sx, sy, delvers.size(), "lord")
	_next_id += 1
	m.l_writ = writ
	m.never_leash = true
	monsters.append(m)
	lord_runs.append({"lord": Content.lord_of_monster(kind), "riseTick": tick, "killTick": 0, "writ": writ, "id": m.id})
	emit({"type": "lord_rise", "lord": Content.lord_of_monster(kind), "id": m.id, "x": sx, "y": sy})


## A lord's death (Floor Lords): its orb (when its essence is written), its regalia and its lordstone,
## anyone's to take, `seized` when the kill had no writ.
func _lord_trophies(m: Monster) -> void:
	var meta := Content.lord(Content.lord_of_monster(m.kind))
	for r in lord_runs:
		if int(r["id"]) == m.id:
			r["killTick"] = tick
	if not Content.essence(String(meta.get("essence", ""))).is_empty():
		var o := Orb.drop(_next_id, String(meta["essence"]), "rainbow", -1, m.x, m.y)
		_next_id += 1
		o.place = rift_now
		orbs.append(o)
		_emit_orb(o)
	var regalia: Dictionary = meta.get("regalia", {})
	if not regalia.is_empty():
		var g := _drop_item(String(regalia["id"]), m.x, m.y, -1, "")
		g.seized = not m.l_writ
	var stone: Dictionary = meta.get("lordstone", {})
	if not stone.is_empty():
		var s := _drop_item(String(stone.get("id", "")), m.x, m.y, -1, "")
		s.seized = not m.l_writ
		s.wear = -1
		s.wear_start = -1


## C1 M4 result `lords`.
func _lord_results() -> Array:
	var out: Array = []
	for r in lord_runs:
		var tolls := 0
		for m in monsters:
			if m.id == int(r["id"]):
				tolls = m.l_tolls
		out.append({"lord": String(r["lord"]), "riseTick": int(r["riseTick"]), "killTick": int(r["killTick"]), "writ": bool(r["writ"]), "tolls": tolls})
	return out


## The lords view (C1 M4): {id, lord, x, y, hp, max, phase, reeling} for each living lord here.
func lords() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in monsters:
		if m.role == "lord" and m.alive():
			out.append({"id": m.id, "lord": Content.lord_of_monster(m.kind), "x": m.x >> 16, "y": m.y >> 16, "hp": m.hp,
					"max": m.max_hp, "phase": m.w_phase, "reeling": m.l_reeling > 0})
	return out


## A keyed opening (C12 M4): a living member carrying a lordstone cut to a rift of this floor holds
## Interact still within 24 px of any rift anchor for 30 ticks; the rift opens there at once, whatever
## the cooldowns, the members' riftBells and the copy's opening say, and the lordstone is spent. Keyed
## openings count from 1, and that number is their claim's and warden draws' opening.
const KEY_TICKS := 30


func _step_key(d: Delver, move: int, low: int) -> void:
	var stone := _lordstone_of(d)
	var at := _anchor_beside(d) if stone != null else -1
	if (low & SimInput.INTERACT) == 0 or move != 0 or at < 0 or rift_now != 0 or (mouth_open and not opening.is_empty() and not _entered(String(opening["rift"]))):
		d.key_ticks = 0
		return
	d.key_ticks += 1
	if d.key_ticks < KEY_TICKS:
		return
	d.key_ticks = 0
	var a: Dictionary = layout["anchors"][at]
	var r: Dictionary = Content.table("rifts")[stone.rift]
	keyed += 1
	stone.spent = true
	opening = {"rift": stone.rift, "number": int(r["number"]), "quake": bell_offset + tick - QUAKE_TICKS, "x": int(a["x"]), "y": int(a["y"]), "opening": keyed}
	mouth_open = true
	mouth = {"rift": stone.rift, "x": int(a["x"]), "y": int(a["y"])}
	channel_ticks = 0
	_draw_variant()
	emit({"type": "keyed", "slot": d.slot, "rift": stone.rift, "opening": keyed})
	emit({"type": "mouth", "rift": stone.rift, "x": int(a["x"]), "y": int(a["y"]), "tell": _tell()})


## The first lordstone a delver carries that is cut to a rift of this floor (lowest entity id), or null.
func _lordstone_of(d: Delver) -> ItemDrop:
	if not bell_descent():
		return null
	for it in items:
		if it.holder == d.slot and not it.on_ground and not it.spent and it.remains < 0 and not it.rift.is_empty() \
				and String(Content.item(it.item).get("kind", "")) == "lordstone" \
				and int(Content.table("rifts").get(it.rift, {}).get("floor", -1)) == floor:
			return it
	return null


## The rift anchor within 24 px of a delver (its index in the layout's anchors), or -1.
func _anchor_beside(d: Delver) -> int:
	var anchors: Array = layout.get("anchors", [])
	for k in anchors.size():
		var a: Dictionary = anchors[k]
		if Geo.dist2_px(d.x, d.y, int(a["x"]) << 16, int(a["y"]) << 16) <= MOUTH_PX * MOUTH_PX:
			return k
	return -1


## The Cartographer's Stele (Hidden Pieces, C12 M4): a delver carrying an offering holds Interact
## still 30 ticks within 24 px of the Stele; before the copy's quake tick and before any mouth has
## opened, once a run, and when the favoured rift's bit is clear in rift_cooldown, the offering is
## spent and the copy's opening redrawn (Seeds.offering_opening). Otherwise it is refused and kept.
const STELE_TICKS := 30
const STELE_GRADE := 8


func _step_stele(d: Delver, move: int, low: int) -> void:
	var id := _offering_of(d)
	if (low & SimInput.INTERACT) == 0 or move != 0 or id.is_empty() or not _stele_beside(d) or rift_now != 0:
		d.stele_ticks = 0
		return
	d.stele_ticks += 1
	if d.stele_ticks < STELE_TICKS:
		return
	d.stele_ticks = 0
	var favours := String(Content.item(id).get("favours", ""))
	var f := Content.floor_by_number(floor)
	var redraw := Seeds.offering_opening(seed, f, rift_cooldown, favours)
	var why := ""
	if not stele.is_empty():
		why = "offered"
	elif mouth_open or bell_offset + tick >= int(redraw["quake_tick"]):
		why = "late"
	elif (rift_cooldown >> int(Content.table("rifts").get(favours, {}).get("number", 0))) & 1 == 1:
		why = "cooldown"
	if not why.is_empty():
		emit({"type": "stele_refused", "slot": d.slot, "favours": favours, "why": why})
		return
	d.spend_item(id)
	stele = {"slot": d.slot, "tick": tick, "favours": favours}
	var anchors: Array = layout.get("anchors", [])
	if not String(redraw["rift"]).is_empty() and not anchors.is_empty():
		var a: Dictionary = anchors[int(redraw["anchor_draw"]) % anchors.size()]
		opening = {"rift": String(redraw["rift"]), "number": int(redraw["number"]), "quake": int(redraw["quake_tick"]), "x": int(a["x"]), "y": int(a["y"])}
		drawn_opening = opening.duplicate()
	emit({"type": "stele", "slot": d.slot, "favours": favours, "rift": String(redraw["rift"])})


## The first offering good a delver carries, or "".
func _offering_of(d: Delver) -> String:
	for it in d.pack:
		if int(it["count"]) > 0 and String(Content.item(String(it["id"])).get("kind", "")) == "offering":
			return String(it["id"])
	return ""


## True within 24 px of this floor's Stele.
func _stele_beside(d: Delver) -> bool:
	var s: Dictionary = layout.get("stele", {})
	if s.is_empty() or int(s.get("room", -1)) < 0:
		return false
	return Geo.dist2_px(d.x, d.y, int(s["x"]) << 16, int(s["y"]) << 16) <= MOUTH_PX * MOUTH_PX


## The Forsworn Curse (Rift - Sanguine Bastion, fields.json forsworn): every damaging hit taken from
## a monster or the warden adds a stack, blocked hits too (damage over time and the collapse do not),
## to 15; at 5, 10 and 15 the delver deals 90, 80 and 70%. Leaving with 15 keeps the Forsworn Mark;
## fewer clear. Two fonts remove 5 each, once per delver.
func forsworn() -> Dictionary:
	return Content.table("fields").get("forsworn", {}) if (rift.get("fields", []) as Array).has("forsworn") else {}


func forsworn_add(d: Delver, n: int) -> void:
	var f := forsworn()
	if f.is_empty() or n <= 0 or not d.alive():
		return
	var before := curse_stage(d)
	d.forsworn = mini(int(f.get("max", 15)), d.forsworn + n)
	if curse_stage(d) != before:
		emit({"type": "curse_stage", "slot": d.slot, "stage": curse_stage(d), "stacks": d.forsworn})


## The Forsworn stage, 0 (clean) to 3 (forsworn) (C1 M4 view curse_stage).
func curse_stage(d: Delver) -> int:
	var f := forsworn()
	var stage := 0
	var stages: Array = f.get("stages", [])
	for k in stages.size():
		if d.forsworn >= int(stages[k].get("from", 0)):
			stage = k
	return stage


func forsworn_dealt(d: Delver) -> int:
	var f := forsworn()
	if f.is_empty():
		return 100
	return int((f["stages"] as Array)[curse_stage(d)].get("dealt", 100))


func _forsworn_leave(d: Delver) -> void:
	var f := forsworn()
	if f.is_empty():
		return
	if d.alive() and d.forsworn >= int(f.get("mark_at", 15)):
		var mk := String(f.get("mark", ""))
		if not d.marks_run.has(mk) and not (d.sheet.get("marks", []) as Array).has(mk):
			d.marks_run.append(mk)
			var hp := d.hp
			d.recompute()
			d.hp = mini(hp, d.max_hp)
			emit({"type": "lasting_mark", "slot": d.slot, "mark": mk})
	d.forsworn = 0


## The rift's fonts (devices.json font): Interact held still 30 ticks within 24 px drinks, 5 stacks off,
## once per delver per font.
func _step_font(d: Delver, move: int, low: int) -> void:
	var k := _font_beside(d)
	if (low & SimInput.INTERACT) == 0 or move != 0 or k < 0:
		d.font_ticks = 0
		return
	var conf := device("font")
	d.font_ticks += 1
	if d.font_ticks < int(conf.get("channel", 30)):
		return
	d.font_ticks = 0
	d.fonts_drunk |= 1 << k
	d.forsworn = maxi(0, d.forsworn - int(conf.get("remove", 5)))
	emit({"type": "device", "id": _device_id("font", k), "kind": "font", "state": "used", "slot": d.slot, "index": k, "stacks": d.forsworn})


## The map id of the k-th device of a kind, in map order ("" when there is none).
func _device_id(kind: String, k: int) -> String:
	var n := 0
	for dv: Dictionary in (rift.get("map", {}) as Dictionary).get("devices", []):
		if String(dv.get("kind", "")) == kind:
			if n == k:
				return String(dv.get("id", ""))
			n += 1
	return ""


## The index of an undrunk font within reach, or -1. Fonts are the map's devices of kind font, in order.
func _font_beside(d: Delver) -> int:
	if forsworn().is_empty():
		return -1
	var reach := int(device("font").get("reach", 24))
	var k := 0
	for dv: Dictionary in (rift.get("map", {}) as Dictionary).get("devices", []):
		if String(dv.get("kind", "")) != "font":
			continue
		var px := (int(dv["x"]) * Grid.TILE + Grid.TILE / 2) << 16
		var py := (int(dv["y"]) * Grid.TILE + Grid.TILE / 2) << 16
		if (d.fonts_drunk >> k) & 1 == 0 and Geo.dist2_px(d.x, d.y, px, py) <= reach * reach:
			return k
		k += 1
	return -1


## After a delver's hit lands on a monster: the Hollow Mail's Rewind (once a life, on first falling
## under 30%, back to its health of 300 ticks before, gaining at most a quarter of its maximum), the
## Charnel Golem's acid on a melee attacker (3 fixed, once per 60 ticks; a hit under the Forsworn
## Curse), and Leech Strike's healing.
func _after_monster_hit(d: Delver, m: Monster, amount: int, melee: bool) -> void:
	var rw := m.trait_def("health_rewind")
	if not rw.is_empty() and not m.rewound and m.hp > 0 and m.hp * 100 < m.max_hp * int(rw.get("below_pct", 30)) and not m.hp_log.is_empty():
		m.rewound = true
		var gain := mini(int(m.hp_log[0]) - m.hp, m.max_hp * int(rw.get("gain_pct", 25)) / 100)
		if gain > 0:
			m.hp += gain
			emit({"type": "health_rewind", "monster": m.id, "hp": m.hp})
	var acid := m.trait_def("acid_splash")
	if melee and not acid.is_empty() and tick >= m.acid_ready and d.alive():
		m.acid_ready = tick + int(acid.get("every", 60))
		_lose_hp(d, int(acid.get("damage", 3)), m.id, m.kind, true)
		forsworn_add(d, 1)
	if melee and d.leech_ticks > 0 and d.leech_left > 0:
		var lc := _active_of(d, "leech")
		var heal := mini(d.leech_left, maxi(1, amount * int(lc.get("pct", 10)) / 100))
		d.leech_left -= heal
		d.hp = mini(d.max_hp, d.hp + heal)


## After a monster's attack hurt a delver: the red order heals 10% of the damage, and Acid Blood
## (Charnel Golem Essence) gives a melee attacker 3 fixed back, once per attacker every 30 ticks.
func _after_delver_hit(d: Delver, m: Monster, dealt: int) -> void:
	var o: Dictionary = (m.def.get("orders", {}) as Dictionary).get(m.order, {})
	if dealt > 0 and o.has("leech_pct") and m.alive():
		m.hp = mini(m.max_hp, m.hp + maxi(1, dealt * int(o["leech_pct"]) / 100))
	if dealt <= 0 or not m.alive() or String(m.attack().get("shape", "cone")) == "projectile":
		return
	for p in d.passives_of("acid_reflect"):
		if m.acid_from.size() < delvers.size():
			m.acid_from.resize(delvers.size())
		if tick < m.acid_from[d.slot]:
			return
		m.acid_from[d.slot] = tick + int(p.get("every", 30))
		m.hp -= int(p.get("damage", 3))
		emit({"type": "hit", "target": m.id, "by": d.slot, "amount": int(p.get("damage", 3)), "fixed": true})
		if m.hp <= 0:
			_monster_downed(m, d.slot, "")
		return


## The first held essence active of a kind, or {}.
func _active_of(d: Delver, kind: String) -> Dictionary:
	for e in d.bar:
		if String((e["active"] as Dictionary).get("kind", "")) == kind:
			return e["active"]
	return {}


## Rewind (Hollow Mail Essence): every 300 ticks the equipment state is recorded (durability, relic
## charges, relic cooldowns), the last 4 kept; the record restored is the oldest, 900 to 1,199 ticks old.
func _record_gear(d: Delver) -> void:
	var a := _active_of(d, "rewind_gear")
	if a.is_empty() or tick % int(a.get("every", 300)) != 0:
		return
	d.gear_log.append({"wears": d.wears.duplicate(), "relic_cd": d.relic_cd.duplicate()})
	if d.gear_log.size() > int(a.get("keep", 4)):
		d.gear_log.pop_front()


## True when 16.16 point x, y lies on a line shape from the delver along `aim`.
func _in_line(d: Delver, aim: int, shape: Dictionary, x: int, y: int) -> bool:
	var dx := (x - d.x) >> 8
	var dy := (y - d.y) >> 8
	var c := Geo.cos_u(aim) >> 8
	var s := Geo.sin_u(aim) >> 8
	var along := (dx * c + dy * s) >> 16
	var across := absi(dy * c - dx * s) >> 16
	return along >= 0 and along <= int(shape.get("length", 80)) and across * 2 <= int(shape.get("width", 12))


## A rift's variant warden (C7 M4 variant): drawn when its mouth opens in a Bell copy, never in a
## sealed rift: below(100) of child(copy seed, "variant:<rift>:<opening>") under its chance. A kind the
## sim does not field yet is never drawn.
func _draw_variant() -> void:
	var sheet: Dictionary = Content.table("rifts").get(String(opening.get("rift", "")), {})
	var v: Dictionary = sheet.get("variant", {})
	if v.is_empty() or Content.monster(String(v.get("kind", ""))).is_empty():
		return
	var w := Seeds.child(seed, "variant:%d:%d" % [int(opening["number"]), int(opening.get("opening", 0))])
	if w.decode_u32(0) % 100 < int(v.get("chance", 10)):
		opening["variant"] = String(v["kind"])


## The portal rim's colour (C7 M4 tell): the variant's when it holds the rift, else the sheet's.
func _tell() -> String:
	var sheet: Dictionary = Content.table("rifts").get(String(opening.get("rift", "")), {})
	if not String(opening.get("variant", "")).is_empty():
		return String((sheet.get("variant", {}) as Dictionary).get("tell", ""))
	return String(sheet.get("tell", ""))


## The rift's clock: ticks since the party entered this rift (a pool attempt's whole run).
func rift_clock() -> int:
	if rift_now > 0 and not rift_runs.is_empty():
		return tick - int(rift_runs[rift_runs.size() - 1]["enterTick"])
	return tick


## The Iron Barrow (Rift - The Iron Barrow): the lodestone pull, the basin and the drop-hammer.
func _step_barrow(inputs: PackedByteArray) -> void:
	if not crack.is_empty():
		_step_crack()
	var pull: Dictionary = Content.table("fields").get("lodestone_pull", {}) if (rift.get("fields", []) as Array).has("lodestone_pull") else {}
	if not pull.is_empty():
		_step_pull(pull)
	if (rift.get("fields", []) as Array).has("dark"):
		_step_lamps(inputs)
		_step_clouds()
	var map: Dictionary = rift.get("map", {})
	for dv: Dictionary in map.get("devices", []):
		match String(dv.get("kind", "")):
			"basin":
				_step_basin(dv, inputs)
			"anvil":
				_step_anvil(dv)
			"oil_keg":
				_step_keg(dv, inputs)


## The device's centre, 16.16.
static func _device_xy(dv: Dictionary) -> Array[int]:
	return [(int(dv["x"]) * Grid.TILE + Grid.TILE / 2) << 16, (int(dv["y"]) * Grid.TILE + Grid.TILE / 2) << 16]


## Every 450 ticks of the rift's clock the lodestone of each delver's room hums for 30 ticks and then
## drags them 48 px straight towards it over 6 ticks (1% less per WGT point, to 50%), walls and solid
## objects stopping the slide; ending within 16 px deals 20 blunt. The vault's two stones pull in turn;
## in Ferrun's Lodestar phase his body pulls instead. Rooted Stance and a negated knockback hold firm.
func _step_pull(pull: Dictionary) -> void:
	var clock := rift_clock()
	var every := int(pull.get("every", 450))
	var k := clock / every
	var phase := clock % every
	var hum := int(pull.get("hum", 30))
	var n := int(pull.get("slide_ticks", 6))
	if k < 1 or phase > hum + n:
		return
	for d in delvers:
		if not d.alive():
			continue
		var target := _pull_target(d, k)
		if target.is_empty():
			continue
		if phase == 0:
			emit({"type": "hum", "slot": d.slot, "x": int(target[0]) >> 16, "y": int(target[1]) >> 16})
		if phase < hum or phase >= hum + n:
			if phase == hum + n and Geo.dist2_px(d.x, d.y, int(target[0]), int(target[1])) <= int(pull.get("near", 16)) * int(pull.get("near", 16)):
				_lose_hp(d, Combat.armoured(int(pull.get("damage", 20)), d.armour_pr()), -1, "lodestone", false, {"dtype": String(pull.get("type", "blunt"))})
			continue
		if d.rooted_ticks > 0 or d.steady_relic_ticks > 0:
			continue
		var slide := int(pull.get("slide", 48)) * (100 - mini(maxi(0, d.stat("WGT")), int(pull.get("weight_cap", 50)))) / 100
		var i := phase - hum
		var step := slide * (i + 1) / n - slide * i / n
		var h := Geo.heading(d.x, d.y, int(target[0]), int(target[1]))
		for _s in step:
			if Geo.dist2_px(d.x, d.y, int(target[0]), int(target[1])) <= 2 * 2:
				break
			_shift(d, Fx.mul(Geo.cos_u(h), 1 << 16), Fx.mul(Geo.sin_u(h), 1 << 16))


## What pulls a delver on pulse k: its room's lodestone (the vault's west and east in turn), or in
## Ferrun's Lodestar phase the warden himself. [] when its room has none.
func _pull_target(d: Delver, k: int) -> Array:
	var map: Dictionary = rift.get("map", {})
	var stones: Array = []
	var room := ""
	for dv: Dictionary in map.get("devices", []):
		if String(dv.get("kind", "")) == "lodestone" and _in_room(d.x, d.y, String(dv.get("room", ""))):
			stones.append(dv)
			room = String(dv["room"])
	if stones.is_empty():
		return []
	for m in monsters:
		if m.alive() and m.role == "warden" and m.w_started and _in_room(m.x, m.y, room):
			var ph: Dictionary = (m.def.get("phases", []) as Array)[m.w_phase] if m.w_phase < (m.def.get("phases", []) as Array).size() else {}
			if int(ph.get("lodestar", 0)) == 1:
				return [m.x, m.y]
	var dv: Dictionary = stones[(k - 1) % stones.size()]
	return _device_xy(dv)


## The basin (a rite): Interact held still 45 ticks within 24 px; it costs 40 fixed damage and gives
## its rite, once per character, one rite a visit, within the 180 bp cap, never in a sealed rift.
func _step_basin(dv: Dictionary, inputs: PackedByteArray) -> void:
	var conf := device("basin")
	var at := _device_xy(dv)
	var reach := int(conf.get("reach", 24))
	for d in delvers:
		var low := inputs[d.slot * SimInput.SIZE + 2] if d.slot * SimInput.SIZE + 2 < inputs.size() else 0
		var move := inputs[d.slot * SimInput.SIZE] if d.slot * SimInput.SIZE < inputs.size() else 0
		if not d.alive() or (low & SimInput.INTERACT) == 0 or move != 0 or Geo.dist2_px(d.x, d.y, at[0], at[1]) > reach * reach:
			d.basin_ticks = 0
			continue
		d.basin_ticks += 1
		if d.basin_ticks < int(conf.get("channel", 45)):
			continue
		d.basin_ticks = 0
		emit({"type": "device", "id": String(dv.get("id", "")), "kind": "basin", "state": "used", "slot": d.slot})
		var rite := String(conf.get("rite", ""))
		var why := _rite_refused(d, rite)
		if not why.is_empty():
			emit({"type": "rite_refused", "slot": d.slot, "rite": rite, "why": why})
			continue
		_lose_hp(d, int(conf.get("damage", 40)), -1, "basin", true)
		if d.alive():
			_take_rite(d, rite)


## The forge's drop-hammer: it falls every 300 ticks of the rift's clock after a 36-tick warning; a
## delver on its tile when it lands takes a 52 physical hit (armour, not Guard; a roll avoids it and the
## rite alike) and, standing after it, takes its rite on the same terms as the basin's.
func _step_anvil(dv: Dictionary) -> void:
	var conf := device("anvil")
	var every := int(conf.get("every", 300))
	var clock := rift_clock()
	var warning := int(conf.get("warning", 36))
	if clock > 0 and (clock + warning) % every == 0:
		# P10: the drop-hammer's warning, `open` (raised) with its ticks, then its strike, `used`.
		emit({"type": "device", "id": String(dv.get("id", "")), "kind": "anvil", "state": "open", "slot": -1, "ticks": warning})
	if clock == 0 or clock % every != 0:
		return
	emit({"type": "device", "id": String(dv.get("id", "")), "kind": "anvil", "state": "used", "slot": -1})
	var at := _device_xy(dv)
	for d in delvers:
		if not d.alive() or Geo.dist2_px(d.x, d.y, at[0], at[1]) > (Grid.TILE / 2) * (Grid.TILE / 2):
			continue
		if d.immune():
			emit({"type": "dodged", "slot": d.slot, "by": -1})
			continue
		var rite := String(conf.get("rite", ""))
		var why := _rite_refused(d, rite)
		_lose_hp(d, Combat.armoured(int(conf.get("damage", 52)), d.armour_pr()), -1, "anvil", false, {"dtype": String(conf.get("type", "blunt")), "class": "heavy"})
		if not why.is_empty():
			emit({"type": "rite_refused", "slot": d.slot, "rite": rite, "why": why})
		elif d.alive():
			_take_rite(d, rite)


## Why a rite is refused (Rift - The Iron Barrow): never in a sealed rift; once per character; one a
## visit; within the 180 bp cap. "" when it may be taken.
func _rite_refused(d: Delver, rite: String) -> String:
	if sealed():
		return "sealed"
	if (d.sheet.get("rites", []) as Array).has(rite) or d.rites_run.has(rite):
		return "held"
	if d.rite_visit:
		return "visit"
	var bp := int(Content.table("rites").get(rite, {}).get("bp", 0))
	for rt: Variant in (d.sheet.get("rites", []) as Array) + d.rites_run:
		bp += int(Content.table("rites").get(String(rt), {}).get("bp", 0))
	if bp > Budget.RITES_CAP:
		return "cap"
	return ""


func _take_rite(d: Delver, rite: String) -> void:
	d.rites_run.append(rite)
	d.rite_visit = true
	var hp := d.hp
	d.recompute()
	d.hp = mini(hp, d.max_hp)
	emit({"type": "rite", "slot": d.slot, "rite": rite})


## The devices view (C1 M4): {id, kind, x, y, state} for the rift's devices.
func devices_view() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for dv: Dictionary in (rift.get("map", {}) as Dictionary).get("devices", []):
		out.append({"id": String(dv.get("id", "")), "kind": String(dv.get("kind", "")), "x": int(dv["x"]) * Grid.TILE + Grid.TILE / 2,
				"y": int(dv["y"]) * Grid.TILE + Grid.TILE / 2, "state": ""})
	if not crack.is_empty() and bool(crack["seen"]):
		# The cracked wall shows once noticed: shut, then broken.
		out.append({"id": CRACK_ID, "kind": CRACK_ID, "x": int(crack["x"]) * Grid.TILE + int(crack["w"]) * Grid.TILE / 2,
				"y": int(crack["y"]) * Grid.TILE + int(crack["h"]) * Grid.TILE / 2,
				"state": "broken" if int(crack["damage"]) >= int(device(CRACK_ID).get("hp", 60)) else "shut"})
	return out


## The Shaft's lamps (Rift - The Verdigris Shaft): one from the rack for each delver as the party
## comes in, 5,400 ticks of oil; refilled at a keg (30 ticks still); in the arena shuttered or opened
## with 10 ticks of Interact (a shuttered lamp gives no light and burns no oil).
func _issue_lamps() -> void:
	if not (rift.get("fields", []) as Array).has("dark"):
		return
	var f: Dictionary = Content.table("fields").get("dark", {})
	for d in delvers:
		if d.alive():
			d.lamp_oil = int(f.get("oil", 5400))
			d.lamp_open = true
			d.lamp_out = 0


func _step_lamps(inputs: PackedByteArray) -> void:
	var f: Dictionary = Content.table("fields").get("dark", {})
	var arena := String((rift.get("seal", {}) as Dictionary).get("room", ""))
	for d in delvers:
		if not d.alive() or d.lamp_oil < 0:
			continue
		if d.lamp_lit():
			d.lamp_oil -= 1
			if d.lamp_oil == 0:
				emit({"type": "lamp", "slot": d.slot, "what": "out", "oil": 0})
		if d.lamp_out > 0:
			var in_cloud := clouds.any(func(c: Dictionary) -> bool: return Geo.dist2_px(d.x, d.y, int(c["x"]) << 16, int(c["y"]) << 16) <= int(c["radius"]) * int(c["radius"]))
			d.lamp_out = 1 if in_cloud else d.lamp_out + 1
			if d.lamp_out > RELIGHT_TICKS:
				d.lamp_out = 0             # relit, 30 ticks outside every cloud
				emit({"type": "lamp", "slot": d.slot, "what": "lit", "oil": d.lamp_oil})
		var low := inputs[d.slot * SimInput.SIZE + 2] if d.slot * SimInput.SIZE + 2 < inputs.size() else 0
		var move := inputs[d.slot * SimInput.SIZE] if d.slot * SimInput.SIZE < inputs.size() else 0
		if (low & SimInput.INTERACT) != 0 and move == 0 and _in_room(d.x, d.y, arena) and _keg_beside(d) < 0:
			d.shutter_ticks += 1
			if d.shutter_ticks == int(f.get("shutter", 10)):
				d.lamp_open = not d.lamp_open
				emit({"type": "lamp", "slot": d.slot, "what": "open" if d.lamp_open else "shut", "oil": d.lamp_oil})
		else:
			d.shutter_ticks = 0
	var kept: Array[Dictionary] = []
	for c in clouds:
		if tick < int(c["until"]):
			kept.append(c)
	clouds = kept


func _keg_beside(d: Delver) -> int:
	var map: Dictionary = rift.get("map", {})
	var devs: Array = map.get("devices", [])
	for k in devs.size():
		var dv: Dictionary = devs[k]
		if String(dv.get("kind", "")) == "oil_keg":
			var at := _device_xy(dv)
			var reach := int(device("oil_keg").get("reach", 24))
			if Geo.dist2_px(d.x, d.y, at[0], at[1]) <= reach * reach:
				return k
	return -1


func _step_keg(dv: Dictionary, inputs: PackedByteArray) -> void:
	var conf := device("oil_keg")
	var at := _device_xy(dv)
	var reach := int(conf.get("reach", 24))
	for d in delvers:
		var low := inputs[d.slot * SimInput.SIZE + 2] if d.slot * SimInput.SIZE + 2 < inputs.size() else 0
		var move := inputs[d.slot * SimInput.SIZE] if d.slot * SimInput.SIZE < inputs.size() else 0
		if not d.alive() or d.lamp_oil < 0 or (low & SimInput.INTERACT) == 0 or move != 0 or Geo.dist2_px(d.x, d.y, at[0], at[1]) > reach * reach:
			continue
		d.keg_ticks += 1
		if d.keg_ticks >= int(conf.get("channel", 30)):
			d.keg_ticks = 0
			d.lamp_oil = int(conf.get("oil", 5400))
			emit({"type": "lamp", "slot": d.slot, "what": "filled", "oil": d.lamp_oil})


## A Blackdamp cloud: inside it a lamp goes out and loses 600 ticks of oil, and the delver takes light
## poison; it relights 30 ticks after leaving every cloud.
func blackdamp_cloud(x: int, y: int, mv: Dictionary) -> void:
	clouds.append({"id": _next_id, "x": x >> 16, "y": y >> 16, "radius": int(mv.get("radius", 32)), "until": tick + int(mv.get("cloud", 300))})
	emit({"type": "cloud", "id": _next_id, "x": x >> 16, "y": y >> 16, "radius": int(mv.get("radius", 32)), "ticks": int(mv.get("cloud", 300))})
	_next_id += 1


func _step_clouds() -> void:
	if clouds.is_empty():
		return
	for d in delvers:
		if not d.alive():
			continue
		for c in clouds:
			if Geo.dist2_px(d.x, d.y, int(c["x"]) << 16, int(c["y"]) << 16) <= int(c["radius"]) * int(c["radius"]):
				if d.lamp_oil > 0 and d.lamp_out == 0:
					d.lamp_oil = maxi(0, d.lamp_oil - BLACKDAMP_OIL)
					d.lamp_out = 1
					emit({"type": "lamp", "slot": d.slot, "what": "out", "oil": d.lamp_oil})
				if not d.st.has("poison") and not d.st.has("heavy_poison"):
					_afflict(d, "poison", 60, String(c.get("kind", "")))
				break


const BLACKDAMP_OIL := 600
const RELIGHT_TICKS := 30


## Hunger (Light and Hunger): 1 satiety a 30 ticks; Hungry at 250 or less, Starving at 0 (1 fixed
## damage a 90 ticks, never below 1 HP). Natural regeneration: REG HP every 300 ticks fed, 600
## hungry, none starving; a quarter of it while any monster has the delver in its table.
func _step_hunger(d: Delver) -> void:
	if tick > 0 and tick % Delver.SATIETY_EVERY == 0:
		d.satiety = maxi(0, d.satiety - 1)
	var state := 2 if d.satiety == 0 else (1 if d.satiety <= Delver.HUNGRY_AT else 0)
	if state != d.hunger:
		d.hunger = state
		emit({"type": "hunger", "slot": d.slot, "state": ["fed", "hungry", "starving"][state]})
	if d.hunger == 2 and tick > 0 and tick % Delver.STARVING_EVERY == 0 and d.hp > 1:
		_lose_hp(d, 1, -1, "starvation", true)
	var every: int = [300, 600, 0][d.hunger]
	var reg := maxi(0, d.stat("REG"))
	if every > 0 and reg > 0 and tick > 0 and tick % every == 0 and d.hp < d.max_hp:
		var fighting := monsters.any(func(m: Monster) -> bool: return m.alive() and m.in_table(d.slot))
		var div := 4
		for tb in d.passives_of("troll_regen"):
			div = int(tb.get("combat_div", 2))   # Trollblood: in-combat REG halved, not quartered
		if tick >= d.regen_stop:
			d.hp = mini(d.max_hp, d.hp + (reg / div if fighting else reg))


## A press of ITEM_1 or ITEM_2 (Consumables and Tools): the button's stack is used. A draught roots
## its drinker for its stagger (less 1 tick a 10 PAIN, to its floor) and is refused for 900 ticks
## after another; a ration, an antidote or a bandage is a still channel; a flare is thrown at once.
func _start_use(d: Delver, b: int, move: int, aim: int) -> void:
	var id := d.buttons[b - 1]
	if not Content.relic(id).is_empty():
		_use_relic(d, b)
		return
	if String(Content.item(id).get("kind", "")) == "phial":
		_use_phial(d, b, move)
		return
	var def := Content.item(id)
	if id.is_empty() or d.held_count(id) == 0:
		emit({"type": "use_refused", "slot": d.slot, "item": id, "why": "none_left"})
		return
	var kind := String(def.get("kind", ""))
	if kind == "draught" and tick < d.draught_ready:
		emit({"type": "use_refused", "slot": d.slot, "item": id, "why": "draught_wait"})
		return
	if int(def.get("still", 0)) == 1 and move != 0:
		emit({"type": "use_refused", "slot": d.slot, "item": id, "why": "moving"})
		return
	if def.has("throw"):
		d.spend_item(id)
		var reach := int(def.get("throw", 160))
		var fx := clampi((d.x >> 16) + (Fx.mul(Geo.cos_u(aim), reach << 16) >> 16), 0, arena_w)
		var fy := clampi((d.y >> 16) + (Fx.mul(Geo.sin_u(aim), reach << 16) >> 16), 0, arena_h)
		flares.append({"id": _next_id, "slot": d.slot, "x": fx, "y": fy, "lands": tick + int(def.get("land", 15)),
				"until": tick + int(def.get("land", 15)) + int(def.get("lasts", 600)), "def": id})
		_next_id += 1
		emit({"type": "use", "slot": d.slot, "item": id, "button": b})
		return
	d.using = id
	d.use_button = b
	if kind == "draught":
		d.use_ticks = maxi(int(def.get("stagger_floor", 0)), int(def.get("stagger", 30)) - maxi(0, d.stat("PAIN")) / 10)
		d.draught_ready = tick + d.use_ticks + Delver.DRAUGHT_WAIT
	else:
		d.use_ticks = int(def.get("use_ticks", 30))


## One tick of a use or a rummage. A still channel breaks if the delver moves; damage breaks either
## (in _lose_hp). True while a draught's stagger holds the delver.
func _step_use(d: Delver, move: int) -> bool:
	if d.rummage_ticks > 0:
		if move != 0:
			d.rummage_ticks = 0
			d.rummage_button = 0
			return false
		d.rummage_ticks -= 1
		if d.rummage_ticks == 0:
			_finish_rummage(d)
		return false
	var def := Content.item(d.using)
	var draught := String(def.get("kind", "")) == "draught"
	if not draught and move != 0:
		emit({"type": "use_refused", "slot": d.slot, "item": d.using, "why": "moving"})
		d.using = ""
		d.use_ticks = 0
		return false
	d.use_ticks -= 1
	if d.use_ticks <= 0 and String(def.get("kind", "")) == "phial":
		d.using = ""
		_fill_phial(d)
		return false
	if d.use_ticks <= 0:
		var id := d.using
		d.using = ""
		d.spend_item(id)
		if def.has("heal"):
			var amount := int(def["heal"]) * (100 + clampi(d.stat("RST"), 0, Delver.RST_CAP)) / 100
			d.hp = mini(d.max_hp, d.hp + amount * d.st.healing_pct() / 100)
		if def.has("soul"):
			d.soul100 = mini(d.max_soul * 100, d.soul100 + int(def["soul"]) * 100)
		if def.has("satiety"):
			d.satiety = mini(Delver.SATIETY_MAX, d.satiety + int(def["satiety"]))
		for cure: String in def.get("cures", []):
			d.st.clear(cure)
		var lighten := String(def.get("lighten", ""))
		if not lighten.is_empty() and d.st.has(lighten):
			d.st.clear(lighten)
			d.afflict("poison", int(Status.row("poison").get("base", 150)), "")
		emit({"type": "use", "slot": d.slot, "item": id, "button": d.use_button})
	return draught


## A rummage ends: the next stack in pack order not on the other button moves onto this one.
func _finish_rummage(d: Delver) -> void:
	var b := d.rummage_button
	d.rummage_button = 0
	var other := d.buttons[2 - b]
	var start := -1
	for k in d.pack.size():
		if String(d.pack[k]["id"]) == d.buttons[b - 1]:
			start = k
	for step in range(1, d.pack.size() + 1):
		var it: Dictionary = d.pack[(start + step) % d.pack.size()] if start >= 0 else d.pack[(step - 1) % d.pack.size()]
		var kind := String(Content.item(String(it["id"])).get("kind", ""))
		var phials := kind == "phial" and (int(it["count"]) > 0 or _filled_phial(d) != null)
		if String(it["id"]) != other and (int(it["count"]) > 0 or phials) and (["consumable", "draught"].has(kind) or phials):
			d.buttons[b - 1] = String(it["id"])
			emit({"type": "rummage", "slot": d.slot, "button": b, "item": String(it["id"])})
			return


## The torch from the belt (Light and Hunger): Interact held still for 30 ticks, away from anything
## else to interact with, lights it (the first lighting spends one torch, which burns for the Bell)
## or puts it out.
func _step_torch(d: Delver, move: int, low: int) -> void:
	var holding := (low & SimInput.INTERACT) != 0 and move == 0
	if holding and (d.torch_burning or d.held_count("torch") > 0) and not _beside_interactable(d):
		d.torch_hold += 1
		if d.torch_hold >= Delver.TORCH_TICKS:
			d.torch_hold = 0
			if not d.torch_lit and not d.torch_burning:
				d.spend_item("torch")
				d.torch_burning = true
			d.torch_lit = not d.torch_lit
			emit({"type": "light", "slot": d.slot, "what": "torch_lit" if d.torch_lit else "torch_out", "x": d.x >> 16, "y": d.y >> 16})
	else:
		d.torch_hold = 0


## True when a trap, the mouth or an orb lies within 24 px: Interact means them first.
func _beside_interactable(d: Delver) -> bool:
	var r := Trap.BESIDE_PX * Trap.BESIDE_PX
	for t in traps:
		if t.seen and t.state == Trap.ARMED and Geo.dist2_px(d.x, d.y, t.x(), t.y()) <= r:
			return true
	if mouth_open and rift_now == 0 and Geo.dist2_px(d.x, d.y, int(opening["x"]) << 16, int(opening["y"]) << 16) <= MOUTH_PX * MOUTH_PX:
		return true
	if d.lamp_oil >= 0 or _keg_beside(d) >= 0:
		return true                        # in the Shaft the lamp replaces the torch
	if d.absorb_orb >= 0 or _orb_to_hold(d) != null:
		return true                        # an orb's hold takes Interact first (T-111)
	return _chest_beside(d) != null or _remains_beside(d) != null or _font_beside(d) >= 0 or (_offering_of(d) != "" and _stele_beside(d)) or (_lordstone_of(d) != null and _anchor_beside(d) >= 0)


## Flares (Light and Hunger): one lands 15 ticks after the throw and lights 240 px for 600 ticks;
## on landing every monster within 320 px that is not in a fight walks to it.
func _step_flares() -> void:
	var kept: Array[Dictionary] = []
	for f in flares:
		if tick >= int(f["until"]):
			continue
		kept.append(f)
		if tick == int(f["lands"]):
			var def := Content.item(String(f["def"]))
			emit({"type": "light", "slot": int(f["slot"]), "what": "flare", "x": int(f["x"]), "y": int(f["y"])})
			var lure := int(def.get("lure", 320))
			for m in monsters:
				if m.alive() and m.state == Monster.ST_IDLE and not m.hidden and Geo.dist2_px(m.x, m.y, int(f["x"]) << 16, int(f["y"]) << 16) <= lure * lure:
					m.last_x = int(f["x"]) << 16
					m.last_y = int(f["y"]) << 16
					m.state = Monster.ST_SEARCH
					m.state_ticks = 0
	flares = kept


## Every light source (C1 lights): each delver's own light, landed flares, lit braziers, and the
## crystals of a lit floor's rooms (a lit place is lit throughout).
func lights() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in delvers:
		if d.alive():
			out.append({"x": d.x >> 16, "y": d.y >> 16, "radius": d.light_px()})
	for f in flares:
		if tick > int(f["lands"]):
			out.append({"x": int(f["x"]), "y": int(f["y"]), "radius": int(Content.item(String(f["def"])).get("light", 240))})
	for z in braziers:
		if z.lit():
			out.append({"x": z.x() >> 16, "y": z.y() >> 16, "radius": BRAZIER_LIGHT_PX})
	return out


const BRAZIER_LIGHT_PX := 96


## True when a point (16.16) is lit (Light and Hunger, distance only): every rift and practice space
## is lit; on a Bell floor, inside a lit room or within any light source's radius.
func is_lit(x: int, y: int) -> bool:
	if (rift.get("fields", []) as Array).has("dark"):
		if tick < lit_until:
			return true                   # Firedamp's blast lights the hall
		for l in lights():
			if Geo.dist2_px(x, y, int(l["x"]) << 16, int(l["y"]) << 16) <= int(l["radius"]) * int(l["radius"]):
				return true
		return false
	if not bell_descent() or rift_now != 0:
		return true
	var px := x >> 16
	var py := y >> 16
	for r: Dictionary in layout.get("rooms", []):
		if bool(r.get("lit", false)) and px >= int(r["x"]) and px < int(r["x"]) + int(r["w"]) and py >= int(r["y"]) and py < int(r["y"]) + int(r["h"]):
			return true
	for l in lights():
		if Geo.dist2_px(x, y, int(l["x"]) << 16, int(l["y"]) << 16) <= int(l["radius"]) * int(l["radius"]):
			return true
	return false


## The kill's noonshard (Monster Drops, Noonshards): its grade's value by the party's shard row;
## a monster that multiplies with the pack pays value x shards% / pack%, the pack's remainder on its
## last kill of that kind; a variant, Named, warden or lord pays its multiple x shards% / 100.
func _drop_shard(m: Monster) -> void:
	var players := delvers.size()
	var grade := clampi(int(m.def.get("grade", 9)), 1, 9)
	var base := Shard.VALUE[grade]
	var shard_pct := 100 + SHARD_K * (players - 1)
	var worth := 0
	if SHARD_MULT.has(m.role):
		worth = base * int(SHARD_MULT[m.role]) / 100 * shard_pct / 100
	else:
		var pack_pct := 100 + PACK_K * (players - 1)
		worth = base * shard_pct / pack_pct
		var same := 0
		var dead := 0
		for o in monsters:
			if o.pack == m.pack and o.kind == m.kind and not o.minion and o.respawned == m.respawned and not SHARD_MULT.has(o.role):
				same += 1
				if not o.alive():
					dead += 1
		if dead == same:
			worth += same * base * shard_pct / pack_pct - same * worth
	if worth <= 0:
		return
	var sh := Shard.drop(_next_id, grade, worth, m.x, m.y, rift_now)
	if grade == STELE_GRADE and not String(m.def.get("stele", "")).is_empty():
		sh.offering = String(m.def["stele"])   # Hidden Pieces: a Stele monster's grade-8 shard is an offering
	# Glint (Mimic Essence): who holds it within its radius of the death, never in a sealed rift.
	if not sealed():
		for d in delvers:
			for p in d.passives_of("shard_glint"):
				var r := int(p.get("radius", 240))
				if d.alive() and Geo.dist2_px(d.x, d.y, m.x, m.y) <= r * r:
					sh.glint |= 1 << d.slot
	shards.append(sh)
	emit({"type": "shard", "id": _next_id, "grade": grade, "value": worth, "x": m.x >> 16, "y": m.y >> 16})
	_next_id += 1


## Noonshards on the ground (Loot Rules, Noonshards): one an eligible member touches within 24 px
## pays every eligible member (alive, not absent) at once: (V + R) / m each, the rest the new R. Each
## share weighs its grade's grams. A shard lies 1,800 ticks.
func _step_shards() -> void:
	var kept: Array[Shard] = []
	for sh in shards:
		sh.ticks_left -= 1
		if sh.ticks_left <= 0:
			continue
		if sh.place != rift_now:
			kept.append(sh)
			continue
		_draw_in(sh)
		var taker := -1
		for d in delvers:
			if d.alive() and not d.absent and Geo.dist2_px(d.x, d.y, sh.x, sh.y) <= Shard.PICKUP_PX * Shard.PICKUP_PX:
				taker = d.slot
				break
		if taker < 0:
			kept.append(sh)
			continue
		if not sh.offering.is_empty():
			# Picked up whole as an offering good, outside the split (C7 M4).
			delvers[taker].add_item("offering_" + sh.offering, 1)
			emit({"type": "shard_pickup", "id": sh.id, "slot": taker, "value": sh.value, "share": 0, "members": 1, "offering": sh.offering})
			continue
		var eligible: Array[Delver] = []
		for d in delvers:
			if d.alive() and not d.absent:
				eligible.append(d)
		var share := (sh.value + shard_rest) / eligible.size()
		shard_rest = (sh.value + shard_rest) - share * eligible.size()
		for d in eligible:
			# №7007 Gambler's Torc: the wearer's share is raised by 20%.
			var got := share * (100 + int(d.relic_def("shard_bet").get("share_pct", 0))) / 100
			if (sh.glint >> d.slot) & 1 == 1:
				for p in d.passives_of("shard_glint"):
					got += share * int(p.get("share_pct", 30)) / 100   # Glint: 30% of the holder's own share
			d.shards += got
			d.shard_grams += Shard.grams_of(sh.grade, got)
		emit({"type": "shard_pickup", "id": sh.id, "slot": taker, "value": sh.value, "share": share, "members": eligible.size()})
	shards = kept


## Every kill of a monster with an essence makes one roll on the loot stream: 0.5% for grades 9
## to 7, 1% for 6 to 4, 2% for 3 to 1, ten times that inside a rift (Essence Drops). Wardens and
## floor lords roll their own loot instead. The orb is anyone's, or in a sealed rift the
## killing blow's, held for the spoils window.
func _essence_roll(m: Monster, killer: Delver) -> void:
	if String(m.def.get("essence", "")).is_empty():
		return
	var grade := int(m.def.get("grade", 9))
	var bp := 50 if grade >= 7 else (100 if grade >= 4 else 200)
	if sealed() or rift_now > 0:
		bp *= RIFT_DROP_MULT
	if rng(Rng.STREAM_LOOT).chance_bp(bp):
		_drop_orb(m, killer.slot if sealed() and killer != null else -1)


## An orb of the monster's essence where it died, lasting 1,800 ticks. Its colour is the
## essence's only colour, or a draw from the loot stream among several.
func _drop_orb(m: Monster, owner: int) -> void:
	var essence := String(m.def.get("essence", ""))
	var colours: Array = Content.essence(essence).get("colours", [])
	if colours.is_empty():
		return
	var colour := String(colours[0] if colours.size() == 1 else colours[rng(Rng.STREAM_LOOT).below(colours.size())])
	if _is_boss(m) and Content.has_warden_form(essence):
		colour = "rainbow"           # a warden of an ordinary kind drops its essence's warden form
	var o := Orb.drop(_next_id, essence, colour, owner, m.x, m.y)
	o.place = rift_now
	_next_id += 1
	o.held = sealed() and spoils_end == 0
	orbs.append(o)
	if not o.held:
		_emit_orb(o)


func _emit_orb(o: Orb) -> void:
	emit({"type": "orb", "id": o.id, "essence": o.essence, "colour": o.colour, "owner": o.owner, "x": o.x, "y": o.y})


## Orbs are absorbed by a hold, then age and lapse at 1,800 ticks. The holds run first, in slot
## order, so a lower slot finishing on the same tick takes a shared orb.
func _step_orbs(inputs: PackedByteArray) -> void:
	for d in delvers:
		_step_absorb_hold(d, inputs)
	for o in orbs:
		if o.held or o.place != rift_now:
			continue
		if o.alive:
			o.ticks_left -= 1
			if o.ticks_left <= 0:
				o.alive = false
	var kept: Array[Orb] = []
	for o in orbs:
		if o.alive:
			kept.append(o)
	orbs = kept


## Absorbing (Essence Rules; C1 as amended by CR-010, P8): a delver an orb is open to touches it and
## holds Interact for Orb.HOLD_TICKS ticks in a row, the first counting. A hit landing on the delver
## (its hit_tick, as for a brazier's channel) or its death cancels the hold with "damage", leaving
## the orb's touch with "moved", letting go of Interact with "released", and the orb lapsing, being
## taken by another or becoming blocked with "gone". An orb the delver cannot take never starts a
## hold, so it shows no prompt and passes through. Runs after the monsters, so this tick's hits count.
func _step_absorb_hold(d: Delver, inputs: PackedByteArray) -> void:
	var at := d.slot * SimInput.SIZE
	var interact := d.alive() and at + SimInput.SIZE <= inputs.size() and SimInput.valid(inputs, at) \
			and (inputs[at + 2] & SimInput.INTERACT) != 0
	if d.absorb_orb >= 0:
		var o: Orb = null
		for k in orbs:
			if k.id == d.absorb_orb:
				o = k
				break
		var why := ""
		if not d.alive() or d.hit_tick == tick:
			why = "damage"
		elif o == null or not o.open_to(d.slot) or o.place != rift_now or not _can_absorb(d, o):
			why = "gone"
		elif not _touches_orb(d, o):
			why = "moved"
		elif not interact:
			why = "released"
		if not why.is_empty():
			emit({"type": "absorb_cancel", "slot": d.slot, "orb": d.absorb_orb, "why": why})
			d.absorb_orb = -1
			d.absorb_ticks = 0
			return
		d.absorb_ticks += 1
		if d.absorb_ticks >= Orb.HOLD_TICKS:
			d.absorb_orb = -1
			d.absorb_ticks = 0
			_absorb(d, o)
		return
	if not interact or d.hit_tick == tick:
		return
	var start := _orb_to_hold(d)
	if start != null:
		d.absorb_orb = start.id
		d.absorb_ticks = 1
		emit({"type": "absorb_start", "slot": d.slot, "orb": start.id})


## The orb a hold by `d` would start on: the first in id order that is on the ground here, open to
## it, touched and takeable, or null.
func _orb_to_hold(d: Delver) -> Orb:
	if not d.alive():
		return null
	for o in orbs:
		if not o.held and o.place == rift_now and o.open_to(d.slot) and _touches_orb(d, o) and _can_absorb(d, o):
			return o
	return null


func _touches_orb(d: Delver, o: Orb) -> bool:
	var touch := Orb.RADIUS + Delver.RADIUS
	return Geo.dist2_px(d.x, d.y, o.x, o.y) <= touch * touch


## Free slots are the delver's level; slots are filled by the sheet and by this run's orbs.
func free_slot(d: Delver) -> int:
	var filled := {}
	for e: Dictionary in d.sheet.get("essences", []):
		filled[int(e["slot"])] = true
	for e in d.absorbed:
		filled[int(e["slot"])] = true
	for s in d.level:
		if not filled.has(s):
			return s
	return -1


## The checks of Essence Rules, in order: a free slot, a race the essence allows, and no skill
## the orb would grant already held.
func _can_absorb(d: Delver, o: Orb) -> bool:
	var def := Content.essence(o.essence)
	var races: Array = def.get("races", [])
	if not races.is_empty() and not races.has(d.race_id):
		return false
	if _upgrade_slot(d, o) >= 0:
		return true                  # the one exception to No Duplicates: no free slot needed
	if free_slot(d) < 0:
		return false
	var held := {}
	for e in d.held_essences():
		for skill in _skills(String(e["id"]), String(e["colour"])):
			held[skill] = true
	for skill in _skills(o.essence, o.colour):
		if held.has(skill):
			return false
	return true


## The skill ids an essence grants in a colour: its passive and that colour's actives
## (a rainbow warden essence grants every active it has).
static func _skills(essence: String, colour: String) -> Array[String]:
	var def := Content.essence(essence)
	var out: Array[String] = [_skill_id(def.get("passive", {}))]
	var actives: Dictionary = def.get("actives", {})
	for c: String in actives:
		if c == colour or colour == "rainbow":
			for a: Dictionary in actives[c]:
				out.append(_skill_id(a))
	return out


## A skill's id for No Duplicates (C7 `skill`; its `id` before the field existed).
static func _skill_id(skill: Dictionary) -> String:
	return String(skill.get("skill", skill.get("id", "")))


func _absorb(d: Delver, o: Orb) -> void:
	var grade := int(Content.essence(o.essence).get("grade", 9))
	var up := _upgrade_slot(d, o)
	if up >= 0:
		# Upgrading (Warden and Floor-Lord Essences): the rainbow orb replaces the slot's normal
		# version in place, its line and every active; this run's own entry changes colour, a
		# sheet slot gains an entry naming it (C11 M4).
		var done := false
		for e in d.absorbed:
			if int(e["slot"]) == up:
				e["colour"] = o.colour
				e["grade"] = grade
				done = true
		if not done:
			d.absorbed.append({"slot": up, "id": o.essence, "colour": o.colour, "grade": grade})
		d.lines_due = true
		o.alive = false
		emit({"type": "upgrade", "slot": d.slot, "essence": o.essence, "index": up})
		return
	var index := free_slot(d)
	d.absorbed.append({"slot": index, "id": o.essence, "colour": o.colour, "grade": grade})
	d.lines_due = true
	o.alive = false
	emit({"type": "absorb", "slot": d.slot, "essence": o.essence, "colour": o.colour, "index": index})


## The slot a rainbow orb would upgrade: one holding the normal version of the same essence (its
## warden form exists), else -1.
func _upgrade_slot(d: Delver, o: Orb) -> int:
	if o.colour != "rainbow" or not Content.has_warden_form(o.essence):
		return -1
	for e in d.held_essences():
		if String(e["id"]) == o.essence and String(e["colour"]) != "rainbow":
			return int(e["slot"])
	return -1


## The spoils window opens: every held orb and item appears beside its owner (orbs to the east,
## items to the west), or lapses if its owner fell.
func _release_spoils() -> void:
	for it in items:
		if not it.held:
			continue
		it.held = false
		if it.owner < 0 or not delvers[it.owner].alive():
			it.on_ground = false
			continue
		var owner_d := delvers[it.owner]
		it.x = maxi(owner_d.x - (SPOILS_OFFSET_PX << 16), ItemDrop.RADIUS << 16)
		it.y = owner_d.y
		emit({"type": "item", "id": it.id, "item": it.item, "owner": it.owner, "x": it.x, "y": it.y})
	for o in orbs:
		if not o.held:
			continue
		o.held = false
		if o.owner < 0 or not delvers[o.owner].alive():
			o.alive = false
			continue
		var d := delvers[o.owner]
		o.x = mini(d.x + (SPOILS_OFFSET_PX << 16), (arena_w << 16) - (Orb.RADIUS << 16))
		o.y = d.y
		_emit_orb(o)


## XP lands at once; a threshold crossed opens a slot and its soul power on this tick.
## Health is not refilled. Soul power rises by what the level adds, to the new maximum.
func _gain_xp(d: Delver, amount: int, why: String) -> void:
	if amount <= 0 or d.absent:        # an absent slot earns no XP (C13, Parties and Tether rule 11)
		return
	d.xp += amount
	emit({"type": "xp", "slot": d.slot, "amount": amount, "why": why})
	var reached := Delver.level_for(d.xp)
	while d.level < reached:
		d.level += 1
		var max_before := d.max_soul
		d.max_soul = Delver.BASE_SOUL + d.stat("SOUL") + Delver.level_soul(d.level)
		d.soul100 += (d.max_soul - max_before) * 100
		emit({"type": "level", "slot": d.slot, "level": d.level})


## Rear Arc: x125% from a monster's rear half. Steady Aim: x115% on a target more than 96 px away.
func _passive_pct(d: Delver, m: Monster) -> int:
	# A damage bonus of kind bonus_damage: "behind" a monster's rear half, or "beyond" a range.
	for p in d.passives_of("bonus_damage"):
		match String(p.get("when", "")):
			"behind":
				if Geo.angle_diff(m.aim, Geo.heading(m.x, m.y, d.x, d.y)) > Delver.GUARD_FRONT:
					return int(p.get("damage_pct", 100))
			"beyond":
				var r := int(p.get("range", 96))
				if Geo.dist2_px(d.x, d.y, m.x, m.y) > r * r:
					return int(p.get("damage_pct", 100))
	return 100


# ------------------------------------------------------------------ essences

## The bar place a Q, E or C press asks for (the second page while SKILL_PAGE is held), or -1.
func _bar_pressed(_d: Delver, pressed_low: int, high: int) -> int:
	var page := 3 if (high & SimInput.SKILL_PAGE) != 0 else 0
	for k in Delver.BAR_KEYS.size():
		if (pressed_low & Delver.BAR_KEYS[k]) != 0:
			return page + k
	return -1


## An essence active from the bar: it needs its full soul cost and a finished cooldown; both are
## paid on its first active tick, which for every slice active is the press.
func _use_essence_active(d: Delver, place: int, aim: int) -> bool:
	if place >= d.bar.size() or d.bar_cd[place] > 0:
		return false
	var a: Dictionary = d.bar[place]["active"]
	var cost := int(a.get("cost", 0))
	if d.soul100 < cost * 100:
		return false
	if not _cast(d, a, 0, aim):
		return false
	d.soul100 -= cost * 100
	d.bar_cd[place] = int(a.get("cooldown", 0)) * (100 - cooldown_cut(d)) / 100
	emit({"type": "active", "slot": d.slot, "id": String(a.get("id", "")), "aim": aim})
	return true


## Lunge (64 px in 8 ticks, stops at the first enemy or wall, 150% to it) and Glacier Charge
## (96 px in 12 ticks, 200% to each enemy on the line once, knockback 32 px). Neither is immune.
func _dash_tick(d: Delver, charge: bool) -> void:
	var a := d.dash_def
	var n := int(a.get("ticks", 8))
	var gone := (int(a.get("distance", 64)) * d.state_ticks / n) << 16
	var nx := d.dash_from_x + Fx.mul(Geo.cos_u(d.dash_dir), gone)
	var ny := d.dash_from_y + Fx.mul(Geo.sin_u(d.dash_dir), gone)
	var r := Delver.RADIUS << 16
	var stopped := nx < r or ny < r or nx > (arena_w << 16) - r or ny > (arena_h << 16) - r \
			or not body_fits(nx, ny, Delver.RADIUS)
	if not stopped:
		d.x = nx
		d.y = ny
	for m in monsters:
		var reach := m.radius + Delver.RADIUS
		if not m.alive() or d.dash_hits.has(m.id) or Geo.dist2_px(d.x, d.y, m.x, m.y) > reach * reach:
			continue
		d.dash_hits.append(m.id)
		_hit_monster(d, m, int(a.get("damage_pct", 100)), true, true, String(a.get("element", "")))
		if a.has("status") and m.alive():
			_monster_status(m, String(a["status"]), int(a.get("status_ticks", 60)), d.slot)   # Snowveil Chills
		if not charge:
			stopped = true
			break
		if m.alive() and not m.boss() and m.trait_def("immovable").is_empty():
			var push := int(a.get("knockback", 32)) * maxi(0, 100 - int(m.def.get("wgt", 0))) / 100
			var px := m.x + Fx.mul(Geo.cos_u(d.dash_dir), push << 16)
			var py := m.y + Fx.mul(Geo.sin_u(d.dash_dir), push << 16)
			var mr := m.radius << 16
			px = clampi(px, mr, (arena_w << 16) - mr)
			py = clampi(py, mr, (arena_h << 16) - mr)
			if body_fits(px, py, m.radius):
				m.x = px
				m.y = py
	if stopped or d.state_ticks >= n:
		d.state = Delver.ST_IDLE
		d.state_ticks = 0


## Soft Step: unseen for 90 ticks, threat cleared on every monster; monsters that were chasing
## choose again at once, and with nobody to choose walk to where they last saw the delver.
## Stealth (Goblin Slinger Essence, Burrow Gnome Essence), one code for both: unseen for `ticks`.
## Soft Step clears threat. Stonecloak needs a wall within 32 px and no monster that has the delver
## in its threat table; moving or taking damage ends it, and the attack that ends it is critical.
## False when the conditions refuse it.
func _stealth(d: Delver, a: Dictionary) -> bool:
	var wall := int(a.get("near_wall", 0))
	if wall > 0 and not Ai._near_wall_at(self, d.x, d.y, wall):
		return false
	if int(a.get("untargeted", 0)) == 1:
		for m in monsters:
			if m.alive() and (m.target == d.slot or m.in_table(d.slot)):
				return false
	if int(a.get("clears_threat", 1)) == 1:
		_soft_step(d, int(a.get("ticks", 90)))
	else:
		d.unseen_ticks = int(a.get("ticks", 90))
	d.cloaked = int(a.get("breaks_on_move", 0)) == 1
	d.cloak_opener = int(a.get("opener_crit", 0)) == 1
	return true


func _soft_step(d: Delver, ticks: int) -> void:
	d.unseen_ticks = ticks
	for m in monsters:
		m.threat[d.slot] = 0
		if m.target == d.slot and m.state != Monster.ST_WINDUP and m.state != Monster.ST_ACTIVE:
			m.target = Ai.rechoose(self, m)
			if m.target < 0 and m.state == Monster.ST_ENGAGE:
				m.state = Monster.ST_SEARCH
				m.state_ticks = 0


## Unseen ends. An attack that ends a Stonecloak is critical (`by_attack`).
func _end_unseen(d: Delver, by_attack: bool = false) -> void:
	if d.unseen_ticks > 0:
		if by_attack and d.cloak_opener:
			d.opener = true
		d.unseen_ticks = 0
		d.cloaked = false
		d.cloak_opener = false
		emit({"type": "seen", "slot": d.slot})


## Monsters' damage over time (Status Effects): each pulse is fixed damage; removed damage is
## the threat of the delver who applied it, and a kill is theirs.
func _monster_pulses() -> void:
	var band := int(rift.get("band", 1))
	for m in monsters:
		if not m.alive():
			continue
		for p in m.st.tick(Status.DOTS, band, 0):
			var slot := int(p["slot"])
			var pulse := mini(int(p["amount"]), m.hp)
			m.hp -= pulse
			if slot >= 0:
				m.threat[slot] += pulse
			emit({"type": "hit", "target": m.id, "by": slot, "amount": pulse, "fixed": true})
			if slot >= 0:
				m.last_slot = slot
			m.last_hurt = tick
			_damage_lands(m.st, m.id)
			if m.hp <= 0:
				_monster_downed(m, slot, String(Status.row(String(p["status"])).get("element", "")))
				break


## Bloodscent (Razorhound Essence): the monsters under 50% health within 160 px that `slot`
## sees through darkness. A view for presentation; both slice spaces are lit.
func bloodscent_for(slot: int) -> Array[Monster]:
	var out: Array[Monster] = []
	var d := delvers[slot]
	var reveal := d.passives_of("reveal")
	if reveal.is_empty() or not d.alive():
		return out
	var p := reveal[0]
	var r := int(p.get("range", 160))
	for m in monsters:
		if m.alive() and m.hp * 100 < m.max_hp * int(p.get("below_pct", 50)) and Geo.dist2_px(d.x, d.y, m.x, m.y) <= r * r:
			out.append(m)
	return out


## Arrows fly `speed` px a tick, checked every 2 px, and hit the first living monster (lowest id)
## whose body they enter; they fall at their range or the arena's edge.
func _step_projectiles() -> void:
	for p in projectiles:
		var left := p.speed
		while left > 0:
			var step := mini(Projectile.SUBSTEP_PX, left)
			left -= step
			p.x += Fx.mul(Geo.cos_u(p.dir), step << 16)
			p.y += Fx.mul(Geo.sin_u(p.dir), step << 16)
			p.travelled += step
			if p.monster < 0:
				for m in monsters:
					if m.alive() and not p.pierced.has(m.id) and Geo.dist2_px(p.x, p.y, m.x, m.y) <= m.radius * m.radius:
						_arrow_hits(p, m)
						break
			else:
				for d in delvers:
					if d.alive() and not d.immune() and Geo.dist2_px(p.x, p.y, d.x, d.y) <= Delver.RADIUS * Delver.RADIUS:
						_shot_hits(p, d)
						break
			if not p.alive:
				break
			if p.travelled >= p.range_px or p.x < 0 or p.y < 0 or p.x > (arena_w << 16) or p.y > (arena_h << 16) \
					or grid.blocked(Grid.tile_of(p.x), Grid.tile_of(p.y)):
				p.alive = false
				break
	var flying: Array[Projectile] = []
	for p in projectiles:
		if p.alive:
			flying.append(p)
	projectiles = flying


func _arrow_hits(p: Projectile, m: Monster) -> void:
	p.pierced.append(m.id)
	if p.pierce > 0:
		p.pierce -= 1                # it flies on through
	else:
		p.alive = false
	var d := delvers[p.slot]
	_hit_monster(d, m, p.skill_pct, p.pin, true, p.element, false, p.opener)
	for on_hit in d.passives_of("on_hit"):
		if String(on_hit.get("hits", "")) == "ranged" and m.alive():
			_monster_status(m, String(on_hit.get("status", "")), int(on_hit.get("ticks", 0)), d.slot)
	if not p.riders.is_empty() and m.alive():
		var rider: Dictionary = p.riders.get("normal" if m.role == "normal" else "other", {})
		if not rider.is_empty():
			_monster_status(m, String(rider.get("status", "")), int(rider.get("ticks", 0)), d.slot)


## Applies a monster's hit to a delver (Damage and Armour, a monster hits a delver): dodge
## immunity; armour (PR, or MR for an element); element resistance, capped at 75 and floored at
## -25; then Guard on a hit from the front. True when the hit landed.
func hurt_delver(d: Delver, amount: int, by: Monster, damage_type: String = "slashing", hit_class: String = "light", push: int = -1) -> bool:
	return _hurt(d, amount, by.id, by.kind, by.x, by.y, damage_type, hit_class, push)


func _hurt(d: Delver, amount: int, by_id: int, by_kind: String, from_x: int, from_y: int, damage_type: String,
		hit_class: String = "light", push: int = -1) -> bool:
	if d.immune():
		emit({"type": "dodged", "slot": d.slot, "by": by_id})
		return false
	var element := Sheet.ELEMENTS.has(damage_type)
	amount = Combat.armoured(amount, d.stat("MR") if element else d.armour_pr())
	if element:
		var res := clampi(d.stat("RES_" + damage_type.to_upper()), -25, 75)
		amount = maxi(Combat.MIN_DAMAGE, amount * (100 - res) / 100)
	# Statuses that raise damage taken: hypothermia's cold damage (Damage and Armour step 4).
	if damage_type == "cold":
		amount = amount * int(cold_stage(d).get("cold_taken", 100)) / 100
	d.hit_tick = tick
	# Owned reductions multiply and never pass x0.5 (Damage and Armour step 5).
	var keep := 100
	var key := damage_type if element else "physical"
	for p in d.passives_of("resist"):
		var taken: Dictionary = p.get("taken", {})
		if d.hp * 100 <= d.max_hp * int(p.get("above_pct", 0)):
			continue
		if taken.has(key):
			keep = keep * int(taken[key]) / 100
		elif not element and taken.has(damage_type):
			keep = keep * int(taken[damage_type]) / 100   # by physical type (Cairn Hide)
	keep = keep * (100 - int(d.relic_def("steady").get("taken_pct", 0))) / 100   # №2907: damage taken -5%
	if d.frenzy_ticks > 0:
		keep = keep * int(_active_of(d, "rage_buff").get("taken_pct", 115)) / 100   # Frenzy: +15% taken
	if damage_type == "fire":
		for tb in d.passives_of("troll_regen"):
			d.regen_stop = tick + int(tb.get("fire_stop", 150))   # fire suspends a troll's regeneration
	if d.ward_until > tick:
		var bw := _active_of(d, "ward_next")
		keep = keep * (100 - int(bw.get("pct", 30))) / 100      # Bone Ward: this hit, then it ends
		d.ward_until = 0
	if keep != 100:
		# Owned reductions never pass x0.5; a penalty (Cairn Hide's blunt +15%) applies as it stands.
		amount = maxi(Combat.MIN_DAMAGE, amount * maxi(keep, 50) / 100)
	# The fifth-hit floor, sealed rifts only: a heavy-class hit removes at least max HP / 5.
	if sealed() and hit_class != "light":
		amount = maxi(amount, (d.max_hp + 4) / 5)
	# The quarter floor (The Margin Rule): while a reprieve is unspent, a heavy hit removes at least
	# a quarter of max HP, rounded up.
	if d.reprieve_ready() and hit_class != "light":
		amount = maxi(amount, (d.max_hp + 3) / 4)
	if not Content.monster(by_kind).is_empty():
		forsworn_add(d, 1)                     # the Forsworn Curse: one stack a hit, blocked or not
	if d.guarding and Geo.angle_diff(d.aim, Geo.heading(d.x, d.y, from_x, from_y)) <= Delver.GUARD_FRONT \
			and d.stamina100 >= Delver.GUARD_BLOCK_COST * 100:
		d.blocked_hp += amount - maxi(1, amount / 2)
		amount = maxi(1, amount / 2)
		var cost := Delver.GUARD_BLOCK_COST
		for bc in d.passives_of("block_cheap"):
			cost = int(bc.get("block_cost", 8))     # Braced (Ramhorn Essence)
		_spend(d, cost)
		_wear_slots(d, ["offhand"])            # a shield loses 1 per blocked hit
		emit({"type": "blocked", "slot": d.slot, "by": by_id})
		_lose_hp(d, amount, by_id, by_kind, false, {"dtype": damage_type, "class": hit_class})
		return true
	if hit_class != "light":
		_wear_slots(d, ARMOUR_SLOTS)           # armour loses 1 more per heavy or crushing hit taken
	_lose_hp(d, amount, by_id, by_kind, false, {"dtype": damage_type, "class": hit_class})
	if d.alive():
		_stagger_delver(d, hit_class, from_x, from_y, push)
		_burn_shards(d, hit_class)
	return true


## Raw Mark (Barbarians; C9 M4, C11 rawServed): each tick alive in a Bell descent serves one tick
## of the newest stage's pain. raw_mark tells what is left on the first tick served and 0 when the
## stage sets; from then its packet applies and the stamina cut lifts.
func _serve_raw(d: Delver) -> void:
	if d.raw_served == 0:
		emit({"type": "raw_mark", "slot": d.slot, "left": d.raw_left})
	d.raw_left -= 1
	d.raw_served += 1
	if d.raw_left == 0:
		emit({"type": "raw_mark", "slot": d.slot, "left": 0})
		d.lines_due = true


## Hit-stun and knockback on a delver by the hit's class: the stun less 1 tick per 10 PAIN (at
## most 6), the push along the hit less 1% per WGT (at most 50%); none while steady. A move with
## its own knockback (a Charge) pushes by that instead. A stunned wind-up is lost.
func _stagger_delver(d: Delver, hit_class: String, from_x: int, from_y: int, push: int) -> void:
	if d.steady_ticks > 0 or d.hitstun_ticks > 0:
		return
	var stun := maxi(0, int(Delver.HIT_STUN.get(hit_class, 0)) - mini(maxi(0, d.stat("PAIN")) / 10, 6))
	if d.raw_left > 0 and int(Delver.HIT_STUN.get(hit_class, 0)) > 0:
		stun += int(Status.row("raw_mark").get("hitstun_add", 2))     # Raw Mark: hit-stun taken +2 ticks
	if stun > 0:
		d.hitstun_ticks = stun
		if d.state == Delver.ST_WINDUP:
			d.state = Delver.ST_IDLE
			d.state_ticks = 0
			d.heavy = false
		emit({"type": "status", "target": d.slot, "status": "hitstun", "ticks": stun})
	var px := int(Delver.HIT_PUSH.get(hit_class, 0)) if push < 0 else push
	if px > 0 and d.steady_relic_ticks == 0:
		knock_back(d, Geo.heading(from_x, from_y, d.x, d.y), px)


## Removes health and handles the fall: the delver leaves every threat table and attack slot.
func _lose_hp(d: Delver, amount: int, by_id: int, by_kind: String, fixed: bool, extra: Dictionary = {}) -> void:
	d.hp -= amount
	if amount > 0:
		_damage_lands(d.st, d.slot)
		if d.cloaked:
			_end_unseen(d)
		if d.rummage_ticks > 0:
			d.rummage_ticks = 0
			d.rummage_button = 0
		if d.gear_ticks > 0:
			emit({"type": "gear_change", "slot": d.slot, "piece": d.gear_piece, "done": false, "error": null})
			d.gear_ticks = 0
			d.gear_piece = -1
		if d.using != "" and int(Content.item(d.using).get("breaks_on_damage", 0)) == 1:
			emit({"type": "use_refused", "slot": d.slot, "item": d.using, "why": "damage"})
			d.using = ""
			d.use_ticks = 0
		d.torch_hold = 0
		if d.open_chest >= 0:
			d.open_chest = -1            # damage breaks a chest's opening
			d.open_ticks = 0
		if d.take_remains >= 0:
			d.take_remains = -1          # and a take from remains
			d.take_ticks = 0
		if d.stash_ticks > 0:
			d.stash_ticks = 0            # and the Hidden Hold's channel
			emit({"type": "stash", "slot": d.slot, "what": "broken", "items": []})
	var hit := {"type": "hit", "target": d.slot, "by": by_id, "amount": amount}
	if fixed:
		hit["fixed"] = true
	hit.merge(extra)
	emit(hit)
	if d.hp <= 0 and tick < d.undying_until:
		d.hp = 1                         # Undying Heart's 30 ticks: no fall below 1 HP
	if d.hp > 0:
		return
	if not fixed and d.reprieve_ready():
		_reprieve(d, by_kind)
		return
	d.hp = 0
	d.state = Delver.ST_DEAD
	d.guarding = false
	d.death_tick = tick
	d.death_cause = by_kind
	deaths += 1
	emit({"type": "death", "target": d.slot, "cause": by_kind})
	_leave_remains(d)
	for m in monsters:
		m.threat[d.slot] = 0
		m.table &= ~(1 << d.slot)
		if m.holds_slot == d.slot:
			m.holds_slot = -1
		if m.target == d.slot:
			m.target = Ai.rechoose(self, m)
	d.attackers.clear()
	d.heavy_attacker = -1


## A delver's statuses count down (Status Effects); each pulse of damage over time is fixed
## damage through Guard and armour, after Adaptability.
func _tick_statuses(d: Delver) -> void:
	for p in d.st.tick(Status.ALL, int(rift.get("band", 1)), d.stat("ADP")):
		var amount := int(p["amount"])
		if ["poison", "heavy_poison", "bleeding"].has(String(p["status"])):
			for h in d.passives_of("half_dots"):
				amount = maxi(1, amount * int(h.get("pct", 50)) / 100)   # Bloodless
		_lose_hp(d, amount, -1, String(p["kind"]), true)
		if not d.alive():
			return


## Any damage landing ends the statuses it breaks (Pin), each with an event of 0 ticks.
func _damage_lands(st: Status, target: int) -> void:
	for id in st.on_damage():
		emit({"type": "status", "target": target, "status": id, "ticks": 0})


## A monster's attack lands on a delver (Ai calls this on each active tick it hits).
func monster_hits(d: Delver, m: Monster, atk: Dictionary) -> void:
	var hp_before := d.hp
	# A pull (the Mimic's Tongue) draws the delver in instead of pushing it away.
	if hurt_delver(d, int(atk.get("damage", 10)), m, String(atk.get("type", "slashing")), String(atk.get("hit", "light")), 0 if atk.has("pull") else -1) and d.alive():
		if atk.has("pull"):
			_pull(d, m, int(atk["pull"]))
		_after_delver_hit(d, m, hp_before - d.hp)
		var rider: Dictionary = atk.get("rider", {})
		if not rider.is_empty():
			_afflict(d, String(rider.get("status", "")), int(rider.get("ticks", 0)), m.kind)


func _afflict(d: Delver, status: String, base: int, by: String) -> void:
	var got := d.afflict(status, base, by)
	if int(got[1]) > 0:
		emit({"type": "status", "target": d.slot, "status": String(got[0]), "ticks": int(got[1])})


func _shot_hits(p: Projectile, d: Delver) -> void:
	p.alive = false
	if _hurt(d, p.damage, p.monster, p.kind, p.x - Fx.mul(Geo.cos_u(p.dir), 8 << 16), p.y - Fx.mul(Geo.sin_u(p.dir), 8 << 16), p.damage_type, p.hit_class) \
			and d.alive() and not p.rider.is_empty():
		_afflict(d, p.rider, p.rider_ticks, p.kind)


## A monster's projectile leaves on its first active tick.
func loose_monster_shot(m: Monster, atk: Dictionary) -> void:
	projectiles.append(Projectile.shot(_next_id, m, atk))
	_next_id += 1


## Attack slots (Monster Behaviours rule 9): two per delver, only one holding a heavy. Taken when
## intent begins; monsters act in id order, so free slots go to the lowest id.
func take_slot(m: Monster, d: Delver, atk: Dictionary) -> bool:
	var heavy := String(atk.get("hit", "light")) == "heavy"
	if d.attackers.size() >= Delver.ATTACK_SLOTS or (heavy and d.heavy_attacker >= 0):
		return false
	d.attackers.append(m.id)
	if heavy:
		d.heavy_attacker = m.id
	m.holds_slot = d.slot
	return true


## Frees the attack slot a monster holds (when its recovery begins, or it is staggered or falls).
func free_slot_of(m: Monster) -> void:
	if m.holds_slot < 0:
		return
	var d := delvers[m.holds_slot]
	d.attackers.erase(m.id)
	if d.heavy_attacker == m.id:
		d.heavy_attacker = -1
	m.holds_slot = -1


func lay_snare(m: Monster) -> void:
	snares.append(Snare.lay(_next_id, m, m.def.get("snare", {})))
	snares[-1].laid_at = tick
	_next_id += 1
	emit({"type": "snare", "id": snares[-1].id, "x": m.x, "y": m.y})


## Snares arm, spring on the first delver within their radius (lowest slot), lapse, or are
## disarmed by a delver holding Interact from beside them for their disarm ticks.
func _step_snares(inputs: PackedByteArray) -> void:
	for s in snares:
		if s.laid_at == tick:
			continue
		if s.arm_left > 0:
			s.arm_left -= 1
			continue
		s.life_left -= 1
		if s.owner_slot >= 0:
			for m in monsters:
				if m.alive() and Geo.dist2_px(m.x, m.y, s.x, s.y) <= s.radius * s.radius:
					s.alive = false
					if m.boss():
						_monster_status(m, "numb", s.boss_numb, s.owner_slot)
					else:
						_monster_status(m, "root", s.root, s.owner_slot)
					emit({"type": "snare_sprung", "id": s.id, "monster": m.id})
					break
			if s.alive and s.life_left <= 0:
				s.alive = false
			continue
		# A goblin snare (Hazards): stepped on, it warns for 15 ticks, then roots whoever stands in it.
		if s.spring_left > 0:
			s.spring_left -= 1
			if s.spring_left == 0:
				s.alive = false
				for d in delvers:
					if d.alive() and Geo.dist2_px(d.x, d.y, s.x, s.y) <= s.radius * s.radius:
						_afflict(d, "root", s.root, s.by)
						emit({"type": "snare_sprung", "id": s.id, "slot": d.slot})
						break
			continue
		for d in delvers:
			if d.alive() and Geo.dist2_px(d.x, d.y, s.x, s.y) <= s.radius * s.radius:
				s.spring_left = s.spring
				emit({"type": "snare_triggered", "id": s.id, "slot": d.slot, "ticks": s.spring})
				break
		if s.spring_left > 0:
			continue
		var holder := -1
		for d in delvers:
			var at := d.slot * SimInput.SIZE
			var interact := at + SimInput.SIZE <= inputs.size() and (inputs[at + 2] & SimInput.INTERACT) != 0
			if d.alive() and interact and Geo.dist2_px(d.x, d.y, s.x, s.y) <= Snare.BESIDE_PX * Snare.BESIDE_PX:
				holder = d.slot
				break
		if holder >= 0 and holder == s.disarm_slot:
			s.disarm_ticks += 1
		else:
			s.disarm_slot = holder
			s.disarm_ticks = 1 if holder >= 0 else 0
		if s.disarm_ticks >= s.disarm:
			s.alive = false
			emit({"type": "snare_disarmed", "id": s.id, "slot": holder})
		elif s.life_left <= 0:
			s.alive = false
	var kept: Array[Snare] = []
	for s in snares:
		if s.alive:
			kept.append(s)
	snares = kept


# ------------------------------------------------------------------ world

## Telegraphs are derived from monster state each tick, so they are not part of the hash.
## One per monster in its wind-up, with the locked shape: "cone" (range, arc as a half-angle in
## angle units), "line" (length, width), "circle" (radius, its centre `ahead` px along the aim),
## "projectile" (range) or "snare".
func _build_telegraphs() -> void:
	telegraphs.clear()
	for mk in marks:
		telegraphs.append({"monster": int(mk["by"]), "shape": "circle", "x": int(mk["x"]), "y": int(mk["y"]), "aim": 0,
				"radius": int(mk["radius"]), "elapsed": int(mk["total"]) - (int(mk["land"]) - tick), "total": int(mk["total"]), "hit": "heavy"})
	for m in monsters:
		if m.state == Monster.ST_WINDUP and String(m.def.get("behaviour", "")) == "warden":
			_warden_telegraph(m)
		elif m.state == Monster.ST_WINDUP and String(m.def.get("behaviour", "")) == "lord":
			if not m.l_move.is_empty():
				telegraphs.append(Lord.telegraph(m))
		elif m.state == Monster.ST_WINDUP:
			var atk := m.attack()
			var shape := "snare" if m.attack_index == Monster.ATTACK_SNARE else String(atk.get("shape", "cone"))
			var t := {
				"monster": m.id, "shape": shape, "x": m.lock_x, "y": m.lock_y, "aim": m.aim,
				"elapsed": m.state_ticks, "total": int(atk.get("windup", 12)), "hit": String(atk.get("hit", "")),
			}
			for key: String in ["range", "arc", "length", "width", "radius", "ahead"]:
				if atk.has(key):
					t[key] = int(atk[key])
			telegraphs.append(t)


## The telegraph of a warden's move under way, with its locked shape.
func _warden_telegraph(m: Monster) -> void:
	var phase: Dictionary = (m.def.get("phases", []) as Array)[m.w_phase]
	var entry: Dictionary = phase["rotation"][m.w_act]
	var mv: Dictionary = (m.def.get("moves", {}) as Dictionary).get(String(entry["do"]), {})
	var t := {"monster": m.id, "x": m.lock_x, "y": m.lock_y, "aim": m.aim, "hit": String(mv.get("hit", "heavy")),
			"elapsed": m.w_clock - int(entry["at"]), "total": int(mv.get("telegraph", 0))}
	match String(mv.get("kind", "")):
		"blackdamp":
			t["shape"] = "circle"
			t["radius"] = int(mv.get("radius", 32))
		"adds", "firedamp":
			t["shape"] = "all"
		"verdict":
			t["shape"] = "circle"
			t["radius"] = int(mv.get("radius", 56))
		"volley_line":
			t["shape"] = "line"
			t["length"] = Fx.isqrt(Geo.dist2_px(m.lock_x, m.lock_y, m.w_end_x, m.w_end_y))
			t["width"] = int(mv.get("width", 16))
		"smother", "floe":
			t["shape"] = "circle"
			t["radius"] = int(mv.get("radius", 40))
		"deep_cold":
			t["shape"] = "all"
		"ring":
			t["shape"] = "ring"
			t["radius"] = int(mv.get("outer", 104))
			t["inner"] = int(mv.get("inner", 40))
		"oath":
			var stride := int(mv.get("stride", 30))
			t["shape"] = "all"
			t["elapsed"] = int(t["elapsed"]) - stride
			t["total"] = int(mv.get("channel", 90))
			t["window"] = [int((mv.get("window", [0, 0]) as Array)[0]), int((mv.get("window", [0, 0]) as Array)[1])]
		"cone":
			t["shape"] = "cone"
			t["range"] = int(mv.get("range", 72))
			t["arc"] = int(mv.get("arc", 32))
		"charge":
			t["shape"] = "line"
			t["length"] = Fx.isqrt(Geo.dist2_px(m.lock_x, m.lock_y, m.w_end_x, m.w_end_y)) + m.radius
			t["width"] = int(mv.get("width", 32))
			if m.w_charge_pillar >= 0:
				var c := _pillar_centre(m.w_charge_pillar)
				telegraphs.append({"monster": m.id, "shape": "circle", "x": c[0], "y": c[1], "aim": 0,
						"radius": int((mv.get("shards", {}) as Dictionary).get("radius", 40)), "elapsed": t["elapsed"], "total": t["total"], "hit": "light"})
		"howl":
			t["shape"] = "all"
		_:
			return
	telegraphs.append(t)


## How a run ends (contract C1). A sealed rift: the warden's death sets clearTick, makes the
## outcome "clear" and opens the spoils window, in which no monster acts; the run ends when it
## closes. Reaching the time limit first is an enrage. Any other rift: clearTick is the warden's
## death tick if it has one, and the run ends only at the timer ("timeout") or at a wipe.
## A wipe or an enrage opens no window.
func _check_outcome() -> void:
	if spoils_end != 0:
		if tick >= spoils_end:
			_end()
		return
	if clear_tick == 0:
		var had_boss := false
		var boss_alive := false
		for m in monsters:
			if _is_boss(m):
				had_boss = true
				boss_alive = boss_alive or m.alive()
		if had_boss and not boss_alive:
			clear_tick = tick
	var any_delver := false
	for d in delvers:
		if d.alive():
			any_delver = true
			break
	if not any_delver:
		outcome = OUT_WIPE
		if sealed():
			clear_tick = 0
		_end()
	elif sealed() and clear_tick != 0:
		outcome = OUT_CLEAR
		spoils_end = tick + SPOILS_TICKS
		emit({"type": "spoils", "ticks": SPOILS_TICKS})
		_release_spoils()
	elif not bell_descent() and tick >= (enrage_tick() if sealed() else time_limit):
		outcome = OUT_ENRAGE if sealed() else OUT_TIMEOUT
		_end()


func _end() -> void:
	if sealed():
		for d in delvers:
			_forsworn_leave(d)       # a pool attempt's end is its leaving
	over = true
	emit({"type": "over", "outcome": OUTCOME_NAMES[outcome]})
