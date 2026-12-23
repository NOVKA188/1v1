class_name PlayerView
extends Node3D
## The first-person view. Landing dips, leaning and zooming with speed are only
## for the eye and never change how the player moves.

const EYE_STANDING := 1.62
const EYE_LOW := 0.82
const HEAD_ROOM := 0.12

const SPRING := 180.0
const DAMPING := 17.0
const DIP_PER_IMPACT := 0.2
const DIP_LIMIT := 3.5
const BOB := 0.022

## Degrees.
const LEAN_STRAFING := 1.2
const LEAN_SLIDING := 3.0
const LEAN_LATCHED := 7.0
const ZOOM_AT_SPEED := 10.0
const ZOOM_KICKS := {
	PlayerMover.Event.EDGE: 4.0,
	PlayerMover.Event.PERFECT_EDGE: 6.0,
	PlayerMover.Event.KICK: 3.0,
	PlayerMover.Event.SLIDE_JUMP: 2.0,
}

var _eye := EYE_STANDING
## Height of a step the view still has to climb.
var _step := 0.0
var _last_height := 0.0
var _dip := 0.0
var _dip_speed := 0.0
var _lean := 0.0
var _zoom := 0.0
var _zoom_kick := 0.0

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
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
	var bob := 0.0
	if s.mode == MoveState.Mode.GROUND:
		bob = -absf(sin(_player.steps * PI)) * BOB * minf(s.flat_speed() / 9.0, 1.0)

	position.y = minf(_eye + _step + (_dip + bob) * _motion(), _room_above(s))


func _process(delta: float) -> void:
	_lean = lerpf(_lean, _lean_goal(), _ease(10.0, delta))
	var fast := smoothstep(Settings.tuning.run_speed, Settings.tuning.soft_cap, _player.state.flat_speed())
	_zoom = lerpf(_zoom, fast * ZOOM_AT_SPEED, _ease(6.0, delta))
	_zoom_kick = lerpf(_zoom_kick, 0.0, _ease(5.0, delta))

	_camera.position = get_global_transform_interpolated().origin
	_camera.rotation = Vector3(_player.pitch, _player.yaw, deg_to_rad(_lean) * _motion())
	_camera.fov = _vertical(Settings.options.field_of_view + (_zoom + _zoom_kick) * _motion())


func _on_happened(event: PlayerMover.Event, amount: float) -> void:
	if event == PlayerMover.Event.LAND:
		_dip_speed -= minf(amount * DIP_PER_IMPACT, DIP_LIMIT)
	_zoom_kick += ZOOM_KICKS.get(event, 0.0)


func _on_spawned() -> void:
	_last_height = _player.state.position.y
	_eye = EYE_STANDING
	_step = 0.0
	_dip = 0.0
	_dip_speed = 0.0


## Into the direction of travel, or away from the wall while hanging on it.
func _lean_goal() -> float:
	var s := _player.state
	var right := Vector3.RIGHT.rotated(Vector3.UP, _player.yaw)
	var sideways := clampf(s.velocity.dot(right) / Settings.tuning.run_speed, -1.0, 1.0)
	match s.mode:
		MoveState.Mode.LATCH:
			return -s.wall_normal.dot(right) * LEAN_LATCHED
		MoveState.Mode.SLIDE:
			return -LEAN_SLIDING * (0.6 + sideways)
	return -sideways * LEAN_STRAFING


## Highest the eyes may be without poking through a ceiling.
func _room_above(s: MoveState) -> float:
	var low := s.position + Vector3.UP * EYE_LOW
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
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(minf(horizontal, 150.0)) * 0.5) * 9.0 / 16.0))
