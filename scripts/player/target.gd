@abstract
class_name Target
extends Node3D
## Anybody whom shots and strikes can meet: a fighter, or a monster from the floors below.

## All of them, whatever they are.
const TARGETS := &"targets"

var health := 0.0
## Dead, or not there yet.
var down := false
## How far they are turned to the left, in radians.
var yaw := 0.0


## Takes the damage and the push of a hit.
@abstract func take(hit: Hit) -> void


## The health that they start with.
@abstract func most_health() -> float


## How fast they move, and where to.
@abstract func moving() -> Vector3


@abstract func color() -> Color


# --- Where the body is ----------------------------------------------------


## The line down the middle of the body. All that is no further from it than thickness() can
## be hit.
@abstract func spine() -> Array[Vector3]


@abstract func head() -> Vector3


@abstract func eyes() -> Vector3


@abstract func middle() -> Vector3


func thickness() -> float:
	return PlayerMover.RADIUS


func head_size() -> float:
	return Fighter.HEAD_RADIUS


## Nothing of the body or the head is further from the middle than this.
func reach() -> float:
	return 1.7


func nearest_point(to: Vector3) -> Vector3:
	var line := spine()
	var inside := Geometry3D.get_closest_point_to_segment(to, line[0], line[1])
	return inside + (to - inside).limit_length(thickness())


func distance_to(point: Vector3) -> float:
	return nearest_point(point).distance_to(point)


# --- Who can hit them -----------------------------------------------------


## Nothing can hit them right now.
func is_safe() -> bool:
	return false


## They are on the same side, so shots and strikes go through them.
func is_friend_of(_other: Target) -> bool:
	return false
