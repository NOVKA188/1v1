class_name PlayerBody
extends Node3D
## The figure of a fighter. Of your own, only the shadow is left in first person.
##
## It looks like the sign on a men's restroom: one flat colour, a round head that
## floats above the body, and plain tubes for arms and legs.
##
## It has no animation files. Every pose is a few points that follow from what the
## fighter is doing: hips, neck, feet and the free left hand. The right hand always
## holds the gun. Knees and elbows are worked out from those.
##
## Points are measured from the fighter's feet, with -z the way they look. Only what
## the arms do is measured from the chest and turns with it. Otherwise a hand would end
## up on the wrong side as soon as the shoulders turn.

const Event := PlayerMover.Event

const LEG_BONE := 0.43
const ARM_BONE := 0.3
const TORSO := 0.46
const HEAD_ABOVE := 0.255
const HIP_WIDTH := 0.1
const SHOULDER_WIDTH := 0.315
## Half as thick as a leg, so the round end of it stands on the floor.
const ANKLE := 0.09

## Nobody sees a part of somebody else that is closer to their eyes than this, in metres. Right
## inside of it, they would see nothing but the line around it.
const INSIDE := 0.4

## How quickly one pose turns into the next, per second.
const AGILITY := 24.0
## A dash that goes down more steeply than this ends feet first.
const STEEP := -0.75
## No part of the body gets anywhere faster than this, in m/s, and no knee or elbow turns
## to another side faster than this, in radians per second.
const FASTEST := 14.0
const FASTEST_BEND := 30.0
## The same for the shoulders.
const FASTEST_TURN := 14.0
## Where the free hand is out to the side for balance.
const BALANCE := Vector3(-0.72, -0.1, -0.05)
## The stride is full at this speed, and each foot then reaches out this far.
const FULL_STRIDE := 9.0
const REACH := 0.52
## Metres the neck moves for each m/s² of speeding up, braking or turning.
const LEAN := 0.004

## Where the hand holds the gun, from the middle of the shoulders.
const GRIP := Vector3(0.27, -0.09, -0.43)
## The gun points where they look, but the hand goes only this much of the way up or down.
const HAND_SHARE := 0.65
## The same for the head, in case a face is painted on it.
const HEAD_SHARE := 0.6
## What can be seen of somebody behind a wall. The next pass is the line around it.
const SEEN_THROUGH := preload("res://scenes/seen_through.tres")
const GLASS := preload("res://scripts/player/glass.gdshader")
## How far the shoulders turn, in radians, for each metre the hand moves aside, and as a
## share of how far the hips do. The gun has to stay within reach of its shoulder.
const SHOULDER_TURN := 1.3
const HIP_SHARE := 0.4
const MOST_TURN_RIGHT := -0.35
const MOST_TURN_LEFT := 0.75

## An arm that points ahead has its elbow down and outside. This is the right one, seen
## from the chest. The left one is its mirror image. Pointing anywhere else, the arm turns
## there the shortest way, and the elbow with it. So an elbow can only flip over while the
## arm points straight back, which none ever does.
const ARM_AHEAD := Vector3(-0.018, -0.219, -0.976)
const ELBOW_AHEAD := Vector3(0.556, -0.813, 0.172)

## Seen from above, the trunk, the head and an arm next to them take up a half circle
## in front of the shoulders, this wide and this deep, and everything behind it. A hand
## in there comes out on the line from a point behind the back.
const WIDE := 0.31
const DEEP := 0.25
const BEHIND_THE_BACK := 0.7
## As far over the middle as the right hand gets without going through the chest.
const FURTHEST_ACROSS := -0.12
## The free hand crosses the middle only to help. Behind the shoulder it hangs low, and
## it never comes closer to it than this.
const NEAR_THE_MIDDLE := -0.08
const LOW_BEHIND := -0.28
const FURTHEST_BACK := 0.32
## Where it does cross the middle, it stays in front of the chest, this many metres for each
## one beyond the middle. Otherwise the arm would go through there.
const AHEAD_BEYOND := 0.7
const HIGHEST := 0.42
## How far from its shoulder the hand holds on to the line of a grapple, and how much of
## the way there the neck goes along.
const HOLDS_ON := 0.5
const DRAGGED := 0.45
const NEAR_THE_SHOULDER := 0.27
## Seconds that the free hand takes at least to whatever it helps with, and back. A gun
## can be put away in the middle of it.
const HELP_TIME := 0.1
## How quickly a new gun comes to where it belongs, per second.
const TAKE_OUT := 16.0

