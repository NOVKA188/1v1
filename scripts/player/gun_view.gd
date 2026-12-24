class_name GunView
extends Node3D
## Your own gun and the arm that holds it, in first person. It trails behind the
## mouse, bobs with your steps, floats up while you fall and jumps when you fire.

## Where the hand is, seen from the eyes.
const REST := Vector3(0.27, -0.265, -0.7)
## Degrees from top to bottom that the gun is drawn with, whatever your own
## field of view is.
const FIELD := 52.0

const BOB := 0.011
const LAG := 0.05
const LAG_LIMIT := 0.05
## Metres for each m/s you move.
const DRIFT := 0.0016
const DRIFT_LIMIT := 0.03

const SPRING := 260.0
const DAMPING := 22.0
## How far a shot throws the gun back, and how many degrees up.
const KICK_BACK := 0.075
const KICK_UP := 9.0
const LOWERED := Vector3(0.05, -0.32, 0.12)
const LOWERED_TURN := 55.0

var _model: GunModel
var _kick := 0.0
var _kick_speed := 0.0
var _lag := Vector2.ZERO
var _drift := Vector3.ZERO
var _last_look := Vector2.ZERO
var _stride := 0.0

@onready var _player: Player = owner
@onready var _camera: Camera3D = get_parent()
@onready var _arm: MeshInstance3D = $Arm


func _ready() -> void:
	_player.fired.connect(_on_fired)
	_player.swapped.connect(_take_out)
	_player.spawned.connect(func() -> void: _take_out(_player.gun()))


## Where the end of the barrel appears to be in the arena.
func muzzle() -> Vector3:
	var at := _camera.global_transform.affine_inverse() * _model.muzzle()
	var zoom := _zoom()
	return _camera.global_transform * Vector3(at.x * zoom, at.y * zoom, at.z)


func _process(delta: float) -> void:
	if not visible or _model == null:
		return
	var s := _player.state
	var share := 1.0 - exp(-14.0 * delta)
	var motion := Settings.options.camera_motion / 100.0

	var look := Vector2(_player.yaw, _player.pitch)
	var turned := Vector2(angle_difference(_last_look.x, look.x), look.y - _last_look.y)
	_last_look = look
	_lag = (_lag + turned * LAG).limit_length(LAG_LIMIT).lerp(Vector2.ZERO, share)

	var flow := _camera.global_basis.inverse() * s.velocity
	_drift = _drift.lerp((-flow * DRIFT).limit_length(DRIFT_LIMIT), 1.0 - exp(-9.0 * delta))

	var running := s.mode in [MoveState.Mode.GROUND, MoveState.Mode.WALL_RUN]
	_stride = lerpf(_stride, minf(s.flat_speed() / 9.0, 1.3) if running else 0.0, share)
	var step := _player.steps * PI
	var bob := Vector3(sin(step), -absf(cos(step)), 0.0) * BOB * _stride

	_kick_speed -= (_kick * SPRING + _kick_speed * DAMPING) * delta
	_kick += _kick_speed * delta

	var low := ease(_player.guns.raise_left / GunHandler.SWAP_TIME, 0.6)
	position = REST + (bob + _drift + Vector3(-_lag.x, -_lag.y, 0.0)) * motion
	position += LOWERED * low + Vector3(0.0, 0.0, KICK_BACK * _kick)
	rotation = Vector3(
			deg_to_rad(KICK_UP * _kick - LOWERED_TURN * low) - _lag.y * motion,
			_lag.x * motion, 0.0)
	_model.show_close_up(_zoom())
	_arm.set_instance_shader_parameter(&"close_up", _zoom())


func _take_out(gun: Gun) -> void:
	if _model:
		_model.free()
	_model = gun.model.instantiate()
	add_child(_model)
	_kick = 0.0
	_kick_speed = 0.0


func _on_fired(gun: Gun) -> void:
	# The spring turns a push into about 1/27 of its size.
	_kick_speed += gun.heft * 27.0
	_model.flash(gun)


## How much bigger than the camera would the gun is drawn.
func _zoom() -> float:
	return tan(deg_to_rad(_camera.fov) * 0.5) / tan(deg_to_rad(FIELD) * 0.5)
