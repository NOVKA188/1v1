class_name ButterflyKnifeModel
extends BladeModel
## The butterfly knife. One of its two handles is in the hand. The blade turns around a pin
## in there, and the other handle around a pin in the blade.

## Between the middle of the knife and each of its pins.
const PIN := Vector3(0.0064, 0.0, 0.0)
## Where the fist holds it, seen from between the pins, and where it does while the knife
## goes around the fingers.
const HELD := Vector3(0.0, 0.07, 0.0)
const SLIPPED := Vector3(0.0, 0.015, 0.0)

@onready var _steel: Node3D = $Hand/Blade/Steel
@onready var _loose: Node3D = $Hand/Blade/Steel/Loose


func _init() -> void:
	_motion = ButterflyKnifeMotion.new()
	size = 1.7
	own_size = 1.35
	closer = -GunView.REST
	tip = Vector3(0.0022, -0.0986, 0.0)
	trail = 0.1
	trail_width = 0.035


func step(delta: float) -> void:
	super(delta)
	var now := _motion.pose()
	_steel.transform = _steel_at(now)
	_loose.transform = Transform3D(Basis(Vector3.BACK, now.spins[1] * TAU), PIN)


func _blade_at(pose: BladeMotion.Pose) -> Transform3D:
	var turned := Basis(Vector3.BACK, pose.spins[2] * TAU).scaled(Vector3.ONE * _size)
	return Transform3D(turned, turned * -HELD.lerp(SLIPPED, pose.slip))


## The blade, seen from the handle that is held.
static func _steel_at(pose: BladeMotion.Pose) -> Transform3D:
	var turned := Basis(Vector3.BACK, pose.spins[0] * TAU)
	return Transform3D(turned, turned * PIN - PIN)


func _tip_at(pose: BladeMotion.Pose) -> Vector3:
	return _hand_at(pose) * _blade_at(pose) * _steel_at(pose) * tip