const FLASH_TIME := 0.14
## How long the figure stretches out for a dash.
const DASH_TIME := 0.2

## Landings push the body down on a spring. Metres for each m/s, and the most one
## landing can do.
const SINK := 0.011
const SINK_LIMIT := 0.25


## Where the main joints are. Lists hold the left side, then the right.
class Pose:
	var hips := Vector3(0.0, 0.94, 0.0)
	## The middle of the line between the shoulders.
	var neck := Vector3(0.0, 1.4, 0.0)
	var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	## The free one, seen from the chest.
	var hand := Vector3(-0.33, -0.6, 0.0)
	## The way each knee points.
	var knees: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]

	## A share of the way, but no point goes further than that at once.
	func move_towards(goal: Pose, share: float, furthest: float) -> void:
		hips += ((goal.hips - hips) * share).limit_length(furthest)
		neck += ((goal.neck - neck) * share).limit_length(furthest)
		hand = swing(hand, goal.hand, share, furthest)
		for side in 2:
			feet[side] += ((goal.feet[side] - feet[side]) * share).limit_length(furthest)
			knees[side] = knees[side].lerp(goal.knees[side], share)

	## The free hand swings around its shoulder, so the arm never folds up on the way.
	## Between low and high it always passes in front, never behind the back.
	static func swing(from: Vector3, to: Vector3, share: float, furthest := INF) -> Vector3:
		var a := _around_shoulder(from)
		var b := _around_shoulder(to)
		var way := (b - a).abs()
		way.z *= maxf(a.y, b.y)
		var now := a.lerp(b, minf(share, furthest / maxf(way.length(), 0.001)))
		return Vector3(now.x - SHOULDER_WIDTH, -now.y * cos(now.z), -now.y * sin(now.z))

	## How far the hand is aside, how far away otherwise, and at which angle, from hanging
	## down over straight ahead up to above the head.
	static func _around_shoulder(point: Vector3) -> Vector3:
		var angle := atan2(-point.z, -point.y)
		return Vector3(point.x + SHOULDER_WIDTH, Vector2(point.y, point.z).length(), angle if angle > -2.2 else angle + TAU)


## In first person you would look out from inside the head.
var shadow_only := false:
	set(value):
		if value != shadow_only:
			shadow_only = value
			_show_parts()

## How much of them can be seen, from 0 to 1. With less than all of it, they and what they
## hold are like glass, which has no shadow.
var clearness := 1.0:
	set(value):
		if value == clearness:
			return
		var is_new := value == 1.0 or clearness == 1.0
		clearness = value
		_glass.set_shader_parameter(&"clearness", value)
		if is_new:
			_show_parts()

var _pose := Pose.new()
## Where the legs carry the body, as a share of a full stride.
var _stride := Vector3.ZERO
## How far the hips are turned that way, away from where the player looks.
var _twist := 0.0
var _lean := Vector3.ZERO
var _height := 1.0
var _sink := Spring.new(160.0, 15.0)
var _last_velocity := Vector3.ZERO
## The leg in front changes with every jump.
var _front := 0
var _dash_left := 0.0
## The last dash went straight down.
var _stomps := false
## To which side the elbows and the knees bend. Nothing is known before the first time.
var _bends: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _gun: GunModel
## How far the gun still is from where it belongs, after another one was put away.
var _late := Vector3.ZERO
## Where the free hand helps at the gun, seen from the figure, and how far it has got there.
## With another gun in the hand it leaves from there.
var _helps_at := Vector3.ZERO
var _help := 0.0
## The middle of the line between the shoulders, turned with them, and how far that is.
var _chest := Transform3D(Basis.IDENTITY, Vector3(0.0, 1.4, 0.0))
var _chest_turn := 0.0
var _flash: Tween
## Everybody needs these for themselves, because they do not all show equally clearly.
var _shape: ShaderMaterial
var _glass := ShaderMaterial.new()

