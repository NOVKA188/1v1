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
## Whoever only comes past lifts it less than this, and nobody hears it.
const CREAKS := 0.08
const PAINT := Color("3b3f49")
const RIBS := Color("2a2d35")
const JAMMED := Color("d8322a")
## How loud it is, in dB: lifted by hand, when it has fallen all the way, and with power. Somebody
## goes through one all the time, so it is a little louder than steps and no louder than a shot.
const LIFTING := -12.0
const FALLING := -10.0
const SLIDING := -18.0
## So far away it is as loud as right next to it, and from here on nobody hears it, in metres.
const NEAR := 4.0
const FAR := 22.0

## The two rooms that it is between.
var rooms: Array[RoomPlan] = []
var has_power := false:
	set(on):
		if on != has_power:
			has_power = on
			_show_sign()
## Nobody gets it open any more, with or without power.
var is_jammed := false:
	set(on):
		is_jammed = on
		_show_sign()
## From 0 while it is shut to 1.
var open := 0.0

var _idle := INF
## How far it was open before it began to fall.
var _highest := 0.0
var _sign: MeshInstance3D


func _init(from: RoomPlan, to: RoomPlan, side: int) -> void:
	rooms = [from, to]
	sync_to_physics = false
	collision_layer = PlayerMover.WORLD_LAYER
	collision_mask = 0
	position = from.door_at(side)
	rotation.y = 0.0 if side % 2 == 0 else PI * 0.5
	var solid := CollisionShape3D.new()
	solid.shape = BoxShape3D.new()
	solid.shape.size = SIZE
	solid.position.y = SIZE.y * 0.5
	add_child(solid)
	PlainShapes.box(self, SIZE, solid.position, PlainShapes.painted(PAINT))
	for y: float in [0.12, 1.0, 1.95, SIZE.y - 0.12]:
		PlainShapes.box(self, Vector3(SIZE.x, 0.2, SIZE.z + 0.08), Vector3(0.0, y, 0.0), PlainShapes.painted(RIBS))
	_sign = PlainShapes.box(self, Vector3(0.7, 0.07, SIZE.z + 0.05), Vector3(0.0, 1.48, 0.0), null)
	_show_sign()


func is_free() -> bool:
	return open >= FREE


func _show_sign() -> void:
	_sign.material_override = PlainShapes.shining(JAMMED if is_jammed else Chore.READY if has_power else Chore.TO_DO)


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
	_highest = maxf(_highest, open)
	if was <= CREAKS and open > CREAKS:
		_sound(preload("res://audio/door_slides.wav") if has_power else preload("res://audio/door_lifts.wav"), SLIDING if has_power else LIFTING)
	elif open == 0.0:
		if _highest > CREAKS and not has_power:
			_sound(preload("res://audio/door_drops.wav"), FALLING + linear_to_db(_highest))
		_highest = 0.0


## Somebody does not wait until it is up.
func burst_open() -> void:
	_idle = 0.0
	open = 1.0
	position.y = SIZE.y
	_highest = 1.0
	Effects.sound(get_parent(), _middle(), preload("res://audio/brute_crash.wav"), -2.0)


func _sound(what: AudioStream, volume_db: float) -> void:
	var sound := Effects.sound(get_parent(), _middle(), what, volume_db)
	sound.unit_size = NEAR
	sound.max_distance = FAR


## It may be up in the wall by now.
func _middle() -> Vector3:
	return Vector3(position.x, 1.2, position.z)
