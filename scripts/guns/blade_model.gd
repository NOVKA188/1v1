@abstract
class_name BladeModel
extends GunModel
## A blade in somebody's fist, which moves as its fighter attacks.

## How many parts the trail of a strike is made of.
const PARTS := 28

## The figure has bigger fists than your own, and may need a bigger blade. Your own hand is
## that much closer to you.
var size := 1.0
var own_size := 1.0
var closer := Vector3.ZERO
## The end of the blade, seen from where the node is.
var tip := Vector3.ZERO
## Seconds that the trail of a strike lasts, and how wide it is in the middle.
var trail := 0.11
var trail_width := 0.1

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


## The way that the tip has just come, as a cut in the air: wide in the middle, with its
## glow on the side of the hand. It turns its face to whoever looks.
func _draw_trail() -> void:
	_trail.clear_surfaces()
	var cut := _motion.cut(trail)
	if cut.y <= cut.x:
		return
	var tips := PackedVector3Array()
	for i in PARTS + 1:
		tips.append(_tip_at(_motion.pose(lerpf(cut.x, cut.y, float(i) / PARTS))))
	var camera := get_viewport().get_camera_3d()
	var eye := to_local(camera.global_position) if camera else Vector3.ZERO
	var middle := tips[PARTS / 2]
	var aside := (tips[0] - tips[-1]).cross(middle - eye)
	var side := signf(aside.dot(_hand.position - middle)) * trail_width
	_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in PARTS + 1:
		var ago := lerpf(cut.x, cut.y, float(i) / PARTS)
		var along := _motion.along_cut(ago)
		var way := tips[maxi(i - 1, 0)] - tips[mini(i + 1, PARTS)]
		var out := way.cross(tips[i] - eye).normalized() * side * pow(sin(PI * along), 0.8)
		_trail.surface_set_color(Color(1.0, 1.0, 1.0, 1.0 - ago / trail))
		_trail.surface_set_uv(Vector2(along, 0.0))
		_trail.surface_add_vertex(tips[i] - out * 0.16)
		_trail.surface_set_uv(Vector2(along, 1.0))
		_trail.surface_add_vertex(tips[i] + out * 0.84)
	_trail.surface_end()


func _tip_at(pose: BladeMotion.Pose) -> Vector3:
	return _hand_at(pose) * _blade_at(pose) * tip
