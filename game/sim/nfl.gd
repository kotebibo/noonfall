class_name Nfl
## The merged input log of one run (contract C3 in docs/CONTRACTS.md, with its M2 amendment).
##
## Header v1 (44 + 32 * players bytes):
##   0  "NFL1"   4  sim version u16   6  tick rate u8   7  players u8
##   8  seed[32]   40  rift id u16   42  class u8, always 1 (OPEN)   43  reserved   44  sheet hash[32] per slot
## Header v2 (88 + 32 * players bytes): as v1 to byte 42, then
##   40 place u16 (the floor's number for a Bell descent, else the rift id)
##   43 flags (bit 0 Bell descent, bit 1 Tethered, bit 2 salted)   44 bell id u32   48 bell offset u32
##   52 party seed[32]   84 rift cooldown u32   88 sheet hash[32] per slot
## Body: groups of [count u8 1..255][row = players * 4 bytes]; v2 adds stamp groups [0][stamp
## record], each belonging to the first tick of the next row group (C13). Salts are never written.
## Input hash chain: h0 = SHA-256(header), hn = SHA-256(h(n-1) + row n + tick n's stamp records).

const MAGIC := "NFL1"
const MAGIC_V2 := "NFL2"
const HEADER_FIXED := 44
const HEADER_FIXED_V2 := 88
const MAX_TICKS := 30 * 60 * 30  # thirty minutes
const CLASS_OPEN := 1           # the only class byte (C3); any other is refused
const FLAG_BELL := 1
const FLAG_TETHERED := 2
const FLAG_SALTED := 4
const WRITTEN_STAMPS := {2: 6, 3: 2, 4: 6, 5: 2}   # C13 kinds that may be written, and their sizes

var version: int = 1            # 1 (NFL1) or 2 (NFL2)
var sim_version: int = 0
var tick_rate: int = Fx.TICKS
var players: int = 0
var seed: PackedByteArray = PackedByteArray()
var rift: int = 0               # the place: rift id, or the floor's number when `bell_descent`
var flags: int = 0
var bell: int = 0
var bell_offset: int = 0
var party_seed: PackedByteArray = PackedByteArray()
var rift_cooldown: int = 0
var sheet_hashes: Array[PackedByteArray] = []
## Expanded rows, one per tick, each players * 4 bytes, concatenated.
var rows: PackedByteArray = PackedByteArray()
## Written stamp records by tick index (0 for the first row): their bytes concatenated, in order.
var stamps: Dictionary = {}
var error: String = ""


func row_size() -> int:
	return players * SimInput.SIZE


func ticks() -> int:
	return 0 if players == 0 else rows.size() / row_size()


func row(tick: int) -> PackedByteArray:
	return rows.slice(tick * row_size(), (tick + 1) * row_size())


func add_row(r: PackedByteArray) -> void:
	rows.append_array(r)


## The written stamp records of tick index `tick` (empty when none).
func stamps_at(tick: int) -> PackedByteArray:
	return stamps.get(tick, PackedByteArray())


## Adds one stamp record [kind][len][payload] to the tick that the next add_row will write.
func add_stamp(record: PackedByteArray) -> void:
	var t := ticks()
	var list: PackedByteArray = stamps.get(t, PackedByteArray())
	list.append_array(record)
	stamps[t] = list


func bell_descent() -> bool:
	return flags & FLAG_BELL != 0


func salted() -> bool:
	return flags & FLAG_SALTED != 0


func header_bytes() -> PackedByteArray:
	var h := PackedByteArray()
	h.resize(HEADER_FIXED if version == 1 else HEADER_FIXED_V2)
	h.fill(0)
	var magic := (MAGIC if version == 1 else MAGIC_V2).to_ascii_buffer()
	for k in 4:
		h[k] = magic[k]
	h.encode_u16(4, sim_version)
	h[6] = tick_rate
	h[7] = players
	for k in 32:
		h[8 + k] = seed[k]
	h.encode_u16(40, rift)
	h[42] = CLASS_OPEN
	if version == 2:
		h[43] = flags
		h.encode_u32(44, bell)
		h.encode_u32(48, bell_offset)
		for k in 32:
			h[52 + k] = party_seed[k] if party_seed.size() == 32 else 0
		h.encode_u32(84, rift_cooldown)
	for sh in sheet_hashes:
		h.append_array(sh)
	return h


