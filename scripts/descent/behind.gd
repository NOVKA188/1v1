class_name Behind
extends Node3D
## Rooms on a floor below are not the same any more once you have turned your back on them. Whatever has
## a face looks to where you were, what stands on a wall says something else, and whoever lay there is
## gone. Nobody can run into any of it, so every game does it for its own player, and your friends do
## not see what you see.
##
## It only happens while nothing else does: whoever is hunted does not care about chairs.

## Seconds between two rooms, at least and at most, on the first floor and on the last one.
const FIRST := Vector2(28.0, 50.0)
const LAST := Vector2(13.0, 28.0)
## After so many seconds in a room somebody knows what it looks like.
const KNOWS := 2.0
## Nobody sees what is this far beside the middle of their view, in degrees, or so many metres away. And
## it is never something that they could touch.
const VIEW := 72.0
const SEES := 22.0
const CLOSE := 1.5
## Above the ground, in metres. That is where somebody looks at a chair.
const HIGH := 0.5
## Chance for a room as close as this, in metres, and for one that has changed before to be as it was.
const NEXT_TO_YOU := 0.7
const NEAR := 12.0
const BACK_AGAIN := 0.3
## Nobody who is awake is this close to you, in metres.
const QUIET := 15.0
## It looks for a room this often, in seconds. To draw one again takes a moment, so that is done in
## parts, this far apart, or the picture would stop.
const LOOKS := 0.15
const PART := 0.035
## So all five floors are as soft as each other for an ear.
const DB: Array[float] = [-12.0, -10.0, -4.0, -9.0, -13.0]

## How long you have been in each room, in seconds.
var known: Dictionary[RoomPlan, float] = {}
## The last one that has changed.
var last: RoomPlan
## Whatever you hear behind you, for as long as it can be heard.
var sound: AudioStreamPlayer3D

var _floor: BuiltFloor
var _wait := 0.0
var _parts: Array[Callable] = []


func step(who: Fighter, lair: Lair, built: BuiltFloor, delta: float) -> void:
	if built != _floor:
		_floor = built
		known.clear()
		last = null
		_parts.clear()
		_wait = _pause()
	var here := built.plan.room_at(who.position)
	if here:
		known[here] = known.get(here, 0.0) + delta
	_wait -= delta
	if _wait > 0.0:
		return
	if _parts:
		_wait = PART
		# By now they may have turned around.
		if _parts.size() > 1 or not sees(who, last):
			_parts.pop_front().call()
		return
	_wait = LOOKS
	var closest := lair.closest_to(who.position, true)
	if who.down or Elevator.holds(who.position) or closest and closest.position.distance_to(who.position) < QUIET:
		return
	var room := _choose(who)
	if room:
		_change(room, who)


func _pause() -> float:
	var deep := (_floor.plan.number - 1.0) / (FloorPlan.FLOORS - 1.0)
	return randf_range(lerpf(FIRST.x, LAST.x, deep), lerpf(FIRST.y, LAST.y, deep))


## One that they know, but see nothing of right now. Null if there is none.
func _choose(who: Fighter) -> RoomPlan:
	var near: Array[RoomPlan] = []
	var others: Array[RoomPlan] = []
	for room in known:
		if known[room] < KNOWS or room == last or room.restless.is_empty() or sees(who, room):
			continue
		if room == _floor.plan.entry():
			# Whatever stands there helps at first. Later on it is for whoever comes back.
			if _floor.done > 0 and room.turned_to == Vector3.INF:
				return room
			continue
		if room.middle.distance_to(who.position) < NEAR:
			near.append(room)
		else:
			others.append(room)
	if near and (others.is_empty() or randf() < NEXT_TO_YOU):
		return near.pick_random()
	return null if others.is_empty() else others.pick_random()


## Whether anything in there that can change is in view, no matter whether there is a wall in between.
static func sees(who: Fighter, room: RoomPlan) -> bool:
	var eyes := who.eyes()
	var look := who.look()
	var edge := cos(deg_to_rad(VIEW))
	for at in room.restless:
		var way := at + Vector3.UP * HIGH - eyes
		var far := way.length()
		if far < CLOSE or far < SEES and look.dot(way) > far * edge:
			return true
	return false


func _change(room: RoomPlan, who: Fighter) -> void:
	last = room
	var at := who.position
	if room.turned_to != Vector3.INF and randf() < BACK_AGAIN:
		at = Vector3.INF
	var built := _floor
	var looks: Array[BlockMesh] = []
	_parts = [
		func() -> void: room.turn_to(at, built.plan.theme),
		func() -> void: looks.append(built.looks_of(room)),
		func() -> void:
			built.swap_looks(room, looks[0])
			_let_them_hear(room, who)
			_wait = _pause(),
	]


## Only whoever could see it if they turned around hears anything.
func _let_them_hear(room: RoomPlan, who: Fighter) -> void:
	var closest := Vector3.INF
	for at in room.restless:
		if closest == Vector3.INF or at.distance_to(who.position) < closest.distance_to(who.position):
			closest = at
	if Trace.is_clear(self, who.eyes(), closest + Vector3.UP * HIGH * 2.0):
		sound = Effects.sound(self, closest, _floor.plan.theme.turns, DB[_floor.plan.number - 1])
