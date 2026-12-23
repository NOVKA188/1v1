class_name PlayerView
extends Node3D
## The player's eyes, and everything that lets you feel speed and impacts. All of
## it is only for the eye and never changes how the player moves.
##
## Zoom, leaning and dips leave the crosshair where you aim. Only hard hits
## knock it aside, and only for a moment.

const Event := PlayerMover.Event

const EYE_STANDING := 1.62
const EYE_LOW := 0.82
const HEAD_ROOM := 0.12
const LOWEST_EYE := 0.4

## The head sits on a spring, and landings push it down.
const SPRING := 180.0
const DAMPING := 17.0
const DIP_PER_IMPACT := 0.3
const DIP_WHEN_HARD := 0.5
const DIP_LIMIT := 9.0

## Metres the head moves with each step, and degrees it rolls.
const BOB := 0.035
const SWAY := 0.02
const SWAY_ROLL := 0.6

## Degrees.
const LEAN_STRAFING := 1.8
const LEAN_SLIDING := 4.0
const LEAN_LATCHED := 8.0
const LEAN_WALL_RUN := 14.0
## Degrees for each m/s² of turning, and the most it can add.
const BANK := 0.16
const BANK_LIMIT := 7.0

## A slide rattles the view, more the faster it is. This never moves your aim.
const RATTLE := 0.16

const ZOOM_AT_SPEED := 22.0
## Degrees the view widens for a moment.
const ZOOM_KICKS := {
	Event.HOP: 2.0,
	Event.SLIDE: 5.0,
	Event.SLIDE_JUMP: 5.0,
	Event.EDGE: 7.0,
	Event.PERFECT_EDGE: 11.0,
	Event.KICK: 7.0,
	Event.WALL_RUN: 4.0,
}
## How hard a move shakes the view, from 0 to 1.
const SHAKES := {
	Event.EDGE: 0.2,
	Event.PERFECT_EDGE: 0.35,
	Event.KICK: 0.35,
}

## Landings softer than this do not shake the view. A plain jump lands at 8.4.
const HARD_LANDING := 9.5
const HARDEST_LANDING := 18.0
const SHAKE_FADE := 1.7
const SHAKE_RATE := 19.0
## The strongest shake, in degrees and metres.
const SHAKE_ROLL := 5.0
const SHAKE_TURN := 2.2
const SHAKE_SHIFT := 0.09
## Degrees the hardest hit nods the view, and narrows it.
const NOD := 4.0
const SQUEEZE := 9.0

var _eye := EYE_STANDING
## Height of a step the view still has to climb.
var _step := 0.0
var _last_height := 0.0
var _last_velocity := Vector3.ZERO
var _dip := 0.0
var _dip_speed := 0.0

var _lean := 0.0
var _bank := 0.0
var _turning := 0.0
var _zoom := 0.0
var _zoom_kick := 0.0
var _shake := 0.0
var _shake_time := 0.0
var _nod := 0.0
var _nod_speed := 0.0
var _noise := FastNoiseLite.new()

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	_noise.frequency = 1.0
	_player.happened.connect(_on_happened)
	_player.spawned.connect(_on_spawned)


## Heights change on physics ticks, so they are smoothed along with the body.
func _physics_process(delta: float) -> void:
	var s := _player.state

	_eye = lerpf(_eye, EYE_LOW if s.low else EYE_STANDING, _ease(14.0, delta))

	# Steps lift the body in one tick. Let the eyes catch up.
	var jolt := s.position.y - _last_height - s.velocity.y * delta
	if s.on_ground() and absf(jolt) > 0.03:
		_step = clampf(_step - jolt, -0.5, 0.5)
	_step = lerpf(_step, 0.0, _ease(16.0, delta))
	_last_height = s.position.y

	_dip_speed -= (_dip * SPRING + _dip_speed * DAMPING) * delta
	_dip += _dip_speed * delta
	_turning = _sideways_pull(s, delta)
	_last_velocity = s.velocity

	var stride := _stride(s)
	var bob := -absf(sin(_player.steps * PI)) * BOB * stride
	var height := _eye + _step + (_dip + bob) * _motion()
	position = _right() * sin(_player.steps * PI) * SWAY * stride * _motion()
	position.y = minf(maxf(height, LOWEST_EYE), _room_above(s))


