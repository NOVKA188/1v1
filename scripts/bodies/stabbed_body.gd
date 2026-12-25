class_name StabbedBody
extends DeadBody
## Many quick stabs. It stays whole, sinks to its knees and tips over forwards.

const STABS := 6
const PAUSE := 0.065
const WIDE := 0.022
const SLIM := 3.2
const KNEELS := 0.36
const TIPS := 3.4


func _fall() -> void:
	var trunk := looks[&"Trunk"].global_position - middle
	aim = hit.shooter.look().slide(Vector3.UP).normalized()
	var side := aim.cross(Vector3.UP).normalized()
	var holes := PackedVector4Array()
	holes.resize(STABS)
	_tell(&"shot", aim)
	_tell(&"slim", SLIM)
	_tell(&"seam", 0.02)
	var stand := _stand()
	for i in STABS:
		var at := trunk + side * randf_range(-0.16, 0.16) + Vector3.UP * randf_range(-0.2, 0.33)
		_after(PAUSE * i + 0.01, func() -> void:
			holes[i] = Vector4(at.x, at.y, at.z, WIDE)
			_tell(&"holes", holes)
			stand.linear_velocity = velocity * 0.4 + aim * 1.4
			stand.looks.rotation = _over(aim) * 0.1 + Vector3.UP * randf_range(-0.12, 0.12)
			var back := _in_time()
			back.tween_property(stand.looks, "rotation", Vector3.ZERO, PAUSE)
			if not is_own:
				var where := stand.global_position + at - aim * 0.2
				Effects.slit(self, where, (side * cos(i * 2.4) + Vector3.UP * sin(i * 2.4)) * 0.75, hit.gun.color, 0.045, 0.16)
				Effects.sparks(self, where + aim * 0.4, aim, hit.gun.color, 5, 12.0, 14.0, 0.2))
	_after(PAUSE * STABS + 0.06, func() -> void:
		var limp := _go_limp(stand)
		if not on_ground:
			return
		limp[&"Trunk"].lock_rotation = true
		_after(KNEELS, func() -> void:
			limp[&"Trunk"].lock_rotation = false
			limp[&"Trunk"].angular_velocity = _over(-aim) * TIPS))
