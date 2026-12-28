class_name PlayerView
extends Node3D
## The player's eyes, and everything that lets you feel speed and impacts. All of
## it is only for the eye and never changes how the player moves. In a replay you can look
## out of anybody's eyes.
##
## Zoom, leaning and dips leave the crosshair where you aim. Only hard hits and
## heavy guns knock it aside, and only for a moment.
##
## In third person the camera hangs behind the right shoulder instead. It also
## goes there while you are down, and then the view goes along with what is left of you.

const Event := PlayerMover.Event

const EYE_STANDING := Fighter.EYES
const EYE_LOW := Fighter.EYES_LOW
const HEAD_ROOM := 0.12
const LOWEST_EYE := 0.4

## The head sits on a spring, and landings push it down. Metres for each m/s, and
## the most one landing can do.
const DIP_PER_IMPACT := 0.0095
const DIP_WHEN_HARD := 0.016
const DIP_LIMIT := 0.28
## A jump pad starts so fast that the head is left behind for a moment.
const DIP_ON_PAD := 0.14
## Metres a dash down leaves the head behind.
const DIP_ON_DIVE := 0.16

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
	Event.JUMP_PAD: 9.0,
	Event.SPEED_TILE: 12.0,
	Event.DASH: 6.0,
	Event.DIVE: 9.0,
	Event.GATE: 8.0,
	Event.LAUNCH: 14.0,
}
## How hard a move shakes the view, from 0 to 1.
const SHAKES := {
	Event.EDGE: 0.2,
	Event.PERFECT_EDGE: 0.35,
	Event.KICK: 0.35,
	Event.JUMP_PAD: 0.35,
	Event.SPEED_TILE: 0.4,
	Event.DASH: 0.3,
	Event.DIVE: 0.3,
	Event.GATE: 0.25,
	Event.LAUNCH: 0.5,
}

## Landings softer than this do not shake the view. A plain jump lands at 8.4.
const HARD_LANDING := 9.5
const HARDEST_LANDING := 18.0
## Whoever dashes down wants to land hard, so it costs them only this much of their aim.
const MEANT := 0.5
const SHAKE_FADE := 1.7
const SHAKE_RATE := 19.0
## The strongest shake, in degrees and metres.
const SHAKE_ROLL := 5.0
const SHAKE_TURN := 2.2
const SHAKE_SHIFT := 0.09
## Degrees the hardest hit nods the view, and narrows it.
const NOD := 3.4
const SQUEEZE := 9.0
## The same for a gun, and how hard it shakes the view. All of it is for a heft of 1.
const GUN_NOD := 1.1
const GUN_SQUEEZE := 3.0
const GUN_SHAKE := 0.28
## How many degrees a kill narrows the view, and how hard it shakes it.
const KILL_SQUEEZE := 6.0
const KILL_SHAKE := 0.3
## A rocket that meets your bat. A bolt has this share of that, and so has a light swing.
const BAT_SQUEEZE := 8.0
const BAT_SHAKE := 0.6
const LIGHTER := 0.5
## A hit that takes this much health shakes the view as hard as it gets.
const WORST_HIT := 80.0
## Whoever a bat sends off feels it too, however little it hurts. That is the hardest
## throw, in m/s.
const WORST_THROW := 45.0

## How quickly the picture comes closer when you zoom in.
const ZOOM_PACE := 30.0

## Third person: how far right of the head, above and behind it the camera is.
const SHOULDER := Vector3(0.6, 0.2, 2.8)
## It trails this many seconds behind, so you pull ahead of it when you are fast.
const TRAIL := 0.05
## Leaning looks stronger from out there, so only this share is left.
const LEAN_BEHIND := 0.4
## Closer than this your own body would block the view.
const TOO_CLOSE := 0.9
const CAMERA_SIZE := 0.1

## While you are down, the eyes are this far above what is left of you, and this is how
## quickly they follow it. With a wall behind it the camera is closer, and they are lower. But
## without any room at all they stay up, or it would be in your face.
const ABOVE_YOU := 0.9
const GOES_ALONG := 8.0
## If something gets between, they slip past it this fast, in m/s.
const SLIPS_PAST := 18.0

## How many times closer things look because you zoom in.
var closer := 1.0

var _eye := EYE_STANDING
## Height of a step the view still has to climb.
var _step := 0.0
var _last_height := 0.0
var _last_velocity := Vector3.ZERO
var _dip := Spring.new(180.0, 17.0)

