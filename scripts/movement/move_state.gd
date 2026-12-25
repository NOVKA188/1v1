class_name MoveState
extends RefCounted
## Everything the movement step remembers from one tick to the next.
## Copying this object is all it takes to save, restore or rewind a player.

## Snapshots and replays hold these numbers, so a new one goes to the end.
enum Mode { GROUND, SLIDE, AIR, LATCH, WALL_RUN, HOOK, RAIL }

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
## Time since the slide going on began.
var slide_time := 0.0
var land_time := 1.0
var land_impact := 0.0

## What dashes, hanging and wall runs use up, as a share of a full bar.
var stamina := 1.0
## Time left on a dash that was pressed early, and where it was meant to go.
var dash_buffer := 0.0
var dash_way := Vector3.ZERO
## Time left on the dash going on.
var dash_left := 0.0
## On the way down after a dash straight down, until they land or something stops it.
var diving := false
## How much of the speed is left when the dash ends.
var dash_after := 1.0
## Dashes left until the next landing.
var dashes_left := 0

## How many times as fast as usual they run. A blade in hand changes it, and so does haste,
## but not from one moment to the next.
var pace := 1.0
## How many times as high as usual the limit for all of their boosts is.
var haste := 1.0

## Gates they have gone through, and how far around those have turned them, in radians.
var gates := 0
var turned := 0.0

## Already used the pad under the feet. It works again after leaving it.
var on_pad := false
## The keys they held when a launch pad threw them, or when they came onto a rail. Those do
## not steer until they change, or until the flight or the ride is over.
var thrown_with := Vector2.ZERO
## Time left in which the ground takes no speed away.
var glide := 0.0

var wall_normal := Vector3.ZERO
## Time since a wall was last in reach.
var wall_time := 1.0
## Speed the next kick can still use.
var carried_speed := 0.0
var latch_time := 0.0
var latch_lock := 0.0
var kicks_left := 0

## The last wall that was run along, and for how long. A run climbs first and then
## sinks. Only landing or another wall lets you climb again.
var run_wall := Plane()
var run_time := 0.0

## Where the line of a grapple ends that pulls them, how fast it gets them at most, how
## hard it pulls, and for how long yet.
var hook := Vector3.ZERO
var hook_speed := 0.0
var hook_pull := 0.0
var hook_left := 0.0
## The way onto the top of the wall it pulls them over, or zero if it does not.
var hook_over := Vector3.ZERO
## Time that something has been in the way of the line.
var hook_blocked := 0.0

## Which rail they ride, how many metres along they are, and how far off it, which is over
## soon. After leaving one, no rail catches them for a moment.
var rail := -1
var rail_at := 0.0
var rail_off := Vector3.ZERO
var rail_lock := 0.0

static var _fields: PackedStringArray


func on_ground() -> bool:
	return mode == Mode.GROUND or mode == Mode.SLIDE


func on_wall() -> bool:
	return mode == Mode.LATCH or mode == Mode.WALL_RUN


## Speed over the ground, ignoring up and down.
func flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## What is left of a speed without the moment's burst of a dash.
func lasting(speed: float) -> float:
	return speed * dash_after if dash_left > 0.0 else speed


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
