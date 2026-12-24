class_name Player
extends Node3D
## One player: reads the controls, runs the movement step and moves the body.

signal happened(event: PlayerMover.Event, amount: float)
signal spawned

## Degrees turned per mouse count at sensitivity 1.
const DEGREES_PER_COUNT := 0.022
const MAX_PITCH := deg_to_rad(89.0)
const STEP_LENGTH := 2.4
const FELL_OUT := -10.0

@export var spawn: Marker3D

var state := MoveState.new()
var yaw := 0.0
var pitch := 0.0
## How far the feet have run, counted in steps.
var steps := 0.0

var _mover: PlayerMover
var _command := MoveCommand.new()


func _ready() -> void:
	Input.use_accumulated_input = false
	_mover = PlayerMover.new(get_world_3d().space, Settings.tuning)
	_mover.happened.connect(_on_happened)
	respawn()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var degrees := Settings.options.mouse_sensitivity * DEGREES_PER_COUNT
		var turn: Vector2 = event.screen_relative * deg_to_rad(degrees)
		yaw = wrapf(yaw - turn.x, -PI, PI)
		pitch = clampf(pitch - turn.y, -MAX_PITCH, MAX_PITCH)


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("respawn") or state.position.y < FELL_OUT:
		respawn()
		return

	_read_controls()
	_mover.step(state, _command, delta)
	position = state.position
	if state.mode in [MoveState.Mode.GROUND, MoveState.Mode.WALL_RUN]:
		steps += state.flat_speed() * delta / STEP_LENGTH


func respawn() -> void:
	# A little above the floor, so the first tick can find it.
	_mover.place(state, spawn.global_position + Vector3.UP * 0.05)
	position = state.position
	yaw = spawn.global_rotation.y
	pitch = 0.0
	reset_physics_interpolation()
	spawned.emit()


func _on_happened(event: PlayerMover.Event, amount: float) -> void:
	if event in [PlayerMover.Event.JUMP_PAD, PlayerMover.Event.SPEED_TILE]:
		_mover.last_pad.react()
	happened.emit(event, amount)


func _read_controls() -> void:
	_command.move = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	_command.yaw = yaw
	_command.pitch = pitch
	_command.jump = Input.is_action_pressed("jump")
	_command.jump_pressed = Input.is_action_just_pressed("jump")
	_command.slide = Input.is_action_pressed("slide")
	_command.slide_pressed = Input.is_action_just_pressed("slide")
	_command.latch = Input.is_action_pressed("latch")
