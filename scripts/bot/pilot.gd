class_name Pilot
extends RefCounted
## Turns "go there" into the keys a player would press. The opponent moves like
## this, and so does the tool that finds out which jumps work, so the two agree.

const Way := ArenaPaths.Way
const ON_FOOT := [Way.WALK, Way.GATE]

## Close enough to a spot to go on to the next one.
const ARRIVED := 0.6
## Before a jump or a drop it gets rid of any speed to the side above this.
const LINED_UP := 1.5
## In the air it starts to brake this close to where it wants to land.
const BRAKING := 0.9
## Metres in front of the feet where it looks for a drop, and for a wall.
const DROP_AHEAD := 0.35
const WALL_AHEAD := 1.05
## On foot, somebody slower than this is held up by what is right in front of them.
const HELD_UP := 1.0
## Metres above the floor: whatever reaches up to the knee is too high for a step, and at the
## shin any rim is in the way.
const KNEE := 0.5
const SHIN := 0.2
## So many metres from a gate, the closest spot is on the same side.
const OFF_GATE := 1.0
## Corners are cut as long as the spots in between are this close to the way.
const CUT := 0.45
const FARTHEST_CUT := 12
## It only hops where it has this many metres straight ahead.
const HOP_ROOM := 9.0
## After this long without getting to the next spot, something is in the way.
const PATIENCE := 1.5
const FLIGHT_PATIENCE := 3.0
const RIDE_PATIENCE := 9.0

## It has to come down again at most this far below where it dashes on foot, and this
## far below in the air.
const DEEPEST_DASH := 1.0
const DEEPEST_AIR_DASH := 3.0
## After a blink it goes on for at least so many seconds with the speed that it had.
const GOES_ON := 0.35
## A dash still carries it this many metres on, unless a wall is in the way.
const RUN_OUT := 3.0
## Metres between two places where it looks for the floor. A gap may not be wider.
const LOOK_EVERY := 0.8
## A jump that misses its goal by more than this needs help, and a dash gets no
## further than that.
const SHORT := 0.5
const RESCUE := 6.0

## Whoever falls off a rail this close to where they wanted to land has arrived.
const RIDE_ARRIVED := 3.0
## It thinks about letting go from so many metres before the end of its ride on, and does it
## so many metres after that at the latest. A loop has no other way to tell what is past.
const LET_GO_BEFORE := 8.0
const LET_GO_AFTER := 3.0
const PAST := 10.0
## In its head it follows a jump or a fall in steps of so many seconds, for so long.
const FALL_STEP := 0.08
const FALL_STEPS := 16

## Every way was tried out with these.
static var _usual := MoveTuning.new()

var may_hop := true
## How far it can go straight on, on foot. Zero while there is a jump ahead.
var heading := Vector3.ZERO
## It has got nowhere for a while.
var is_impatient := false

var _paths: ArenaPaths
var _space: PhysicsDirectSpaceState3D
var _rails: Array[ArenaRail]
var _gates: Array[ArenaGate]
var _deadly: Array[DeadlyPlace]
## The spots still ahead. The first one is where the current link started.
var _route: Array[int] = []
var _waited := 0.0
## It has been on the rail that leads to the next spot.
var _has_ridden := false


func _init(space: RID, paths: ArenaPaths = null) -> void:
	_space = PhysicsServer3D.space_get_direct_state(space)
	_rails = ArenaRail.in_space(space)
	_gates = ArenaGate.in_space(space)
	_deadly = DeadlyPlace.in_space(space)
	_paths = paths


# --- Going somewhere ------------------------------------------------------


## Returns false if there is no way.
func go_to(at: Vector3, spot: int) -> bool:
	take(_paths.find(_closest_spot(at), spot))
	if _route.size() == 1:
		# No spot is closer than the goal itself, but that may still be some steps away.
		_route.append(spot)
	elif _is_almost_through(at):
		_route.remove_at(0)
	return not _route.is_empty()


