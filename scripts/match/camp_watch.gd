class_name CampWatch
extends RefCounted
## Tells for how long somebody has been in one spot: a stretch of time in which no two
## places they were at are further apart than the spot is wide, and in which they never
## were as fast as they can run. It looks down from above, so jumping changes nothing.

## Seconds between two looks at where they are.
const EVERY := 0.2
## A smaller step than this is no new place.
const STEP := 0.1
## Places it remembers, enough for a minute without rest.
const MOST := 300
## Somebody who runs is a hair slower at times.
const SLACK := 0.05

## Seconds in this spot so far.
var stayed := 0.0

## Where they were, the oldest place first, and since when.
var _places: Array[Vector2] = []
var _since: Array[float] = []
var _now := 0.0
var _next_look := 0.0
## Who this is about, and which of their lives.
var _who := 0
var _life := -1


func start_over() -> void:
	stayed = 0.0
	_places.clear()
	_since.clear()
	_next_look = _now


## Moves on by one tick with somebody in the arena. A new life starts over, and so does
## somebody else.
func follow(fighter: Fighter, delta: float) -> void:
	if fighter.life != _life or fighter.get_instance_id() != _who:
		_who = fighter.get_instance_id()
		_life = fighter.life
		start_over()
	var s := fighter.state
	step(s.position, s.flat_speed(), fighter.tuning.run_speed, fighter.rules.reveal_circle, delta)


## The same by hand. Speed is what they do over the ground right now.
func step(at: Vector3, speed: float, run_speed: float, width: float, delta: float) -> void:
	_now += delta
	stayed += delta
	if speed >= run_speed - SLACK:
		start_over()
	if _now >= _next_look:
		_next_look = _now + EVERY
		_look(Vector2(at.x, at.z), width)


## Forgets the last place that is too far away, and everything before it.
func _look(here: Vector2, width: float) -> void:
	for i in range(_places.size() - 1, -1, -1):
		if _places[i].distance_to(here) > width:
			_places = _places.slice(i + 1)
			_since = _since.slice(i + 1)
			stayed = _now - _since[0] if _since else 0.0
			break
	if _places.is_empty() or _places[-1].distance_to(here) > STEP:
		_places.append(here)
		_since.append(_now)
	if _places.size() > MOST:
		_places.pop_front()
		_since.pop_front()
