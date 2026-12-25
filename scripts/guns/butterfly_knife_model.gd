class_name ButterflyKnifeModel
extends BladeModel
## The butterfly knife. One of its two handles is in the hand. The blade turns around a pin
## in there, and the other handle around a pin in the blade.

## Between the middle of the knife and each of its pins.
const PIN := Vector3(0.0064, 0.0, 0.0)
## Where the fist holds it, seen from between the pins, and where the fist is while the
## knife only lies on its front.
const HELD := Vector3(0.0, 0.045, 0.0)
const SLIPPED := Vector3(0.0, 0.045, -0.027)
const OWN_SIZE := 1.5
## Your elbow, seen from your eyes. It is further back than for a gun, so that the handles
## stay in the fist and behind the arm.
const OWN_ELBOW := Vector3(0.36, -0.62, 0.1)

@onready var _open: Node3D = $Hand/Blade/Steel
@onready var _loose: Node3D = $Hand/Blade/Steel/Loose


func _init() -> void:
	_motion = ButterflyKnifeMotion.new()
	size = 2.0
	own_size = OWN_SIZE
	closer = -IN_YOUR_HAND
	tip = Vector3(-0.0085, -0.108, 0.0)
	trail = 0.12
	trail_width = 0.08


func elbow() -> Vector3:
	return OWN_ELBOW + _closer if _is_own else super()


func step(delta: float) -> void:
	super(delta)
	var now := _motion.pose()
	_open.transform = _steel_at(now)
	_loose.transform = Transform3D(_turned(now.spins[1]), PIN)


func _blade_at(pose: BladeMotion.Pose) -> Transform3D:
	return Transform3D(Basis(), -HELD.lerp(SLIPPED, pose.slip)).scaled(Vector3.ONE * _size)


## The blade, seen from the handle that is held.
static func _steel_at(pose: BladeMotion.Pose) -> Transform3D:
	var turned := _turned(pose.spins[0])
	return Transform3D(turned, turned * PIN - PIN)


## Open, they rest against each other.
static func _turned(spins: float) -> Basis:
	return Basis(Vector3.BACK, minf(spins, 0.0) * TAU)


func _tip_at(pose: BladeMotion.Pose) -> Vector3:
	return _hand_at(pose) * _blade_at(pose) * _steel_at(pose) * tip
