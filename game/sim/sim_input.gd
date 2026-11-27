class_name SimInput
## The input record: 4 bytes per player per tick (contract C2 in docs/CONTRACTS.md).
##   byte 0  move     0 = none, 1..16 = direction; heading in angle units = (move - 1) * 16
##   byte 1  aim      0..255 angle units (0 east, 64 south, 128 west, 192 north)
##   byte 2  buttons low
##   byte 3  buttons high
## Buttons are held states; the simulation detects presses itself.

const SIZE := 4

# buttons low (byte 2)
const ATTACK := 1
const HEAVY_GUARD := 2
const DODGE := 4
const INTERACT := 8
const SKILL_1 := 16
const SKILL_2 := 32
const SKILL_3 := 64
const SKILL_4 := 128
# buttons high (byte 3)
const ITEM_1 := 1
const ITEM_2 := 2
const SKILL_PAGE := 4
const PING := 8


static func pack(move: int, aim: int, low: int, high: int) -> PackedByteArray:
	return PackedByteArray([move & 0xFF, aim & 0xFF, low & 0xFF, high & 0x0F])


static func neutral() -> PackedByteArray:
	return PackedByteArray([0, 0, 0, 0])


## A row of neutral records for `players` slots.
static func neutral_row(players: int) -> PackedByteArray:
	var row := PackedByteArray()
	row.resize(players * SIZE)
	return row


## True when a record is well formed (move in range, reserved bits clear).
static func valid(row: PackedByteArray, offset: int) -> bool:
	return row[offset] <= 16 and (row[offset + 3] & 0xF0) == 0


## Heading in angle units for a move value 1..16.
static func move_units(move: int) -> int:
	return ((move - 1) * 16) & 0xFF
