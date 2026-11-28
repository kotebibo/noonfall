class_name Floorgen
## A rebuilt floor's compass rose (Seeded Generation, C12), from its row in floors.json: four
## zones or regions (north, east, south, west), each a room walk on its own cells, around a centre,
## and on Floor 1 an outer edge, all on one grid of cells; tiles are 16 px and every corridor or pass
## is straight. Floor 1 - The Lantern Caves: zones of 6 to 8 rooms on 4 x 3 cells of 32 x 20, a
## centre of 5 rooms around the Stele chamber, an outer-edge loop of 8 rooms, 3-tile corridors.
## Floor 2 - The False Sky: regions of 5 glades (28 to 40 by 16 to 24 tiles) on 3 x 2 cells of 44 x
## 28, a single crossroads, no outer edge, 5-tile passes.
##
## Where the notes are silent this is the sim's choice (T-049, T-081, told to the lead):
## - Placement. The centre (a plus of five cells, or one crossroads cell) stands at the floor's
##   `origin`. Each zone is built by the room walk on its own cells, then set beside the centre with
##   one empty row or column between, slid along that side so that its inner room (the room nearest
##   the centre, ties: lowest cell index) shares a column (north, south) or a row (east, west) with
##   the centre's gate on that side: one straight corridor joins them. Floor 1's outer edge has eight
##   rooms at the corners of the grid and beyond each zone, in line with that zone's outer room (the
##   room farthest out), so the loop and its four joins are straight too.
## - A zone's room count is lo + u32le(zone seed bytes 0 to 3) mod (hi - lo + 1), so its layout
##   stream starts with the walk's entry, as in the worked example.
## - A zone's edge rooms are those in its outermost line of cells (or its outer room when that line
##   is empty). Starts are drawn there, and they hold no pack.
## - The rift anchors are the four zones' far rooms, in the order north, east, south, west (C12
##   step 4). The portal is beyond, or on Floor 2 in the outer room of, the zone drawn first from the
##   edge's layout stream.
## Draw order: the zones in order north, east, south, west (each on its own layout stream: the walk,
## then the corridors); the centre (its rooms in cell-index order, its inner corridors, then the
## joins in zone order); the edge (the portal's zone, then on Floor 1 its eight rooms from the
## north-west corner clockwise, the loop and its joins in zone order).

const ZONES: Array[String] = ["north", "east", "south", "west"]
## Floor 1's grid, the defaults of every rose (their values for any other floor are in spec()).
const CW := 32
const CH := 20
const ZONE_COLS := 4
const ZONE_ROWS := 3
const C0 := 7
const R0 := 6
const COLS := 17
const ROWS := 15
## Where a Tethered party stands in its start room: within 48 px of each other (Parties and Tether).
const CLUSTER: Array = [[0, 0], [16, 0], [-16, 0], [0, 16], [0, -16]]
const SINGLE_PACK := 1000        # pack numbers of singles; room packs use their room's id
const ROAM_PACK := 2000          # pack numbers of roaming packs
const CHEST_PACK := 3000         # pack numbers of Mimics, by zone


## The rose of a floors.json row: cells, zone grid, room rule, pass width, centre and ring, and
## the grid's extent, which follows from them.
static func spec(f: Dictionary) -> Dictionary:
	var cell: Array = f.get("cell", [CW, CH])
	var grid: Array = f.get("zone_grid", [ZONE_COLS, ZONE_ROWS])
	var zc := int(grid[0])
	var zr := int(grid[1])
	var plus := String(f.get("centre", "plus")) == "plus"
	var ring := int(f.get("ring", 1)) == 1
	var origin: Array = f.get("origin", [C0, R0])
	var cx0 := int(origin[0])
	var cy0 := int(origin[1])
	var span := 3 if plus else 1
	var cx1 := cx0 + span - 1
	var cy1 := cy0 + span - 1
	var mid_x := cx0 + span / 2
	var mid_y := cy0 + span / 2
	var cols := cx1 + 2 + zc + (2 if ring else 0)
	var rows := cy1 + 2 + zr + (2 if ring else 0)
	return {"cw": int(cell[0]), "ch": int(cell[1]), "zc": zc, "zr": zr, "plus": plus, "ring": ring,
			"cx0": cx0, "cy0": cy0, "cx1": cx1, "cy1": cy1, "mid_x": mid_x, "mid_y": mid_y, "cols": cols, "rows": rows,
			"room_w": f.get("room_w", Rooms.ROOM_W), "room_h": f.get("room_h", Rooms.ROOM_H), "pass": int(f.get("pass", Rooms.CORRIDOR)),
			"ring_n": cy0 - 1 - zr - 2, "ring_s": cy1 + 2 + zr + 1, "ring_w": cx0 - 1 - zc - 2, "ring_e": cx1 + 2 + zc + 1}


