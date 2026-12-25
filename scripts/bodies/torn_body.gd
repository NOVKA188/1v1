class_name TornBody
extends DeadBody
## The blast tears the upper half to bits, which fly on with it. The legs are left
## standing for a moment, until they notice.

const SPEED := Vector2(7.0, 16.0)
const STANDS := 0.45
const SOONER := 0.18
const TOPPLES := 2.6
## How many bits each part goes into, down its length and across.
const BITS := {
	&"Head": Vector2i(1, 1), &"Shoulders": Vector2i(3, 1), &"Trunk": Vector2i(3, 2),
	&"UpperArmL": Vector2i(2, 1), &"UpperArmR": Vector2i(2, 1), &"ForearmL": Vector2i(1, 1), &"ForearmR": Vector2i(1, 1),
}


func _fall() -> void:
	_tell(&"ragged", 0.09)
	_tell(&"seam", 0.05)
	for part: StringName in BITS:
		for y in BITS[part].x:
			for x in BITS[part].y:
				var bit := _bit(looks[part], Vector2(x, y) / Vector2(BITS[part].y, BITS[part].x), Vector2.ONE / Vector2(BITS[part].y, BITS[part].x))
				var out := (bit.global_position - middle).slide(aim)
				bit.linear_velocity = velocity * 0.6 + aim * randf_range(SPEED.x, SPEED.y) + out * randf_range(2.0, 6.0)\
						+ any_way() * 1.5 + Vector3.UP * randf_range(0.0, 3.0)
				bit.angular_velocity = any_way() * 22.0
		looks[part].free()
		looks.erase(part)
	var wait := STANDS
	for thigh: StringName in LEGS:
		var leg := _knock_off([thigh, LEGS[thigh]])
		leg.lock_rotation = true
		leg.linear_velocity = velocity * 0.6 + aim * 1.2
		_after(wait, func() -> void:
			leg.lock_rotation = false
			leg.angular_velocity = _over(aim.rotated(Vector3.UP, randf_range(-1.4, 1.4))) * TOPPLES)
		wait -= SOONER


## A piece of a part, from there on and that large, as shares of it.
func _bit(part: MeshInstance3D, from: Vector2, size: Vector2) -> Remains:
	var extent := Vector2(part.mesh.radius * 2.0, part.mesh.height)
	var low := (from - Vector2.ONE * 0.5) * extent
	var high := low + size * extent
	var core := _bone(part) * 0.5
	var at := Vector3((low.x + high.x) * 0.5, clampf((low.y + high.y) * 0.5, -core, core), 0.0)
	var piece := _piece(Transform3D(part.global_basis.orthonormalized(), part.global_transform * at))
	var look := _copy(part)
	look.set_instance_shader_parameter(&"limits", Vector4(low.y, high.y, low.x, high.x))
	look.reparent(piece.looks)
	piece.add_solid(part.mesh.radius * 0.8, 0.0)
	piece.reset_physics_interpolation()
	return piece