## Whoever has just come out of a gate may be closer to a spot on its other side, but that one
## is far away.
func _closest_spot(at: Vector3) -> int:
	var spot := _paths.nearest(at)
	var gate := _gate_between(at, _paths.spots[spot])
	if gate:
		spot = _paths.nearest(at + gate.global_basis.z * signf(gate.to_local(at).z) * OFF_GATE)
	return spot


## The way through a gate begins a little in front of it. Nobody turns back for that who only
## has to go straight on.
func _is_almost_through(at: Vector3) -> bool:
	return (_route.size() > 2 and _paths.way(_route[1], _route[2]) == Way.GATE
			and _gate_between(at, _paths.aim(_route[1], _route[2])) != null)


func _gate_between(from: Vector3, to: Vector3) -> ArenaGate:
	for gate in _gates:
		if gate.is_crossed(from, to):
			return gate
	return null


## Follows these spots, one after the other.
func take(route: Array) -> void:
	_route.assign(route)
	_waited = 0.0
	_has_ridden = false


func stop() -> void:
	_route.clear()


## Goes on where another one is.
func become(other: Pilot) -> void:
	_route.assign(other._route)
	_waited = other._waited
	_has_ridden = other._has_ridden
	may_hop = other.may_hop


## Where the way leads from here, as far as it goes straight on. Zero in front of a
## jump, a drop or a pad, and at the end.
func straight_ahead(at: Vector3) -> Vector3:
	if has_arrived() or has_leap_ahead():
		return Vector3.ZERO
	if _is_before_gate(at):
		return _paths.aim(_route[0], _route[1]) - at
	return _paths.spots[_route[_farthest_straight(at)]] - at


## The next spot is one to jump, drop, fly or ride to.
func has_leap_ahead() -> bool:
	return not has_arrived() and _next_way() not in ON_FOOT


## The same goal, after something moved it off the way.
func find_again(at: Vector3) -> void:
	if not has_arrived():
		go_to(at, _route[-1])


func has_arrived() -> bool:
	return _route.size() < 2


func is_stuck() -> bool:
	if has_arrived():
		return false
	if _next_way() == Way.RAIL:
		return _waited > RIDE_PATIENCE
	return _waited > (FLIGHT_PATIENCE if has_leap_ahead() else PATIENCE)