## Builds the floor from its seed. Returns {w, h (tiles), cols, rows, rooms: [{id, zone, cell:
## [col, row], local, x, y, w, h (tiles), role, lit, depth}], corridors: [[x, y, w, h]], zones: {zone:
## {rooms, edge, entry, far, inner, outer}}, centre: [ids], ring: [ids], anchors: [ids], portal:
## {zone, room}, stele: id (or -1)}.
static func build(f: Dictionary, floor_seed: PackedByteArray) -> Dictionary:
	var sp := spec(f)
	var cw := int(sp["cw"])
	var ch := int(sp["ch"])
	var lit := int(f.get("dark", 0)) == 0
	var rooms: Array[Dictionary] = []
	var corridors: Array = []
	var zones := {}
	var span: Array = f.get("zone_rooms", [6, 8])
	for z in ZONES:
		var zs := Seeds.child(floor_seed, "zone:" + z)
		var count := int(span[0]) + zs.decode_u32(0) % (int(span[1]) - int(span[0]) + 1)
		var built := Rooms.build({"cols": sp["zc"], "rows": sp["zr"], "rooms": count, "cell_w": cw, "cell_h": ch,
				"room_w": sp["room_w"], "room_h": sp["room_h"], "pass": sp["pass"]}, Rng.stream(zs, Rng.STREAM_LAYOUT))
		var cells: Array = (built["rooms"] as Dictionary).keys()
		cells.sort()
		var inner := _extreme(cells, z, true, sp)
		var outer := _extreme(cells, z, false, sp)
		var off := _zone_offset(z, inner, sp)
		var ids := {}
		var info := {"rooms": [], "edge": [], "entry": -1, "far": -1, "inner": -1, "outer": -1}
		for c: int in cells:
			var r: Dictionary = built["rooms"][c]
			var id := rooms.size()
			ids[c] = id
			rooms.append({"id": id, "zone": z, "cell": [off[0] + c % int(sp["zc"]), off[1] + c / int(sp["zc"])], "local": c,
					"x": int(r["x"]) + off[0] * cw, "y": int(r["y"]) + off[1] * ch, "w": int(r["w"]), "h": int(r["h"]),
					"role": "room", "lit": lit, "depth": int(r["depth"])})
			(info["rooms"] as Array).append(id)
		for k: Array in built["corridors"]:
			corridors.append([int(k[0]) + off[0] * cw, int(k[1]) + off[1] * ch, int(k[2]), int(k[3])])
		info["entry"] = ids[built["entry"]]
		info["far"] = ids[built["far"]]
		# The Cache (Floor 1): the lowest-index spare dead end, or the deepest room but the far room.
		var roles := Rooms.roles(built)
		info["cache"] = -1
		for c: int in cells:
			if String(roles.get(c, "")) == "cache":
				info["cache"] = ids[c]
		info["inner"] = ids[inner]
		info["outer"] = ids[outer]
		for c: int in cells:
			if _outermost_line(c, z, sp):
				(info["edge"] as Array).append(ids[c])
		if (info["edge"] as Array).is_empty():
			(info["edge"] as Array).append(ids[outer])
		rooms[int(info["far"])]["role"] = "far"
		zones[z] = info
	# The centre: a plus of five rooms around the Stele chamber, or one crossroads.
	var crng := Rng.stream(Seeds.child(floor_seed, "zone:centre"), Rng.STREAM_LAYOUT)
	var cx0 := int(sp["cx0"])
	var cy0 := int(sp["cy0"])
	var gates := {}
	var stele := -1
	var centre_ids: Array[int] = []
	if bool(sp["plus"]):
		var plus := {"north": [cx0 + 1, cy0], "west": [cx0, cy0 + 1], "stele": [cx0 + 1, cy0 + 1], "east": [cx0 + 2, cy0 + 1], "south": [cx0 + 1, cy0 + 2]}
		for name: String in ["north", "west", "stele", "east", "south"]:
			var cell: Array = plus[name]
			var r := Rooms.room_in_cell(int(cell[0]), int(cell[1]), cw, ch, crng, sp["room_w"], sp["room_h"])
			var id := rooms.size()
			gates[name] = id
			centre_ids.append(id)
			rooms.append({"id": id, "zone": "centre", "cell": cell, "local": (int(cell[1]) - cy0) * 3 + int(cell[0]) - cx0,
					"x": int(r["x"]), "y": int(r["y"]), "w": int(r["w"]), "h": int(r["h"]),
					"role": "stele" if name == "stele" else "gate", "lit": lit, "depth": 0})
		stele = int(gates["stele"])
		var st: Dictionary = rooms[stele]
		corridors.append(Rooms.corridor(rooms[gates["north"]], st, false, crng, int(sp["pass"])))
		corridors.append(Rooms.corridor(rooms[gates["west"]], st, true, crng, int(sp["pass"])))
		corridors.append(Rooms.corridor(st, rooms[gates["east"]], true, crng, int(sp["pass"])))
		corridors.append(Rooms.corridor(st, rooms[gates["south"]], false, crng, int(sp["pass"])))
	else:
		var r := Rooms.room_in_cell(cx0, cy0, cw, ch, crng, sp["room_w"], sp["room_h"])
		var id := rooms.size()
		centre_ids.append(id)
		rooms.append({"id": id, "zone": "centre", "cell": [cx0, cy0], "local": 0, "x": int(r["x"]), "y": int(r["y"]),
				"w": int(r["w"]), "h": int(r["h"]), "role": "crossroads", "lit": lit, "depth": 0})
		for z in ZONES:
			gates[z] = id
	for z in ZONES:
		corridors.append(_join(rooms[int(zones[z]["inner"])], rooms[gates[z]], z, crng, int(sp["pass"])))
	# The edge: the portal's zone; on Floor 1 eight rooms in a loop, unlit.
	var erng := Rng.stream(Seeds.child(floor_seed, "zone:edge"), Rng.STREAM_LAYOUT)
	var portal_zone := ZONES[erng.below(ZONES.size())]
	var ring: Array[int] = []
	var portal_room := int(zones[portal_zone]["outer"])
	if bool(sp["ring"]):
		var rn := int(sp["ring_n"])
		var rs := int(sp["ring_s"])
		var rw := int(sp["ring_w"])
		var re := int(sp["ring_e"])
		var ring_cells: Array = [
			["corner", [rw, rn]], ["north", [int(rooms[int(zones["north"]["outer"])]["cell"][0]), rn]],
			["corner", [re, rn]], ["east", [re, int(rooms[int(zones["east"]["outer"])]["cell"][1])]],
			["corner", [re, rs]], ["south", [int(rooms[int(zones["south"]["outer"])]["cell"][0]), rs]],
			["corner", [rw, rs]], ["west", [rw, int(rooms[int(zones["west"]["outer"])]["cell"][1])]],
		]
		var beyond := {}
		for entry: Array in ring_cells:
			var cell: Array = entry[1]
			var r := Rooms.room_in_cell(int(cell[0]), int(cell[1]), cw, ch, erng, sp["room_w"], sp["room_h"])
			var id := rooms.size()
			ring.append(id)
			if String(entry[0]) != "corner":
				beyond[String(entry[0])] = id
			rooms.append({"id": id, "zone": "edge", "cell": cell, "local": ring.size() - 1,
					"x": int(r["x"]), "y": int(r["y"]), "w": int(r["w"]), "h": int(r["h"]),
					"role": "edge" if String(entry[0]) == "corner" else "beyond_" + String(entry[0]), "lit": false, "depth": 0})
		for k in ring.size():
			corridors.append(_straight(rooms[ring[k]], rooms[ring[(k + 1) % ring.size()]], erng, int(sp["pass"])))
		for z in ZONES:
			corridors.append(_straight(rooms[int(zones[z]["outer"])], rooms[beyond[z]], erng, int(sp["pass"])))
		portal_room = int(beyond[portal_zone])
	rooms[portal_room]["role"] = "portal"
	var anchors: Array[int] = []
	for z in ZONES:
		anchors.append(int(zones[z]["far"]))
	return {"w": int(sp["cols"]) * cw, "h": int(sp["rows"]) * ch, "cols": sp["cols"], "rows": sp["rows"], "rooms": rooms,
			"corridors": corridors, "zones": zones, "centre": centre_ids, "ring": ring, "anchors": anchors,
			"portal": {"zone": portal_zone, "room": portal_room}, "stele": stele}


