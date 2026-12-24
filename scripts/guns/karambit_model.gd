class_name KarambitModel
extends GunModel
## The karambit in somebody's fist, with its ring sticking out at the top and the blade
## at the bottom. For a spin the handle slips out of the fist and turns around a finger.

## Where the blade begins and where it ends, seen from the middle of the ring.
const HEEL := Vector3(-0.01, -0.124, 0.0)
const TIP := Vector3(-0.126, -0.242, 0.0)

## Where the middle of the ring is, seen from the middle of the fist, with the fist
## around the handle and with only a finger in the ring.
const HELD := Vector3(0.0, 0.064, 0.0)
const ON_A_FINGER := Vector3(0.0, 0.012, -0.054)

## The figure has bigger fists than your own, and needs a bigger blade. Your own hand is
## that much closer to you.
const SIZE := 1.5
const OWN_SIZE := 1.08
const CLOSER := Vector3(-0.053, 0.095, 0.12)

## Seconds that the trail of a strike lasts.
const TRAIL := 0.11
const TRAIL_PARTS := 18

var _motion := KarambitMotion.new()
var _size := SIZE
var _closer := Vector3.ZERO

@onready var _hand: Node3D = $Hand
@onready var _blade: Node3D = $Hand/Blade
@onready var _trail: ImmediateMesh = $Trail.mesh


func _ready() -> void:
	super()
	step(0.0)


## Until then it only shows its side.
func belong_to(fighter: Fighter) -> void:
	_motion.draw()
	step(0.0)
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


func show_close_up(zoom: float) -> void:
	super(zoom)
	if _size != OWN_SIZE:
		_size = OWN_SIZE
		_closer = CLOSER
		step(0.0)


func step(delta: float) -> void:
	_motion.step(delta)
	var now := _motion.pose()
	_hand.transform = _hand_at(now)
	_blade.transform = _blade_at(now)
	_draw_trail()


func _hand_at(pose: KarambitMotion.Pose) -> Transform3D:
	return Transform3D(Basis(pose.turn), pose.place + _closer)


## Seen from the hand.
func _blade_at(pose: KarambitMotion.Pose) -> Transform3D:
	var turned := Basis(Vector3.BACK, pose.spins * TAU).scaled(Vector3.ONE * _size)
	return Transform3D(turned, HELD.lerp(ON_A_FINGER, pose.slip) * _size)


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
		var blade := _hand_at(then) * _blade_at(then)
		var strength := 1.0 - ago / TRAIL
		_trail.surface_set_color(Color(1.0, 1.0, 1.0, 0.1 * strength))
		_trail.surface_add_vertex(blade * HEEL)
		_trail.surface_set_color(Color(1.0, 1.0, 1.0, 0.85 * strength))
		_trail.surface_add_vertex(blade * TIP)
	_trail.surface_end()
