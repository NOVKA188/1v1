class_name Runner
extends RefCounted
## Moves the way somebody does who has practised for a long time: hopping, strafing
## left and right, sliding, kicking off walls and dashing.
##
## It tries out a few tricks in its head before it does one, with the same rules that
## move everybody. So it finds its way with other movement values, too. It uses the
## keys and the mouse like you do: it goes where it looks, and it cannot turn faster
## than its mouse.

## Thinking takes bigger steps than moving, so it can think further.
const THINK := 1.0 / 60.0
## Slower than this there is no way to strafe.
const STRAFING := 5.0
## Below this many degrees a second it just holds W.
const NEARLY_STRAIGHT := 25.0
const FASTEST_TURN := 400.0
## A kick waits until it looks about where it wants to go, but no longer than this.
const KICK_AIM := 0.35
const KICK_WAIT := 0.07
## It writes down where it was this often, for somebody who wants to hit it.
const TRAIL := 0.05
## Somebody who sees this many seconds late needs to be off by this much to miss: with
## a bullet, and with a rocket.
const LATE := [0.2, 0.6]
const MISS := [0.5, 1.8]
## Seconds without getting closer until it goes the safe way, and for how long.
const PATIENCE := 3.0
const CAUTIOUS := 2.0
## Passing this close to its goal is enough.
const ARRIVED := 1.0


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
	## Kicks off a wall it meets, this many degrees away from the way along the wall.
	## Below zero it does not kick.
	var kick_turn := -1.0
	## Goes from spot to spot instead, slowly and surely.
	var is_safe := false


## How much it cares about what, and which tricks come to its mind.
class Taste:
	var progress := 1.0
	var speed := 0.6
	var end_speed := 0.4
	var room := 0.3
	var dodge := 1.0
	var arrive := 10.0
	## Seconds it thinks ahead, how long it then goes straight on, and seconds between
	## two decisions.
	var ahead := 0.55
	var coast := 0.35
	var every := 0.2
	## Degrees it strays from the way, and how hard it swings from side to side.
	var stray := 45.0
	var swing := 260.0
	## How often it thinks of these, from 0 to 1.
	var weaves := 0.6
	var straight := 0.15
	var hops := 0.9
	var slides := 0.7
	var dashes := 0.1
	var kicks := 0.8
	## Tricks it compares each time.
	var ideas := 8


var taste := Taste.new()
## Degrees a second the mouse can turn at most.
var mouse := 720.0
## Where it looks.
var look := 0.0
var goal := -1

var _mover: PlayerMover
var _tuning: MoveTuning
var _paths: ArenaPaths
var _space: PhysicsDirectSpaceState3D
var _ray := PhysicsRayQueryParameters3D.new()
var _pilot: Pilot

var _trick := Trick.new()
var _time := 0.0
var _closest := INF
var _waited := 0.0
var _careful := 0.0
## Where it was, and how fast, at every step of the trail. The newest comes last.
var _been := PackedVector3Array()
var _went := PackedVector3Array()
var _trail_left := 0.0

# What it is thinking about.
var _start := MoveState.new()
var _start_look := 0.0
var _start_far := 0.0
var _way := Vector3.ZERO
var _best: Trick
var _best_score := -INF
var _ideas_left := 0
var _idea: Trick
var _ghost: Pilot
var _state := MoveState.new()
var _command := MoveCommand.new()
var _look := 0.0
var _thought := 0.0
var _speeds := 0.0
var _seen := PackedVector3Array()
var _seen_speed := PackedVector3Array()
var _is_ready := false


func _init(space: RID, tuning: MoveTuning, paths: ArenaPaths) -> void:
	_tuning = tuning
	_paths = paths
	_mover = PlayerMover.new(space, tuning)
	_space = PhysicsServer3D.space_get_direct_state(space)
	_ray.collision_mask = PlayerMover.WORLD_LAYER
	_pilot = Pilot.new(_space, paths)
	_ghost = Pilot.new(_space, paths)


func has_arrived(s: MoveState) -> bool:
	return goal < 0 or _is_there(s.position, _paths.spots[goal])