## The whole file: header, then the run-length encoded body. A stamped tick starts a new group,
## its stamp groups written just before it.
func to_bytes() -> PackedByteArray:
	var out := header_bytes()
	var size := row_size()
	var total := ticks()
	var t := 0
	while t < total:
		var list := stamps_at(t)
		var at := 0
		while at < list.size():
			var n := 2 + list[at + 1]
			out.append(0)
			out.append_array(list.slice(at, at + n))
			at += n
		var run := 1
		while run < 255 and t + run < total and not stamps.has(t + run) and _same_row(t, t + run, size):
			run += 1
		out.append(run)
		out.append_array(rows.slice(t * size, (t + 1) * size))
		t += run
	return out


func _same_row(a: int, b: int, size: int) -> bool:
	for k in size:
		if rows[a * size + k] != rows[b * size + k]:
			return false
	return true


## Parses a file (NFL1 or NFL2). On failure `error` is set and the log is unusable.
static func from_bytes(data: PackedByteArray) -> Nfl:
	var log := Nfl.new()
	var magic := data.slice(0, 4).get_string_from_ascii() if data.size() >= 4 else ""
	if magic == MAGIC_V2:
		log.version = 2
	elif magic != MAGIC or data.size() < HEADER_FIXED:
		log.error = "not an NFL1 or NFL2 file"
		return log
	var fixed := HEADER_FIXED if log.version == 1 else HEADER_FIXED_V2
	if data.size() < fixed:
		log.error = "truncated header"
		return log
	log.sim_version = data.decode_u16(4)
	log.tick_rate = data[6]
	log.players = data[7]
	if log.players < 1 or log.players > 5 or log.tick_rate != Fx.TICKS:
		log.error = "bad player count or tick rate"
		return log
	log.seed = data.slice(8, 40)
	log.rift = data.decode_u16(40)
	if data[42] != CLASS_OPEN:
		log.error = "class byte must be 1 (OPEN)"
		return log
	if log.version == 2:
		log.flags = data[43]
		if log.flags & ~(FLAG_BELL | FLAG_TETHERED | FLAG_SALTED) != 0:
			log.error = "flag bits 3 to 7 must be zero"
			return log
		log.bell = data.decode_u32(44)
		log.bell_offset = data.decode_u32(48)
		log.party_seed = data.slice(52, 84)
		log.rift_cooldown = data.decode_u32(84)
		if not log.bell_descent() and (log.bell != 0 or log.bell_offset != 0 or log.rift_cooldown != 0 or log.party_seed.count(0) != 32):
			log.error = "Bell fields are set on a run that is not a Bell descent"
			return log
	var at := fixed
	if data.size() < at + 32 * log.players:
		log.error = "truncated header"
		return log
	for _p in log.players:
		log.sheet_hashes.append(data.slice(at, at + 32))
		at += 32
	var size := log.row_size()
	var total := 0
	var pending := PackedByteArray()
	while at < data.size():
		if data[at] == 0:
			if log.version == 1:
				log.error = "truncated or empty group"
				return log
			if at + 3 > data.size():
				log.error = "truncated stamp record"
				return log
			var kind := data[at + 1]
			var length := data[at + 2]
			if int(WRITTEN_STAMPS.get(kind, -1)) != length or at + 3 + length > data.size():
				log.error = "unknown stamp kind %d or wrong length" % kind
				return log
			pending.append_array(data.slice(at + 1, at + 3 + length))
			at += 3 + length
			continue
		if at + 1 + size > data.size():
			log.error = "truncated or empty group"
			return log
		var count := data[at]
		if not pending.is_empty():
			log.stamps[total] = pending
			pending = PackedByteArray()
		total += count
		if total > MAX_TICKS:
			log.error = "run too long"
			return log
		var r := data.slice(at + 1, at + 1 + size)
		for p in log.players:
			if not SimInput.valid(r, p * SimInput.SIZE):
				log.error = "invalid input record"
				return log
		for _c in count:
			log.rows.append_array(r)
		at += 1 + size
	if not pending.is_empty():
		log.error = "stamp records with no tick after them"
	return log


## The input hash chain's final value, as 32 bytes.
func input_hash() -> PackedByteArray:
	var h := _sha(header_bytes())
	var size := row_size()
	for t in ticks():
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(h)
		ctx.update(rows.slice(t * size, (t + 1) * size))
		if stamps.has(t):
			ctx.update(stamps[t])
		h = ctx.finish()
	return h


static func _sha(data: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish()
