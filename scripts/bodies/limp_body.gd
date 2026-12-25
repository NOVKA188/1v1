class_name LimpBody
extends DeadBody
## Riddled with small holes, but still in one piece. It goes limp and tumbles backwards.

const HOLES := 6
const WIDE := Vector2(0.036, 0.05)
const TUMBLES := 3.4


func _fall() -> void:
	var trunk := looks[&"Trunk"].global_position - middle
	var side := aim.cross(Vector3.UP).normalized()
	var holes := PackedVector4Array()
	for i in HOLES:
		var at := trunk + side * randf_range(-0.17, 0.17) + Vector3.UP * randf_range(-0.32, 0.32)
		holes.append(Vector4(at.x, at.y, at.z, randf_range(WIDE.x, WIDE.y)))
	_tell(&"shot", aim)
	_tell(&"holes", holes)
	_flash(Effects.blow, middle + trunk, 0.4)
	if hit.is_special:
		_knock_head_off()
	_tip(_go_limp(), _over(aim) * TUMBLES, feet)
