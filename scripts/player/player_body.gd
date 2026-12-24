class_name PlayerBody
extends Node3D
## The figure you see in third person. In first person only its shadow is left.
##
## It is made of plain shapes and has no animation files. Every pose is a few
## points that follow from what the player is doing: hips, neck, feet and hands.
## Knees and elbows are worked out from those.
##
## Points are measured from the player's feet, with -z the way they look.

const Event := PlayerMover.Event

const THIGH := 0.45
const SHIN := 0.43
const UPPER_ARM := 0.28
const FOREARM := 0.27
const TORSO := 0.5
const HIP_WIDTH := 0.1
const SHOULDER_WIDTH := 0.22
const ANKLE := 0.08

## How quickly one pose turns into the next, per second.
const AGILITY := 24.0
## The stride is full at this speed, and each foot then reaches out this far.
const FULL_STRIDE := 9.0
const REACH := 0.52
## Metres the neck moves for each m/s² of speeding up, braking or turning.
const LEAN := 0.004

## Landings push the body down on a spring.
const SPRING := 160.0
const DAMPING := 15.0
const SINK := 0.32
const SINK_LIMIT := 7.0


## Where the main joints are. Lists hold the left side, then the right.
class Pose:
	var hips := Vector3(0.0, 0.9, 0.0)
	var neck := Vector3(0.0, 1.4, 0.0)
	var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var hands: Array[Vector3] = [Vector3.UP, Vector3.UP]
	## The way each knee points.
	var knees: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]

	func move_towards(goal: Pose, share: float) -> void:
		hips = hips.lerp(goal.hips, share)
		neck = neck.lerp(goal.neck, share)
		for side in 2:
			feet[side] = feet[side].lerp(goal.feet[side], share)
			hands[side] = hands[side].lerp(goal.hands[side], share)
			knees[side] = knees[side].lerp(goal.knees[side], share)


## In first person you would look out from inside the head.
var shadow_only := true:
	set(value):
		if value != shadow_only:
			shadow_only = value
			_show_parts()

var _pose := Pose.new()
## Where the legs carry the body, as a share of a full stride.
var _stride := Vector3.ZERO
## How far the hips are turned that way, away from where the player looks.
var _twist := 0.0
var _lean := Vector3.ZERO
var _height := 1.0
var _sink := 0.0
var _sink_speed := 0.0
var _last_velocity := Vector3.ZERO
## The leg in front changes with every jump.
var _front := 0

@onready var _player: Player = get_parent()
@onready var _thighs: Array[Node3D] = [$ThighL, $ThighR]
@onready var _shins: Array[Node3D] = [$ShinL, $ShinR]
@onready var _shoes: Array[Node3D] = [$ShoeL, $ShoeR]
@onready var _shoulders: Array[Node3D] = [$ShoulderL, $ShoulderR]
@onready var _upper_arms: Array[Node3D] = [$UpperArmL, $UpperArmR]
@onready var _forearms: Array[Node3D] = [$ForearmL, $ForearmR]
@onready var _palms: Array[Node3D] = [$HandL, $HandR]


func _ready() -> void:
	_player.happened.connect(_on_happened)
	_show_parts()


func _physics_process(delta: float) -> void:
	var s := _player.state
	rotation.y = _player.yaw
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
	_pose.move_towards(goal, _ease(AGILITY, delta))
	_place_parts()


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
	_sink_speed -= (_sink * SPRING + _sink_speed * DAMPING) * delta
	_sink += _sink_speed * delta


# --- Poses ----------------------------------------------------------------


