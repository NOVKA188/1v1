class_name Runner
extends RefCounted
## Moves the way somebody does who has practised for a long time: hopping, strafing
## left and right, sliding, kicking off walls and dashing.
##
## It tries out a few tricks in its head before it does one, with the same rules that
## move everybody. So it finds its way with other movement values, too. It uses the
## keys and the mouse like you do: it goes where it looks, and it cannot turn faster
## than its mouse. While it aims at somebody, only the keys are left to it.

## Thinking takes bigger steps than moving, so it can think further. Even bigger ones
## will do for the time after the next decision, because then it thinks again.
const THINK := 1.0 / 60.0
const THINK_ON := 1.0 / 30.0
## Among several of them, it goes only this many ticks ahead of itself in one tick.
const PORTION := 6
## Slower than this there is no way to strafe.
const STRAFING := 5.0
## Below this many degrees a second it just holds W.
const NEARLY_STRAIGHT := 25.0
const FASTEST_TURN := 400.0
## A kick waits until it looks about where it wants to go, but no longer than this.
const KICK_AIM := 0.35
const KICK_WAIT := 0.07
## It writes down where it was this often, for somebody who wants to hit it.
const TRAIL := 1.0 / 15.0
const TRAIL_LENGTH := 18
## Passing this close to its goal is enough.
const ARRIVED := 1.0
## Seconds without getting closer until it goes the safe way, and for how long.
const PATIENCE := 3.0
const CAUTIOUS := 4.0
## Degrees to either side in which it still sees them.
const VIEW := 50.0
## Metres it drops at most, and how bad it is to have nothing below.
const DROP := 12.0
const ABYSS := 1000.0
## What a ride on a rail is worth to it. Otherwise it would hardly ever stay on one.
const RIDES := 5.0
## Everything below this score may make it fall.
const RISKY := -100.0
## How much worse it is for every metre to the nearest place to stand on.
const LOST := 10.0
## Ways back to the floor it thinks of when everything else makes it fall, or nearly so.
const WAYS_BACK := 4
## Once there was nothing below, it thinks this many seconds further, to see where it lands.
const LEAP_ON := 0.7
## Up to so many times the speed of running, the safe way can be trusted.
const ON_FOOT := 1.2
## Seconds it takes to stop.
const STOPPING := 0.15
## So many times it looks for the floor while it goes straight on, but only this close to a
## deadly place.
const LOOKS_DOWN := 4
const NEAR := 8.0


## What to do with the keys and the mouse for the next moment.
class Trick:
	## Degrees a second it turns to the left, first until that time and then after it.
	var turn := 0.0
	var until := 0.3
	var turn_after := 0.0
	var hops := true
	var slides := false
	## Seconds until it dashes, and degrees to the left of where it is going. Or down.
	var dash_at := INF
	var dash_turn := 0.0
	var dives := false
	## Which way that is, from when it first imagines it. The keys only point in eight
	## directions, so looking a hair further to the side could make it 45 degrees more.
	var dash_bearing := INF
	## Goes this way at once, whatever speed that costs: where it would look for that.
	var bearing := INF
	## How far gates had turned it when it set those bearings.
	var turned := 0.0
	## Kicks off a wall it meets, this many degrees away from the way along the wall.
	## Below zero it does not kick.
	var kick_turn := -1.0
	## The keys to go with while it aims, first until that time and then after it.
	var keys := Vector2.ZERO
	var keys_after := Vector2.ZERO
	## Goes up the walls in its way.
	var climbs := false
	## Goes from spot to spot instead, slowly and surely.
	var is_safe := false


## How much it cares about what, and which tricks come to its mind.
class Taste:
	var progress := 1.5
	var speed := 0.6
	var end_speed := 0.4
	var room := 0.3
	var dodge := 10.0
	var arrive := 10.0
	## Against spending the stamina it may need to get out of the way.
	var thrift := 2.0
	## For a clear line to them, or for none, and against looking elsewhere.
	var sight := 0.0
	var view := 0.0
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
	var dives := 0.05
	var kicks := 0.8
	var darts := 0.1
	## While it aims: how often it goes where the way leads, and how often it turns back.
	var follows := 0.4
	var reverses := 0.4


