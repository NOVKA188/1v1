class_name BaseballBatModel
extends BladeModel
## The baseball bat. A figure swings it with both hands.

## Around this point it turns once it is in the air, and here the left hand holds it.
const MIDDLE := Vector3(0.0, -0.33, 0.0)
const OTHER_HAND := Vector3(0.0, 0.078, 0.0)


func _init() -> void:
	_motion = BaseballBatMotion.new()
	size = 1.3
	closer = -IN_YOUR_HAND
	tip = Vector3(0.0, -0.74, 0.0)
	trail = 0.2
	trail_width = 0.32
	stouter = 0.9


func helping_hand() -> Vector3:
	return _hand.transform * _blade.transform * OTHER_HAND


func help() -> float:
	return 0.0 if _is_own else 1.0 - _motion.pose().slip


func _blade_at(pose: HandPose) -> Transform3D:
	var around_hand := Basis(Vector3.BACK, pose.spins[0] * TAU)
	var in_the_air := Basis(Vector3.BACK, pose.spins[1] * TAU)
	var at := around_hand * (MIDDLE - in_the_air * MIDDLE) * _size + Vector3.DOWN * pose.spins[2]
	return Transform3D((around_hand * in_the_air).scaled(Vector3.ONE * _size), at)