## Fills in one tick of the way. Leaves the command alone once it has arrived.
func follow(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	heading = Vector3.ZERO
	_waited += dt
	while not has_arrived() and _is_at_next(s):
		_route.remove_at(0)
		_waited = 0.0
		_has_ridden = false
	if has_arrived():
		return
	var way := _next_way()
	if way == Way.RAIL:
		_take_rail(s, cmd, _paths.aim(_route[0], _route[1]))
		return
	if s.mode == MoveState.Mode.RAIL:
		_get_off(s, cmd)
		return
	if way == Way.GATE:
		steer(s, cmd, _paths.aim(_route[0], _route[1]) if _is_before_gate(s.position) else _paths.spots[_route[1]], Way.WALK)
		return
	if way == Way.LAUNCH and s.on_ground():
		steer(s, cmd, _paths.aim(_route[0], _route[1]), Way.WALK)
		return
	# Jumps start from their own spot, and pads only work where they are.
	if way != Way.WALK and s.on_ground() and not _passed(s, _paths.spots[_route[0]]) and _waited < 0.5:
		steer(s, cmd, _paths.spots[_route[0]], Way.WALK)
		return
	var ahead := _farthest_straight(s.position) if way == Way.WALK else 1
	steer(s, cmd, _paths.spots[_route[ahead]], way)
	if way == Way.WALK:
		heading = _paths.spots[_route[ahead]] - s.position
		cmd.jump = may_hop and heading.length() > HOP_ROOM and s.flat_speed() > 7.0
		# Nothing stands in the way itself. So it is somewhere beside it and has to get up there.
		cmd.jump_pressed = s.on_ground() and _is_held_up(s, _flat(heading).normalized())


## Its number. Only while there is one.
func next_spot() -> int:
	return _route[1]


func _next_way() -> Way:
	return _paths.way(_route[0], _route[1])


## The way leads through a gate, and it is not out on the other side yet.
func _is_before_gate(at: Vector3) -> bool:
	return (_next_way() == Way.GATE
			and at.distance_squared_to(_paths.spots[_route[0]]) < at.distance_squared_to(_paths.spots[_route[1]]))


## The number of the farthest spot it can walk to in a straight line.
func _farthest_straight(at: Vector3) -> int:
	var best := 1
	for i in range(2, mini(_route.size(), FARTHEST_CUT)):
		if _paths.way(_route[i - 1], _route[i]) != Way.WALK:
			break
		var goal := _paths.spots[_route[i]]
		for between in range(1, i):
			var spot := _paths.spots[_route[between]]
			var line := Geometry3D.get_closest_point_to_segment(spot, at, goal)
			if Vector2(line.x - spot.x, line.z - spot.z).length() > CUT:
				return best
		best = i
	return best


## Hops may pass over a spot. A jump or a flight has to land on it first.
func _is_at_next(s: MoveState) -> bool:
	if _next_way() == Way.RAIL:
		var off := _paths.spots[_route[1]] - s.position
		return _has_ridden and s.on_ground() and _flat(off).length() < RIDE_ARRIVED and absf(off.y) < 0.8
	return ((s.on_ground() or not has_leap_ahead())
			and _passed(s, _paths.spots[_route[1]]))


func _passed(s: MoveState, spot: Vector3) -> bool:
	var to := spot - s.position
	return Vector2(to.x, to.z).length() < ARRIVED and absf(to.y) < (0.8 if s.on_ground() else 1.6)


# --- One link -------------------------------------------------------------


## Fills in one tick of the way straight to a spot.
func steer(s: MoveState, cmd: MoveCommand, goal: Vector3, way: Way) -> void:
	var to := goal - s.position
	to.y = 0.0
	var far := to.length()
	var dir := to / far if far > 0.01 else Vector3.ZERO
	_let_go_of_keys(cmd)
	if dir != Vector3.ZERO:
		cmd.yaw = atan2(-dir.x, -dir.z)
	cmd.move = Vector2(0.0, 1.0)

	if s.on_ground():
		var right := dir.cross(Vector3.UP)
		var aside := s.velocity.dot(right)
		if way != Way.WALK and absf(aside) > LINED_UP:
			cmd.move = Vector2(-signf(aside), 0.0)
			return
		cmd.jump_pressed = way == Way.JUMP and _has_to_jump(s, dir)
	elif way != Way.WALK and far < BRAKING:
		var closing := s.velocity.dot(dir)
		cmd.move.y = -1.0 if closing > far * 4.0 else 0.3


func arrived(s: MoveState, goal: Vector3) -> bool:
	return s.on_ground() and _passed(s, goal)


# --- Rails ----------------------------------------------------------------


## Jumps onto a rail, rides along it and lets go where it falls onto the next spot.
func _take_rail(s: MoveState, cmd: MoveCommand, ride: Vector3) -> void:
	if s.mode == MoveState.Mode.RAIL and s.rail == int(ride.x):
		_has_ridden = true
		_ride(s, cmd, ride)
	elif s.mode == MoveState.Mode.RAIL:
		_get_off(s, cmd)
	elif _has_ridden:
		if s.on_ground():
			# Something threw it off on the way.
			_waited = INF
		steer(s, cmd, _paths.spots[_route[1]], Way.RAIL)
	else:
		var rail := _rails[int(ride.x)]
		steer(s, cmd, rail.place(ride.y), Way.WALK)
		cmd.jump_pressed = s.on_ground() and _jumps_onto(s, rail)


func _ride(s: MoveState, cmd: MoveCommand, ride: Vector3) -> void:
	_let_go_of_keys(cmd)
	var way := _rails[s.rail].way(s.rail_at) * signf(ride.z - ride.y)
	cmd.yaw = atan2(-way.x, -way.z)
	if s.velocity.dot(way) < 0.0:
		# It came from the wrong side, so it turns around.
		cmd.move = Vector2(0.0, 1.0)
	elif _has_to_let_go(s, ride_left(s)):
		_press_slide(cmd)


## Metres of the ride that are still ahead. INF if it is not on the way to the next spot by
## rail.
func ride_left(s: MoveState) -> float:
	if has_arrived() or _next_way() != Way.RAIL or s.mode != MoveState.Mode.RAIL:
		return INF
	var ride := _paths.aim(_route[0], _route[1])
	if s.rail != int(ride.x):
		return INF
	var left := (ride.z - s.rail_at) * signf(ride.z - ride.y)
	return fposmod(left + PAST, _rails[s.rail].length) - PAST if _rails[s.rail].is_loop else left


## The faster it is, the earlier it has to.
func _has_to_let_go(s: MoveState, left: float) -> bool:
	if left > LET_GO_BEFORE:
		return false
	var to := _paths.spots[_route[1]] - s.position
	var speed := _flat(s.velocity)
	var root := s.velocity.y * s.velocity.y - 2.0 * _usual.gravity * to.y
	var time := (s.velocity.y + sqrt(maxf(root, 0.0))) / _usual.gravity
	return left < -LET_GO_AFTER or _flat(to).dot(speed.normalized()) <= speed.length() * time


## It is on a rail that it never wanted to ride. It lets go once there is a floor to fall
## onto.
func _get_off(s: MoveState, cmd: MoveCommand) -> void:
	_let_go_of_keys(cmd)
	var landing := _follow_fall(s.position, s.velocity, func(_at: Vector3) -> bool: return false)
	if landing < Vector3.INF and not _deadly.any(func(place: DeadlyPlace) -> bool: return place.holds(landing)):
		_press_slide(cmd)


## Whether a jump right now ends on that rail.
func _jumps_onto(s: MoveState, rail: ArenaRail) -> bool:
	var velocity := _flat(s.velocity) + Vector3.UP * sqrt(2.0 * _usual.gravity * _usual.jump_height)
	var caught := [false]
	_follow_fall(s.position, velocity, func(at: Vector3) -> bool:
		caught[0] = PlayerMover.caught_at(rail, at) < INF
		return caught[0])
	return caught[0]


## Where somebody lands who flies off like that. INF if they do not, or if they get somewhere
## that will do before that.
func _follow_fall(from: Vector3, velocity: Vector3, will_do: Callable) -> Vector3:
	var at := from + Vector3.UP * PlayerMover.LIP_HEIGHT
	for i in FALL_STEPS:
		var next := at + velocity * FALL_STEP + Vector3.DOWN * _usual.gravity * FALL_STEP * FALL_STEP * 0.5
		velocity.y -= _usual.gravity * FALL_STEP
		var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(at, next, PlayerMover.WORLD_LAYER))
		if hit:
			return hit.position if hit.normal.y >= PlayerMover.WALKABLE else Vector3.INF
		at = next
		if will_do.call(at + Vector3.DOWN * PlayerMover.LIP_HEIGHT):
			return Vector3.INF
	return Vector3.INF