func go_to(at: Vector3, spot: int) -> void:
	goal = spot
	_pilot.go_to(at, spot)
	_closest = INF
	_waited = 0.0
	_careful = 0.0
	_is_ready = false


## Fills in one tick.
func follow(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	_remember(s, dt)
	if not _is_ready:
		_think_from(s)
	# The thinking is spread out over the time until the decision.
	_think(ceili(taste.ideas * taste.ahead / THINK * dt / taste.every))
	if _time >= taste.every - dt * 0.5:
		_think(100000)
		_trick = _best
		_time = 0.0
		_is_ready = false
		_lose_patience(s)
	look = _drive(_trick, _pilot, _time, s, look, cmd, dt)
	_time += dt


func _remember(s: MoveState, dt: float) -> void:
	_trail_left -= dt
	if _trail_left > 0.0:
		return
	_trail_left += TRAIL
	_been.append(s.position)
	_went.append(s.velocity * s.lasting(1.0))
	if _been.size() > 14:
		_been.remove_at(0)
		_went.remove_at(0)


func _lose_patience(s: MoveState) -> void:
	var far := _far(s.position)
	_careful = maxf(_careful - taste.every, 0.0)
	if far < _closest - 1.0:
		_closest = far
		_waited = 0.0
	else:
		_waited += taste.every
	if _waited > PATIENCE:
		_waited = 0.0
		_closest = far
		_careful = CAUTIOUS


# --- Thinking -------------------------------------------------------------


## Goes through what it is doing now until the next decision, and starts from there.
func _think_from(s: MoveState) -> void:
	_start.become(s)
	_start_look = look
	_ghost.become(_pilot)
	var time := _time
	while time < taste.every - THINK * 0.5:
		_start_look = _drive(_trick, _ghost, time, _start, _start_look, _command, THINK)
		_mover.step(_start, _command, THINK)
		time += THINK
	if not _trick.is_safe or not _ghost.has_leap_ahead() or _ghost.is_stuck():
		_pilot.go_to(_start.position, goal)
	_way = _pilot.straight_ahead(_start.position)
	_start_far = _far(_start.position)
	_best = null
	_best_score = -INF
	_ideas_left = taste.ideas
	_idea = null
	_is_ready = true


func _think(steps: int) -> void:
	for i in steps:
		if _idea == null:
			if _ideas_left == 0:
				return
			_begin(_next_trick())
		_look = _drive(_idea, _ghost, _thought, _state, _look, _command, THINK)
		_mover.step(_state, _command, THINK)
		_thought += THINK
		_speeds += _state.lasting(_state.flat_speed()) * THINK
		if _thought >= TRAIL * _seen.size() + TRAIL - THINK * 0.5:
			_seen.append(_state.position)
			_seen_speed.append(_state.velocity * _state.lasting(1.0))
		if _thought >= taste.ahead:
			_judge()


func _begin(trick: Trick) -> void:
	_idea = trick
	_ideas_left -= 1
	_state.become(_start)
	_look = _start_look
	_ghost.become(_pilot)
	_thought = 0.0
	_speeds = 0.0
	_seen.clear()
	_seen_speed.clear()


func _judge() -> void:
	var speed := _state.lasting(_state.flat_speed())
	# Then it goes straight on, up to the next wall, or down to the floor.
	var on := Vector3(_state.velocity.x, 0.0, _state.velocity.z).limit_length(speed) * taste.coast
	var room := _room(_state.position, on)
	var progress := (_start_far - _far(_floor_under(_state.position + on * room))) / (taste.ahead + taste.coast)
	var arrives := _arrives()
	if arrives < INF:
		progress = maxf(progress, _start_far / (arrives + taste.coast)) + taste.arrive
	var score := taste.progress * progress
	score += taste.speed * _speeds / _thought + taste.end_speed * speed
	score -= taste.room * (1.0 - room) * speed
	if taste.dodge > 0.0:
		score += taste.dodge * 10.0 * _hard_to_hit()
	if score > _best_score:
		_best_score = score
		_best = _idea
	_idea = null


## Seconds until it passes its goal, if it does.
func _arrives() -> float:
	if _start_far > 12.0:
		return INF
	var spot := _paths.spots[goal]
	var from := _start.position
	for i in _seen.size():
		var at := Geometry3D.get_closest_point_to_segment(spot, from, _seen[i])
		if _is_there(at, spot):
			return i * TRAIL
		from = _seen[i]
	return INF


func _is_there(at: Vector3, spot: Vector3) -> bool:
	return _flat_length(at - spot) < ARRIVED and absf(at.y - spot.y) < 1.2


## How much of the way from here on is free, from 0 to 1.
func _room(at: Vector3, way: Vector3) -> float:
	var length := way.length()
	if length < 0.1:
		return 0.0
	_ray.from = at + Vector3.UP * PlayerMover.CHEST_HEIGHT
	_ray.to = _ray.from + way * (1.0 + PlayerMover.RADIUS / length)
	var hit := _space.intersect_ray(_ray)
	return maxf(_ray.from.distance_to(hit.position) - PlayerMover.RADIUS, 0.0) / length if hit else 1.0


func _floor_under(at: Vector3) -> Vector3:
	_ray.from = at + Vector3.UP * 0.5
	_ray.to = at + Vector3.DOWN * 12.0
	var hit := _space.intersect_ray(_ray)
	return hit.position if hit else at


func _far(at: Vector3) -> float:
	var spot := _paths.nearest(at)
	return minf(_paths.length(spot, goal), 1000.0) + at.distance_to(_paths.spots[spot])


## How often somebody would miss who shoots at where it seems to be going, straight
## on or in a curve. From 0 to 1.
func _hard_to_hit() -> float:
	var missed := 0.0
	var before := _been.size()
	for kind in LATE.size():
		var late: float = LATE[kind]
		var steps := roundi(late / TRAIL)
		var off := 0.0
		for i in _seen.size():
			var then := i - steps
			var at: Vector3
			var speed: Vector3
			var turning := 0.0
			if then >= 0:
				at = _seen[then]
				speed = _seen_speed[then]
				turning = _turning(_seen_speed[then - 1], speed) if then > 0 else 0.0
			elif before + then >= 1:
				at = _been[before + then]
				speed = _went[before + then]
				turning = _turning(_went[before + then - 1], speed)
			else:
				continue
			var straight := _seen[i] - at - speed * late
			var curved := _seen[i] - at - speed.rotated(Vector3.UP, turning * late * 0.5) * late
			off += minf(minf(_flat_length(straight), _flat_length(curved)) / MISS[kind], 1.0)
		missed += off / maxi(_seen.size(), 1)
	return missed / LATE.size()


## Radians a second between two steps of the trail.
func _turning(before: Vector3, after: Vector3) -> float:
	return Vector2(after.x, after.z).angle_to(Vector2(before.x, before.z)) / TRAIL


func _flat_length(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


# --- Ideas ----------------------------------------------------------------


func _next_trick() -> Trick:
	if _ideas_left == taste.ideas:
		return _safe()
	if _careful > 0.0:
		_ideas_left = 1
		return _safe()
	if _ideas_left == taste.ideas - 1:
		return _continued()
	return _any_trick()


func _safe() -> Trick:
	var trick := Trick.new()
	trick.is_safe = true
	return trick


## The same trick, from the next decision on.
func _continued() -> Trick:
	if _trick.is_safe:
		return _any_trick()
	var trick := Trick.new()
	var is_later := _trick.until <= taste.every
	trick.turn = _trick.turn_after if is_later else _trick.turn
	trick.until = taste.ahead if is_later else _trick.until - taste.every
	trick.turn_after = _trick.turn_after
	trick.hops = _trick.hops
	trick.slides = _trick.slides
	trick.kick_turn = _trick.kick_turn
	return trick


func _any_trick() -> Trick:
	var trick := Trick.new()
	# In the end it goes about where the way leads.
	var towards := 0.0
	if _way.length() > 0.5 and _start.flat_speed() > 1.0:
		towards = rad_to_deg(Vector3(_start.velocity.x, 0.0, _start.velocity.z).signed_angle_to(
				Vector3(_way.x, 0.0, _way.z), Vector3.UP))
	towards += randfn(0.0, taste.stray)
	if randf() < taste.weaves:
		var side := 1.0 if randf() < 0.5 else -1.0
		trick.turn = side * taste.swing * randf_range(0.4, 1.6)
		trick.turn_after = -side * taste.swing * randf_range(0.4, 1.6)
		var time := (towards - trick.turn_after * taste.ahead) / (trick.turn - trick.turn_after)
		trick.until = clampf(time, 0.05, taste.ahead)
	elif randf() < taste.straight:
		trick.until = taste.ahead
	else:
		trick.until = randf_range(0.15, taste.ahead)
		trick.turn = clampf(towards / trick.until, -FASTEST_TURN, FASTEST_TURN)
		trick.turn_after = randf_range(-1.0, 1.0) * taste.swing
	trick.hops = randf() < taste.hops
	trick.slides = randf() < taste.slides
	if randf() < taste.dashes:
		trick.dash_at = randf_range(0.0, taste.ahead * 0.5)
		trick.dash_turn = clampf(towards + randf_range(-60.0, 60.0), -180.0, 180.0)
	if randf() < taste.kicks:
		trick.kick_turn = randf_range(20.0, 150.0)
	return trick


# --- Keys and mouse -------------------------------------------------------


## Fills in the keys for one tick of a trick. Returns where it looks then.
func _drive(trick: Trick, pilot: Pilot, time: float, s: MoveState, from_look: float, cmd: MoveCommand, dt: float) -> float:
	var most := deg_to_rad(mouse) * dt
	cmd.pitch = 0.0
	cmd.jump_pressed = false
	cmd.dash_pressed = false
	if trick.is_safe:
		cmd.yaw = from_look
		cmd.move = Vector2.ZERO
		cmd.jump = false
		cmd.slide = false
		pilot.follow(s, cmd, dt)
		cmd.yaw = from_look + clampf(angle_difference(from_look, cmd.yaw), -most, most)
		return cmd.yaw

	var speed := s.flat_speed()
	var heading := atan2(-s.velocity.x, -s.velocity.z) if speed > 0.5 else from_look
	var turn := trick.turn if time < trick.until else trick.turn_after
	var wanted := heading
	cmd.move = Vector2(0.0, 1.0)
	if trick.kick_turn >= 0.0 and s.mode == MoveState.Mode.AIR and s.wall_time <= KICK_WAIT and s.kicks_left > 0:
		# Along the wall the way it goes, and then away from it.
		var normal := s.wall_normal
		var along := normal.cross(Vector3.UP)
		if along.dot(s.velocity) < 0.0:
			along = -along
		var away := deg_to_rad(trick.kick_turn)
		var way := along * cos(away) + normal * sin(away)
		wanted = atan2(-way.x, -way.z)
		cmd.jump_pressed = absf(angle_difference(from_look, wanted)) < KICK_AIM or s.wall_time > KICK_WAIT - dt
	elif trick.dash_at < INF and time < trick.dash_at + dt * 0.5:
		wanted = heading + deg_to_rad(trick.dash_turn)
		cmd.dash_pressed = time >= trick.dash_at - dt * 0.5
	elif speed > STRAFING and absf(turn) > NEARLY_STRAIGHT and not (s.on_ground() and not trick.hops):
		# A or D push to the side while the mouse turns along. The closer it looks to
		# where it is going, the harder they push.
		var side := signf(turn)
		var limit := _tuning.strafe_gain * _tuning.headroom(speed)
		var push := deg_to_rad(absf(turn)) * speed * dt
		wanted = heading - side * asin(clampf((limit - push) / speed, 0.0, 1.0))
		cmd.move = Vector2(-side, 0.0)
	else:
		wanted = heading + deg_to_rad(turn) * 0.1

	cmd.yaw = from_look + clampf(angle_difference(from_look, wanted), -most, most)
	cmd.jump = trick.hops
	# A press right when it lands also counts at a ledge.
	cmd.jump_pressed = cmd.jump_pressed or (trick.hops and s.on_ground())
	cmd.slide_pressed = trick.slides and not cmd.slide
	cmd.slide = trick.slides
	cmd.latch = false
	return cmd.yaw
