class_name Seeds
## The seed tree of the Bell (contract C12). child(parent, label) = SHA-256(parent + label), the
## label in ASCII, numbers in decimal without padding. The simulation reads the floor seed and the
## party seed from its config; the rest is here for the re-run (resim.gd --bell-seed), the
## vectors (docs/vectors/bell.json) and the tests, so the notes, the server and the chain agree.
##
##   bell seed = HMAC-SHA256(SEED_SECRET, "bell:" + bell_id)
##   ├─ floor:<n>          the floor seed (zone:<id>, start:<party>, rifts below it)
##   ├─ party:<party>      the party seed; its floor:<n> seeds loot, crit:<slot> and ai
##   ├─ salt:<party>       the salt key; the salt of tick n = HMAC-SHA256(key, u32le(n))[0..4]
##   └─ warden:<rift>:<opening>:<party>   the three warden draws (C13)

const ESSENCE_BELOW := 33         # Rift Loot Rolls: the essence drops below 33 of 100,
const RELIC_BELOW := 33           # the relic below 33,
const RIFTKEY_BELOW := 66         # and the riftkey below 66


static func child(parent: PackedByteArray, label: String) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(parent)
	ctx.update(label.to_ascii_buffer())
	return ctx.finish()


static func sha256(data: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish()


static func hmac(key: PackedByteArray, message: PackedByteArray) -> PackedByteArray:
	var ctx := HMACContext.new()
	ctx.start(HashingContext.HASH_SHA256, key)
	ctx.update(message)
	return ctx.finish()


## The bell seed of `bell_id` under `secret` (the server's; tests and vectors use an example).
static func bell_seed(secret: String, bell_id: int) -> PackedByteArray:
	return hmac(secret.to_utf8_buffer(), ("bell:%d" % bell_id).to_ascii_buffer())


## The commitment published before the Bell: SHA-256(bell seed).
static func commitment(bell: PackedByteArray) -> PackedByteArray:
	return sha256(bell)


static func floor_seed(bell: PackedByteArray, floor_number: int) -> PackedByteArray:
	return child(bell, "floor:%d" % floor_number)


## `party_id` is the base58 asset of the party's slot-0 character.
static func party_seed(bell: PackedByteArray, party_id: String) -> PackedByteArray:
	return child(bell, "party:" + party_id)


## The party's own seed for floor n: loot, crit:<slot> and ai.
static func party_floor_seed(party: PackedByteArray, floor_number: int) -> PackedByteArray:
	return child(party, "floor:%d" % floor_number)


static func salt_key(bell: PackedByteArray, party_id: String) -> PackedByteArray:
	return child(bell, "salt:" + party_id)


## The salt of tick n (4 bytes). Ticks count from 1, as the relay numbers its TICK frames.
static func salt(key: PackedByteArray, tick_number: int) -> PackedByteArray:
	return hmac(key, u32le(tick_number)).slice(0, 4)


## A salted stream: on its first draw in salted tick n, `loot` or `crit:<slot>` is re-seeded as
## Rng.seeded(decode_s64(SHA-256(party floor seed + name + u32le(n) + salt), 0), stream id).
static func salted(party_floor: PackedByteArray, name: String, tick_number: int, tick_salt: PackedByteArray, stream_id: int) -> Rng:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(party_floor)
	ctx.update(name.to_ascii_buffer())
	ctx.update(u32le(tick_number))
	ctx.update(tick_salt)
	return Rng.seeded(ctx.finish().decode_s64(0), stream_id)


## The warden draws of an open rift (C13): [essence, relic, riftkey], each 0 to 99.
static func warden_draws(bell: PackedByteArray, rift_number: int, opening: int, party_id: String) -> Array[int]:
	var w := child(bell, "warden:%d:%d:%s" % [rift_number, opening, party_id])
	return [w.decode_u32(0) % 100, w.decode_u32(4) % 100, w.decode_u32(8) % 100]


## A hidden boss's draws (C13 M4, the chief's roll): w = child(bell, "chief:<floor>:<party>"),
## [essence, relic, unused], and its pick from bytes 12 to 15. A chief's warden_roll names rift
## 32,768 + floor.
const CHIEF_RIFT := 32768


static func chief_draws(bell: PackedByteArray, floor_n: int, party_id: String) -> Array[int]:
	var w := child(bell, "chief:%d:%s" % [floor_n, party_id])
	return [w.decode_u32(0) % 100, w.decode_u32(4) % 100, w.decode_u32(8) % 100]


static func chief_pick(bell: PackedByteArray, floor_n: int, party_id: String) -> int:
	return child(bell, "chief:%d:%s" % [floor_n, party_id]).decode_u32(12)


## The relic pick of the same warden draws (C13 M3 relic_pick): u32le(w[12..16]).
static func relic_pick(bell: PackedByteArray, rift_number: int, opening: int, party_id: String) -> int:
	return child(bell, "warden:%d:%d:%s" % [rift_number, opening, party_id]).decode_u32(12)


## The floor's scheduled rift opening (C12, Rift Rules) from o = child(floor seed, "rifts"), with
## u(i) = bytes 4i to 4i + 3 of o as a u32 LE:
## 1. a rift opens when u(0) mod 100 < the floor's rift_chance;
## 2. of this floor's rifts with weight above 0 and their bit clear in `cooldown`, in ascending
##    number, the first whose running weight exceeds u(1) mod W opens (none when W is 0);
## 3. the quake's Bell tick is close x 10 / 100 + u(2) mod (close x 20 / 100 + 1);
## 4. the anchor is u(3) mod the floor's anchor count (T-049); `anchor_draw` is u(3) itself.
## Returns {rift: id or "", number, quake_tick, anchor_draw}; rift "" when nothing opens.
static func opening(floor_seed_bytes: PackedByteArray, floor_def: Dictionary, cooldown: int) -> Dictionary:
	var o := child(floor_seed_bytes, "rifts")
	var none := {"rift": "", "number": 0, "quake_tick": 0, "anchor_draw": o.decode_u32(12)}
	if o.decode_u32(0) % 100 >= int(floor_def.get("rift_chance", 0)):
		return none
	var eligible: Array[Dictionary] = []
	var table := Content.table("rifts")
	for id: String in table:
		var r: Dictionary = table[id]
		var n := int(r.get("number", 0))
		if int(r.get("floor", 0)) == int(floor_def.get("number", -1)) and int(r.get("weight", 0)) > 0 and (cooldown >> n) & 1 == 0:
			var e := r.duplicate()
			e["_id"] = id
			eligible.append(e)
	eligible.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["number"]) < int(b["number"]))
	var total := 0
	for e in eligible:
		total += int(e["weight"])
	if total == 0:
		return none
	var draw := o.decode_u32(4) % total
	var run := 0
	var chosen: Dictionary = eligible[eligible.size() - 1]
	for e in eligible:
		run += int(e["weight"])
		if run > draw:
			chosen = e
			break
	var close := int(floor_def.get("close_tick", 0))
	return {"rift": String(chosen["_id"]), "number": int(chosen["number"]),
			"quake_tick": close * 10 / 100 + o.decode_u32(8) % (close * 20 / 100 + 1), "anchor_draw": o.decode_u32(12)}


