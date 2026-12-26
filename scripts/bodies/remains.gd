class_name Remains
extends RigidBody3D
## A piece of a dead body. It bumps into the arena, but is in nobody's way.

## Pieces closer than this to your eyes are not drawn, least of all your own.
const IN_YOUR_FACE := 0.9
## They fall faster than anybody who jumps, or it would take too long to see how it ends.
const WEIGHT := 1.7

## All that can be seen of it.
var looks := Node3D.new()


func _init() -> void:
	collision_layer = 0
	collision_mask = PlayerMover.WORLD_LAYER
	gravity_scale = WEIGHT
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.2
	add_child(looks)


## A ball or a capsule that bumps into things.
func add_solid(radius: float, height: float, place := Transform3D.IDENTITY) -> void:
	var solid := CollisionShape3D.new()
	if height > radius * 2.0:
		solid.shape = CapsuleShape3D.new()
		solid.shape.height = height
	else:
		solid.shape = SphereShape3D.new()
	solid.shape.radius = radius
	solid.transform = place
	add_child(solid)


## Flies like the point of a bigger thing that turns around another one.
func fly(speed: Vector3, spin := Vector3.ZERO, around := global_position) -> void:
	linear_velocity = speed + spin.cross(global_position - around)
	angular_velocity = spin


## It drops, no matter what held it until now.
func fall() -> void:
	gravity_scale = WEIGHT
	linear_damp = 0.0


## Stays where it is for so many seconds, and flies off after that.
func fly_off(speed: Vector3, spin: Vector3, wait: float) -> void:
	freeze = true
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(wait)
	tween.tween_callback(func() -> void:
		freeze = false
		linear_velocity = speed
		angular_velocity = spin)
