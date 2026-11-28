class_name InputLag
extends RefCounted
## How many ticks later than offline a player's input lands through the relay (task T-041).
##
## Offline, a record decided on the state after tick T is applied by step T + 1. Through the relay
## it is applied by the first tick the relay closes after the INPUT arrives (contract C4: the
## latest input wins), which is T + 1 + lag: the rows still in flight to us, our frame, and the
## INPUT's trip back. A pilot that plans for the state it sees is `lag` ticks late, so the bot
## client measures the lag and passes it to the pilot as its look-ahead.
##
## The relay echoes every record it used in the TICK rows, and a slot's bit in the substituted
## mask is clear exactly when its own INPUT landed on that tick. So: note each record when it is
## sent (only when it differs from the one before, so every note is recognisable), and when an
## unsubstituted row shows a record we have not seen land yet, the oldest note with those bytes
## is the INPUT that landed. Its lag is the row's tick minus the decision tick minus one.
## Ambiguous echoes (a record that came back after another was overwritten in flight) can only
## make a sample larger, and a quantile of a short window keeps one such sample from steering.

## Samples kept for the estimate.
const WINDOW := 31
## Notes kept while waiting for their echo; older ones are dropped.
const MAX_PENDING := 64
## A lag past this is not an input delay but a client that fell behind; it is clamped.
const MAX_LAG := 30
## Samples needed before the estimate moves off 0.
const MIN_SAMPLES := 3

## Every sample taken, and the largest.
var count: int = 0
var peak: int = 0

var _pending: Array[Dictionary] = []
var _last_sent: PackedByteArray = PackedByteArray()
var _landed: PackedByteArray = PackedByteArray()
var _samples: Array[int] = []


## Starts over: a new run (or a reconnect, which replays the run from tick 0).
func reset() -> void:
	count = 0
	peak = 0
	_pending.clear()
	_last_sent = PackedByteArray()
	_landed = PackedByteArray()
	_samples.clear()


## The client sent `record`, decided on the state after `decision_tick`.
func sent(decision_tick: int, record: PackedByteArray) -> void:
	if record == _last_sent:
		return
	_last_sent = record.duplicate()
	_pending.append({"tick": decision_tick, "record": _last_sent})
	if _pending.size() > MAX_PENDING:
		_pending.pop_front()


## The row of `tick` was applied; `record` is this slot's 4 bytes in it, `substituted` its mask bit.
func applied(tick: int, record: PackedByteArray, substituted: bool) -> void:
	if substituted or record == _landed:
		return
	_landed = record.duplicate()
	for i in _pending.size():
		var note: Dictionary = _pending[i]
		if note["record"] != record:
			continue
		var lag := tick - int(note["tick"]) - 1
		_pending = _pending.slice(i + 1)
		if lag >= 0:
			_add(mini(lag, MAX_LAG))
		return


## The look-ahead to plan with: the upper quartile of the recent samples (a late dodge is worse
## than an early one), 0 until there are MIN_SAMPLES of them.
func estimate() -> int:
	if _samples.size() < MIN_SAMPLES:
		return 0
	var sorted := _samples.duplicate()
	sorted.sort()
	return sorted[(sorted.size() * 3) / 4]


func _add(lag: int) -> void:
	count += 1
	peak = maxi(peak, lag)
	_samples.append(lag)
	if _samples.size() > WINDOW:
		_samples.pop_front()
