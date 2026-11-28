class_name Floorgen
## A rebuilt floor's compass rose (Floor 1 - The Lantern Caves, Seeded Generation, C12): four
## zones (north, east, south, west) of 6 to 8 rooms on 4 x 3 cells each, a centre of 5 rooms
## around the Stele chamber, and the outer edge, a loop of 8 rooms, all on one grid of 32 x 20
## tile cells (17 x 15 cells; tiles are 16 px). Every corridor is three tiles wide and straight.
##
## Where the notes are silent this is the sim's choice (T-049, told to the lead):
## - Placement. The centre is a plus of five cells at columns 7 to 9, rows 6 to 8, the Stele
##   chamber in its middle. Each zone is built by the room walk on its own 4 x 3 cells, then set
##   beside the centre with one empty row or column between, slid along that side so that its
##   inner room (the room nearest the centre, ties: lowest cell index) shares a column (north,
##   south) or a row (east, west) with the centre's gate on that side: one straight corridor joins
##   them. The outer edge's eight rooms stand at the corners of the grid and beyond each zone, in
##   line with that zone's outer room (the room farthest out), so the loop and its four joins are
##   straight too. Nothing else stands in any corridor's way.
## - A zone's room count is 6 + u32le(zone seed bytes 0 to 3) mod 3, so its layout stream starts
##   with the walk's entry, as in the worked example.
## - A zone's edge rooms are those in its outermost line of cells (or its outer room when that
##   line is empty). Starts are drawn among them, and they hold no pack.
## - The rift anchors are the four zones' far rooms, in the order north, east, south, west (C12
##   step 4). The portal is in the outer-edge room beyond the zone drawn first from the edge's
##   layout stream.
## - Packs. Every other zone room and the centre's four gates spend a budget of pack points from
##   their own room seed, child(zone seed, "room:<i>") with i in cell-index order: 4 or 6 points
##   in a zone, 6 or 8 at the centre (steps of 2), each pick a monster of the zone's list (the
##   centre: every zone's), drawn among those it can afford; then each type's count is scaled by
##   the party (Party Scaling). The Stele chamber and the outer edge hold none.
## Draw order: the zones in order north, east, south, west (each on its own layout stream: the
## walk, then the corridors); the centre (its five rooms in cell-index order, its four inner
## corridors, then the joins in zone order); the edge (the portal's zone, its eight rooms from the
## north-west corner clockwise, the loop, then the joins in zone order).

const ZONES: Array[String] = ["north", "east", "south", "west"]
const CW := 32                   # tiles per cell
const CH := 20
const ZONE_COLS := 4
const ZONE_ROWS := 3
const C0 := 7                    # the centre's cells: columns C0 to C0 + 2, rows R0 to R0 + 2
const R0 := 6
const COLS := 17
const ROWS := 15
const RING_N := 0                # the outer edge's row and column of cells
const RING_S := 14
const RING_W := 0
const RING_E := 16
## Where a Tethered party stands in its start room: within 48 px of each other (Parties and Tether).
const CLUSTER: Array = [[0, 0], [16, 0], [-16, 0], [0, 16], [0, -16]]
const SINGLE_PACK := 1000        # pack numbers of singles; room packs use their room's id
const ROAM_PACK := 2000          # pack numbers of roaming packs


