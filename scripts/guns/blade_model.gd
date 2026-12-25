@abstract
class_name BladeModel
extends GunModel
## A blade in somebody's fist, which moves as its fighter attacks.

## The figure has bigger fists than your own, and may need a bigger blade. Your own hand is
## that much closer to you.
var size := 1.0
var own_size := 1.0
var closer := Vector3.ZERO
## Where the blade begins and where it ends, seen from where it is held.
var heel := Vector3.ZERO
var tip := Vector3.ZERO
## Seconds that the trail of a strike lasts, and how many parts it is made of.
var trail := 0.11
var trail_parts := 18

var _motion: BladeMotion
var _is_own := false
var _size := 1.0
var _closer := Vector3.ZERO

@onready var _hand: Node3D = $Hand
@onready var _blade: Node3D = $Hand/Blade
@onready var _trail: ImmediateMesh = $Trail.mesh


## Where the blade is, seen from the hand.
@abstract func _blade_at(pose: BladeMotion.Pose) -> Transform3D


func _ready() -> void:
	super()
	_size = size
	step(0.0)


## Until then it only shows its side.
func belong_to(fighter: Fighter) -> void:
	_motion.draw()
	step(0.0)
	fighter.wound_up.connect(_motion.wind_up)
	fighter.twirled.connect(_motion.show_off)
	fighter.fired.connect(func(_gun: Gun) -> void:
		if fighter.guns.is_heavy:
			_motion.strike()
		else:
			_motion.attack())


func hand() -> Vector3:
	return _hand.position


## Nothing goes off here.
func flash(_gun: Gun) -> void:
	pass


func show_close_up(zoom: float) -> void:
	super(zoom)
	if not _is_own:
		_is_own = true
		_size = own_size
		_closer = closer
		step(0.0)


func step(delta: float) -> void:
	_motion.step(delta)
	var now := _motion.pose()
	_hand.transform = _hand_at(now)
	_blade.transform = _blade_at(now)
	_draw_trail()


func _hand_at(pose: BladeMotion.Pose) -> Transform3D:
	return Transform3D(Basis(pose.turn), pose.place + _closer)


## A ribbon between the ways that both ends of the blade have just come.
func _draw_trail() -> void:
	_trail.clear_surfaces()
	var cut := _motion.cut(trail)
	if cut.y <= cut.x:
		return
	_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in trail_parts + 1:
		var ago := lerpf(cut.x, cut.y, float(i) / trail_parts)
		var then := _motion.pose(ago)
		var blade := _hand_at(then) * _blade_at(then)
		var strength := 1.0 - ago / trail
		_trail.surface_set_color(Color(1.0, 1.0, 1.0, 0.1 * strength))
		_trail.surface_add_vertex(blade * heel)
		_trail.surface_set_color(Color(1.0, 1.0, 1.0, 0.85 * strength))
		_trail.surface_add_vertex(blade * tip)
	_trail.surface_end()
