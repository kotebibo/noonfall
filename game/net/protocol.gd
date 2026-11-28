class_name NetProtocol
## The relay protocol of contract C4 in docs/CONTRACTS.md, mirrored by server/src/net/protocol.ts:
## three binary frames and a handful of JSON control messages.
##
##   0x01 INPUT  client -> server  [01][tick u32 LE][4 bytes C2]                    9 bytes
##   0x02 HASH   client -> server  [02][tick u32 LE][first 8 bytes of state hash]  13 bytes
##   0x03 TICK   server -> client  [03][tick u32 LE][players * 4 bytes][mask u8]   6 + 4 * players bytes
##                                 then [salt 4 bytes] if mask bit 6, then [n u8][n stamp records] if bit 7
##
## Mask bits 0 to 4 are the substituted slots and bit 5 is zero, so a frame with bits 5 to 7
## clear is the M1 frame (C4 and C13 as amended for M2).
##
## Ticks count from 1: tick N is the Nth row the relay closed, and a simulation that has applied
## it has `tick == N`. HASH and `over` speak of the state after N rows.
##
## Godot's JSON parser turns every number into a float, so every number read from a message is
## converted to int here, before anything can reach the simulation.

const FRAME_INPUT := 0x01
const FRAME_HASH := 0x02
const FRAME_TICK := 0x03
const INPUT_FRAME_SIZE := 9
const HASH_FRAME_SIZE := 13
## Bytes of the state hash that travel in a HASH frame.
const HASH_PREFIX := 8
## A client reports its state hash every this many ticks, and on the last tick.
const HASH_EVERY := 30
const MASK_SUBSTITUTED := 0x1f
const MASK_SALT := 0x40
const MASK_STAMPS := 0x80
## The stamp kinds a TICK frame's list may carry, and their payload sizes (C13); the salt has its own field.
## 5 lord_wake (C13 M4): lord number, writ byte, on the run's first tick.
const FRAME_STAMPS := {2: 6, 3: 2, 4: 6, 5: 2}


static func encode_input(tick: int, record: PackedByteArray) -> PackedByteArray:
	var out := _frame(FRAME_INPUT, tick)
	out.append_array(record)
	return out


static func encode_hash(tick: int, state_hash: PackedByteArray) -> PackedByteArray:
	var out := _frame(FRAME_HASH, tick)
	out.append_array(state_hash.slice(0, HASH_PREFIX))
	return out


## Reads a TICK frame for a run of `players` slots: {"tick": int, "row": PackedByteArray,
## "mask": int (the substituted slots), "salt": PackedByteArray (4 bytes, or empty), "stamps":
## PackedByteArray (the written stamp records, concatenated)}, or {} when the frame is not a
## valid TICK for that party: an unknown stamp kind or a wrong length is a malformed frame (C13).
static func decode_tick(data: PackedByteArray, players: int) -> Dictionary:
	var size := players * SimInput.SIZE
	if data.size() < 6 + size or data[0] != FRAME_TICK:
		return {}
	var row := data.slice(5, 5 + size)
	for slot in players:
		if not SimInput.valid(row, slot * SimInput.SIZE):
			return {}
	var full := data[5 + size]
	var mask := full & MASK_SUBSTITUTED
	if mask >> players != 0 or full & 0x20 != 0:
		return {}
	var at := 6 + size
	var salt := PackedByteArray()
	if full & MASK_SALT:
		if data.size() < at + 4:
			return {}
		salt = data.slice(at, at + 4)
		at += 4
	var stamps := PackedByteArray()
	if full & MASK_STAMPS:
		if data.size() < at + 1 or data[at] == 0:
			return {}
		var n := data[at]
		at += 1
		var first := at
		for _k in n:
			if data.size() < at + 2 or int(FRAME_STAMPS.get(data[at], -1)) != data[at + 1] or data.size() < at + 2 + data[at + 1]:
				return {}
			at += 2 + data[at + 1]
		stamps = data.slice(first, at)
	if at != data.size():
		return {}
	return {"tick": data.decode_u32(1), "row": row, "mask": mask, "salt": salt, "stamps": stamps}