## Builds the floor from its seed. Returns {w, h (tiles), rooms: [{id, zone, cell: [col, row],
## local, x, y, w, h (tiles), role, lit, depth}], corridors: [[x, y, w, h]], zones: {zone: {rooms,
## edge, entry, far, inner, outer}}, centre: [ids], ring: [ids], anchors: [ids], portal: {zone,
## room}, stele: id}.
static func build(f: Dictionary, floor_seed: PackedByteArray) -> Dictionary:
	var rooms: Array[Dictionary] = []
	var corridors: Array = []
	var zones := {}
	var span: Array = f.get("zone_rooms", [6, 8])
	for z in ZONES:
		var zs := Seeds.child(floor_seed, "zone:" + z)
		var count := int(span[0]) + zs.decode_u32(0) % (int(span[1]) - int(span[0]) + 1)
		var built := Rooms.build({"cols": ZONE_COLS, "rows": ZONE_ROWS, "rooms": count, "cell_w": CW, "cell_h": CH},
				Rng.stream(zs, Rng.STREAM_LAYOUT))
		var cells: Array = (built["rooms"] as Dictionary).keys()
		cells.sort()
		var inner := _extreme(cells, z, true)
		var outer := _extreme(cells, z, false)
		var off := _zone_offset(z, inner)
		var ids := {}
		var info := {"rooms": [], "edge": [], "entry": -1, "far": -1, "inner": -1, "outer": -1}
		for c: int in cells:
			var r: Dictionary = built["rooms"][c]
			var id := rooms.size()
			ids[c] = id
			rooms.append({"id": id, "zone": z, "cell": [off[0] + c % ZONE_COLS, off[1] + c / ZONE_COLS], "local": c,
					"x": int(r["x"]) + off[0] * CW, "y": int(r["y"]) + off[1] * CH, "w": int(r["w"]), "h": int(r["h"]),
					"role": "room", "lit": true, "depth": int(r["depth"])})
			(info["rooms"] as Array).append(id)
		for k: Array in built["corridors"]:
			corridors.append([int(k[0]) + off[0] * CW, int(k[1]) + off[1] * CH, int(k[2]), int(k[3])])
		info["entry"] = ids[built["entry"]]
		info["far"] = ids[built["far"]]
		info["inner"] = ids[inner]
		info["outer"] = ids[outer]
		for c: int in cells:
			if _outermost_line(c, z):
				(info["edge"] as Array).append(ids[c])
		if (info["edge"] as Array).is_empty():
			(info["edge"] as Array).append(ids[outer])
		rooms[int(info["far"])]["role"] = "far"
		zones[z] = info
	# The centre: a plus of five rooms, the Stele chamber in its middle.
	var crng := Rng.stream(Seeds.child(floor_seed, "zone:centre"), Rng.STREAM_LAYOUT)
	var plus := {"north": [C0 + 1, R0], "west": [C0, R0 + 1], "stele": [C0 + 1, R0 + 1], "east": [C0 + 2, R0 + 1], "south": [C0 + 1, R0 + 2]}
	var centre := {}
	for name: String in ["north", "west", "stele", "east", "south"]:
		var cell: Array = plus[name]
		var r := Rooms.room_in_cell(int(cell[0]), int(cell[1]), CW, CH, crng)
		var id := rooms.size()
		centre[name] = id
		rooms.append({"id": id, "zone": "centre", "cell": cell, "local": (int(cell[1]) - R0) * 3 + int(cell[0]) - C0,
				"x": int(r["x"]), "y": int(r["y"]), "w": int(r["w"]), "h": int(r["h"]),
				"role": "stele" if name == "stele" else "gate", "lit": true, "depth": 0})
	var st: Dictionary = rooms[centre["stele"]]
	corridors.append(Rooms.corridor(rooms[centre["north"]], st, false, crng))
	corridors.append(Rooms.corridor(rooms[centre["west"]], st, true, crng))
	corridors.append(Rooms.corridor(st, rooms[centre["east"]], true, crng))
	corridors.append(Rooms.corridor(st, rooms[centre["south"]], false, crng))
	for z in ZONES:
		var gate: Dictionary = rooms[centre[z]]
		var near: Dictionary = rooms[int(zones[z]["inner"])]
		corridors.append(_join(near, gate, z, crng))
	# The outer edge: eight rooms in a loop, unlit.
	var erng := Rng.stream(Seeds.child(floor_seed, "zone:edge"), Rng.STREAM_LAYOUT)
	var portal_zone := ZONES[erng.below(ZONES.size())]
	var ring_cells: Array = [
		["corner", [RING_W, RING_N]], ["north", [int(rooms[int(zones["north"]["outer"])]["cell"][0]), RING_N]],
		["corner", [RING_E, RING_N]], ["east", [RING_E, int(rooms[int(zones["east"]["outer"])]["cell"][1])]],
		["corner", [RING_E, RING_S]], ["south", [int(rooms[int(zones["south"]["outer"])]["cell"][0]), RING_S]],
		["corner", [RING_W, RING_S]], ["west", [RING_W, int(rooms[int(zones["west"]["outer"])]["cell"][1])]],
	]
	var ring: Array[int] = []
	var beyond := {}
	for entry: Array in ring_cells:
		var cell: Array = entry[1]
		var r := Rooms.room_in_cell(int(cell[0]), int(cell[1]), CW, CH, erng)
		var id := rooms.size()
		ring.append(id)
		if String(entry[0]) != "corner":
			beyond[String(entry[0])] = id
		rooms.append({"id": id, "zone": "edge", "cell": cell, "local": ring.size() - 1,
				"x": int(r["x"]), "y": int(r["y"]), "w": int(r["w"]), "h": int(r["h"]),
				"role": "edge" if String(entry[0]) == "corner" else "beyond_" + String(entry[0]), "lit": false, "depth": 0})
	for k in ring.size():
		var a: Dictionary = rooms[ring[k]]
		var b: Dictionary = rooms[ring[(k + 1) % ring.size()]]
		corridors.append(_straight(a, b, erng))
	for z in ZONES:
		corridors.append(_straight(rooms[int(zones[z]["outer"])], rooms[beyond[z]], erng))
	rooms[beyond[portal_zone]]["role"] = "portal"
	var anchors: Array[int] = []
	for z in ZONES:
		anchors.append(int(zones[z]["far"]))
	var centre_ids: Array[int] = []
	for name: String in ["north", "west", "stele", "east", "south"]:
		centre_ids.append(int(centre[name]))
	return {"w": COLS * CW, "h": ROWS * CH, "rooms": rooms, "corridors": corridors, "zones": zones, "centre": centre_ids,
			"ring": ring, "anchors": anchors, "portal": {"zone": portal_zone, "room": beyond[portal_zone]},
			"stele": int(centre["stele"])}