## The room nearest the centre (`inner`) or farthest out, by local cell; ties: lowest index.
static func _extreme(cells: Array, z: String, inner: bool, sp: Dictionary) -> int:
	var zc := int(sp["zc"])
	var best := -1
	var best_v := 0
	for c: int in cells:
		var v := 0
		match z:
			"north":
				v = c / zc
			"south":
				v = -(c / zc)
			"west":
				v = c % zc
			"east":
				v = -(c % zc)
		if not inner:
			v = -v
		if best < 0 or v > best_v:
			best = c
			best_v = v
	return best


## True when local cell c is in the zone's outermost line of cells.
static func _outermost_line(c: int, z: String, sp: Dictionary) -> bool:
	var zc := int(sp["zc"])
	var zr := int(sp["zr"])
	match z:
		"north":
			return c / zc == 0
		"south":
			return c / zc == zr - 1
		"west":
			return c % zc == 0
		"east":
			return c % zc == zc - 1
	return false


## A zone's first cell [column, row] in the grid: beside the centre with one cell between, slid so
## that its inner room lines up with the centre's gate on that side.
static func _zone_offset(z: String, inner: int, sp: Dictionary) -> Array[int]:
	var zc := int(sp["zc"])
	var zr := int(sp["zr"])
	var col := inner % zc
	var row := inner / zc
	match z:
		"north":
			return [int(sp["mid_x"]) - col, int(sp["cy0"]) - 1 - zr]
		"south":
			return [int(sp["mid_x"]) - col, int(sp["cy1"]) + 2]
		"west":
			return [int(sp["cx0"]) - 1 - zc, int(sp["mid_y"]) - row]
		_:
			return [int(sp["cx1"]) + 2, int(sp["mid_y"]) - row]


