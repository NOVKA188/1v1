class_name KarambitModel
extends BladeModel
## The karambit in somebody's fist, with its ring sticking out at the top and the blade
## at the bottom. For a spin the handle slips out of the fist and turns around a finger.

## Where the middle of the ring is, seen from the middle of the fist, with the fist
## around the handle and with only a finger in the ring.
const HELD := Vector3(0.0, 0.064, 0.0)
const ON_A_FINGER := Vector3(0.0, 0.012, -0.054)


func _init() -> void:
	_motion = KarambitMotion.new()
	size = 1.5
	own_size = 1.08
	closer = Vector3(-0.053, 0.095, 0.12)
	# Seen from the middle of the ring.
	heel = Vector3(-0.01, -0.124, 0.0)
	tip = Vector3(-0.126, -0.242, 0.0)


func _blade_at(pose: BladeMotion.Pose) -> Transform3D:
	var turned := Basis(Vector3.BACK, pose.spins[0] * TAU).scaled(Vector3.ONE * _size)
	return Transform3D(turned, HELD.lerp(ON_A_FINGER, pose.slip) * _size)