## The room nearest the centre (`inner`) or farthest out, by local cell; ties: lowest index.
static func _extreme(cells: Array, z: String, inner: bool) -> int:
	var best := -1
	var best_v := 0
	for c: int in cells:
		var v := 0
		match z:
			"north":
				v = c / ZONE_COLS
			"south":
				v = -(c / ZONE_COLS)
			"west":
				v = c % ZONE_COLS
			"east":
				v = -(c % ZONE_COLS)
		if not inner:
			v = -v
		if best < 0 or v > best_v:
			best = c
			best_v = v
	return best


## True when local cell c is in the zone's outermost line of cells.
static func _outermost_line(c: int, z: String) -> bool:
	match z:
		"north":
			return c / ZONE_COLS == 0
		"south":
			return c / ZONE_COLS == ZONE_ROWS - 1
		"west":
			return c % ZONE_COLS == 0
		"east":
			return c % ZONE_COLS == ZONE_COLS - 1
	return false


## A zone's first cell [column, row] in the grid: beside the centre with one cell between, slid so
## that its inner room lines up with the centre's gate on that side.
static func _zone_offset(z: String, inner: int) -> Array[int]:
	var col := inner % ZONE_COLS
	var row := inner / ZONE_COLS
	match z:
		"north":
			return [C0 + 1 - col, R0 - 1 - ZONE_ROWS]
		"south":
			return [C0 + 1 - col, R0 + 4]
		"west":
			return [C0 - 1 - ZONE_COLS, R0 + 1 - row]
		_:
			return [C0 + 4, R0 + 1 - row]


## The corridor from a zone's inner room to the centre's gate on its side.
static func _join(near: Dictionary, gate: Dictionary, z: String, rng: Rng) -> Array[int]:
	match z:
		"north":
			return Rooms.corridor(near, gate, false, rng)
		"south":
			return Rooms.corridor(gate, near, false, rng)
		"west":
			return Rooms.corridor(near, gate, true, rng)
		_:
			return Rooms.corridor(gate, near, true, rng)


## The straight corridor between two rooms that share a row or a column of cells.
static func _straight(a: Dictionary, b: Dictionary, rng: Rng) -> Array[int]:
	var ac: Array = a["cell"]
	var bc: Array = b["cell"]
	if int(ac[1]) == int(bc[1]):
		return Rooms.corridor(a, b, true, rng) if int(ac[0]) < int(bc[0]) else Rooms.corridor(b, a, true, rng)
	return Rooms.corridor(a, b, false, rng) if int(ac[1]) < int(bc[1]) else Rooms.corridor(b, a, false, rng)