## The Stele's redraw (C12 M4): from the same o = child(floor seed, "rifts"), step 1 skipped (a rift
## opens); the eligible rifts are the floor's with offering 1, their bit clear in `cooldown`, and a
## map (a draft cannot be entered); the favoured rift weighs 70 and every other 10; with r = u(1) mod W
## in ascending number the first whose running total exceeds r opens. The quake tick and the anchor
## are the scheduled ones, from u(2) and u(3). {rift: "" ...} when nothing is eligible.
static func offering_opening(floor_seed_bytes: PackedByteArray, floor_def: Dictionary, cooldown: int, favours: String) -> Dictionary:
	var o := child(floor_seed_bytes, "rifts")
	var close := int(floor_def.get("close_tick", 0))
	var out := {"rift": "", "number": 0, "quake_tick": close * 10 / 100 + o.decode_u32(8) % (close * 20 / 100 + 1), "anchor_draw": o.decode_u32(12)}
	var eligible: Array = []
	var table := Content.table("rifts")
	for id: String in table:
		var r: Dictionary = table[id]
		var n := int(r.get("number", 0))
		if int(r.get("floor", 0)) == int(floor_def.get("number", -1)) and int(r.get("offering", 0)) == 1 and (cooldown >> n) & 1 == 0 and r.has("map"):
			eligible.append([n, id])
	eligible.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var pick := stele_pick(o.decode_u32(4), eligible, favours)
	if pick >= 0:
		out["rift"] = String(eligible[pick][1])
		out["number"] = int(eligible[pick][0])
	return out


const STELE_FAVOURED := 70
const STELE_OTHER := 10


## The index in `eligible` ([[number, id]] by ascending number) that u(1) = `u` picks, or -1.
static func stele_pick(u: int, eligible: Array, favours: String) -> int:
	var total := 0
	for e: Array in eligible:
		total += STELE_FAVOURED if String(e[1]) == favours else STELE_OTHER
	if total == 0:
		return -1
	var r := u % total
	var running := 0
	for k in eligible.size():
		running += STELE_FAVOURED if String(eligible[k][1]) == favours else STELE_OTHER
		if running > r:
			return k
	return eligible.size() - 1


static func u32le(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_u32(0, n)
	return b