@onready var _fighter: Fighter = get_parent()
@onready var _skin: ShaderMaterial = $Head.material_override
@onready var _thighs: Array[Node3D] = [$ThighL, $ThighR]
@onready var _shins: Array[Node3D] = [$ShinL, $ShinR]
@onready var _upper_arms: Array[Node3D] = [$UpperArmL, $UpperArmR]
@onready var _forearms: Array[Node3D] = [$ForearmL, $ForearmR]


func _ready() -> void:
	_fighter.happened.connect(_on_happened)
	_fighter.fired.connect(func(gun: Gun) -> void: _gun.flash(gun, _fighter.guns.burst))
	_fighter.swapped.connect(_hold)
	_fighter.spawned.connect(_on_spawned)
	_fighter.passed_gate.connect(func(turn: float) -> void:
		_last_velocity = _last_velocity.rotated(Vector3.UP, turn))
	_fighter.was_hit.connect(_on_was_hit)
	_fighter.died.connect(_on_died)
	_fighter.repainted.connect(_dress)
	_fighter.paintwork.put_on_figure(self, _skin)
	_glass.shader = GLASS
	_show_parts()


## Puts the parts of a figure that nobody plays where they are when somebody just stands
## there, with arms and legs a little apart.
static func stand(figure: Node3D) -> void:
	var pose := Pose.new()
	figure.get_node("Head").position = pose.neck + Vector3.UP * HEAD_ABOVE
	for side in 2:
		var way := _outward(side)
		var leg := (Vector3.DOWN + way * 0.16).normalized() * LEG_BONE
		var arm := (Vector3.DOWN + way * 0.36).normalized() * ARM_BONE
		var hip := pose.hips + way * HIP_WIDTH
		var shoulder := pose.neck + way * SHOULDER_WIDTH
		var title := "LR"[side]
		_stretch(figure.get_node("Thigh" + title), hip, hip + leg, Vector3.BACK)
		_stretch(figure.get_node("Shin" + title), hip + leg, hip + leg * 2.0, Vector3.BACK)
		_stretch(figure.get_node("UpperArm" + title), shoulder, shoulder + arm, Vector3.BACK)
		_stretch(figure.get_node("Forearm" + title), shoulder + arm, shoulder + arm * 2.0, Vector3.BACK)


func head() -> Vector3:
	return $Head.global_position


func muzzle() -> Vector3:
	return _gun.muzzle()


## Of the blade in hand. See GunModel.
func side_of_cut() -> Vector3:
	return _gun.side_of_cut(_fighter.eyes())


## The hand that holds no gun.
func free_hand() -> Vector3:
	var arm := _forearms[0].global_transform
	return arm.origin - arm.basis.y.normalized() * ARM_BONE * 0.5


func paint(color: Color) -> void:
	_skin.set_shader_parameter(&"color", color)


## Draws the shape in front of every wall, as clearly as the colour is solid. At 0 there
## is nothing left to draw.
func show_through_walls(shape: Color) -> void:
	if shape.a > 0.0 and _shape == null:
		_shape = SEEN_THROUGH.duplicate(true)
	var wanted: ShaderMaterial = _shape if shape.a > 0.0 else null
	var layer := wanted
	while layer:
		layer.set_shader_parameter(&"color", shape)
		layer = layer.next_pass
	if $Head.material_overlay != wanted:
		for part: GeometryInstance3D in find_children("*", "GeometryInstance3D"):
			if not (_gun and _gun.is_ancestor_of(part)):
				part.material_overlay = wanted