## The centre of a room in pixels.
static func room_centre(r: Dictionary) -> Array[int]:
	return [(int(r["x"]) + int(r["w"]) / 2) * Grid.TILE, (int(r["y"]) + int(r["h"]) / 2) * Grid.TILE]


## Start points per slot (Parties and Tether, C12). A Tethered party draws one edge room of slot
## 0's zone from child(floor seed, "start:<party>") and stands within 48 px; otherwise each slot
## draws an edge room of its own zone from child(floor seed, "start:<party>:<slot>").
static func starts(built: Dictionary, floor_seed: PackedByteArray, party_id: String, zones_of: Array, tether: bool) -> Array:
	var out: Array = []
	var zones: Dictionary = built["zones"]
	if tether:
		var rng := Rng.stream(Seeds.child(floor_seed, "start:" + party_id), Rng.STREAM_LAYOUT)
		var edge: Array = zones[String(zones_of[0])]["edge"]
		var at := room_centre(built["rooms"][int(edge[rng.below(edge.size())])])
		for slot in zones_of.size():
			out.append({"x": at[0] + int(CLUSTER[slot][0]), "y": at[1] + int(CLUSTER[slot][1]), "room": -1})
		return out
	for slot in zones_of.size():
		var rng := Rng.stream(Seeds.child(floor_seed, "start:%s:%d" % [party_id, slot]), Rng.STREAM_LAYOUT)
		var edge: Array = zones[String(zones_of[slot])]["edge"]
		var at := room_centre(built["rooms"][int(edge[rng.below(edge.size())])])
		out.append({"x": at[0], "y": at[1]})
	return out


