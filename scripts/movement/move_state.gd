class_name MoveState
extends RefCounted
## Everything the movement step remembers from one tick to the next.
## Copying this object is all it takes to save, restore or rewind a player.

enum Mode { GROUND, SLIDE, AIR, LATCH, WALL_RUN }

## Position of the feet.
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var mode := Mode.AIR
## Using the short hull, for slides and low gaps.
var low := false
var ground_normal := Vector3.UP

var air_time := 0.0
## Time left to still jump after walking off something.
var coyote := 0.0
## What was walked off is a real drop, so a late jump still counts as an edge.
var left_ledge := false
var left_sliding := false
## Time left on a jump that was pressed early.
var jump_buffer := 0.0

## The slide key was pressed, or held through a landing, since the last slide.
var slide_armed := false
var slide_cooldown := 0.0
var land_time := 1.0
var land_impact := 0.0

## Already used the pad under the feet. It works again after leaving it.
var on_pad := false
## Time left in which the ground takes no speed away.
var glide := 0.0

var wall_normal := Vector3.ZERO
## Time since a wall was last in reach.
var wall_time := 1.0
## Speed the next kick can still use.
var carried_speed := 0.0
var latch_time := 0.0
## Hang time left until the next landing.
var latch_left := 0.0
var latch_lock := 0.0
var kicks_left := 0

## The last wall that was run along, and the time left on it. Only landing or
## another wall gives a fresh run.
var run_wall := Plane()
var run_left := 0.0

static var _fields: PackedStringArray


func on_ground() -> bool:
	return mode == Mode.GROUND or mode == Mode.SLIDE


## Speed over the ground, ignoring up and down.
func flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func copy() -> MoveState:
	var other := MoveState.new()
	other.become(self)
	return other


func become(other: MoveState) -> void:
	for field in _field_names():
		set(field, other.get(field))


func same_as(other: MoveState) -> bool:
	for field in _field_names():
		if get(field) != other.get(field):
			return false
	return true


func _field_names() -> PackedStringArray:
	if _fields.is_empty():
		for property in get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_fields.append(property.name)
	return _fields
