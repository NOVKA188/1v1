class_name KarambitModel
extends GunModel
## The karambit in somebody's hand, with one finger through its ring. The hand moves
## around, and the blade around the finger.

## Where the blade begins and where it ends, seen from the middle of the ring.
const HEEL := Vector3(0.0, -0.15, 0.0)
const TIP := Vector3(-0.118, -0.218, 0.0)

## Seconds that the trail of a strike lasts.
const TRAIL := 0.11
const TRAIL_PARTS := 18

var _motion := KarambitMotion.new()

@onready var _hand: Node3D = $Hand
@onready var _blade: Node3D = $Hand/Blade
@onready var _trail: ImmediateMesh = $Trail.mesh


func _ready() -> void:
	super()
	step(0.0)


func belong_to(fighter: Fighter) -> void:
	$Hand/Finger.material_override.set_shader_parameter(&"color", fighter.color())
	fighter.wound_up.connect(_motion.wind_up)
	fighter.twirled.connect(_motion.twirl)
	fighter.fired.connect(func(_gun: Gun) -> void:
		if fighter.guns.is_heavy:
			_motion.strike()
		else:
			_motion.slash())


func hand() -> Vector3:
	return _hand.position


## Nothing goes off here.
func flash(_gun: Gun) -> void:
	pass


func step(delta: float) -> void:
	_motion.step(delta)
	var now := _motion.pose()
	_hand.transform = now.hand()
	_blade.rotation.z = now.spins * TAU
	_draw_trail()


## A ribbon between the ways that both ends of the blade have just come.
func _draw_trail() -> void:
	_trail.clear_surfaces()
	var cut := _motion.cut(TRAIL)
	if cut.y <= cut.x:
		return
	_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in TRAIL_PARTS + 1:
		var ago := lerpf(cut.x, cut.y, float(i) / TRAIL_PARTS)
		var then := _motion.pose(ago)
		var ring := then.hand() * _blade.transform.rotated_local(Vector3.BACK, then.spins * TAU - _blade.rotation.z)
		var strength := 1.0 - ago / TRAIL
		_trail.surface_set_color(Color(1.0, 1.0, 1.0, 0.1 * strength))
		_trail.surface_add_vertex(ring * HEEL)
		_trail.surface_set_color(Color(1.0, 1.0, 1.0, 0.85 * strength))
		_trail.surface_add_vertex(ring * TIP)
	_trail.surface_end()
