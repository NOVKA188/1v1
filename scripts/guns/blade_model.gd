@abstract
class_name BladeModel
extends GunModel
## A blade in somebody's fist, which moves as its fighter attacks.

## How many parts the trail of a strike is made of, and how much of its width is on either
## side of the way of the tip.
const PARTS := 28
const OUTSIDE := -0.2
const INSIDE := 0.8
## Seconds for which it stands still once it has met a shot, so that you can feel it.
const HANGS := 0.05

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
var _hangs_for := 0.0

@onready var _hand: Node3D = $Hand
@onready var _blade: Node3D = $Hand/Blade
@onready var _trail: ImmediateMesh = $Trail.mesh
## What light can run along.
@onready var _steel := find_children("Back") + find_children("Side") + find_children("Edge") + find_children("Barrel")


## Where the blade is, seen from the hand.
@abstract func _blade_at(pose: HandPose) -> Transform3D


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
	fighter.shot_turned.connect(func(_shot: Projectile, _new_number: int, _at: Vector3, _velocity: Vector3) -> void:
		if fighter.guns.swing_left > 0.0:
			_hangs_for = HANGS)


## Right through the flat of the blade.
func mirror() -> Plane:
	var place := _hand.transform * _blade.transform
	return Plane(place.basis.z.normalized(), place.origin)


func hand() -> Vector3:
	return _hand.position


func fist() -> Vector3:
	return _hand.position


func side_of_cut(eye: Vector3) -> Vector3:
	if not _motion.has_cut():
		return super(eye)
	var from := global_transform * _tip_at(_motion.in_cut(0.0))
	var to := global_transform * _tip_at(_motion.in_cut(1.0))
	return (from - eye).cross(to - eye).normalized()


## Nothing goes off here.
func flash(_gun: Gun, _bullets := 1) -> void:
	pass


## The trail of a strike stays in the air until somebody moves it on.
func show_use(_gun: Gun, _seconds: float) -> void:
	_motion.strike()
	step(trail * 0.5)


func show_close_up(zoom: float) -> void:
	super(zoom)
	if not _is_own:
		_is_own = true
		_motion.is_own = true
		_size = own_size
		_closer = closer
		step(0.0)


func step(delta: float) -> void:
	_motion.step(maxf(delta - _hangs_for, 0.0))
	_hangs_for = maxf(_hangs_for - delta, 0.0)
	var now := _motion.pose()
	_hand.transform = _hand_at(now)
	_blade.transform = _blade_at(now)
	for part: MeshInstance3D in _steel:
		part.set_instance_shader_parameter(&"shine", _motion.shine())
	_draw_trail()


func _hand_at(pose: HandPose) -> Transform3D:
	return Transform3D(Basis(pose.turn), pose.place + _closer)


## The way that the tip has just come, as a cut in the air: wide in the middle, with its
## glow on the side of the hand. It turns its face to whoever looks.
func _draw_trail() -> void:
	_trail.clear_surfaces()
	var cut := _motion.cut(trail)
	if cut.y <= cut.x:
		return
	var along := PackedFloat64Array()
	for i in PARTS + 1:
		along.append(_motion.along_cut(lerpf(cut.x, cut.y, float(i) / PARTS)))
	var tips := _arc(along)
	var camera := get_viewport().get_camera_3d()
	var eye := to_local(camera.global_position) if camera else Vector3.ZERO
	var side := -signf((tips[-1] - tips[0]).cross(tips[0] - eye).dot(_hand.position - tips[0])) * trail_width
	for way: float in [OUTSIDE, INSIDE]:
		_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in PARTS + 1:
			var ahead := tips[maxi(i - 1, 0)] - tips[mini(i + 1, PARTS)]
			var out := ahead.cross(tips[i] - eye).normalized() * side * pow(sin(PI * along[i]), 0.8)
			_trail.surface_set_color(Color(1.0, 1.0, 1.0, 1.0 - lerpf(cut.x, cut.y, float(i) / PARTS) / trail))
			_trail.surface_set_uv(Vector2(along[i], 0.0))
			_trail.surface_add_vertex(tips[i])
			_trail.surface_set_uv(Vector2(along[i], way))
			_trail.surface_add_vertex(tips[i] + out * way)
		_trail.surface_end()


## Points on the part of a circle that goes through where the tip is when the cut begins,
## when it is halfway and when it ends.
func _arc(along: PackedFloat64Array) -> PackedVector3Array:
	var from := _tip_at(_motion.in_cut(0.0))
	var over := _tip_at(_motion.in_cut(0.5))
	var to := _tip_at(_motion.in_cut(1.0))
	var a := from - over
	var b := to - over
	var around := b.cross(a)
	var middle := over + (b * a.length_squared() - a * b.length_squared()).cross(-around) / (2.0 * around.length_squared())
	around = around.normalized()
	var first := fposmod((from - middle).signed_angle_to(over - middle, around), TAU)
	var second := fposmod((over - middle).signed_angle_to(to - middle, around), TAU)
	var points := PackedVector3Array()
	for share in along:
		var angle := first * share * 2.0 if share < 0.5 else first + second * (share * 2.0 - 1.0)
		points.append(middle + (from - middle).rotated(around, angle))
	return points


func _tip_at(pose: HandPose) -> Vector3:
	return _hand_at(pose) * _blade_at(pose) * tip
