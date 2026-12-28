class_name HeavyDoor
extends AnimatableBody3D
## One door on the floors below, which goes up into the wall. Without power somebody has to lift
## it. That takes a moment in which nobody knows what is behind it, and whatever comes after them
## has to do the same. With power it opens by itself before anybody gets there.

const SIZE := Vector3(RoomPlan.DOOR, RoomPlan.DOOR_HEIGHT, 0.24)
## Seconds to lift it alone, to open it with power, and to fall shut.
const LIFTS := 1.3
const SLIDES := 0.3
const FALLS := 0.45
## Everybody who helps makes it this much faster, and there is space for so many.
const MORE_HANDS := 0.5
const MOST_HANDS := 4
## It stays up for so many seconds after the last one has gone.
const WAITS := 1.4
## How close somebody has to come to lift it, and to one with power, in metres.
const REACH := 2.0
const SENSES := 4.5
## Those who live here do not get through before it is open this far, from 0 to 1.
const FREE := 0.6
const PAINT := Color("3b3f49")
const RIBS := Color("2a2d35")
## So far away its sounds are as loud as right next to it, in metres.
const HEARD := 7.0

## The two rooms that it is between.
var rooms: Array[RoomPlan] = []
var has_power := false:
	set(on):
		if on != has_power or _sign.material_override == null:
			_sign.material_override = PlainShapes.shining(Chore.READY if on else Chore.TO_DO)
		has_power = on
## From 0 while it is shut to 1.
var open := 0.0

var _idle := INF
var _sign: MeshInstance3D


func _init(from: RoomPlan, to: RoomPlan, side: int) -> void:
	rooms = [from, to]
	sync_to_physics = false
	collision_layer = PlayerMover.WORLD_LAYER
	collision_mask = 0
	var out := Vector3(RoomPlan.SIDES[side].x, 0.0, -RoomPlan.SIDES[side].y)
	var along := Vector3(absf(out.z), 0.0, absf(out.x))
	position = from.middle + out * RoomPlan.PITCH * 0.5 + along * from.doors[side].x
	rotation.y = 0.0 if out.x == 0.0 else PI * 0.5
	var solid := CollisionShape3D.new()
	solid.shape = BoxShape3D.new()
	solid.shape.size = SIZE
	solid.position.y = SIZE.y * 0.5
	add_child(solid)
	PlainShapes.box(self, SIZE, solid.position, PlainShapes.painted(PAINT))
	for y: float in [0.12, 1.0, 1.95, SIZE.y - 0.12]:
		PlainShapes.box(self, Vector3(SIZE.x, 0.2, SIZE.z + 0.08), Vector3(0.0, y, 0.0), PlainShapes.painted(RIBS))
	_sign = PlainShapes.box(self, Vector3(0.7, 0.07, SIZE.z + 0.05), Vector3(0.0, 1.48, 0.0), null)
	has_power = false


func is_free() -> bool:
	return open >= FREE


## So many of you are there to lift it.
func step(hands: int, delta: float) -> void:
	var was := open
	_idle = 0.0 if hands > 0 else _idle + delta
	if hands > 0:
		var pace := 1.0 / SLIDES if has_power else (1.0 + MORE_HANDS * (mini(hands, MOST_HANDS) - 1)) / LIFTS
		open = minf(open + pace * delta, 1.0)
	elif _idle > WAITS:
		open = maxf(open - delta / FALLS, 0.0)
	if open == was:
		return
	position.y = open * SIZE.y
	if was == 0.0:
		_sound(preload("res://audio/door_slides.wav") if has_power else preload("res://audio/door_lifts.wav"))
	elif open == 0.0:
		_sound(preload("res://audio/door_drops.wav"))


## Somebody does not wait until it is up.
func burst_open() -> void:
	_idle = 0.0
	open = 1.0
	position.y = SIZE.y
	_sound(preload("res://audio/brute_crash.wav"))


func _sound(what: AudioStream) -> void:
	var at := Vector3(position.x, 1.2, position.z)
	Effects.sound(get_parent(), at, what, -2.0, randf_range(0.93, 1.07)).unit_size = HEARD