func _physics_process(delta: float) -> void:
	if _fighter.down:
		return
	var s := _fighter.state
	rotation.y = _fighter.yaw
	_follow_movement(s, delta)

	var goal := Pose.new()
	match s.mode:
		MoveState.Mode.GROUND:
			_run(goal, s)
		MoveState.Mode.SLIDE:
			_slide(goal, s)
		MoveState.Mode.AIR:
			_fly(goal, s)
		MoveState.Mode.LATCH:
			_hang(goal, s)
		MoveState.Mode.WALL_RUN:
			_run_on_wall(goal, s)
		MoveState.Mode.HOOK:
			_swing(goal, s)
		MoveState.Mode.RAIL:
			_ride(goal, s)
	_dash_left = maxf(_dash_left - delta, 0.0)
	if _dash_left > 0.0:
		if _stomps or s.velocity.normalized().y < STEEP:
			_stomp(goal)
		else:
			_lunge(goal, s)
	_pose.move_towards(goal, _ease(AGILITY, delta), FASTEST * delta)
	_gun.step(delta)
	_gun.work(_fighter.guns, _fighter.gun())
	_late = _late.lerp(Vector3.ZERO, _ease(TAKE_OUT, delta))
	_help = move_toward(_help, _gun.help(), delta / HELP_TIME)
	_place_parts(delta)


func _follow_movement(s: MoveState, delta: float) -> void:
	var velocity := _turned(s.velocity)
	var pace := Vector3(velocity.x, 0.0, velocity.z) / FULL_STRIDE
	_stride = _stride.lerp(pace.limit_length(1.25), _ease(14.0, delta))

	# Going backwards the legs run in reverse. Only a slide turns them around.
	var ahead := _stride
	if s.mode != MoveState.Mode.SLIDE and ahead.z > 0.0:
		ahead = -ahead
	var twist := atan2(-ahead.x, -ahead.z) if ahead.length() > 0.15 else 0.0
	if s.mode != MoveState.Mode.SLIDE:
		twist = clampf(twist, -1.1, 1.1)
	_twist = lerp_angle(_twist, twist, _ease(12.0, delta))

	var push := _turned(s.velocity - _last_velocity) / delta
	push = Vector3(push.x, 0.0, push.z).limit_length(50.0)
	_lean = _lean.lerp(push * LEAN, _ease(9.0, delta))
	_last_velocity = s.velocity

	_height = lerpf(_height, 0.0 if s.low else 1.0, _ease(16.0, delta))
	_sink.step(delta)


# --- Poses ----------------------------------------------------------------


## Standing, crouching and running, from the length of the stride alone.
func _run(goal: Pose, s: MoveState) -> void:
	var pace := _stride.length()
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, _twist)
	var bounce := 0.06 * pace * absf(sin(PI * _fighter.steps))

	goal.hips = Vector3.UP * (lerpf(0.5, 0.94, _height) - 0.04 * pace - bounce)
	goal.hips.y += _floor_height(Vector3.ZERO, s)
	goal.neck = goal.hips + Vector3.UP * lerpf(0.4, TORSO, _height)
	goal.neck += _stride * 0.13 + Vector3.FORWARD * 0.22 * (1.0 - _height)
	for side in 2:
		var out := _outward(side, _twist)
		var turn := PI * (_fighter.steps + side)
		var lift := maxf(-sin(turn), 0.0) * pace
		var foot := out * lerpf(lerpf(0.17, 0.1, _height), 0.08, minf(pace, 1.0)) + _stride * cos(turn) * REACH
		foot.y = _floor_height(foot, s) + ANKLE + lift * (0.3 - 0.16 * cos(turn))
		goal.feet[side] = foot
		goal.knees[side] = ahead + out * 0.15

	# Standing, the arm hangs straight down. Running bends and swings it.
	var effort := minf(pace, 1.0)
	var swing := -cos(PI * _fighter.steps) * effort
	goal.hand = Vector3(-lerpf(0.33, 0.3, effort), lerpf(-0.6, -0.36, effort) + 0.14 * maxf(swing, 0.0),
			-0.12 * effort - 0.32 * swing)


## One knee up on the way up, legs reaching for the floor on the way down.
func _fly(goal: Pose, s: MoveState) -> void:
	var rise := clampf(inverse_lerp(-9.0, 5.0, s.velocity.y), 0.0, 1.0)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, _twist)

	goal.hips = Vector3.UP * 0.94
	goal.neck = goal.hips + Vector3.UP * TORSO + _stride * 0.12
	for side in 2:
		var out := _outward(side, _twist) * 0.11
		if side == _front:
			goal.feet[side] = out + ahead * lerpf(0.2, 0.34, rise) + Vector3.UP * lerpf(0.14, 0.5, rise)
		else:
			goal.feet[side] = out - ahead * lerpf(0.14, 0.46, rise) + Vector3.UP * lerpf(0.2, 0.32, rise)
		goal.knees[side] = ahead + out
	goal.hand = Vector3(-lerpf(0.72, 0.46, rise), lerpf(0.04, -0.2, rise), 0.12 if _front == 0 else -0.28)