static func running() -> Taste:
	var taste := Taste.new()
	taste.progress = 1.06
	taste.speed = 0.97
	taste.end_speed = 0.15
	taste.room = 0.08
	taste.dodge = 11.0
	taste.arrive = 11.0
	taste.ahead = 0.57
	taste.coast = 0.37
	taste.stray = 28.0
	taste.swing = 234.0
	taste.weaves = 0.78
	taste.straight = 0.13
	taste.hops = 0.86
	taste.slides = 0.76
	taste.kicks = 0.63
	taste.darts = 0.14
	return taste


## When nobody shoots at it, only getting there counts.
static func hurrying() -> Taste:
	var taste := running()
	taste.speed = 0.0
	taste.end_speed = 0.0
	taste.dodge = 0.0
	return taste


static func fighting() -> Taste:
	var taste := Taste.new()
	taste.progress = 0.07
	taste.speed = 0.63
	taste.end_speed = 0.82
	taste.room = 0.34
	taste.dodge = 15.4
	taste.arrive = 7.7
	taste.thrift = 1.96
	taste.sight = 3.1
	taste.view = 3.4
	taste.ahead = 0.39
	taste.coast = 0.31
	taste.stray = 48.0
	taste.swing = 197.0
	taste.weaves = 0.47
	taste.hops = 0.89
	taste.slides = 0.59
	taste.dashes = 0.07
	taste.dives = 0.2
	taste.kicks = 0.95
	taste.follows = 0.53
	taste.reverses = 0.49
	return taste


var taste := running()
## Tricks it compares each time. With only one, it goes the safe way.
var ideas := 8
## Degrees a second the mouse can turn at most.
var mouse := 720.0
## Where it looks. While it aims, somebody else turns this.
var look := 0.0
var goal := -1

## Whoever it fights, as far as it knows, and seconds until it has to look at them.
var them := Vector3.ZERO
var their_velocity := Vector3.ZERO
var aims_in := INF
## It would rather not be seen.
var hides := false
## Something has thrown it off its way, but it has yet to notice that.
var is_off_balance := false
## It is not the only one that thinks, so none of them may take long in one tick.
var in_portions := false
## In a panic nobody thinks of everything.
var forgets_dashes := false
## Somebody who shoots at it sees this many seconds late, and misses if they are off by
## this much.
var late: Array[float] = [0.2, 0.6]
var miss: Array[float] = [0.5, 1.8]

var _mover: PlayerMover
var _tuning: MoveTuning
var _paths: ArenaPaths
var _space: PhysicsDirectSpaceState3D
var _deadly: Array[DeadlyPlace] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _pilot: Pilot

var _trick := _safe()
var _time := 0.0
var _decides_at := 0.0
var _closest := INF
var _waited := 0.0
var _careful := 0.0
## It has no idea that it could fall soon.
var _is_carefree := false
## Where it was, and how fast, at every step of the trail. The newest comes last.
var _been := PackedVector3Array()
var _went := PackedVector3Array()
var _trail_left := 0.0

# What it is thinking about.
var _start := MoveState.new()
var _start_time := 0.0
var _start_look := 0.0
var _start_far := 0.0
## Whether it holds the key for sliding by then.
var _start_slides := false
var _way := Vector3.ZERO
var _best: Trick
var _best_score := -INF
var _best_hung := false
## Tricks to compare this time, and those it has begun with.
var _enough := 0
var _begun := 0
var _idea: Trick
## Those of the time after the next decision, and of the trick it imagines.
var _planned: Pilot
var _ghost: Pilot
var _state := MoveState.new()
var _command := MoveCommand.new()
var _look := 0.0
var _thought := 0.0
var _speeds := 0.0
var _unseen := 0.0
## There was nothing below for a moment.
var _hung := false
## And that was not on the safe way, which knows the jumps that get it to the other side.
var _dares := false
## Seconds it can go straight on after the trick until there is no floor, and whether that is
## too short to stop.
var _coasted := 0.0
var _is_too_fast := false
var _seen := PackedVector3Array()
var _seen_speed := PackedVector3Array()
var _is_thinking := false
## It knows where it will be at the next decision, so the ideas can come. That many steps
## of them in a tick, to be done in time.
var _is_ready := false
var _pace := 0
var _heading_for := -1
## Seconds from the start of a thought: until the next decision, and until it has to aim.
var _begins := 0.0
var _aims_at := INF
var _them := Vector3.ZERO
var _their_velocity := Vector3.ZERO