## What Sim.step takes for a tick (C1, C13 rule 5): the salt record first, then the written ones.
static func step_stamps(salt: PackedByteArray, written: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	if salt.size() == 4:
		out.append_array(PackedByteArray([Sim.STAMP_SALT, 4]))
		out.append_array(salt)
	out.append_array(written)
	return out


static func ready_message(value: bool) -> String:
	return _json({"t": "ready", "ready": value})


static func start_message() -> String:
	return _json({"t": "start"})


static func over_message(tick: int, outcome: String) -> String:
	return _json({"t": "over", "tick": tick, "outcome": outcome})


## The C4 `claim` a client sends when its simulation emits the C1 `claim` event: the warden of an
## open rift died in this copy. `tick` is the tick it saw; the relay only logs it.
static func claim_message(kind: String, rift: int, opening: int, tick: int) -> String:
	return _json({"t": "claim", "kind": kind, "rift": rift, "opening": opening, "tick": tick})


## The C4 M4 `claim` of a hidden boss (the war camp's chief) dead in this copy: it names its floor.
static func chief_claim_message(floor: int, tick: int) -> String:
	return _json({"t": "claim", "kind": "chief", "floor": floor, "tick": tick})


## A control message from the relay, or {} when the text is not a JSON object with a type.
static func parse_message(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary or not (json.data as Dictionary).get("t") is String:
		return {}
	return json.data


## The players of a `lobby` message: [{slot, character, name, race, class, level, ready}].
static func lobby_players(message: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var players: Variant = message.get("players")
	if players is Array:
		for p: Variant in players:
			if p is Dictionary:
				var player: Dictionary = p
				out.append({
					"slot": int(player.get("slot", 0)), "name": str(player.get("name", "")),
					"character": str(player.get("character", "")), "race": str(player.get("race", "")),
					"class": str(player.get("class", "")), "level": int(player.get("level", 0)),
					"ready": player.get("ready") == true,
				})
	return out


## The Bell of a `lobby` message (C4 as amended for M2): its bell id, or -1 for a rift room.
static func lobby_bell(message: Dictionary) -> int:
	var bell: Variant = message.get("bell")
	return int(bell) if (bell is float or bell is int) and float(bell) >= 0.0 else -1


## The gate of a `lobby` message: {"opens": unix s, "closes": unix s}, or {} for a rift room.
static func lobby_gate(message: Dictionary) -> Dictionary:
	var gate: Variant = message.get("gate")
	if not gate is Dictionary:
		return {}
	var g: Dictionary = gate
	if not (g.get("opens") is float or g.get("opens") is int) or not (g.get("closes") is float or g.get("closes") is int):
		return {}
	return {"opens": int(g["opens"]), "closes": int(g["closes"])}


## True when a `start` is a Bell descent's (C4 as amended for M2): it has a floor and no rift.
static func is_bell_start(start: Dictionary) -> bool:
	return start.has("floor") and not start.has("rift")


## The Sim.create config of a `start` message (contract C1), or {} when it is malformed. A Bell
## descent's start (C4 as amended for M2) gives the Bell config of C1: the floor seed, the party
## seed, the floor, the Bell, its offset, the Tether and the rift cooldown.
static func sim_config(start: Dictionary) -> Dictionary:
	var seed_hex: Variant = start.get("seed")
	var members: Variant = start.get("party")
	if not seed_hex is String or (seed_hex as String).length() != 64 or not members is Array:
		return {}
	var party: Array = []
	for m: Variant in members:
		if not m is Dictionary:
			return {}
		var member: Dictionary = m
		var sheet: Variant = member.get("sheet")
		if not sheet is Dictionary or not member.has("character") or member["character"] != sheet.get("asset"):
			return {}
		party.append({"slot": int(member.get("slot", -1)), "sheet": Content.ints(sheet)})
	if party.is_empty() or party.size() > 5:
		return {}
	for slot in party.size():
		if int((party[slot] as Dictionary)["slot"]) != slot:
			return {}
	var seed := (seed_hex as String).hex_decode()
	if seed.size() != 32:
		return {}
	if not is_bell_start(start):
		return {"seed": seed, "rift": int(start.get("rift", 0)), "party": party}
	var party_hex: Variant = start.get("partySeed")
	if not party_hex is String or (party_hex as String).length() != 64:
		return {}
	var party_seed := (party_hex as String).hex_decode()
	if party_seed.size() != 32 or not start.get("tether") is bool:
		return {}
	for key: String in ["floor", "bell", "bellOffset", "riftCooldown"]:
		var v: Variant = start.get(key)
		if not (v is float or v is int) or float(v) < 0.0:
			return {}
	var next_hex: Variant = start.get("nextSeeds")
	if not next_hex is Array:
		return {}
	var next_seeds: Array = []
	for h: Variant in next_hex:
		if not h is String or (h as String).length() != 64:
			return {}
		var s := (h as String).hex_decode()
		if s.size() != 32:
			return {}
		next_seeds.append(s)
	return {"seed": seed, "party_seed": party_seed, "floor": int(start["floor"]), "bell": int(start["bell"]),
			"bell_offset": int(start["bellOffset"]), "tether": bool(start["tether"]),
			"rift_cooldown": int(start["riftCooldown"]), "next_seeds": next_seeds, "party": party}


## Keys in the order contract C4 writes them; Godot sorts them unless told not to.
static func _json(message: Dictionary) -> String:
	return JSON.stringify(message, "", false)


static func _frame(type: int, tick: int) -> PackedByteArray:
	var out := PackedByteArray([type, 0, 0, 0, 0])
	out.encode_u32(1, tick)
	return out