## Leaning back with one leg out in front.
func _slide(goal: Pose, s: MoveState) -> void:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, _twist)
	var right := _outward(1, _twist)

	goal.hips = Vector3.UP * 0.2 - ahead * 0.08
	goal.neck = goal.hips + Vector3.UP * 0.4 - ahead * 0.24
	goal.feet = [ahead * 0.34 - right * 0.14 + Vector3.UP * 0.12, ahead * 0.76 + right * 0.1 + Vector3.UP * 0.1]
	goal.knees = [Vector3.UP - right * 0.5, Vector3.UP]
	# On its own side, whichever way they slide.
	goal.hand = Vector3(-0.4, -0.5, 0.0) - _seen_from_chest(ahead) * 0.16

	# Tilt with the slope.
	goal.hips.y += _floor_height(goal.hips, s)
	goal.neck.y += _floor_height(goal.neck, s)
	for side in 2:
		goal.feet[side].y += _floor_height(goal.feet[side], s)


## Both feet against the wall. Facing it the hand holds on, facing away it rests
## against it, ready to push off. A wall on the right is out of its reach.
func _hang(goal: Pose, s: MoveState) -> void:
	var away := _turned(s.wall_normal)
	var along := Vector3.UP.cross(away)
	if along.x < 0.0:
		along = -along
	var facing := clampf(away.z, 0.0, 1.0)

	goal.hips = Vector3.UP * 0.8 + away * 0.04
	goal.neck = Vector3.UP * 1.3 + away * 0.06
	for side in 2:
		var out := along * (side * 2 - 1)
		goal.feet[side] = -away * 0.31 + out * 0.17 + Vector3.UP * (0.5 if side == _front else 0.26)
		goal.knees[side] = (away + Vector3.UP * 0.3).lerp(out + Vector3.UP * 0.4, facing)
	var hold := -away * 0.34 - along * 0.3 + Vector3.UP * lerpf(0.95, 1.7, facing)
	goal.hand = _seen_from_chest(hold - _chest.origin).lerp(BALANCE, clampf(-away.x * 1.5, 0.0, 1.0))


## Feet on the wall, body tilted away from it. A wall on the left has the hand
## feeling along it.
func _run_on_wall(goal: Pose, s: MoveState) -> void:
	var away := _turned(s.wall_normal)
	var ahead := _stride.normalized()

	goal.hips = Vector3.UP * 0.84 + away * 0.06
	goal.neck = goal.hips + Vector3.UP * 0.46 + away * 0.2 + ahead * 0.1
	for side in 2:
		var turn := PI * (_fighter.steps + side)
		var lift := maxf(-sin(turn), 0.0)
		goal.feet[side] = -away * (0.31 - 0.28 * lift) + ahead * cos(turn) * REACH
		goal.feet[side].y = 0.3 + 0.12 * lift
		goal.knees[side] = ahead + away * 0.6
	if away.x > 0.0:
		goal.hand = _seen_from_chest(-away * 0.34 + ahead * 0.22 + Vector3.UP * 1.3 - _chest.origin)
	else:
		goal.hand = BALANCE + Vector3.BACK * cos(PI * _fighter.steps) * 0.2


## Head first where the dash goes, with legs and arm trailing behind.
func _lunge(goal: Pose, s: MoveState) -> void:
	var way := _turned(s.velocity).normalized()

	goal.hips = Vector3.UP * 0.92
	goal.neck = goal.hips + (Vector3.UP * 0.8 + way * 0.75).normalized() * TORSO
	for side in 2:
		var trail := 0.2 if side == _front else 0.62
		goal.feet[side] = goal.hips + _outward(side) * 0.1 - way * trail - Vector3.UP * 0.52
		goal.knees[side] = Vector3.FORWARD + Vector3.UP * 0.3
	goal.hand = Vector3(-0.42, -0.28, 0.0) - _seen_from_chest(way) * 0.36