func _init(space: RID, tuning: MoveTuning, paths: ArenaPaths) -> void:
	_tuning = tuning
	_paths = paths
	_mover = PlayerMover.new(space, tuning)
	_space = PhysicsServer3D.space_get_direct_state(space)
	_deadly = DeadlyPlace.in_space(space)
	_ray.collision_mask = PlayerMover.WORLD_LAYER
	_pilot = Pilot.new(space, paths)
	_planned = Pilot.new(space, paths)
	_ghost = Pilot.new(space, paths)


## Its feet can do something else from now on.
func learn(tuning: MoveTuning) -> void:
	_tuning = tuning
	_mover.tuning = tuning


func has_arrived(s: MoveState) -> bool:
	return goal < 0 or _is_there(s.position, _paths.spots[goal])


## In the middle of a jump that falls short: the way a dash has to go.
func way_to_save(s: MoveState) -> Vector3:
	return _pilot.way_to_save(s, _tuning.gravity) if _trick.is_safe else Vector3.ZERO


## It heads there from its next decision on. Until then it goes on as it does.
func go_to(spot: int) -> void:
	if spot == goal:
		return
	goal = spot
	_is_thinking = false
	_decides_at = maxf(_decides_at, _time + taste.every * 0.5)


## For so many seconds it does without any tricks.
func go_easy(seconds: float) -> void:
	_careful = maxf(_careful, seconds)


## Forgets everything, for a new life.
func start_over(facing: float) -> void:
	look = facing
	goal = -1
	aims_in = INF
	_trick = _safe()
	_time = 0.0
	_decides_at = 0.0
	_heading_for = -1
	_careful = 0.0
	_is_carefree = false
	forgets_dashes = false
	_been.clear()
	_went.clear()
	_is_thinking = false


