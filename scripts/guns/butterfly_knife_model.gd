class_name ButterflyKnifeModel
extends BladeModel
## The butterfly knife. One of its two handles is in the hand. The blade turns around a pin
## in there, and the other handle around a pin in the blade.

## Between the middle of the knife and each of its pins.
const PIN := Vector3(0.0064, 0.0, 0.0)
## Where the fist holds it, seen from between the pins, and where the fist is while the
## knife only lies on it.
const HELD := Vector3(0.0, 0.07, 0.0)
const SLIPPED := Vector3(-0.042, 0.022, 0.0)

@onready var _open: Node3D = $Hand/Blade/Steel
@onready var _loose: Node3D = $Hand/Blade/Steel/Loose


func _init() -> void:
	_motion = ButterflyKnifeMotion.new()
	size = 2.0
	own_size = 1.35
	closer = -GunView.REST
	tip = Vector3(0.0022, -0.0986, 0.0)
	trail = 0.1
	trail_width = 0.05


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
