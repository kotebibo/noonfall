class_name RunDriver
extends Node
## What the presentation layer talks to during a run. A driver owns the Sim and decides when
## it steps: LocalDriver steps it from the local clock (offline play and tests), and
## LockstepClient steps it from the relay's TICK frames (contract C4). Scenes never step a
## Sim themselves, so the same world scene works offline and online.

signal started(sim: Sim)             ## the run began; `sim` is ready to read
signal ticked(sim: Sim)              ## one tick was applied (can fire several times in a frame)
signal ended(result: Dictionary)     ## the run is over; `result` is Sim.result()
signal failed(reason: String)        ## the run cannot continue (connection lost, desync)

var sim: Sim = null
var local_slot: int = 0
var _record: PackedByteArray = SimInput.neutral()


## The scene calls this every frame with the newest 4-byte input record (contract C2).
func set_input(record: PackedByteArray) -> void:
	_record = record


func is_running() -> bool:
	return sim != null and not sim.is_over()