func _let_go_of_keys(cmd: MoveCommand) -> void:
	cmd.move = Vector2.ZERO
	cmd.jump = false
	cmd.jump_pressed = false
	cmd.slide = false
	cmd.slide_pressed = false
	cmd.latch = false
	cmd.dash_pressed = false
	cmd.dive_pressed = false


func _press_slide(cmd: MoveCommand) -> void:
	cmd.slide = true
	cmd.slide_pressed = true


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


# --- Dashes ---------------------------------------------------------------


## Whether a dash that way meets no wall, and floor on all of it.
func has_room(s: MoveState, way: Vector3, metres: float) -> bool:
	var chest := s.position + Vector3.UP * PlayerMover.CHEST_HEIGHT
	if _blocked(chest, chest + way * (metres + PlayerMover.RADIUS)):
		return false
	var is_stopped := _blocked(chest, chest + way * (metres + RUN_OUT))
	var end := chest + way * (metres if is_stopped else metres + RUN_OUT)
	var deepest := DEEPEST_DASH if s.on_ground() else DEEPEST_AIR_DASH
	return _has_floor(chest, end, PlayerMover.CHEST_HEIGHT + deepest)


## Whether a blink that way meets no wall, and leaves it over a floor. Its speed goes on that
## way, and if it rises it takes longer to come down.
func has_room_to_blink(s: MoveState, way: Vector3, metres: float) -> bool:
	var chest := s.position + Vector3.UP * PlayerMover.CHEST_HEIGHT
	var end := chest + way * metres
	var seconds := GOES_ON + maxf(s.velocity.y, 0.0) * 2.0 / _usual.gravity
	var later := end + Vector3(way.x, 0.0, way.z).normalized() * maxf(s.flat_speed(), _usual.run_speed) * seconds
	var deepest := PlayerMover.CHEST_HEIGHT + DEEPEST_AIR_DASH + maxf(way.y, 0.0) * metres
	return (not _blocked(chest, end + way * PlayerMover.RADIUS) and _blocked(end, end + Vector3.DOWN * deepest)
			and (_blocked(end, later) or _has_floor(end, later, deepest)))


