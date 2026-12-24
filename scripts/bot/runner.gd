class_name Runner
extends RefCounted
## Moves the way somebody does who has practised for a long time: hopping, strafing
## left and right, sliding, kicking off walls and dashing.
##
## It tries out a few tricks in its head before it does one, with the same rules that
## move everybody. So it finds its way with other movement values, too. It uses the
## keys and the mouse like you do: it goes where it looks, and it cannot turn faster
## than its mouse.

const TICK := 1.0 / 120.0
## Slower than this there is no way to strafe.
const STRAFING := 5.0
## Below this many degrees a second it just holds W.
const NEARLY_STRAIGHT := 25.0


## What to do with the keys and the mouse for the next moment.
class Trick:
	## Degrees a second it turns to the left, first until that time and then after it.
	var turn := 0.0
	var until := 0.3
	var turn_after := 0.0
	var hops := true
	var slides := false
	## Seconds until it dashes, and degrees to the left of where it is going.
	var dash_at := INF
	var dash_turn := 0.0


## How much it cares about what, and how it thinks. Found by tools/train_bot.gd.
class Taste:
	var progress := 1.0
	var speed := 0.6
	var end_speed := 0.4
	var room := 0.8
	var surprise := 0.0
	var chance := 0.05
	## Seconds it thinks ahead, and seconds between two decisions.
	var ahead := 0.6
	var every := 0.2
	## Tricks it compares each time.
	var ideas := 8


var taste := Taste.new()
## Degrees a second the mouse can turn at most.
var mouse := 500.0
## Where it looks.
var look := 0.0
## Ticks of thinking for each tick that goes by.
var effort := 24

var _mover: PlayerMover
var _tuning: MoveTuning
var _paths: ArenaPaths
var _space: PhysicsDirectSpaceState3D
var goal := -1

var _trick := Trick.new()
var _time := 0.0

# What it is thinking about.
var _start := MoveState.new()
var _start_look := 0.0
var _start_far := 0.0
var _best: Trick
var _best_score := -INF
var _ideas_left := 0
var _idea: Trick
var _state := MoveState.new()
var _command := MoveCommand.new()
var _look := 0.0
var _thought := 0.0
var _speeds := 0.0
var _is_ready := false


func _init(space: RID, tuning: MoveTuning, paths: ArenaPaths) -> void:
	_tuning = tuning
	_paths = paths
	_mover = PlayerMover.new(space, tuning)
	_space = PhysicsServer3D.space_get_direct_state(space)


func go_to(spot: int) -> void:
	goal = spot
	_forget()


func _forget() -> void:
	_is_ready = false
	_best = null