var _lean := 0.0
var _bank := 0.0
var _turning := 0.0
var _zoom := 0.0
var _zoom_kick := 0.0
var _shake := 0.0
var _shake_time := 0.0
var _nod := Spring.new(180.0, 17.0)
var _noise := FastNoiseLite.new()

## How far the view is knocked away from where you aim, up and to the left.
var _off := Vector2.ZERO

## Nobody moves who is down.
var _still := MoveState.new()
## The place that the eyes want to get to while you are down.
var _rest := Vector3.ZERO

## 0 is in the head, 1 is behind the shoulder.
var _behind := 0.0
## Metres from the head.
var _distance := 0.0
var _trail := Vector3.ZERO
## Where the camera is, seen from the eyes.
var _camera_offset := Vector3.ZERO
var _sweep := PhysicsShapeQueryParameters3D.new()

@onready var _player: Fighter = get_parent()
@onready var _body: PlayerBody = $"../Body"
@onready var _camera: Camera3D = $Camera
@onready var _gun: GunView = $Camera/Gun


func _ready() -> void:
	_noise.frequency = 1.0
	var ball := SphereShape3D.new()
	ball.radius = CAMERA_SIZE
	_sweep.shape = ball
	_sweep.collision_mask = PlayerMover.WORLD_LAYER
	_behind = 1.0 if _player.is_seen_from_behind() else 0.0
	_player.happened.connect(_on_happened)
	_player.spawned.connect(_on_spawned)
	_player.passed_gate.connect(_on_passed_gate)
	_player.fired.connect(_on_fired)
	_player.used.connect(_on_used)
	_player.killed.connect(_on_killed)
	_player.was_hit.connect(_on_was_hit)
	_player.shaken.connect(_knock)
	_player.died.connect(func(_hit: Hit) -> void: _rest = global_position)
	_player.shot_turned.connect(_on_shot_turned)
	Settings.changed.connect(_on_settings_changed)
	# In a replay it comes to somebody who has been there all along.
	if _player.is_node_ready():
		_on_spawned()


func _unhandled_input(event: InputEvent) -> void:
	if _player is Player and event.is_action_pressed("switch_view"):
		Settings.change(Settings.options, &"third_person", not Settings.options.third_person)


func is_behind() -> bool:
	return _behind > 0.0


func is_scoped() -> bool:
	var gun := _player.gun()
	return gun.has_scope and closer > lerpf(1.0, gun.zoom, Gun.SCOPED)


## Where the end of the barrel in your hands appears to be.
func muzzle() -> Vector3:
	return _gun.muzzle()


## The same for the hand that holds no gun.
func free_hand() -> Vector3:
	return _gun.free_hand()


func camera() -> Camera3D:
	return _camera


## Your arms in first person.
func paint(color: Color) -> void:
	_gun.paint(color)


## The line you aim along. It already has the mouse movement that the picture will
## only show in the next frame.
func sight() -> Transform3D:
	var aim := Basis.from_euler(Vector3(_player.pitch + _off.x, _player.yaw + _off.y, 0.0))
	return Transform3D(aim, _player.eyes() + aim * _camera_offset)


## Heights change on physics ticks, so they are smoothed along with the body.
func _physics_process(delta: float) -> void:
	if _player.down:
		_go_along(delta)
		return
	var s := _player.state

	_eye = lerpf(_eye, EYE_LOW if s.low else EYE_STANDING, _ease(14.0, delta))

	# Steps lift the body in one tick. Let the eyes catch up.
	var jolt := s.position.y - _last_height - s.velocity.y * delta
	if s.on_ground() and absf(jolt) > 0.03:
		_step = clampf(_step - jolt, -0.5, 0.5)
	_step = lerpf(_step, 0.0, _ease(16.0, delta))
	_last_height = s.position.y

	_dip.step(delta)
	_turning = _sideways_pull(s, delta)
	_last_velocity = s.velocity

	var stride := _stride(s)
	var bob := -absf(sin(_player.steps * PI)) * BOB * stride
	var height := _eye + _step + (_dip.value + bob) * _motion()
	position = _right() * sin(_player.steps * PI) * SWAY * stride * _motion()
	position.y = minf(maxf(height, LOWEST_EYE), _room_above(s))