## Standing, crouching and running, from the length of the stride alone.
func _run(goal: Pose, s: MoveState) -> void:
	var pace := _stride.length()
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, _twist)
	var bounce := 0.06 * pace * absf(sin(PI * _player.steps))

	goal.hips = Vector3.UP * (lerpf(0.5, 0.92, _height) - 0.03 * pace - bounce)
	goal.hips.y += _floor_height(Vector3.ZERO, s)
	goal.neck = goal.hips + Vector3.UP * lerpf(0.4, TORSO, _height)
	goal.neck += _stride * 0.13 + Vector3.FORWARD * 0.22 * (1.0 - _height)
	for side in 2:
		var out := _outward(side, _twist)
		var turn := PI * (_player.steps + side)
		var lift := maxf(-sin(turn), 0.0) * pace
		var foot := out * lerpf(0.17, 0.07, minf(pace, 1.0)) + _stride * cos(turn) * REACH
		foot.y = _floor_height(foot, s) + ANKLE + lift * (0.3 - 0.16 * cos(turn))
		goal.feet[side] = foot
		goal.knees[side] = ahead + out * 0.15

		var swing := -cos(turn) * minf(pace, 1.0)
		goal.hands[side] = goal.neck + _outward(side) * 0.29
		goal.hands[side] += Vector3.UP * (-0.47 + 0.17 * pace + 0.12 * maxf(swing, 0.0))
		goal.hands[side] += Vector3.FORWARD * (0.05 + 0.1 * pace + 0.3 * swing)


## One knee up on the way up, legs reaching for the floor on the way down.
func _fly(goal: Pose, s: MoveState) -> void:
	var rise := clampf(inverse_lerp(-9.0, 5.0, s.velocity.y), 0.0, 1.0)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, _twist)

	goal.hips = Vector3.UP * 0.94
	goal.neck = goal.hips + Vector3.UP * TORSO + _stride * 0.12
	for side in 2:
		var out := _outward(side, _twist) * 0.11
		var in_front := side == _front
		if in_front:
			goal.feet[side] = out + ahead * lerpf(0.2, 0.34, rise) + Vector3.UP * lerpf(0.14, 0.5, rise)
		else:
			goal.feet[side] = out - ahead * lerpf(0.14, 0.46, rise) + Vector3.UP * lerpf(0.2, 0.32, rise)
		goal.knees[side] = ahead + out

		goal.hands[side] = goal.neck + _outward(side) * lerpf(0.5, 0.36, rise)
		goal.hands[side] += Vector3.UP * lerpf(0.04, -0.2, rise)
		goal.hands[side] += Vector3.FORWARD * (-0.12 if in_front else 0.28)


## Leaning back with one leg out in front.
func _slide(goal: Pose, s: MoveState) -> void:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, _twist)
	var right := _outward(1, _twist)

	goal.hips = Vector3.UP * 0.24 - ahead * 0.08
	goal.neck = goal.hips + Vector3.UP * 0.42 - ahead * 0.26
	goal.feet = [ahead * 0.34 - right * 0.14 + Vector3.UP * 0.12, ahead * 0.76 + right * 0.1 + Vector3.UP * 0.1]
	goal.knees = [Vector3.UP - right * 0.5, Vector3.UP]
	goal.hands = [goal.neck - right * 0.36 - ahead * 0.16 - Vector3.UP * 0.5, goal.neck + right * 0.42 + ahead * 0.16]

	# Tilt with the slope.
	goal.hips.y += _floor_height(goal.hips, s)
	goal.neck.y += _floor_height(goal.neck, s)
	for side in 2:
		goal.feet[side].y += _floor_height(goal.feet[side], s)
		goal.hands[side].y += _floor_height(goal.hands[side], s)


## Both feet against the wall. Facing it the hands hold on, facing away they
## rest against it, ready to push off.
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
		goal.hands[side] = -away * 0.34 + out * 0.3
		goal.hands[side].y = lerpf(0.95, 1.7 if side == _front else 1.5, facing)


## Feet on the wall, body tilted away from it, one hand feeling along.
func _run_on_wall(goal: Pose, s: MoveState) -> void:
	var away := _turned(s.wall_normal)
	var ahead := _stride.normalized()
	var near := 0 if away.x > 0.0 else 1

	goal.hips = Vector3.UP * 0.84 + away * 0.06
	goal.neck = goal.hips + Vector3.UP * 0.46 + away * 0.2 + ahead * 0.1
	for side in 2:
		var turn := PI * (_player.steps + side)
		var lift := maxf(-sin(turn), 0.0)
		goal.feet[side] = -away * (0.31 - 0.28 * lift) + ahead * cos(turn) * REACH
		goal.feet[side].y = 0.3 + 0.12 * lift
		goal.knees[side] = ahead + away * 0.6
		if side == near:
			goal.hands[side] = -away * 0.34 + ahead * 0.22 + Vector3.UP * 1.3
		else:
			goal.hands[side] = goal.neck + away * 0.42 - ahead * cos(turn) * 0.2 - Vector3.UP * 0.1