## Fills in one tick.
func follow(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	if not _is_ready:
		_think_from(s)
	_think(effort)
	if _time >= taste.every - dt * 0.5:
		_think(100000)
		_trick = _best
		_time = 0.0
		look = _drive(_trick, 0.0, s, look, cmd, dt)
		_time += dt
		# The next decision comes after this one has gone on for a while.
		_think_from(s)
		return
	look = _drive(_trick, _time, s, look, cmd, dt)
	_time += dt


# --- Thinking -------------------------------------------------------------


## Goes through what it is doing now until the next decision, and starts from there.
func _think_from(s: MoveState) -> void:
	_start.become(s)
	_start_look = look
	var time := _time
	while time < taste.every - TICK * 0.5:
		_start_look = _drive(_trick, time, _start, _start_look, _command, TICK)
		_mover.step(_start, _command, TICK)
		time += TICK
	_start_far = _far(_start.position)
	_best = null
	_best_score = -INF
	_ideas_left = taste.ideas
	_idea = null
	_is_ready = true


func _think(ticks: int) -> void:
	for i in ticks:
		if _idea == null:
			if _ideas_left == 0:
				return
			_ideas_left -= 1
			_idea = _continued() if _ideas_left == taste.ideas - 1 else _any_trick()
			_state.become(_start)
			_look = _start_look
			_thought = 0.0
			_speeds = 0.0
		_look = _drive(_idea, _thought, _state, _look, _command, TICK)
		_mover.step(_state, _command, TICK)
		_thought += TICK
		_speeds += _state.lasting(_state.flat_speed()) * TICK
		if _thought >= taste.ahead:
			_judge()


func _judge() -> void:
	var progress := (_start_far - _far(_state.position)) / taste.ahead
	var speed := _state.lasting(_state.flat_speed())
	var score := taste.progress * progress / _tuning.run_speed
	score += taste.speed * (_speeds / _thought) / _tuning.run_speed
	score += taste.end_speed * speed / _tuning.run_speed
	score -= taste.room * _blocked_soon()
	score += taste.chance * randf()
	if score > _best_score:
		_best_score = score
		_best = _idea
	_idea = null


## How soon it would run into something, from 0 to 1.
func _blocked_soon() -> float:
	var way := Vector3(_state.velocity.x, 0.0, _state.velocity.z) * 0.5
	if way.length() < 0.5:
		return 1.0
	var from := _state.position + Vector3.UP * PlayerMover.CHEST_HEIGHT
	var ray := PhysicsRayQueryParameters3D.create(from, from + way, PlayerMover.WORLD_LAYER)
	var hit := _space.intersect_ray(ray)
	return 1.0 - from.distance_to(hit.position) / way.length() if hit else 0.0


func _far(at: Vector3) -> float:
	var spot := _paths.nearest(at)
	return _paths.length(spot, goal) + at.distance_to(_paths.spots[spot])


func _continued() -> Trick:
	var trick := Trick.new()
	trick.turn = _trick.turn if _trick.until > taste.every else _trick.turn_after
	trick.until = _trick.until - taste.every if _trick.until > taste.every else taste.ahead
	trick.turn_after = _trick.turn_after
	trick.hops = _trick.hops
	trick.slides = _trick.slides
	return trick


func _any_trick() -> Trick:
	var trick := Trick.new()
	trick.turn = randf_range(-1.0, 1.0) * 400.0
	trick.until = randf_range(0.1, taste.ahead)
	trick.turn_after = randf_range(-1.0, 1.0) * 400.0
	if randf() < 0.3:
		trick.turn = 0.0
	if randf() < 0.3:
		trick.turn_after = 0.0
	trick.hops = randf() < 0.85
	trick.slides = randf() < 0.6
	if randf() < 0.15:
		trick.dash_at = randf_range(0.0, taste.ahead * 0.5)
		trick.dash_turn = randf_range(-120.0, 120.0)
	return trick


# --- Keys and mouse -------------------------------------------------------


## Fills in the keys for one tick of a trick. Returns where it looks then.
func _drive(trick: Trick, time: float, s: MoveState, from_look: float, cmd: MoveCommand, dt: float) -> float:
	var speed := s.flat_speed()
	var heading := atan2(-s.velocity.x, -s.velocity.z) if speed > 0.5 else from_look
	var turn := trick.turn if time < trick.until else trick.turn_after
	var wanted := heading
	cmd.move = Vector2(0.0, 1.0)
	if s.on_ground() and not trick.hops:
		wanted = heading + deg_to_rad(turn) * 0.1
	elif speed > STRAFING and absf(turn) > NEARLY_STRAIGHT:
		# The keys push to the side, and the mouse turns along. The closer it looks to
		# where it is going, the harder the push.
		var side := signf(turn)
		var limit := _tuning.strafe_gain * _tuning.headroom(speed)
		var push := deg_to_rad(absf(turn)) * speed * dt
		wanted = heading - side * asin(clampf((limit - push) / speed, 0.0, 1.0))
		cmd.move = Vector2(-side, 0.0)
	else:
		wanted = heading + deg_to_rad(clampf(turn, -_tuning.air_steer, _tuning.air_steer)) * 0.1

	cmd.dash_pressed = false
	if trick.dash_at < INF and time < trick.dash_at + TICK:
		wanted = heading + deg_to_rad(trick.dash_turn)
		cmd.dash_pressed = time >= trick.dash_at - TICK * 0.5
	cmd.yaw = from_look + clampf(angle_difference(from_look, wanted), -deg_to_rad(mouse) * dt, deg_to_rad(mouse) * dt)
	cmd.pitch = 0.0
	cmd.jump = trick.hops
	cmd.jump_pressed = false
	cmd.slide_pressed = trick.slides and not cmd.slide
	cmd.slide = trick.slides
	cmd.latch = false
	return cmd.yaw