## Straight down, one leg stretched out for the floor and the arm torn up.
func _stomp(goal: Pose) -> void:
	goal.hips = Vector3.UP * 1.0
	goal.neck = goal.hips + Vector3.UP * TORSO
	for side in 2:
		goal.feet[side] = _outward(side) * 0.09 + (Vector3.UP * 0.02 if side == _front else Vector3(0.0, 0.46, 0.12))
		goal.knees[side] = Vector3.FORWARD
	goal.hand = Vector3(-0.62, 0.32, -0.1)


## Low, one foot behind the other on the pipe, and the arm out to keep the balance.
func _ride(goal: Pose, s: MoveState) -> void:
	var way := _turned(s.velocity).normalized()
	var aside := way.cross(Vector3.UP).normalized()
	if aside.x < 0.0:
		aside = -aside

	goal.hips = Vector3.UP * 0.68 - way * 0.04
	goal.neck = goal.hips + Vector3.UP * 0.5 + way * 0.16
	for side in 2:
		# The right foot is in front if the ride goes to the right, so the legs never cross.
		var ahead := 0.36 if (side == 1) == (way.x > 0.0) else -0.36
		goal.feet[side] = way * ahead + Vector3.UP * ANKLE
		goal.knees[side] = Vector3.FORWARD + aside * (side * 2 - 1) * 0.5 + Vector3.UP * 0.2
	goal.hand = BALANCE


## The hand on the line drags all the rest along, and the legs trail behind.
func _swing(goal: Pose, s: MoveState) -> void:
	var line := _turned(s.hook - (s.position + goal.neck)).normalized()
	var way := _turned(s.velocity / FULL_STRIDE).limit_length()

	goal.hips = Vector3.UP * 0.94
	goal.neck = goal.hips + (Vector3.UP + line * DRAGGED).normalized() * TORSO
	for side in 2:
		var trail := 0.12 if side == _front else 0.4
		var lift := 0.24 if side == _front else 0.0
		goal.feet[side] = goal.hips + _outward(side) * 0.11 - way * trail + Vector3.UP * (lift - 0.72)
		goal.knees[side] = Vector3.FORWARD + Vector3.UP * 0.3
	goal.hand = Vector3.LEFT * SHOULDER_WIDTH + _seen_from_chest(line) * HOLDS_ON


# --- Shapes ---------------------------------------------------------------


func _place_parts(delta := 0.0) -> void:
	var hips := _pose.hips + Vector3.UP * _sink.value
	var neck := _pose.neck + Vector3.UP * _sink.value * 1.2 + _lean
	_turn_chest(hips, neck, delta)
	$Torso.transform = _chest
	$Head.position = neck + _chest.basis.y.lerp(Vector3.UP, 0.5).normalized() * HEAD_ABOVE
	$Head.basis = Basis(Vector3.RIGHT, _fighter.pitch * HEAD_SHARE)
	for side in 2:
		var hip := hips + _outward(side, _twist) * HIP_WIDTH
		var foot := _within(hip, _pose.feet[side], LEG_BONE)
		var knee := _joint(2 + side, hip, foot, LEG_BONE, _pose.knees[side], delta)
		var back := -_bends[2 + side]
		_stretch(_thighs[side], hip, knee, back)
		_stretch(_shins[side], knee, foot, back)

	var free := _beside(_pose.hand)
	if _gun:
		_gun.basis = Basis(Vector3.RIGHT, _fighter.pitch)
		var wanted := _wanted_hand(neck) + _late
		_gun.position = wanted - _gun.basis * _gun.hand()
		var hand := _seen_from_chest(wanted - neck)
		hand.x = maxf(hand.x, FURTHEST_ACROSS)
		# The gun goes along with the hand.
		_gun.position += _bend_arm(1, _clear(hand), delta) - wanted
		_gun.hang(_gun.transform.affine_inverse() * Transform3D(Basis(Vector3.UP, _twist), hips), hips.y)
		if _gun.helping_hand() < Vector3.INF:
			_helps_at = _gun.transform * _gun.helping_hand()
		var helping := _seen_from_chest(_helps_at - neck)
		helping.z = minf(helping.z, -maxf(helping.x, 0.0) * AHEAD_BEYOND)
		free = Pose.swing(free, helping, _help)
	_bend_arm(0, _clear(free), delta)


