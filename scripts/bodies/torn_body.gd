class_name TornBody
extends DeadBody
## The blast tears the upper half to bits, which fly on with it. The legs are left
## standing for a moment, until they notice.

const SPEED := Vector2(7.0, 16.0)
const STANDS := 0.45
const SOONER := 0.18
const TOPPLES := 2.6
## How many bits each part goes into, across and down its length.
const BITS := {
	&"Head": Vector2(2, 1), &"Shoulders": Vector2(1, 3), &"Trunk": Vector2(2, 3),
	&"UpperArmL": Vector2(1, 2), &"UpperArmR": Vector2(1, 2), &"ForearmL": Vector2(1, 1), &"ForearmR": Vector2(1, 1),
}
## Their edges are this ragged, and glow this wide for a moment.
const RAGGED := 0.09
const SEAM := 0.04
const COOLS := 0.5
## Further away than any part of a body.
const FAR := 1000.0


func _fall() -> void:
	_flash(Effects.burst, looks[&"Shoulders"].global_position, 1.2)
	_tell(&"ragged", RAGGED)
	_in_time().tween_method(func(seam: float) -> void: _tell(&"seam", seam), SEAM, 0.0, COOLS)
	for title: StringName in BITS:
		for y in BITS[title].y:
			for x in BITS[title].x:
				_throw(_bit(looks[title], Vector2(x, y), BITS[title]))
		looks[title].free()
		looks.erase(title)
	var wait := STANDS
	for thigh: StringName in LEGS:
		var leg := _knock_off([thigh, LEGS[thigh]])
		leg.lock_rotation = true
		leg.linear_velocity = velocity * 0.6 + aim * 1.2
		_after(wait, func() -> void:
			leg.lock_rotation = false
			leg.angular_velocity = _over(aim.rotated(Vector3.UP, randf_range(-1.4, 1.4))) * TOPPLES)
		wait -= SOONER


func _throw(bit: Remains) -> void:
	var out := (bit.global_position - middle).slide(aim)
	bit.fly(velocity * 0.6 + aim * randf_range(SPEED.x, SPEED.y) + out * randf_range(2.0, 6.0) + any_way() * 1.5
			+ Vector3.UP * randf_range(0.0, 3.0), any_way() * 22.0)


## One of so many pieces of a part.
func _bit(part: MeshInstance3D, number: Vector2, count: Vector2) -> Remains:
	var size := Vector2(part.mesh.radius * 2.0, part.mesh.height) / count
	var low := (number - count * 0.5) * size
	var high := low + size
	var core := _bone(part) * 0.5
	var at := Vector3((low.x + high.x) * 0.5, clampf((low.y + high.y) * 0.5, -core, core), 0.0)
	var piece := _piece(Transform3D(part.global_basis.orthonormalized(), part.global_transform * at))
	var look := _copy(part)
	look.set_instance_shader_parameter(&"limits", Vector4(
			low.y if number.y > 0.0 else -FAR, high.y if number.y < count.y - 1.0 else FAR,
			low.x if number.x > 0.0 else -FAR, high.x if number.x < count.x - 1.0 else FAR))
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look.reparent(piece.looks)
	piece.add_solid(part.mesh.radius * 0.8, 0.0)
	piece.reset_physics_interpolation()
	return piece
