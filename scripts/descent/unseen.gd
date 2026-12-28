class_name Unseen
extends Node3D
## Now and then there is something to hear that nobody can see: steps in the next room, something
## heavy that is dragged along, nails in a duct above you, knocks on the door that you were about
## to lift. Nothing is there. Every game makes up its own, so your friends have not heard it.
##
## It only happens while nothing else does: whoever is hunted has something real to listen to.

## Seconds between two of them while it is quiet, at least and at most.
const BREAK := Vector2(16.0, 42.0)
## Nobody who is awake is this close to you, in metres.
const QUIET := 17.0
## Without a friend this close, in metres, it does not take that long.
const ALONE := 1.5
const FRIENDS := 14.0
## How close and how far away things are at least and at most, in metres: somebody who walks around,
## a door that something knocks on, and one that falls shut.
const WALKS := Vector2(4.0, 15.0)
const KNOCKS := Vector2(1.6, 6.0)
const SLAMS := Vector2(12.0, 34.0)
## It breathes this far behind you, and only once on each floor. It has to be darker than that.
const BEHIND := 0.9
const DARK := 0.2
## So far somebody gets whom you hear walking, or dragging something, in metres.
const GOES := 3.5
const PULLS := 1.4

const STEPS := preload("res://audio/unseen_steps.wav")
const DRAG := preload("res://audio/unseen_drag.wav")
const SCRATCHES := preload("res://audio/unseen_scratches.wav")
const KNOCK := preload("res://audio/unseen_knocks.wav")
const DOOR := preload("res://audio/unseen_door.wav")
const BREATH := preload("res://audio/unseen_breath.wav")

## The last one, for as long as it can be heard.
var sound: AudioStreamPlayer3D

var _wait := BREAK.y
var _floor: BuiltFloor
var _has_breathed := false
## What has just been there does not come again right away.
var _last := Callable()


func step(who: Fighter, living: Array[Fighter], built: BuiltFloor, lair: Lair, delta: float) -> void:
	if built != _floor:
		_floor = built
		_has_breathed = false
		_wait = randf_range(BREAK.x, BREAK.y)
	var closest := lair.closest_to(who.position, true)
	if who.down or Elevator.holds(who.position) or closest and closest.position.distance_to(who.position) < QUIET:
		return
	_wait -= delta * (ALONE if is_alone(who, living) else 1.0)
	if _wait <= 0.0:
		_wait = randf_range(BREAK.x, BREAK.y)
		play_a_trick(who, living, built)


static func is_alone(who: Fighter, living: Array[Fighter]) -> bool:
	return not living.any(func(other: Fighter) -> bool:
		return other != who and other.position.distance_to(who.position) < FRIENDS)


## Whatever is possible where you are.
func play_a_trick(who: Fighter, living: Array[Fighter], built: BuiltFloor) -> void:
	var tricks: Array[Callable] = [_walk, _drag, _scratch, _knock, _slam, _breathe]
	tricks.erase(_last)
	tricks.shuffle()
	for trick in tricks:
		if trick.call(who, living, built):
			_last = trick
			return


func _walk(who: Fighter, _living: Array[Fighter], built: BuiltFloor) -> bool:
	return _go_next_door(STEPS, 4.0, GOES, who, built)


func _drag(who: Fighter, _living: Array[Fighter], built: BuiltFloor) -> bool:
	return _go_next_door(DRAG, -3.0, PULLS, who, built)


## Along the ground of one of the next rooms, with a wall or a door in between.
func _go_next_door(what: AudioStream, volume_db: float, metres: float, who: Fighter, built: BuiltFloor) -> bool:
	var rooms := built.plan.rooms_around(built.plan.room_near(who.position), 1)
	rooms.shuffle()
	for room in rooms:
		var at := built.plan.some_ground_in(room) + Vector3.UP * 0.4
		var way := at - who.position
		if way.length() > WALKS.x and way.length() < WALKS.y and not Trace.is_clear(self, who.eyes(), at):
			_play(what, at, volume_db)
			Echo.muffle(sound, true)
			var there := at + way.cross(Vector3.UP).normalized() * metres * signf(randf() - 0.5)
			sound.create_tween().tween_property(sound, ^"position", there, what.get_length())
			return true
	return false


func _scratch(who: Fighter, _living: Array[Fighter], built: BuiltFloor) -> bool:
	var room := built.plan.room_near(who.position)
	return built.plan.fittings.vents.has(room) and _play(SCRATCHES, built.plan.fittings.vents[room], 2.0)


## On the other side of a door that you are close to.
func _knock(who: Fighter, _living: Array[Fighter], built: BuiltFloor) -> bool:
	for door in built.doorman.doors:
		var way := door.position - who.position
		if door.open == 0.0 and way.length() > KNOCKS.x and way.length() < KNOCKS.y:
			return _play(KNOCK, door.position + way.normalized() * 0.4 + Vector3.UP * 1.4, 0.0)
	return false


## Some rooms further on.
func _slam(who: Fighter, _living: Array[Fighter], built: BuiltFloor) -> bool:
	var there := built.doorman.doors.filter(func(door: HeavyDoor) -> bool:
		var gap := door.position.distance_to(who.position)
		return gap > SLAMS.x and gap < SLAMS.y)
	return not there.is_empty() and _play(DOOR, there.pick_random().position + Vector3.UP, 1.0)


## Only for somebody who is alone in the dark.
func _breathe(who: Fighter, living: Array[Fighter], built: BuiltFloor) -> bool:
	if _has_breathed or not is_alone(who, living) or built.light_at(who.position) > DARK:
		return false
	_has_breathed = true
	return _play(BREATH, who.eyes() - who.look() * BEHIND, -4.0)


func _play(what: AudioStream, at: Vector3, volume_db: float) -> bool:
	sound = Effects.sound(self, at, what, volume_db)
	return true