## Where the right hand belongs with this gun.
func _wanted_hand(neck: Vector3) -> Vector3:
	return neck + Basis(Vector3.RIGHT, _fighter.pitch * HAND_SHARE) * GRIP + Basis(Vector3.RIGHT, _fighter.pitch) * _gun.hand()


## The shoulders follow the hand that holds the gun, and the hips a little.
func _turn_chest(hips: Vector3, neck: Vector3, delta: float) -> void:
	var up := (neck - hips).normalized()
	var turn := sin(_twist) * HIP_SHARE - (_gun.hand().x * SHOULDER_TURN if _gun else 0.0)
	_chest_turn = move_toward(_chest_turn, clampf(turn, MOST_TURN_RIGHT, MOST_TURN_LEFT), FASTEST_TURN * delta)
	var back := Vector3.RIGHT.rotated(Vector3.UP, _chest_turn).cross(up).normalized()
	_chest = Transform3D(Basis(up.cross(back), up, back), neck)


## Puts an arm between its shoulder and where the hand should be, seen from the chest.
## Returns where the hand really is, seen like everything else.
func _bend_arm(side: int, hand: Vector3, delta: float) -> Vector3:
	var mirror := Vector3(side * 2 - 1, 1.0, 1.0)
	var shoulder := Vector3.RIGHT * SHOULDER_WIDTH * mirror
	hand = _within(shoulder, hand, ARM_BONE)
	var way := ((hand - shoulder) * mirror).normalized()
	var bend := Quaternion(ARM_AHEAD.normalized(), way) * ELBOW_AHEAD * mirror
	var elbow := _joint(side, shoulder, hand, ARM_BONE, bend, delta)
	var back := _chest.basis * _bends[side]
	_stretch(_upper_arms[side], _chest * shoulder, _chest * elbow, back)
	_stretch(_forearms[side], _chest * elbow, _chest * hand, back)
	return _chest * hand


## Keeps a hand, seen from the chest, out of the trunk and the head.
static func _clear(hand: Vector3) -> Vector3:
	var way := Vector2(hand.x, minf(hand.z, FURTHEST_BACK) - BEHIND_THE_BACK)
	# How much further along this line there is room again: beside the back, or in front.
	var further := WIDE / maxf(absf(way.x), 0.001)
	if BEHIND_THE_BACK + way.y * further < 0.0:
		var x := way.x / WIDE
		var z := way.y / DEEP
		var back := BEHIND_THE_BACK / DEEP
		var a := x * x + z * z
		further = (-back * z + sqrt(maxf(back * back * z * z - a * (back * back - 1.0), 0.0))) / a
	way *= maxf(further, 1.0)
	return Vector3(way.x, hand.y, BEHIND_THE_BACK + way.y)


## Keeps the free hand where an arm can comfortably be, seen from the chest.
static func _beside(hand: Vector3) -> Vector3:
	hand.y = minf(hand.y, lerpf(HIGHEST, LOW_BEHIND, clampf(inverse_lerp(-0.15, 0.2, hand.z), 0.0, 1.0)))
	hand.x = minf(hand.x, lerpf(NEAR_THE_MIDDLE, -WIDE, clampf(inverse_lerp(-0.4, -0.1, hand.z), 0.0, 1.0)))
	var shoulder := Vector3.LEFT * SHOULDER_WIDTH
	var arm := hand - shoulder
	return shoulder + arm.normalized() * maxf(arm.length(), NEAR_THE_SHOULDER)


func _show_parts() -> void:
	var is_solid := clearness == 1.0
	var shadows := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow_only\
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for part: MeshInstance3D in find_children("*", "MeshInstance3D"):
		part.cast_shadow = shadows
		part.visibility_range_begin = 0.0 if shadow_only else INSIDE
		part.material_override = _skin if is_solid else _glass
	if _gun:
		_gun.cast_shadows(shadows)
		_gun.can_flash = not shadow_only
		_gun.turn_into(null if is_solid else _glass)