# --- Shapes ---------------------------------------------------------------


func _place_parts() -> void:
	var hips := _pose.hips + Vector3.UP * _sink
	var neck := _pose.neck + Vector3.UP * _sink * 1.2 + _lean
	var up := (neck - hips).normalized()
	var back := Vector3.RIGHT.rotated(Vector3.UP, _twist * 0.3).cross(up).normalized()
	var right := up.cross(back)
	$Torso.transform = Transform3D(Basis(right, up, back), hips.lerp(neck, 0.5))
	$Hips.transform = Transform3D(Basis(Vector3.UP, _twist), hips)
	$Head.transform = Transform3D(
			Basis(Vector3.RIGHT, clampf(_player.pitch, -0.9, 0.9)),
			neck + up.lerp(Vector3.UP, 0.7) * 0.19)

	for side in 2:
		var hip := hips + _outward(side, _twist) * HIP_WIDTH
		var foot := _within(hip, _pose.feet[side], THIGH + SHIN)
		var knee := _joint(hip, foot, THIGH, SHIN, _pose.knees[side])
		_stretch(_thighs[side], hip, knee)
		_stretch(_shins[side], knee, foot)
		var sole := (knee - foot).normalized()
		var heel := -_pose.knees[side].slide(sole).normalized()
		_shoes[side].transform = Transform3D(Basis(sole.cross(heel), sole, heel), foot)

		var out := right * (side * 2 - 1)
		var shoulder := neck - up * 0.08 + out * SHOULDER_WIDTH
		var hand := _within(shoulder, _pose.hands[side] + Vector3.UP * _sink, UPPER_ARM + FOREARM)
		var elbow := _joint(shoulder, hand, UPPER_ARM, FOREARM, out * 0.35 + back * 0.9 - up * 0.5)
		_shoulders[side].position = shoulder
		_stretch(_upper_arms[side], shoulder, elbow)
		_stretch(_forearms[side], elbow, hand)
		_palms[side].position = hand


func _show_parts() -> void:
	var shadows := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow_only\
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D"):
		part.cast_shadow = shadows


func _on_happened(event: Event, amount: float) -> void:
	match event:
		Event.LAND:
			_sink_speed -= minf(amount * SINK, SINK_LIMIT)
		Event.JUMP, Event.HOP, Event.SLIDE_JUMP, Event.KICK:
			_front = 1 - _front


# --- Helpers --------------------------------------------------------------


## From the world into the way the player looks.
func _turned(v: Vector3) -> Vector3:
	return v.rotated(Vector3.UP, -_player.yaw)


## To the left for side 0, to the right for side 1.
static func _outward(side: int, twist := 0.0) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, twist) * (side * 2 - 1)


## Height of the floor beside the feet. The flat bottom of the hull rests on the
## uphill side, so on a slope the floor in the middle is a little lower.
func _floor_height(beside: Vector3, s: MoveState) -> float:
	var normal := _turned(s.ground_normal)
	var tilt := Vector2(normal.x, normal.z)
	return -(tilt.dot(Vector2(beside.x, beside.z)) + tilt.length() * PlayerMover.RADIUS) / normal.y


static func _within(from: Vector3, to: Vector3, reach: float) -> Vector3:
	return from + (to - from).limit_length(reach * 0.995)


## Where a limb of two bones bends, on the side it is meant to point to.
static func _joint(from: Vector3, to: Vector3, upper: float, lower: float, towards: Vector3) -> Vector3:
	var line := to - from
	var length := maxf(line.length(), 0.05)
	var dir := line / length
	var along := (upper * upper - lower * lower + length * length) / (2.0 * length)
	var aside := sqrt(maxf(upper * upper - along * along, 0.0))
	return from + dir * along + towards.slide(dir).normalized() * aside


## Lays a round shape from one point to another.
static func _stretch(part: Node3D, from: Vector3, to: Vector3) -> void:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	part.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)


static func _ease(speed: float, delta: float) -> float:
	return 1.0 - exp(-speed * delta)
