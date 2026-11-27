class_name NetProtocol
## The relay protocol of contract C4 in docs/CONTRACTS.md, mirrored by server/src/net/protocol.ts:
## three binary frames and a handful of JSON control messages.
##
##   0x01 INPUT  client -> server  [01][tick u32 LE][4 bytes C2]                    9 bytes
##   0x02 HASH   client -> server  [02][tick u32 LE][first 8 bytes of state hash]  13 bytes
##   0x03 TICK   server -> client  [03][tick u32 LE][players * 4 bytes][mask u8]   6 + 4 * players bytes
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


static func encode_input(tick: int, record: PackedByteArray) -> PackedByteArray:
	var out := _frame(FRAME_INPUT, tick)
	out.append_array(record)
	return out


static func encode_hash(tick: int, state_hash: PackedByteArray) -> PackedByteArray:
	var out := _frame(FRAME_HASH, tick)
	out.append_array(state_hash.slice(0, HASH_PREFIX))
	return out


## Reads a TICK frame for a run of `players` slots: {"tick": int, "row": PackedByteArray,
## "mask": int}, or {} when the frame is not a valid TICK for that party.
static func decode_tick(data: PackedByteArray, players: int) -> Dictionary:
	var size := players * SimInput.SIZE
	if data.size() != 6 + size or data[0] != FRAME_TICK:
		return {}
	var row := data.slice(5, 5 + size)
	for slot in players:
		if not SimInput.valid(row, slot * SimInput.SIZE):
			return {}
	var mask := data[5 + size]
	if mask >> players != 0:
		return {}
	return {"tick": data.decode_u32(1), "row": row, "mask": mask}


static func ready_message(value: bool) -> String:
	return _json({"t": "ready", "ready": value})


static func start_message() -> String:
	return _json({"t": "start"})


static func over_message(tick: int, outcome: String) -> String:
	return _json({"t": "over", "tick": tick, "outcome": outcome})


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


## The Sim.create config of a `start` message (contract C1), or {} when it is malformed.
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
	return {"seed": seed, "rift": int(start.get("rift", 0)), "party": party}


## Keys in the order contract C4 writes them; Godot sorts them unless told not to.
static func _json(message: Dictionary) -> String:
	return JSON.stringify(message, "", false)


static func _frame(type: int, tick: int) -> PackedByteArray:
	var out := PackedByteArray([type, 0, 0, 0, 0])
	out.encode_u32(1, tick)
	return out