func _dress() -> void:
	_fighter.paintwork.put_on_figure(self, _skin)
	if _gun:
		_hold(_fighter.gun())


func _hold(gun: Gun) -> void:
	var is_first := _gun == null
	var hand := Vector3.ZERO
	if _gun:
		hand = _gun.transform * _gun.hand()
		_gun.free()
	_gun = gun.model.instantiate()
	_fighter.paintwork.put_on(_gun)
	add_child(_gun)
	_gun.belong_to(_fighter)
	# It comes from where the hand was with the last one.
	_late = Vector3.ZERO if is_first else hand - _wanted_hand(_chest.origin)
	_show_parts()
	_place_parts()


func _on_happened(event: Event, amount: float) -> void:
	match event:
		Event.LAND:
			_sink.push(-minf(amount * SINK, SINK_LIMIT))
		Event.JUMP, Event.HOP, Event.SLIDE_JUMP, Event.KICK, Event.JUMP_PAD:
			_front = 1 - _front
		Event.DASH, Event.DIVE:
			_stomps = event == Event.DIVE
			_front = 1 - _front
			_dash_left = DASH_TIME


func _on_spawned() -> void:
	visible = true
	_dash_left = 0.0
	_last_velocity = Vector3.ZERO
	_lean = Vector3.ZERO
	_hold(_fighter.gun())
	_late = Vector3.ZERO
	_help = 0.0
	_place_parts(INF)


func _on_was_hit(_hit: Hit) -> void:
	if _flash:
		_flash.kill()
	_flash = create_tween()
	_flash.tween_method(_show_flash, 1.0, 0.0, FLASH_TIME)


func _show_flash(strength: float) -> void:
	_skin.set_shader_parameter(&"flash", strength)


func _on_died(_hit: Hit) -> void:
	visible = false


# --- Helpers --------------------------------------------------------------


## From the world into the way the fighter looks.
func _turned(v: Vector3) -> Vector3:
	return v.rotated(Vector3.UP, -_fighter.yaw)


## From the way the fighter looks into the way the chest is turned.
func _seen_from_chest(v: Vector3) -> Vector3:
	return _chest.basis.inverse() * v


## To the left for side 0, to the right for side 1.
static func _outward(side: int, twist := 0.0) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, twist) * (side * 2 - 1)


## Height of the floor beside the feet. The flat bottom of the hull rests on the
## uphill side, so on a slope the floor in the middle is a little lower.
func _floor_height(beside: Vector3, s: MoveState) -> float:
	var normal := _turned(s.ground_normal)
	var tilt := Vector2(normal.x, normal.z)
	return -(tilt.dot(Vector2(beside.x, beside.z)) + tilt.length() * PlayerMover.RADIUS) / normal.y


## Pulls a point in until a limb of two such bones can reach it.
static func _within(from: Vector3, to: Vector3, bone: float) -> Vector3:
	return from + (to - from).limit_length(bone * 1.995)


## Where a limb of two equal bones bends, on the side it is meant to point to. It only
## turns there little by little.
func _joint(limb: int, from: Vector3, to: Vector3, bone: float, towards: Vector3, delta: float) -> Vector3:
	var half := (to - from) * 0.5
	var along := half.normalized()
	var aside := sqrt(maxf(bone * bone - half.length_squared(), 0.0))
	var bend := towards.slide(along).normalized()
	var last := _bends[limb].slide(along).normalized()
	if last and bend:
		var most := FASTEST_BEND * delta
		bend = last.rotated(along, clampf(last.signed_angle_to(bend, along), -most, most))
	elif last:
		bend = last
	_bends[limb] = bend
	return from + half + bend * aside


## Lays a round shape from one point to another. Its back faces that way, so what is
## painted on it stays where it is while it moves.
static func _stretch(part: Node3D, from: Vector3, to: Vector3, back: Vector3) -> void:
	var up := (to - from).normalized()
	var side := up.cross(back).normalized()
	part.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)


static func _ease(speed: float, delta: float) -> float:
	return 1.0 - exp(-speed * delta)