## Whether it can walk straight from one place to another nearby.
func is_open(from: Vector3, to: Vector3) -> bool:
	for height: float in [0.5, PlayerMover.CHEST_HEIGHT, PlayerMover.STAND_HEIGHT - 0.1]:
		if _blocked(from + Vector3.UP * height, to + Vector3.UP * height):
			return false
	return _has_floor(from + Vector3.UP * 0.5, to + Vector3.UP * 0.5, 1.0)


## In the middle of a jump that falls short: the way a dash has to go. Zero if it gets
## there anyway, or if nothing can help.
func way_to_save(s: MoveState, gravity: float) -> Vector3:
	if s.on_ground() or s.velocity.y > 0.0 or not has_leap_ahead():
		return Vector3.ZERO
	var to := _paths.spots[_route[1]] - s.position
	var far := Vector2(to.x, to.z).length()
	# A dash keeps its height, so it gets up to nothing higher than a ledge that catches it.
	if far > RESCUE or to.y > PlayerMover.LIP_HEIGHT * 0.5:
		return Vector3.ZERO
	# When its feet pass the height of the goal.
	var root := s.velocity.y * s.velocity.y - 2.0 * gravity * to.y
	var time := maxf((s.velocity.y + sqrt(maxf(root, 0.0))) / gravity, 0.0)
	var closing := s.velocity.dot(Vector3(to.x, 0.0, to.z).normalized())
	if closing * time > far - SHORT:
		return Vector3.ZERO
	return Vector3(to.x, 0.0, to.z) / far


## At the edge of a drop, or in front of something to jump onto.
func _has_to_jump(s: MoveState, dir: Vector3) -> bool:
	var ahead := s.position + Vector3.UP * 0.5 + dir * DROP_AHEAD
	return _meets_wall(s, dir, KNEE) or not _blocked(ahead, ahead + Vector3.DOWN)


## A steep rim may also send it along to the side.
func _is_held_up(s: MoveState, dir: Vector3) -> bool:
	return s.flat_speed() < HELD_UP and _meets_wall(s, dir, KNEE) or is_impatient and _meets_wall(s, dir, SHIN)


func _meets_wall(s: MoveState, dir: Vector3, height: float) -> bool:
	var from := s.position + Vector3.UP * height
	return _blocked(from, from + dir * WALL_AHEAD)


## Whether there is one everywhere below a line, at most so deep.
func _has_floor(from: Vector3, to: Vector3, deepest: float) -> bool:
	var looks := ceili(from.distance_to(to) / LOOK_EVERY)
	for i in looks:
		var over := from.lerp(to, (i + 1.0) / looks)
		if not _blocked(over, over + Vector3.DOWN * deepest):
			return false
	return true


func _blocked(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, PlayerMover.WORLD_LAYER)
	return not _space.intersect_ray(ray).is_empty()
