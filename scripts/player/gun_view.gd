class_name GunView
extends Node3D
## Your own gun and the arm that holds it, in first person. It trails behind the
## mouse, bobs with your steps, floats up while you fall and jumps when you fire.

## Degrees from top to bottom that the gun is drawn with, whatever your own
## field of view is.
const FIELD := 52.0

const BOB := 0.011
const LAG := 0.05
const LAG_LIMIT := 0.05
## Metres for each m/s you move.
const DRIFT := 0.0016
const DRIFT_LIMIT := 0.03

## How far a shot throws the heaviest gun back, and how many degrees up.
const KICK_BACK := 0.045
const KICK_UP := 5.4
## The same for each degree a gun throws your aim up, on top of that. More bullets at once
## add less and less, or the gun would jump out of the picture.
const RECOIL_BACK := 0.007
const RECOIL_LIFT := 0.011
const RECOIL_UP := 3.6
const RECOIL_OF_MORE := 0.75
## Where it moves while you zoom in.
const AIMED := Vector3(-0.09, 0.012, 0.03)
const LOWERED := Vector3(0.05, -0.32, 0.12)
const LOWERED_TURN := 55.0

## The left arm only shows up to help out, and waits out of sight.
const LEFT_ELBOW := Vector3(-0.62, -0.6, 0.45)
const LEFT_AWAY := Vector3(-0.45, -0.62, 0.1)
const ARM_THICK := 0.042
## Where the left hand throws from, which is out of sight as well.
const THROWS_FROM := Vector3(-0.34, -0.36, -0.42)
## How much there is left to see of your hands while hardly anybody sees you.
const CLOAKED := 0.4

var _model: GunModel
var _kick := Spring.new(260.0, 22.0)
var _lag := Vector2.ZERO
var _drift := Vector3.ZERO
var _last_look := Vector2.ZERO
var _stride := 0.0
var _is_cloaked := false

@onready var _camera: Camera3D = get_parent()
@onready var _view: PlayerView = _camera.get_parent()
@onready var _player: Fighter = _view.get_parent()
@onready var _arm: MeshInstance3D = $Arm
@onready var _arm_rest := _arm.transform
@onready var _left_arm: MeshInstance3D = _arm.duplicate()


func _ready() -> void:
	add_child(_left_arm)
	_player.fired.connect(_on_fired)
	_player.swapped.connect(_take_out)
	_player.repainted.connect(_dress)
	_player.passed_gate.connect(func(turn: float) -> void: _last_look.x += turn)
	_player.spawned.connect(func() -> void: _take_out(_player.gun()))
	if _player.is_node_ready():
		_dress()


func paint(color: Color) -> void:
	_arm.material_override.set_shader_parameter(&"color", color)


## Where the end of the barrel appears to be in the arena.
func muzzle() -> Vector3:
	var at := _camera.global_transform.affine_inverse() * _model.muzzle()
	# Through a scope you do not see the gun, so shots come from outside the picture.
	var zoom := _zoom() * (_view.closer if _view.is_scoped() else 1.0)
	return _camera.global_transform * Vector3(at.x * zoom, at.y * zoom, at.z)


## Something goes out from the left hand there.
func free_hand() -> Vector3:
	return _camera.global_transform * THROWS_FROM


func _process(delta: float) -> void:
	if not visible or _model == null:
		return
	if _player.is_hidden() != _is_cloaked:
		_is_cloaked = not _is_cloaked
		_show_cloaked()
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

	_kick.step(delta)

	var low := ease(_player.guns.raise_left / GunHandler.SWAP_TIME, 0.6)
	position = GunModel.IN_YOUR_HAND + (bob + _drift + Vector3(-_lag.x, -_lag.y, 0.0)) * motion
	var recoil := _player.gun().recoil * _player.guns.burst ** RECOIL_OF_MORE
	position += LOWERED * low
	position += Vector3(0.0, RECOIL_LIFT * recoil, KICK_BACK + RECOIL_BACK * recoil) * _kick.value
	position += AIMED * clampf(inverse_lerp(1.0, maxf(_player.gun().zoom, 1.01), _view.closer), 0.0, 1.0)
	rotation = Vector3(
			deg_to_rad((KICK_UP + RECOIL_UP * recoil) * _kick.value - LOWERED_TURN * low) - _lag.y * motion,
			_lag.x * motion, 0.0)
	_model.step(delta)
	_model.work(_player.guns, _player.gun())
	_model.show_close_up(_zoom())
	_arm.transform = _reach(_model.hand(), _model.elbow()) if _model.hand() else _arm_rest
	_arm.set_instance_shader_parameter(&"close_up", _zoom())
	_left_arm.visible = _model.help() > 0.01
	if _left_arm.visible:
		_left_arm.transform = _reach(LEFT_AWAY.lerp(_model.helping_hand(), _model.help()), LEFT_ELBOW)
		_left_arm.set_instance_shader_parameter(&"close_up", _zoom())


func _dress() -> void:
	_player.paintwork.put_part_on("ForearmR", _arm)
	_player.paintwork.put_part_on("ForearmL", _left_arm)
	_take_out(_player.gun())


func _take_out(gun: Gun) -> void:
	if _model:
		_model.free()
	_model = gun.model.instantiate()
	_player.paintwork.put_on(_model)
	add_child(_model)
	_model.show_close_up(_zoom())
	_model.belong_to(_player)
	_kick.rest()
	if _is_cloaked:
		_show_cloaked()


func _show_cloaked() -> void:
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		part.transparency = 1.0 - CLOAKED if _is_cloaked else 0.0


func _on_fired(gun: Gun) -> void:
	_kick.push(gun.heft_of(_player.guns.burst))
	_model.flash(gun, _player.guns.burst)


## The arm from there back to the elbow, which stays out of sight.
func _reach(hand: Vector3, elbow: Vector3) -> Transform3D:
	var up := (hand - elbow).normalized()
	var side := up.cross(Vector3.FORWARD).normalized()
	var length: float = _arm.mesh.height
	return Transform3D(Basis(side, up, side.cross(up)), hand - up * (length * 0.5 - ARM_THICK))


## How much bigger than the camera would the gun is drawn.
func _zoom() -> float:
	return tan(deg_to_rad(_camera.fov) * 0.5) / tan(deg_to_rad(FIELD) * 0.5)
