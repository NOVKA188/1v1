@tool
class_name DeadlyPlace
extends Node3D
## A part of an arena that nobody gets out of: a drop without an end, or lava. Whoever's
## feet get into it is dead at once.
##
## The origin is the middle of its top side.

enum Kind { NONE, VOID, LAVA }

const GROUP := &"deadly_places"

@export var kind := Kind.VOID
## The height goes down from the origin. Make it a few metres at least, so that nobody
## falls through it between two ticks.
@export var size := Vector3(10.0, 4.0, 10.0)


func _ready() -> void:
	add_to_group(GROUP)


func holds(feet: Vector3) -> bool:
	var inside := to_local(feet)
	return (absf(inside.x) < size.x * 0.5 and absf(inside.z) < size.z * 0.5
			and inside.y < 0.0 and inside.y > -size.y)


## What somebody whose feet are there dies of.
static func kind_at(feet: Vector3, tree: SceneTree) -> Kind:
	for place: DeadlyPlace in tree.get_nodes_in_group(GROUP):
		if place.holds(feet):
			return place.kind
	return Kind.NONE