## Each pack as {kind, x, y, pack} in pixels, rooms in id order (Monster Grades, Party Scaling).
static func packs(built: Dictionary, f: Dictionary, floor_seed: PackedByteArray, players: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var defs: Dictionary = f.get("zones", {})
	var mixed: Array = []
	for z in ZONES:
		for kind: String in (defs.get(z, {}) as Dictionary).get("monsters", []):
			if not mixed.has(kind):
				mixed.append(kind)
	var budget: Array = f.get("budget", [4, 6])
	var centre_budget: Array = f.get("centre_budget", [6, 8])
	for r: Dictionary in built["rooms"]:
		var z := String(r["zone"])
		var list: Array = mixed if z == "centre" else (defs.get(z, {}) as Dictionary).get("monsters", [])
		if z == "edge" or String(r["role"]) == "stele" or list.is_empty():
			continue
		if z != "centre" and (built["zones"][z]["edge"] as Array).has(int(r["id"])):
			continue
		var span: Array = centre_budget if z == "centre" else budget
		var room_seed := Seeds.child(Seeds.child(floor_seed, "zone:" + z), "room:%d" % int(r["local"]))
		var spawns := Rng.stream(room_seed, Rng.STREAM_SPAWNS)
		var points := int(span[0]) + 2 * spawns.below((int(span[1]) - int(span[0])) / 2 + 1)
		var base := {}
		while true:
			var affordable: Array = list.filter(func(kind: String) -> bool: return _points(kind) <= points)
			if affordable.is_empty():
				break
			var pick := String(affordable[spawns.below(affordable.size())])
			base[pick] = int(base.get(pick, 0)) + 1
			points -= _points(pick)
		for kind: String in list:
			for _k in Sim.pack_size(int(base.get(kind, 0)), players):
				var at := _place(r, kind, spawns)
				out.append({"kind": kind, "pack": int(r["id"]), "x": at[0], "y": at[1]})
	# Singles (Floor 1's Slimes, "singly anywhere"): one in each listed region, in a room drawn
	# from child(region seed, "single"): a zone's non-edge rooms, the centre's gates, the edge's.
	var singles: Dictionary = f.get("singles", {})
	var regions: Array = singles.get("regions", [])
	for k in regions.size():
		var region := String(regions[k])
		var rooms: Array = []
		for r: Dictionary in built["rooms"]:
			if String(r["zone"]) != region or String(r["role"]) == "stele":
				continue
			if region != "centre" and region != "edge" and (built["zones"][region]["edge"] as Array).has(int(r["id"])):
				continue
			rooms.append(r)
		if rooms.is_empty():
			continue
		var rng := Rng.stream(Seeds.child(Seeds.child(floor_seed, "zone:" + region), "single"), Rng.STREAM_SPAWNS)
		var room: Dictionary = rooms[rng.below(rooms.size())]
		var at := _place(room, String(singles["kind"]), rng)
		out.append({"kind": String(singles["kind"]), "pack": SINGLE_PACK + k, "x": at[0], "y": at[1]})
	return out


## A monster's spawn point in a room, in pixels: a tile at least 2 inside it; an ambusher on the
## room's edge tiles, beside the rock it hides against (Family - Fey).
static func _place(r: Dictionary, kind: String, rng: Rng) -> Array[int]:
	var tx := int(r["x"]) + 2 + rng.below(int(r["w"]) - 4)
	var ty := int(r["y"]) + 2 + rng.below(int(r["h"]) - 4)
	if String(Content.monster(kind).get("behaviour", "")) == "ambusher":
		match rng.below(4):
			0:
				ty = int(r["y"])
			1:
				tx = int(r["x"]) + int(r["w"]) - 1
			2:
				ty = int(r["y"]) + int(r["h"]) - 1
			_:
				tx = int(r["x"])
	return [tx * Grid.TILE + Grid.TILE / 2, ty * Grid.TILE + Grid.TILE / 2]


## The floor's traps (Hazards): rooms / 3 + floor / 2 in each zone, of the kinds its row lists, and
## in the outer edge of its own list; each in a room (a zone's non-edge rooms; the edge's rooms) and
## on a tile at least 2 inside it, all drawn from child(region seed, "traps"). Returns [{kind, tx,
## ty, room}] in region order.
static func traps(built: Dictionary, f: Dictionary, floor_seed: PackedByteArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var defs: Dictionary = f.get("zones", {})
	var regions: Array = []
	for z in ZONES:
		regions.append([z, (defs.get(z, {}) as Dictionary).get("traps", [])])
	regions.append(["edge", f.get("edge_traps", [])])
	for entry: Array in regions:
		var region := String(entry[0])
		var kinds: Array = entry[1]
		if kinds.is_empty():
			continue
		var rooms: Array = []
		for r: Dictionary in built["rooms"]:
			if String(r["zone"]) != region:
				continue
			if region != "edge" and (built["zones"][region]["edge"] as Array).has(int(r["id"])):
				continue
			rooms.append(r)
		if rooms.is_empty():
			continue
		var count := (rooms.size() + (built["zones"][region]["edge"] as Array).size() if region != "edge" else rooms.size()) / 3 \
				+ int(f.get("number", 1)) / 2
		var rng := Rng.stream(Seeds.child(Seeds.child(floor_seed, "zone:" + region), "traps"), Rng.STREAM_LAYOUT)
		for _k in count:
			var room: Dictionary = rooms[rng.below(rooms.size())]
			var kind := String(kinds[rng.below(kinds.size())])
			out.append({"kind": kind, "room": int(room["id"]), "tx": int(room["x"]) + 2 + rng.below(int(room["w"]) - 4),
					"ty": int(room["y"]) + 2 + rng.below(int(room["h"]) - 4)})
	return out


## A zone's roaming route (Monster Behaviours, Hazards): its rooms in an order drawn from
## child(zone seed, "roam"), and that stream, which later draws each member's kind.
static func roam_route(built: Dictionary, floor_seed: PackedByteArray, zone: String) -> Array:
	var rng := Rng.stream(Seeds.child(Seeds.child(floor_seed, "zone:" + zone), "roam"), Rng.STREAM_SPAWNS)
	var route: Array = (built["zones"][zone]["rooms"] as Array).duplicate()
	for k in range(route.size() - 1, 0, -1):
		var j := rng.below(k + 1)
		var t: int = route[k]
		route[k] = route[j]
		route[j] = t
	return [route, rng]


## A monster's pack points (Monster Grades): 2 unless its row says otherwise.
static func _points(kind: String) -> int:
	return maxi(1, int(Content.monster(kind).get("points", 2)))
