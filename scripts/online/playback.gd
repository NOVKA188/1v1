class_name Playback
extends RefCounted
## Shows how a friend moved, a moment late. Packets never arrive evenly and some get
## lost, so snapshots have to wait here for their turn. How long follows from the
## connection: no longer than it takes for nearly all of them to be there in time.

## How many arrivals it looks back at, and how many of those may be late.
const WATCHED := 60
const MAY_BE_LATE := 3
## The wait changes by at most this many seconds per second, which nobody notices.
const PULL := 0.1
## Unless it is off by more than this.
const FAR_OFF := 0.25
## If nothing arrives, they go on the way they went for this long.
const GUESS := 0.1

var _clock := 0.0
## How far their clock is ahead of this one, in what is being shown.
var _ahead := 0.0
## The most it could have been for each of the last snapshots to be here in time.
var _limits: Array[float] = []
var _waiting: Array[Snapshot] = []


func add(new: Snapshot) -> void:
	var place := _waiting.size()
	while place > 0 and _waiting[place - 1].time >= new.time:
		place -= 1
	if place < _waiting.size() and _waiting[place].time == new.time:
		return
	# It has to be here when the one before it has its turn.
	var before := _waiting[place - 1] if place > 0 else new
	_limits.append(before.time - _clock)
	if _limits.size() > WATCHED:
		_limits.pop_front()
	if _waiting.is_empty():
		_ahead = _wanted()
	# Whatever is older than what is shown right now came too late.
	if place > 0 or _waiting.is_empty():
		_waiting.insert(place, new)


## Moves on by one tick. Returns null as long as nothing has arrived.
func step(delta: float) -> Snapshot:
	_clock += delta
	if _waiting.is_empty():
		return null
	var wanted := _wanted()
	_ahead = wanted if absf(wanted - _ahead) > FAR_OFF else move_toward(_ahead, wanted, PULL * delta)

	var now := _clock + _ahead
	while _waiting.size() > 1 and _waiting[1].time <= now:
		_waiting.pop_front()
	var last := _waiting[0]
	if now <= last.time:
		return last
	if _waiting.size() > 1:
		var next := _waiting[1]
		# Nobody runs from one life to the next.
		return last.towards(next, inverse_lerp(last.time, next.time, now)) if next.life == last.life else last
	var guessed := last.towards(last, 0.0)
	guessed.time = now
	guessed.position += last.velocity * minf(now - last.time, GUESS)
	return guessed


## The time on their clock that is being shown.
func shown() -> float:
	return _clock + _ahead


## Seconds until it shows what arrived last.
func lag() -> float:
	return maxf(_waiting[-1].time - shown(), 0.0) if _waiting else 0.0


func _wanted() -> float:
	var sorted := _limits.duplicate()
	sorted.sort()
	return sorted[mini(MAY_BE_LATE, sorted.size() - 1)]
