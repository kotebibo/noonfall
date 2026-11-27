class_name Rng
## The simulation's only source of randomness: PCG32 (PCG-XSH-RR, 64-bit state, 32-bit output)
## in whole numbers. Each named stream has its own increment, so drawing from one stream
## never shifts another. The state is part of the state hash.

const MULT := 6364136223846793005
const MASK32 := 0xFFFFFFFF

## Stream ids. Add new streams at the end; never renumber.
const STREAM_LAYOUT := 1
const STREAM_SPAWNS := 2
const STREAM_LOOT := 3
const STREAM_CRIT := 4
const STREAM_AI := 5
const STREAM_NAMES: Array[String] = ["", "layout", "spawns", "loot", "crit", "ai"]

var state: int = 0
var inc: int = 1


## The reference seeding of PCG32: `pcg32_srandom(init_state, init_seq)`.
static func seeded(init_state: int, init_seq: int) -> Rng:
	var r := Rng.new()
	r.state = 0
	r.inc = (init_seq << 1) | 1
	r.next_u32()
	r.state += init_state
	r.next_u32()
	return r


## A named stream of a 32-byte seed: seeded from the first 8 bytes of SHA-256(seed + name).
static func stream(seed: PackedByteArray, stream_id: int) -> Rng:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(seed)
	ctx.update(STREAM_NAMES[stream_id].to_utf8_buffer())
	var digest := ctx.finish()
	return seeded(digest.decode_s64(0), stream_id)


## A stream of its own for one party slot (critical hits: each slot has its own, so a
## team-mate's hits cannot shift yours): SHA-256(seed + name + ":" + slot), the stream's increment.
static func slot_stream(seed: PackedByteArray, stream_id: int, slot: int) -> Rng:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(seed)
	ctx.update((STREAM_NAMES[stream_id] + ":" + str(slot)).to_utf8_buffer())
	var digest := ctx.finish()
	return seeded(digest.decode_s64(0), stream_id)


## Next value in 0 .. 2^32 - 1.
func next_u32() -> int:
	var old := state
	state = old * MULT + inc  # wraps at 64 bits
	var xorshifted := _lsr(_lsr(old, 18) ^ old, 27) & MASK32
	var rot := _lsr(old, 59)
	return ((xorshifted >> rot) | (xorshifted << ((32 - rot) & 31))) & MASK32


## Next value in 0 .. n - 1 (n must be at least 1).
func below(n: int) -> int:
	return next_u32() % n


## True with a chance given in basis points (10000 = always).
func chance_bp(bp: int) -> bool:
	return next_u32() % 10000 < bp


## Logical shift right: GDScript's >> keeps the sign, so mask the high bits off.
static func _lsr(v: int, n: int) -> int:
	if n == 0:
		return v
	return (v >> n) & ((1 << (64 - n)) - 1)