## Fills in one tick. Without a goal it does nothing.
func follow(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	_remember(s, dt)
	if goal < 0:
		return
	# The thinking is spread out over the time until the decision.
	var is_due := _time >= _decides_at - dt * 0.5
	if not _is_thinking:
		_think_from(s, cmd)
	if not _is_ready:
		_get_ahead(PORTION if in_portions and not is_due else 100000, dt)
	if _is_ready:
		_think(_pace)
	if is_due:
		_think(100000)
		_trick = _best
		_is_carefree = not _best_hung and _best_score > RISKY
		_pilot.become(_planned)
		_time = 0.0
		_decides_at = taste.every
		_is_thinking = false
		_lose_patience(s)
	var most := deg_to_rad(mouse) * dt
	if aims_in <= 0.0:
		_press(_trick, _pilot, _time, s, look, cmd, dt)
	else:
		look = _drive(_trick, _pilot, _time, s, look, most, cmd, dt)
	_time += dt


## Every now and then it writes down where it is, and looks out for an edge.
func _remember(s: MoveState, dt: float) -> void:
	_trail_left -= dt
	if _trail_left > 0.0:
		return
	_trail_left += TRAIL
	if _is_carefree and not is_off_balance and _slips(s):
		# It did not see that coming, so it thinks again at once.
		_decides_at = _time
		_is_thinking = false
	_been.append(s.position)
	_went.append(s.velocity * s.lasting(1.0))
	if _been.size() > TRAIL_LENGTH:
		_been.remove_at(0)
		_went.remove_at(0)


func _lose_patience(s: MoveState) -> void:
	if s.mode == MoveState.Mode.RAIL:
		# A rail may well lead away from the goal for a while.
		return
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


func _think_from(s: MoveState, cmd: MoveCommand) -> void:
	_start.become(s)
	_start_look = look
	_start_time = _time
	_command.slide = cmd.slide
	_command.light = cmd.light
	_command.haste = cmd.haste
	_ghost.become(_pilot)
	_aims_at = aims_in
	_them = them
	_their_velocity = their_velocity
	_begins = 0.0
	_is_thinking = true
	_is_ready = false


## Goes through what it is doing now until the next decision. The ideas start from there.
func _get_ahead(ticks: int, dt: float) -> void:
	while _start_time + _begins < _decides_at - dt * 0.5:
		if ticks == 0:
			return
		ticks -= 1
		_start_look = _go_on(_trick, _start_time + _begins, _start, _start_look, dt)
		_begins += dt
	_planned.become(_ghost)
	var is_leaping := _trick.is_safe and _ghost.has_leap_ahead() and not _ghost.is_stuck()
	if goal != _heading_for:
		_heading_for = goal
		_closest = INF
		_waited = 0.0
		# Whoever has taken off lands first.
		is_leaping = is_leaping and not _start.on_ground()
	if not is_leaping:
		_planned.go_to(_start.position, goal)
	_way = _planned.straight_ahead(_start.position)
	_start_far = _far(_start.position)
	_start_slides = _command.slide
	_best = null
	_best_score = -INF
	var time := _decides_at - _start_time
	# Whoever rides where they want to go stays on until the end.
	_enough = 1 if _careful > 0.0 or _planned.ride_left(_start) < INF\
			else maxi(roundi(ideas * time / taste.every), mini(ideas, 2))
	_begun = 0
	_idea = null
	_is_ready = true
	var steps := ideas * (taste.every / THINK + (taste.ahead - taste.every) / THINK_ON) * dt / taste.every
	_pace = ceili(steps * time / maxf(_decides_at - _time, dt))


## Imagines one step. Returns where it looks then.
func _go_on(trick: Trick, time: float, s: MoveState, from_look: float, dt: float) -> float:
	var most := deg_to_rad(mouse) * dt
	var to_look: float
	if _begins + maxf(_thought, 0.0) >= _aims_at:
		to_look = from_look + clampf(angle_difference(from_look, _towards_them(s.position)), -most, most)
		_press(trick, _ghost, time, s, to_look, _command, dt)
	else:
		to_look = _drive(trick, _ghost, time, s, from_look, most, _command, dt)
	var turned := s.turned
	_mover.step(s, _command, dt)
	return to_look + angle_difference(turned, s.turned)


func _towards_them(at: Vector3) -> float:
	var to := _them + _their_velocity * (_begins + _thought) - at
	return atan2(-to.x, -to.z)


func _think(steps: int) -> void:
	for i in steps:
		if _idea == null:
			var trick := _next_trick()
			if trick == null:
				return
			_begin(trick)
		var step := THINK if _thought < taste.every - THINK * 0.5 or _hung else THINK_ON
		_look = _go_on(_idea, _thought, _state, _look, step)
		_thought += step
		_speeds += _state.lasting(_state.flat_speed()) * step
		if _thought >= TRAIL * (_seen.size() + 1) - THINK * 0.5:
			_seen.append(_state.position)
			_seen_speed.append(_state.velocity * _state.lasting(1.0))
			if _state.mode != MoveState.Mode.RAIL and floor_under(_state.position) == Vector3.INF:
				_hung = true
				_dares = _dares or not (_idea.is_safe and _ghost.has_leap_ahead())
			if _aims_at < INF and absf(angle_difference(_look, _towards_them(_state.position))) > deg_to_rad(VIEW):
				_unseen += TRAIL
		if _thought >= taste.ahead and not _has_to_land():
			_judge()


func _begin(trick: Trick) -> void:
	if forgets_dashes:
		trick.dash_at = INF
	_idea = trick
	_begun += 1
	_state.become(_start)
	_look = _start_look
	_command.slide = _start_slides
	_ghost.become(_planned)
	_thought = 0.0
	_speeds = 0.0
	_unseen = 0.0
	_hung = false
	_dares = false
	_seen.clear()
	_seen_speed.clear()


## Only where it comes down shows whether a leap over nothing ends well.
func _has_to_land() -> bool:
	return _hung and not _state.on_ground() and _thought < taste.ahead + LEAP_ON and not _is_dead()


func _judge() -> void:
	var speed := _state.lasting(_state.flat_speed())
	# Then it goes straight on, up to the next wall, or down to the floor.
	var end := _coast(_state)
	var progress := 0.0
	if end < Vector3.INF:
		progress = (_start_far - _far_from(end)) / (taste.ahead + taste.coast)
	var arrives := _arrives()
	if arrives < INF:
		progress = maxf(progress, _start_far / (arrives + taste.coast)) + taste.arrive
	var score := taste.progress * progress
	score += taste.speed * _speeds / _thought + taste.end_speed * speed
	score -= taste.room * (1.0 - _coasted / taste.coast) * speed
	score -= taste.thrift * maxf(_start.stamina - _state.stamina, 0.0)
	if end == Vector3.INF:
		score -= ABYSS + LOST * _state.position.distance_to(_paths.spots[_paths.nearest(_state.position)])
	elif _is_too_fast and not _is_on_its_way():
		score -= ABYSS * 0.5
	elif _dares:
		score -= ABYSS * 0.25
	if taste.dodge > 0.0:
		score += taste.dodge * _hard_to_hit()
	if _state.mode == MoveState.Mode.RAIL:
		score += RIDES
	if _aims_at < INF:
		score -= taste.view * _unseen / taste.ahead
		if taste.sight > 0.0:
			score += taste.sight * float(_is_open_to_them(_state.position) != hides)
	if score > _best_score:
		_best_score = score
		_best_hung = _hung
		_best = _idea
	_idea = null


## On foot it does not go straight on over an edge, but jumps there or turns, and a leap ends
## where it should.
func _is_on_its_way() -> bool:
	return _idea.is_safe and (_ghost.has_leap_ahead()
			or _state.on_ground() and _state.flat_speed() < _tuning.run_speed * ON_FOOT)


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


func _is_open_to_them(at: Vector3) -> bool:
	_ray.from = at + Vector3.UP * Fighter.EYES
	_ray.to = _them + _their_velocity * (_begins + _thought) + Vector3.UP * Fighter.EYES
	return _space.intersect_ray(_ray).is_empty()


## How much of the way from here on is free, from 0 to 1.
func _room(at: Vector3, way: Vector3) -> float:
	var length := way.length()
	if length < 0.1:
		return 0.0
	_ray.from = at + Vector3.UP * PlayerMover.CHEST_HEIGHT
	_ray.to = _ray.from + way * (1.0 + PlayerMover.RADIUS / length)
	var hit := _space.intersect_ray(_ray)
	return maxf(_ray.from.distance_to(hit.position) - PlayerMover.RADIUS, 0.0) / length if hit else 1.0


## Goes straight on from there, up to the next wall. Returns the farthest place where a floor
## catches it. On a rail that is always the case.
func _coast(s: MoveState) -> Vector3:
	if s.mode == MoveState.Mode.RAIL:
		_coasted = taste.coast
		_is_too_fast = false
		return _mover.ridden(s, taste.coast)
	var speed := Vector3(s.velocity.x, 0.0, s.velocity.z) * s.lasting(1.0)
	var free := _room(s.position, speed * taste.coast) * taste.coast
	var end := floor_under(_mover.beyond_gates(s.position, s.position + speed * free))
	_coasted = free
	_is_too_fast = false
	if end < Vector3.INF and not _is_near_death(s.position):
		return end
	# Here it matters how deep it is by then.
	end = Vector3.INF
	_coasted = 0.0
	var step := free / LOOKS_DOWN
	var stands := s.on_ground()
	var rise := s.velocity.y
	var height := 0.0
	for i in LOOKS_DOWN + 1:
		var at := _mover.beyond_gates(s.position, s.position + speed * step * i)
		var before := at + Vector3.UP * height
		if i > 0:
			height += (rise - _tuning.gravity * step * 0.5) * step
			rise -= _tuning.gravity * step
		var there := floor_under(before, PlayerMover.CHEST_HEIGHT if stands else PlayerMover.LIP_HEIGHT)
		stands = there < Vector3.INF and there.y >= at.y + height
		if stands:
			height = there.y - at.y
			rise = 0.0
		if there < Vector3.INF:
			end = there
			_coasted = step * i
	_is_too_fast = _coasted < minf(free, STOPPING)
	return end


## Whether it falls unless it does something about it.
func _slips(s: MoveState) -> bool:
	return _coast(s) == Vector3.INF or _is_too_fast


## INF if there is none, or none that anybody survives.
func floor_under(at: Vector3, from_above := PlayerMover.LIP_HEIGHT) -> Vector3:
	_ray.from = at + Vector3.UP * from_above
	_ray.to = at + Vector3.DOWN * DROP
	var hit := _space.intersect_ray(_ray)
	if hit.is_empty():
		return Vector3.INF
	for place in _deadly:
		# Nobody stays on the side of a cliff.
		if place.holds(hit.position) or (hit.normal.y < PlayerMover.WALKABLE and place.lies_below(hit.position)):
			return Vector3.INF
	return hit.position


## Whether somebody who is thrown that far away from a place comes down on nothing but death.
## A wall behind them stops them.
func falls_off(them: Vector3, away_from: Vector3, metres: float) -> bool:
	var way := them - away_from
	way.y = 0.0
	var there := them + way.normalized() * metres
	_ray.from = them + Vector3.UP
	_ray.to = there + Vector3.UP
	return _space.intersect_ray(_ray).is_empty() and floor_under(there) == Vector3.INF


func _is_dead() -> bool:
	return _deadly.any(func(place: DeadlyPlace) -> bool: return place.holds(_state.position))


func _is_near_death(at: Vector3) -> bool:
	return _deadly.any(func(place: DeadlyPlace) -> bool: return place.is_near(at, NEAR))


func _far(at: Vector3) -> float:
	var spot := _paths.nearest(at)
	return minf(_paths.length(spot, goal), 1000.0) + at.distance_to(_paths.spots[spot])


## The same from where the idea takes it. If that is on a rail to the next spot, it counts what
## is left of the ride.
func _far_from(end: Vector3) -> float:
	var left := _ghost.ride_left(_state) if _idea.is_safe else INF
	if left == INF:
		return _far(end)
	left = maxf(left - _state.velocity.length() * taste.coast, 0.0)
	return left * ArenaPaths.RAIL_SHARE + minf(_paths.length(_ghost.next_spot(), goal), 1000.0)


## How often somebody would miss who shoots at where it seems to be going, straight
## on or in a curve. From 0 to 1.
func _hard_to_hit() -> float:
	var missed := 0.0
	var before := _been.size()
	for kind in late.size():
		var steps := roundi(late[kind] / TRAIL)
		var time := steps * TRAIL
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
			var straight := _seen[i] - at - speed * time
			var curved := _seen[i] - at - speed.rotated(Vector3.UP, turning * time * 0.5) * time
			off += minf(minf(_flat_length(straight), _flat_length(curved)) / miss[kind], 1.0)
		missed += off / maxi(_seen.size(), 1)
	return missed / late.size()


## Radians a second between two steps of the trail.
func _turning(before: Vector3, after: Vector3) -> float:
	return Vector2(after.x, after.z).angle_to(Vector2(before.x, before.z)) / TRAIL


func _flat_length(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


# --- Ideas ----------------------------------------------------------------


## Null once it has thought enough.
func _next_trick() -> Trick:
	if _begun == 0:
		return _safe()
	if _begun >= _enough:
		var tried := _begun - _enough
		return _way_back(tried) if tried < WAYS_BACK and _best_score < RISKY else null
	if _begun == 1 and not _trick.is_safe:
		return _continued()
	return _any_trick()


func _safe() -> Trick:
	var trick := Trick.new()
	trick.is_safe = true
	return trick


## For when everything else makes it fall. First it turns around. If that does not help, it
## heads for the nearest floor, up any wall on the way, and then the same with a dash.
func _way_back(number: int) -> Trick:
	var trick := Trick.new()
	trick.turned = _start.turned
	trick.hops = false
	if number == 0:
		trick.bearing = atan2(_start.velocity.x, _start.velocity.z)
		return trick
	var to := _paths.spots[_paths.nearest(_start.position)] - _start.position
	trick.bearing = atan2(-to.x, -to.z)
	trick.climbs = true
	trick.dash_at = [INF, 0.0, 0.12][number - 1]
	return trick


## The same trick, from the next decision on.
func _continued() -> Trick:
	var trick := _copy(_trick)
	trick.dash_at = _trick.dash_at - taste.every if _trick.dash_at > taste.every else INF
	trick.until = _trick.until - taste.every
	if trick.until <= 0.0:
		trick.until = taste.ahead
		trick.turn = trick.turn_after
		trick.keys = trick.keys_after
	return trick


func _copy(other: Trick) -> Trick:
	var trick := Trick.new()
	trick.turn = other.turn
	trick.until = other.until
	trick.turn_after = other.turn_after
	trick.hops = other.hops
	trick.slides = other.slides
	trick.dash_at = other.dash_at
	trick.dash_turn = other.dash_turn
	trick.dives = other.dives
	trick.bearing = other.bearing
	trick.turned = other.turned
	trick.climbs = other.climbs
	trick.kick_turn = other.kick_turn
	trick.keys = other.keys
	trick.keys_after = other.keys_after
	return trick


func _any_trick() -> Trick:
	var trick := Trick.new()
	trick.turned = _start.turned
	trick.until = randf_range(0.05, taste.ahead)
	if _aims_at < INF:
		_choose_keys(trick)
	if _aims_at > 0.0:
		_choose_turns(trick)
	if trick.bearing == INF and randf() < taste.dashes + taste.dives:
		trick.dash_at = randf_range(0.0, taste.ahead * 0.5)
		trick.dash_turn = randfn(0.0, 60.0)
		trick.dives = randf() * (taste.dashes + taste.dives) < taste.dives
	trick.hops = randf() < taste.hops
	trick.slides = randf() < taste.slides
	if randf() < taste.kicks:
		trick.kick_turn = randf_range(20.0, 150.0)
	return trick


func _choose_turns(trick: Trick) -> void:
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
		trick.until = maxf(trick.until, 0.15)
		trick.turn = clampf(towards / trick.until, -FASTEST_TURN, FASTEST_TURN)
		trick.turn_after = randf_range(-1.0, 1.0) * taste.swing
	if randf() < taste.darts:
		var there := atan2(-_way.x, -_way.z) if _way.length() > 0.5 else randf_range(-PI, PI)
		trick.bearing = there + deg_to_rad(randfn(0.0, taste.stray))


func _choose_keys(trick: Trick) -> void:
	var facing := _towards_them(_start.position)
	var first := randf_range(-PI, PI)
	if randf() < taste.follows and _way.length() > 0.5:
		first = atan2(-_way.x, -_way.z) + deg_to_rad(randfn(0.0, taste.stray))
	var then := randf_range(-PI, PI)
	if randf() < taste.reverses:
		then = first + PI + deg_to_rad(randfn(0.0, taste.stray))
	trick.keys = _keys_at(angle_difference(facing, first))
	trick.keys_after = _keys_at(angle_difference(facing, then))


# --- Keys and mouse -------------------------------------------------------


## The keys that take you about that way while you look this way.
static func keys_for(way: Vector3, facing: float) -> Vector2:
	if way.length() < 0.5:
		return Vector2.ZERO
	return _keys_at(angle_difference(facing, atan2(-way.x, -way.z)))


## The keys for this angle to the left of where you look.
static func _keys_at(angle: float) -> Vector2:
	var turned := roundi(angle / (PI * 0.25)) * PI * 0.25
	return Vector2(roundf(-sin(turned)), roundf(cos(turned)))


## Fills in the keys for one tick of a trick while it has to look that way.
func _press(trick: Trick, pilot: Pilot, time: float, s: MoveState, facing: float, cmd: MoveCommand, dt: float) -> void:
	cmd.pitch = 0.0
	cmd.dash_pressed = false
	cmd.dive_pressed = false
	cmd.yaw = facing
	if trick.is_safe:
		_go_safely(pilot, s, cmd, dt)
		cmd.move = keys_for(cmd.wish(), facing)
		cmd.yaw = facing
		return
	cmd.move = trick.keys if time < trick.until - dt * 0.5 else trick.keys_after
	if trick.bearing < INF:
		cmd.move = _keys_at(angle_difference(facing, _turned(trick.bearing, trick, s)))
	cmd.jump_pressed = (trick.kick_turn >= 0.0 or trick.climbs) and _can_kick(s)
	_hold(trick, s, cmd)
	_dash(trick, time, s, cmd, dt)


## The same way after a gate has turned it.
func _turned(bearing: float, trick: Trick, s: MoveState) -> float:
	return bearing + angle_difference(trick.turned, s.turned)


## The keys only have to point there for the moment in which it dashes.
func _dash(trick: Trick, time: float, s: MoveState, cmd: MoveCommand, dt: float) -> void:
	if time < trick.dash_at - dt * 0.5 or time >= trick.dash_at + dt * 0.5:
		return
	if trick.dives:
		cmd.dive_pressed = not s.on_ground()
		return
	if trick.dash_bearing == INF:
		var heading := atan2(-s.velocity.x, -s.velocity.z) if s.flat_speed() > 0.5 else cmd.yaw
		if trick.bearing < INF:
			heading = _turned(trick.bearing, trick, s)
		cmd.move = _keys_at(angle_difference(cmd.yaw, heading + deg_to_rad(trick.dash_turn)))
		var way := cmd.wish()
		trick.dash_bearing = atan2(-way.x, -way.z) - angle_difference(trick.turned, s.turned)
	cmd.move = _keys_at(angle_difference(cmd.yaw, _turned(trick.dash_bearing, trick, s)))
	cmd.dash_pressed = true


func _go_safely(pilot: Pilot, s: MoveState, cmd: MoveCommand, dt: float) -> void:
	cmd.move = Vector2.ZERO
	cmd.jump = false
	cmd.jump_pressed = false
	cmd.slide = false
	pilot.is_impatient = _careful > 0.0
	pilot.follow(s, cmd, dt)
	if pilot.has_arrived() and s.flat_speed() > STRAFING:
		# It does not know yet what comes next, so it slows down.
		cmd.move = keys_for(-s.velocity, cmd.yaw)


func _hold(trick: Trick, s: MoveState, cmd: MoveCommand) -> void:
	cmd.jump = trick.hops
	# A press right when it lands also counts at a ledge.
	cmd.jump_pressed = cmd.jump_pressed or (trick.hops and s.on_ground())
	cmd.slide_pressed = trick.slides and not cmd.slide
	cmd.slide = trick.slides
	cmd.latch = false


func _can_kick(s: MoveState) -> bool:
	return s.mode == MoveState.Mode.AIR and s.wall_time <= KICK_WAIT and s.kicks_left > 0


## Fills in the keys and the mouse for one tick of a trick. Returns where it looks then.
func _drive(trick: Trick, pilot: Pilot, time: float, s: MoveState, from_look: float, most: float,
		cmd: MoveCommand, dt: float) -> float:
	cmd.pitch = 0.0
	cmd.jump_pressed = false
	cmd.dash_pressed = false
	cmd.dive_pressed = false
	if trick.is_safe:
		cmd.yaw = from_look
		_go_safely(pilot, s, cmd, dt)
		_turn_to(cmd, from_look, most)
		return cmd.yaw

	if trick.bearing < INF:
		cmd.yaw = _turned(trick.bearing, trick, s)
		cmd.move = Vector2(0.0, 1.0)
		_turn_to(cmd, from_look, most)
		cmd.jump_pressed = trick.climbs and _can_kick(s)
		_hold(trick, s, cmd)
		_dash(trick, time, s, cmd, dt)
		return cmd.yaw

	var speed := s.flat_speed()
	var heading := atan2(-s.velocity.x, -s.velocity.z) if speed > 0.5 else from_look
	var turn := trick.turn if time < trick.until - dt * 0.5 else trick.turn_after
	var wanted := heading
	cmd.move = Vector2(0.0, 1.0)
	if trick.kick_turn >= 0.0 and _can_kick(s):
		# Along the wall the way it goes, and then away from it.
		var normal := s.wall_normal
		var along := normal.cross(Vector3.UP)
		if along.dot(s.velocity) < 0.0:
			along = -along
		var away := deg_to_rad(trick.kick_turn)
		var way := along * cos(away) + normal * sin(away)
		wanted = atan2(-way.x, -way.z)
		cmd.jump_pressed = absf(angle_difference(from_look, wanted)) < KICK_AIM or s.wall_time > KICK_WAIT - dt
	elif speed > STRAFING and absf(turn) > NEARLY_STRAIGHT and not (s.on_ground() and not trick.hops):
		# A or D push to the side while the mouse turns along. The closer it looks to
		# where it is going, the harder they push.
		var side := signf(turn)
		var limit := _tuning.strafe_gain * _tuning.headroom(speed, s.haste)
		var push := deg_to_rad(absf(turn)) * speed * dt
		wanted = heading - side * asin(clampf((limit - push) / speed, 0.0, 1.0))
		cmd.move = Vector2(-side, 0.0)
	else:
		wanted = heading + deg_to_rad(turn) * 0.1
	cmd.yaw = from_look + clampf(angle_difference(from_look, wanted), -most, most)
	_hold(trick, s, cmd)
	_dash(trick, time, s, cmd, dt)
	return cmd.yaw


## Turns the look as far as the mouse gets it. Until it looks where it wants to, other
## keys take it the same way.
func _turn_to(cmd: MoveCommand, from_look: float, most: float) -> void:
	var way := cmd.wish()
	var wanted := cmd.yaw
	cmd.yaw = from_look + clampf(angle_difference(from_look, wanted), -most, most)
	if absf(angle_difference(cmd.yaw, wanted)) > 0.01:
		cmd.move = keys_for(way, cmd.yaw)
