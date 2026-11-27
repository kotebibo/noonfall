class_name Nfl
## The merged input log of one run (contract C3 in docs/CONTRACTS.md).
##
## Header (44 + 32 * players bytes):
##   0  "NFL1"   4  sim version u16   6  tick rate u8   7  players u8
##   8  seed[32]   40  rift id u16   42  class u8, always 1 (OPEN)   43  reserved   44  sheet hash[32] per slot
## Body: groups of [count u8 1..255][row = players * 4 bytes].
## Input hash chain: h0 = SHA-256(header), hn = SHA-256(h(n-1) + row n).

const MAGIC := "NFL1"
const HEADER_FIXED := 44
const MAX_TICKS := 30 * 60 * 30  # thirty minutes
const CLASS_OPEN := 1           # the only class byte (C3); any other is refused

var sim_version: int = 0
var tick_rate: int = Fx.TICKS
var players: int = 0
var seed: PackedByteArray = PackedByteArray()
var rift: int = 0
var sheet_hashes: Array[PackedByteArray] = []
## Expanded rows, one per tick, each players * 4 bytes, concatenated.
var rows: PackedByteArray = PackedByteArray()
var error: String = ""


func row_size() -> int:
	return players * SimInput.SIZE


func ticks() -> int:
	return 0 if players == 0 else rows.size() / row_size()


func row(tick: int) -> PackedByteArray:
	return rows.slice(tick * row_size(), (tick + 1) * row_size())


func add_row(r: PackedByteArray) -> void:
	rows.append_array(r)


func header_bytes() -> PackedByteArray:
	var h := PackedByteArray()
	h.resize(HEADER_FIXED)
	var magic := MAGIC.to_ascii_buffer()
	for k in 4:
		h[k] = magic[k]
	h.encode_u16(4, sim_version)
	h[6] = tick_rate
	h[7] = players
	for k in 32:
		h[8 + k] = seed[k]
	h.encode_u16(40, rift)
	h[42] = CLASS_OPEN
	h[43] = 0
	for sh in sheet_hashes:
		h.append_array(sh)
	return h


## The whole file: header, then the run-length encoded body.
func to_bytes() -> PackedByteArray:
	var out := header_bytes()
	var size := row_size()
	var total := ticks()
	var t := 0
	while t < total:
		var run := 1
		while run < 255 and t + run < total and _same_row(t, t + run, size):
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


## Parses a file. On failure `error` is set and the log is unusable.
static func from_bytes(data: PackedByteArray) -> Nfl:
	var log := Nfl.new()
	if data.size() < HEADER_FIXED or data.slice(0, 4).get_string_from_ascii() != MAGIC:
		log.error = "not an NFL1 file"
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
	var at := HEADER_FIXED
	if data.size() < at + 32 * log.players:
		log.error = "truncated header"
		return log
	for _p in log.players:
		log.sheet_hashes.append(data.slice(at, at + 32))
		at += 32
	var size := log.row_size()
	var total := 0
	while at < data.size():
		if at + 1 + size > data.size() or data[at] == 0:
			log.error = "truncated or empty group"
			return log
		var count := data[at]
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
		h = ctx.finish()
	return h


static func _sha(data: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish()
