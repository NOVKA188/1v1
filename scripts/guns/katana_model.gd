class_name KatanaModel
extends BladeModel
## The katana. In your own hands it comes with its sheath.

## Where the fist holds the handle, seen from the guard.
const HELD := Vector3(-0.0005, 0.07, 0.0)
const LENGTH := 0.7
## Where the sheath goes while nobody needs it.
const AWAY := Vector3(0.22, -0.32, 0.1)
const OWN_ELBOW := Vector3(-0.27, -0.3, -0.42)

@onready var _sheath: Node3D = $Sheath


func _init() -> void:
	_motion = KatanaMotion.new()
	closer = -GunView.REST
	tip = Vector3(-0.112, -LENGTH, 0.0)
	trail = 0.26
	trail_width = 0.26


func _ready() -> void:
	super()
	_sheath.visible = false


func belong_to(fighter: Fighter) -> void:
	super(fighter)
	(_motion as KatanaMotion).sheathed.connect(_on_sheathed.bind(fighter))


func elbow() -> Vector3:
	return OWN_ELBOW + _closer if _is_own else super()


func step(delta: float) -> void:
	super(delta)
	if _is_own:
		_sheath.visible = true
		_sheath.transform = _sheath_at(_motion.pose())


func _blade_at(pose: BladeMotion.Pose) -> Transform3D:
	var turned := Basis(Vector3.BACK, pose.spins[0] * TAU).scaled(Vector3.ONE * _size)
	return Transform3D(turned, turned * -HELD)


func _sheath_at(pose: BladeMotion.Pose) -> Transform3D:
	var places: Array[Transform3D] = []
	for where: Array in [KatanaMotion.HANGS, KatanaMotion.HELD_UP]:
		var with_sword := BladeMotion.Pose.of(where)
		places.append(_hand_at(with_sword) * _blade_at(with_sword))
	return places[0].interpolate_with(places[1], pose.spins[1]).translated(AWAY * pose.slip)


func _on_sheathed(fighter: Fighter) -> void:
	_flash.burst(fighter.gun(), 2.0)
	fighter.sheathed.emit()