func _process(delta: float) -> void:
	var s := _player.state
	var speed := s.flat_speed()

	_bank = lerpf(_bank, clampf(_turning * BANK, -BANK_LIMIT, BANK_LIMIT), _ease(7.0, delta))
	_lean = lerpf(_lean, _lean_goal(s), _ease(10.0, delta))

	var goal := ZOOM_AT_SPEED * pow(_fast(speed), 0.8)
	_zoom = lerpf(_zoom, goal, _ease(8.0 if goal > _zoom else 4.0, delta))
	_zoom_kick = lerpf(_zoom_kick, 0.0, _ease(5.0, delta))

	_nod_speed -= (_nod * SPRING + _nod_speed * DAMPING) * delta
	_nod += _nod_speed * delta
	_shake = move_toward(_shake, 0.0, SHAKE_FADE * delta)
	_shake_time += delta * SHAKE_RATE
	# Squared, so small knocks stay small and big ones stand out.
	var shake := _shake * _shake
	var rattle := shake
	if s.mode == MoveState.Mode.SLIDE:
		rattle = maxf(rattle, RATTLE * minf(speed / 18.0, 1.0))

	var motion := _motion()
	var turn := Vector3(
			_nod + _wobble(0) * shake * SHAKE_TURN,
			_wobble(1) * shake * SHAKE_TURN,
			_lean + _bank + _wobble(2) * rattle * SHAKE_ROLL) * motion
	_camera.rotation = Vector3(_player.pitch, _player.yaw, 0.0)\
			+ Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), deg_to_rad(turn.z))
	_camera.position = get_global_transform_interpolated().origin\
			+ _camera.basis * Vector3(_wobble(3), _wobble(4), 0.0) * rattle * SHAKE_SHIFT * motion
	_camera.fov = _vertical(Settings.options.field_of_view + (_zoom + _zoom_kick) * motion)


func _on_happened(event: Event, amount: float) -> void:
	_zoom_kick += ZOOM_KICKS.get(event, 0.0)
	_knock(SHAKES.get(event, 0.0))
	match event:
		Event.LAND:
			var dip := amount * DIP_PER_IMPACT + maxf(amount - HARD_LANDING, 0.0) * DIP_WHEN_HARD
			_dip_speed -= minf(dip, DIP_LIMIT)
			_hit(clampf(inverse_lerp(HARD_LANDING, HARDEST_LANDING, amount), 0.0, 1.0))
		Event.BUMP:
			_hit(clampf(amount / 18.0, 0.0, 0.9))
		Event.LATCH:
			_hit(clampf(amount / 40.0, 0.0, 0.5))


## How hard you are turning, in m/s². Positive is to the left.
func _sideways_pull(s: MoveState, delta: float) -> float:
	var before := Vector2(_last_velocity.x, _last_velocity.z)
	var after := Vector2(s.velocity.x, s.velocity.z)
	if minf(before.length(), after.length()) < 2.0:
		return 0.0
	return -before.angle_to(after) / delta * after.length()


## The view shakes, nods and narrows for a moment. Strength is from 0 to 1.
func _hit(strength: float) -> void:
	if strength <= 0.0:
		return
	_knock(0.25 + strength * 0.75)
	# The spring turns a push into about 1/28 of its size.
	_nod_speed -= strength * NOD * 28.0
	_zoom_kick -= strength * SQUEEZE


func _knock(strength: float) -> void:
	_shake = minf(_shake + strength, 1.0)


func _on_spawned() -> void:
	_last_height = _player.state.position.y
	_last_velocity = Vector3.ZERO
	_eye = EYE_STANDING
	_step = 0.0
	_dip = 0.0
	_dip_speed = 0.0
	_nod = 0.0
	_nod_speed = 0.0
	_shake = 0.0


## Into the direction of travel, or away from the wall while on it.
func _lean_goal(s: MoveState) -> float:
	var sideways := clampf(s.velocity.dot(_right()) / Settings.tuning.run_speed, -1.0, 1.0)
	var sway := sin(_player.steps * PI) * SWAY_ROLL * _stride(s)
	match s.mode:
		MoveState.Mode.LATCH:
			return -s.wall_normal.dot(_right()) * LEAN_LATCHED
		MoveState.Mode.WALL_RUN:
			return -s.wall_normal.dot(_right()) * LEAN_WALL_RUN + sway
		MoveState.Mode.SLIDE:
			return -LEAN_SLIDING * (0.6 + sideways)
	return -sideways * LEAN_STRAFING + sway


## How strongly each step moves the head: not at all unless the feet are running.
func _stride(s: MoveState) -> float:
	if s.mode not in [MoveState.Mode.GROUND, MoveState.Mode.WALL_RUN]:
		return 0.0
	return minf(s.flat_speed() / 9.0, 1.4)


## 0 at running speed, 1 at the soft cap.
func _fast(speed: float) -> float:
	var top := maxf(Settings.tuning.soft_cap, Settings.tuning.run_speed + 1.0)
	return clampf(inverse_lerp(Settings.tuning.run_speed, top, speed), 0.0, 1.0)


func _right() -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, _player.yaw)


func _wobble(channel: int) -> float:
	return _noise.get_noise_2d(_shake_time, channel * 50.0) * 1.6


## Highest the eyes may be without poking through a ceiling.
func _room_above(s: MoveState) -> float:
	var low := s.position + Vector3.UP * LOWEST_EYE
	var high := s.position + Vector3.UP * (EYE_STANDING + HEAD_ROOM)
	var ray := PhysicsRayQueryParameters3D.create(low, high, PlayerMover.WORLD_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y - s.position.y - HEAD_ROOM if hit else INF


func _motion() -> float:
	return Settings.options.camera_motion / 100.0


## Share of the way to go this frame, the same at any frame rate.
static func _ease(speed: float, delta: float) -> float:
	return 1.0 - exp(-speed * delta)


## Players think of field of view as side to side at 16:9. The engine wants it
## top to bottom.
static func _vertical(horizontal: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(clampf(horizontal, 50.0, 150.0)) * 0.5) * 9.0 / 16.0))
