class_name Murmur
extends Node3D
## On each floor there is one room that can be heard from afar. Somebody sleeps in there, or sings, or
## prays. Whoever comes close finds nobody who does, and it has just stopped.

## It can be heard this far from the middle of the room, in metres, and closer than that it stops.
const HEARD := 30.0
const STOPS := 9.5
## Seconds for which it goes on, and between two times, at least and at most.
const LASTS := Vector2(12.0, 22.0)
const RESTS := Vector2(30.0, 65.0)
## Nobody who is awake is this close to you, in metres.
const QUIET := 14.0
## Up to how far away it is as loud as it gets, in metres, and how high above the ground it is.
const REACH := 9.0
const HIGH := 1.2
## Seconds in which it comes and goes, and in which it is gone once somebody comes close.
const FADES := 3.0
const AT_ONCE := 0.12

## The room that can be heard right now, or null, and how much of it there is, from 0 to 1.
var room: RoomPlan
var share := 0.0

var _floor: BuiltFloor
var _wait := 0.0
var _voice: AudioStreamPlayer3D


func _ready() -> void:
	_voice = PlainShapes.voice(self, null, 0.0, REACH)


func step(who: Fighter, lair: Lair, built: BuiltFloor, delta: float) -> void:
	if built != _floor:
		_floor = built
		stop()
	_wait -= delta
	var closest := lair.closest_to(who.position, true)
	var is_quiet := not who.down and (closest == null or closest.position.distance_to(who.position) > QUIET)
	if room == null:
		if _wait <= 0.0 and is_quiet and not Elevator.holds(who.position):
			_begin(who)
		return
	var is_over := not is_quiet or room.middle.distance_to(who.position) < STOPS
	share = move_toward(share, 0.0 if is_over or _wait <= 0.0 else 1.0, delta / (AT_ONCE if is_over else FADES))
	if share == 0.0:
		stop()
		return
	_voice.volume_db = room.purpose.voice_db + linear_to_db(share)
	Echo.muffle(_voice, not Trace.is_clear(self, who.eyes(), _voice.position))


func stop() -> void:
	room = null
	share = 0.0
	_voice.stop()
	_wait = randf_range(RESTS.x, RESTS.y)


## Null has no voice, and there is one of them that has one.
func _begin(who: Fighter) -> void:
	for one in _floor.plan.rooms:
		var far := one.middle.distance_to(who.position)
		if one.purpose and one.purpose.voice and far > STOPS and far < HEARD:
			room = one
			share = 0.001
			_wait = randf_range(LASTS.x, LASTS.y)
			_voice.stream = one.purpose.voice
			_voice.position = one.middle + Vector3.UP * HIGH
			_voice.play()
			return