## Nobody wants to look at lava from below, so the eyes stay outside of any deadly place. They
## lag behind a little, but only as far as no wall is between.
func _go_along(delta: float) -> void:
	var seat := _player.looks_on_from()
	if seat != Vector3.INF:
		if _rest != seat:
			_rest = seat
			global_position = seat
			reset_physics_interpolation()
		return
	var lies := _player.lies_at()
	if DeadlyPlace.kind_at(lies, _player) == DeadlyPlace.Kind.NONE:
		var above := maxf(ABOVE_YOU * minf(_distance / SHOULDER.z, 1.0), ABOVE_YOU - _distance)
		_rest = _reach(lies, Vector3.UP * above)
	var here := global_position.lerp(_rest, _ease(GOES_ALONG, delta))
	var furthest := global_position.distance_to(here) + SLIPS_PAST * delta
	global_position = global_position.move_toward(_reach(_rest, here - _rest), furthest)


func _process(delta: float) -> void:
	var s := _still if _player.down else _player.state
	var speed := s.flat_speed()

	_bank = lerpf(_bank, clampf(_turning * BANK, -BANK_LIMIT, BANK_LIMIT), _ease(7.0, delta))
	_lean = lerpf(_lean, _lean_goal(s), _ease(10.0, delta))

	var goal := ZOOM_AT_SPEED * pow(_fast(speed), 0.8)
	_zoom = lerpf(_zoom, goal, _ease(8.0 if goal > _zoom else 4.0, delta))
	_zoom_kick = lerpf(_zoom_kick, 0.0, _ease(5.0, delta))

	_nod.step(delta)
	_shake = move_toward(_shake, 0.0, SHAKE_FADE * delta)
	_shake_time += delta * SHAKE_RATE
	# Squared, so small knocks stay small and big ones stand out.
	var shake := _shake * _shake
	var rattle := shake
	if s.mode == MoveState.Mode.SLIDE:
		rattle = maxf(rattle, RATTLE * minf(speed / 18.0, 1.0))
	elif s.mode == MoveState.Mode.RAIL:
		rattle = maxf(rattle, RATTLE * 0.6)

	var wanted := _player.wanted_zoom()
	closer = lerpf(closer, wanted, _ease(ZOOM_PACE, delta))
	if absf(closer - wanted) < 0.005:
		closer = wanted

	var motion := _motion()
	# What you see from closer by also jumps about more, so it is knocked less.
	var turn := Vector3(
			(_nod.value + _wobble(0) * shake * SHAKE_TURN) / closer,
			_wobble(1) * shake * SHAKE_TURN / closer,
			(_lean + _bank) * lerpf(1.0, LEAN_BEHIND, _behind) + _wobble(2) * rattle * SHAKE_ROLL) * motion
	_off = Vector2(deg_to_rad(turn.x), deg_to_rad(turn.y))
	_camera.rotation = Vector3(_player.pitch + _off.x, _player.yaw + _off.y, deg_to_rad(turn.z))
	var shift := _camera.basis * Vector3(_wobble(3), _wobble(4), 0.0) * rattle * SHAKE_SHIFT * motion
	var head := get_global_transform_interpolated().origin
	var spot := _step_back(head, delta)
	_camera.position = _reach(spot, shift)
	_camera_offset = _camera.basis.inverse() * (spot - head)
	var field := _vertical(Settings.options.field_of_view + (_zoom + _zoom_kick) * motion / closer)
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(field) * 0.5) / closer))


## Where the camera goes: in the head, or as far behind the shoulder as walls allow.
func _step_back(head: Vector3, delta: float) -> Vector3:
	var goal := 1.0 if _player.is_seen_from_behind() or _player.down else 0.0
	_behind = move_toward(lerpf(_behind, goal, _ease(9.0, delta)), goal, delta * 0.2)
	var speed := Vector3.ZERO if _player.down else _player.state.velocity
	_trail = _trail.lerp(-speed * TRAIL * _motion(), _ease(7.0, delta))
	if is_scoped():
		_behind = 0.0
	_body.shadow_only = true
	_gun.visible = _behind == 0.0 and not is_scoped()
	if _behind == 0.0:
		return head

	# First aside, then back, so that a wall beside you does not pull the camera in.
	var aim := Basis.from_euler(Vector3(_player.pitch, _player.yaw, 0.0))
	var spot := _reach(head, _trail * _behind)
	spot = _reach(spot, aim * Vector3(SHOULDER.x, SHOULDER.y, 0.0) * _behind)
	spot = _reach(spot, aim.z * SHOULDER.z * _behind)

	# Then straight from the head, so that no wall ever comes between. The camera
	# gets out of a wall's way at once, but goes back out gently.
	var out := spot - head
	var free := out.length() * _share_free(head, out)
	_distance = minf(free, lerpf(_distance, free, _ease(6.0, delta)))
	_body.shadow_only = _distance < TOO_CLOSE
	return head + out.normalized() * _distance