## The corridor from a zone's inner room to the centre's gate on its side.
static func _join(near: Dictionary, gate: Dictionary, z: String, rng: Rng, width: int) -> Array[int]:
	match z:
		"north":
			return Rooms.corridor(near, gate, false, rng, width)
		"south":
			return Rooms.corridor(gate, near, false, rng, width)
		"west":
			return Rooms.corridor(near, gate, true, rng, width)
		_:
			return Rooms.corridor(gate, near, true, rng, width)


## The straight corridor between two rooms that share a row or a column of cells.
static func _straight(a: Dictionary, b: Dictionary, rng: Rng, width: int) -> Array[int]:
	var ac: Array = a["cell"]
	var bc: Array = b["cell"]
	if int(ac[1]) == int(bc[1]):
		return Rooms.corridor(a, b, true, rng, width) if int(ac[0]) < int(bc[0]) else Rooms.corridor(b, a, true, rng, width)
	return Rooms.corridor(a, b, false, rng, width) if int(ac[1]) < int(bc[1]) else Rooms.corridor(b, a, false, rng, width)


## The arrival room after a descent (Floor 2 - The False Sky): the outer room of a region drawn from
## child(floor seed, "start:<party>") among those other than the portal's.
static func arrival(built: Dictionary, floor_seed: PackedByteArray, party_id: String) -> int:
	var rng := Rng.stream(Seeds.child(floor_seed, "start:" + party_id), Rng.STREAM_LAYOUT)
	var others: Array[String] = []
	for z in ZONES:
		if z != String(built["portal"]["zone"]):
			others.append(z)
	return int(built["zones"][others[rng.below(others.size())]]["outer"])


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


## The floor's chests (floors.json chest): one in each zone's Cache room, at its centre, cursed in a
## zone whose row has cursed_chest (Floor 2's barrow chests); each a Mimic when
## below(100) < chest.mimic on child(zone seed, "chest") (Monster Classes and Variants: rare
## strains), the same for every party of the Bell. Returns [{zone, room, x, y, cursed, mimic}].
static func chests(built: Dictionary, f: Dictionary, floor_seed: PackedByteArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var spec: Dictionary = f.get("chest", {})
	if spec.is_empty():
		return out
	for z in ZONES:
		var room := int((built["zones"][z] as Dictionary).get("cache", -1))
		if room < 0:
			continue
		var at := room_centre(built["rooms"][room])
		var rng := Rng.stream(Seeds.child(Seeds.child(floor_seed, "zone:" + z), "chest"), Rng.STREAM_SPAWNS)
		out.append({"zone": z, "room": room, "x": at[0], "y": at[1],
				"cursed": (f.get("zones", {}).get(z, {}) as Dictionary).has("cursed_chest"),
				"mimic": rng.below(100) < int(spec.get("mimic", 2))})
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
