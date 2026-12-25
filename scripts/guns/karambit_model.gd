class_name KarambitModel
extends BladeModel
## The karambit in somebody's fist, with its ring sticking out at the top and the blade
## at the bottom. For a spin the handle slips out of the fist and turns around a finger.

## Where the middle of the ring is, seen from the middle of the fist, with the fist
## around the handle and with only a finger in the ring.
const HELD := Vector3(0.0, 0.064, 0.0)
const ON_A_FINGER := Vector3(0.0, 0.012, -0.054)
## Where the blade begins, seen from the middle of the ring.
const HEEL := Vector3(-0.01, -0.124, 0.0)
const TRAIL_PARTS := 18


func _init() -> void:
	_motion = KarambitMotion.new()
	size = 1.5
	own_size = 1.08
	closer = Vector3(-0.053, 0.095, 0.12)
	tip = Vector3(-0.126, -0.242, 0.0)


func _blade_at(pose: BladeMotion.Pose) -> Transform3D:
	var turned := Basis(Vector3.BACK, pose.spins[0] * TAU).scaled(Vector3.ONE * _size)
	return Transform3D(turned, HELD.lerp(ON_A_FINGER, pose.slip) * _size)


## A ribbon between the ways that both ends of the blade have just come.
func _draw_trail() -> void:
	_trail.clear_surfaces()
	var cut := _motion.cut(trail)
	if cut.y <= cut.x:
		return
	_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in TRAIL_PARTS + 1:
		var ago := lerpf(cut.x, cut.y, float(i) / TRAIL_PARTS)
		var then := _motion.pose(ago)
		var blade := _hand_at(then) * _blade_at(then)
		var strength := 1.0 - ago / trail
		_trail.surface_set_color(Color(1.0, 1.0, 1.0, 0.1 * strength))
		_trail.surface_add_vertex(blade * HEEL)
		_trail.surface_set_color(Color(1.0, 1.0, 1.0, 0.85 * strength))
		_trail.surface_add_vertex(blade * tip)
	_trail.surface_end()