func _reach(from: Vector3, motion: Vector3) -> Vector3:
	return from + motion * _share_free(from, motion)


## How much of a move the camera can make before it touches something, 0 to 1.
func _share_free(from: Vector3, motion: Vector3) -> float:
	_sweep.transform.origin = from
	_sweep.motion = motion
	return get_world_3d().direct_space_state.cast_motion(_sweep)[0]


## The menu stops the game, so show what a change does behind it at once.
func _on_settings_changed() -> void:
	if get_tree().paused:
		_behind = 1.0 if _player.is_seen_from_behind() else 0.0
		_distance = SHOULDER.length()
		_process(0.0)


func _on_happened(event: Event, amount: float) -> void:
	_zoom_kick += ZOOM_KICKS.get(event, 0.0)
	_knock(SHAKES.get(event, 0.0))
	match event:
		Event.LAND:
			var dip := amount * DIP_PER_IMPACT + maxf(amount - HARD_LANDING, 0.0) * DIP_WHEN_HARD
			_dip.push(-minf(dip, DIP_LIMIT))
			var strength := clampf(inverse_lerp(HARD_LANDING, HARDEST_LANDING, amount), 0.0, 1.0)
			_hit(strength * MEANT if _player.state.diving else strength)
		Event.DIVE:
			_dip.push(DIP_ON_DIVE)
		Event.JUMP_PAD, Event.LAUNCH:
			_dip.push(-DIP_ON_PAD)
		Event.BUMP:
			_hit(clampf(amount / 18.0, 0.0, 0.9))
		Event.LATCH:
			_hit(clampf(amount / 40.0, 0.0, 0.5))


func _on_fired(gun: Gun) -> void:
	var heft := gun.heft_of(_player.guns.burst)
	_zoom_kick -= heft * GUN_SQUEEZE
	_nod.push(heft * GUN_NOD)
	if heft > 0.5:
		_knock(heft * GUN_SHAKE)


func _on_used(use: AbilityUse) -> void:
	if use.found:
		_zoom_kick += use.ability.rush
		_knock(use.ability.heft)


func _on_killed(_target: Target, _hit: Hit) -> void:
	_zoom_kick -= KILL_SQUEEZE
	_knock(KILL_SHAKE)


func _on_shot_turned(shot: Projectile, _new_number: int, _at: Vector3, _velocity: Vector3) -> void:
	if not _player.sends_back():
		return
	var strength := (1.0 if _player.guns.is_heavy and _player.guns.swing_left > 0.0 else LIGHTER) * (1.0 if shot.gun.blast_radius > 2.0 else LIGHTER)
	_zoom_kick -= strength * BAT_SQUEEZE
	_knock(strength * BAT_SHAKE)


func _on_was_hit(hit: Hit) -> void:
	var strength := hit.amount / WORST_HIT
	if hit.gun is BaseballBat:
		strength = maxf(strength, hit.push.length() / WORST_THROW)
	_hit(clampf(strength, 0.0, 1.0))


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
	_nod.push(-strength * NOD)
	_zoom_kick -= strength * SQUEEZE


func _knock(strength: float) -> void:
	_shake = minf(_shake + strength, 1.0)


func _on_spawned() -> void:
	position = Vector3.UP * EYE_STANDING
	reset_physics_interpolation()
	_rest = global_position
	_turning = 0.0
	_behind = 1.0 if _player.is_seen_from_behind() else 0.0
	_last_height = _player.state.position.y
	_last_velocity = Vector3.ZERO
	_eye = EYE_STANDING
	_step = 0.0
	_dip.rest()
	_nod.rest()
	_shake = 0.0
	_trail = Vector3.ZERO
	_distance = SHOULDER.length()
	closer = 1.0
	# Right away, as the menu may stop the game before the next frame.
	_process(0.0)
	_gun._process(0.0)


## Everything goes on as it was, only from another place.
func _on_passed_gate(turn: float) -> void:
	_last_height = _player.state.position.y
	_last_velocity = _last_velocity.rotated(Vector3.UP, turn)
	_trail = _trail.rotated(Vector3.UP, turn)


## Into the direction of travel, or away from the wall while on it.
func _lean_goal(s: MoveState) -> float:
	var sideways := clampf(s.velocity.dot(_right()) / _player.tuning.run_speed, -1.0, 1.0)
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
	var top := maxf(_player.tuning.soft_cap, _player.tuning.run_speed + 1.0)
	return clampf(inverse_lerp(_player.tuning.run_speed, top, speed), 0.0, 1.0)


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
