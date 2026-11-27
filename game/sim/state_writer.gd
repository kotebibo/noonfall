class_name StateWriter
## Builds the canonical state stream: signed 64-bit integers, little-endian, in the order
## they are written. state_hash() is the SHA-256 of this stream (contract C1).

var buf := PackedByteArray()
var _n := 0


func i(v: int) -> void:
	if _n + 8 > buf.size():
		buf.resize(maxi(256, buf.size() * 2))
	buf.encode_s64(_n, v)
	_n += 8


func b(v: bool) -> void:
	i(1 if v else 0)


func sha256() -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(buf.slice(0, _n))
	return ctx.finish()


func size() -> int:
	return _n
