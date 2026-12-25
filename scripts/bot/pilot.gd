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
## Corners are cut as long as the spots in between are this close to the way.
const CUT := 0.45
const FARTHEST_CUT := 12
## It only hops where it has this many metres straight ahead.
const HOP_ROOM := 9.0
## After this long without getting to the next spot, something is in the way.
const PATIENCE := 1.5
const FLIGHT_PATIENCE := 3.0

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

var may_hop := true
## How far it can go straight on, on foot. Zero while there is a jump ahead.
var heading := Vector3.ZERO

var _paths: ArenaPaths
var _space: PhysicsDirectSpaceState3D
## The spots still ahead. The first one is where the current link started.
var _route: Array[int] = []
var _waited := 0.0


func _init(space: PhysicsDirectSpaceState3D, paths: ArenaPaths = null) -> void:
	_space = space
	_paths = paths


# --- Going somewhere ------------------------------------------------------


## Returns false if there is no way.
func go_to(at: Vector3, spot: int) -> bool:
	take(_paths.find(_paths.nearest(at), spot))
	return not _route.is_empty()


## Follows these spots, one after the other.
func take(route: Array) -> void:
	_route.assign(route)
	_waited = 0.0


func stop() -> void:
	_route.clear()


## Goes on where another one is.
func become(other: Pilot) -> void:
	_route.assign(other._route)
	_waited = other._waited
	may_hop = other.may_hop


## Where the way leads from here, as far as it goes straight on. Zero in front of a
## jump, a drop or a pad, and at the end.
func straight_ahead(at: Vector3) -> Vector3:
	if has_arrived() or has_leap_ahead():
		return Vector3.ZERO
	if _is_before_gate(at):
		return _paths.aim(_route[0], _route[1]) - at
	return _paths.spots[_route[_farthest_straight(at)]] - at


## The next spot is one to jump, drop or fly to.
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
	return _waited > (FLIGHT_PATIENCE if has_leap_ahead() else PATIENCE)


## Fills in one tick of the way. Leaves the command alone once it has arrived.
func follow(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	heading = Vector3.ZERO
	_waited += dt
	while not has_arrived() and _is_at_next(s):
		_route.remove_at(0)
		_waited = 0.0
	if has_arrived():
		return
	var way := _next_way()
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
	if dir != Vector3.ZERO:
		cmd.yaw = atan2(-dir.x, -dir.z)
	cmd.move = Vector2(0.0, 1.0)
	cmd.jump = false
	cmd.jump_pressed = false
	cmd.slide = false
	cmd.slide_pressed = false
	cmd.latch = false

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


## Whether a blink that way meets no wall, and leaves it over a floor.
func has_room_to_blink(s: MoveState, way: Vector3, metres: float) -> bool:
	var chest := s.position + Vector3.UP * PlayerMover.CHEST_HEIGHT
	var end := chest + way * metres
	var later := end + Vector3(s.velocity.x, 0.0, s.velocity.z) * GOES_ON
	var deepest := PlayerMover.CHEST_HEIGHT + DEEPEST_AIR_DASH
	return (not _blocked(chest, end + way * PlayerMover.RADIUS) and _blocked(end, end + Vector3.DOWN * deepest)
			and (_blocked(end, later) or _has_floor(end, later, deepest)))


## Whether it can walk straight from one place to another nearby.
func is_open(from: Vector3, to: Vector3) -> bool:
	for height: float in [0.5, PlayerMover.CHEST_HEIGHT]:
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
	var knee := s.position + Vector3.UP * 0.5
	var ahead := knee + dir * DROP_AHEAD
	return _blocked(knee, knee + dir * WALL_AHEAD) or not _blocked(ahead, ahead + Vector3.DOWN)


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
