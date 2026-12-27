extends SceneTree
## Finds out where one can stand, walk, jump and fly in the arenas, and saves it
## for the opponent. Every link is tried out with the real movement. Run it after
## changing an arena:
##   godot --headless --path . -s tools/write_paths.gd

const Way := ArenaPaths.Way

const TICK := 1.0 / 120.0
## Metres between two spots, and in arenas wider than so many metres.
const GRID := 1.0
const WIDE_GRID := 1.5
const WIDE := 80.0
## Places on the grid to look at on each side of the middle.
const REACH := 40
const TOP := 30.0
const BOTTOM := -5.0
const LONGEST_JUMP := 8.0
const LONGEST_FLIGHT := 13.0
const LONGEST_RUN_UP := 3.5
const HIGHEST_JUMP := 1.3
const DEEPEST_DROP := 12.0
## Metres in front of a gate where a way through it begins, and behind it where it ends.
const GATE_RUN_UP := 3.2
const GATE_EXIT := 1.6
## This far behind the gate is what to head for.
const GATE_AIM := 1.2
## Nobody waits this close to the middle of a gate: a step to the side takes them through it.
const GATE_CLEAR := 0.6
## Nor this close to a deadly place, where a push is enough.
const BRINK := 0.5
## Runs onto a launch pad begin at most this far from it.
const LAUNCH_RUN_UP := 4.0
## People get onto a rail and off it in places so many metres apart. They come from this far
## away, and the rail may be that far below or above their feet.
const RAIL_EVERY := 3.0
const RAIL_RUN_UP := Vector2(1.5, 5.0)
const RAIL_BELOW := -1.2
const RAIL_ABOVE := 2.2
## How well the run-up has to point along the rail, from 0 to 1.
const RAIL_ALONG := 0.35
## So many places to come from for each place to get on, and rides from each of them.
const RUN_UPS := 2
const RIDES := 4
## A ride may take detours, but not more than so many times the straight way. The ends of two
## rides from the same place are this far apart.
const RAIL_DETOUR := 1.6
const RIDES_APART := 9.0
## Nobody rides more than this share of a loop.
const LOOP_SHARE := 0.8
## A ride has to save this much compared to going around.
const RIDE_SAVES := 6.0
## Whoever jumps over a deadly place needs strength to spare. They have to get there with
## only this share of the usual speed and height.
const CLUMSY := 0.88
## A link has to save this much compared to going around.
const SHORTCUT := 1.5
const SHORTCUT_EXTRA := 2.0

var _paths: ArenaPaths
var _mover: PlayerMover
var _clumsy: PlayerMover
var _pilot: Pilot
var _space: PhysicsDirectSpaceState3D
var _deadly: Array[DeadlyPlace] = []
var _hull := PhysicsShapeQueryParameters3D.new()
var _grid := GRID
## The pad whose links are being looked for.
var _pad := Vector3.ZERO
## The spots above each place on the grid.
var _columns := {}


func _initialize() -> void:
	await process_frame
	var files := OS.get_cmdline_user_args()
	for file in files if files else PackedStringArray(["figure_eight", "playground", "octagon", "temple_town", "yin_yang",
			"coaster_park", "launch_site", "sky_pillar"]):
		await _write("res://scenes/arena/%s.tscn" % file)
	# It has probes in the physics server, which is gone soon.
	_mover = null
	_clumsy = null
	quit()


func _write(file: String) -> void:
	var started := Time.get_ticks_msec()
	var arena: Node3D = load(file).instantiate()
	root.add_child(arena)
	await physics_frame
	await physics_frame
	_space = root.get_world_3d().direct_space_state
	_deadly = DeadlyPlace.in_space(root.get_world_3d().space)
	_mover = PlayerMover.new(root.get_world_3d().space, MoveTuning.new())
	var tired := MoveTuning.new()
	tired.run_speed *= CLUMSY
	tired.jump_height *= CLUMSY
	tired.pad_height *= CLUMSY
	_clumsy = PlayerMover.new(root.get_world_3d().space, tired)
	_pilot = Pilot.new(root.get_world_3d().space)
	var body := CylinderShape3D.new()
	body.radius = PlayerMover.RADIUS - 0.02
	body.height = PlayerMover.STAND_HEIGHT - 0.1
	_hull.shape = body
	_hull.collision_mask = PlayerMover.WORLD_LAYER | PlayerMover.BOUNDS_LAYER

	_paths = ArenaPaths.new()
	_columns.clear()
	_grid = WIDE_GRID if _is_wide(arena) else GRID
	_find_spots(arena)
	_paths.prepare()
	_link_neighbours()
	_link_pads(arena)
	_link_jumps()
	_drop_shaky_links()
	_link_gates(arena)
	_link_launch_pads(arena)
	_link_rails()
	_keep_what_connects(arena.get_node("SpawnA").global_position)
	_paths.made_for = ArenaPaths.fingerprint(arena)
	var target := file.replace(".tscn", "_paths.res")
	ResourceSaver.save(_paths, target, ResourceSaver.FLAG_COMPRESS)

	var ways := [0, 0, 0, 0, 0, 0, 0]
	for i in range(2, _paths.links.size(), 3):
		ways[_paths.links[i]] += 1
	print("%s: %d spots, links to walk %d, drop %d, jump %d, fly %d, gates %d, launch pads %d, rides %d, in %.0f s" % [
			target, _paths.spots.size(), ways[0], ways[1], ways[2], ways[3], ways[4], ways[5], ways[6],
			(Time.get_ticks_msec() - started) / 1000.0])
	arena.free()


func _is_wide(arena: Node3D) -> bool:
	return arena.find_children("*", "ArenaBlock", true, false).any(func(block: ArenaBlock) -> bool:
		return block.solid and block.role == ArenaBlock.Role.WALL and absf(block.global_position.x) > WIDE * 0.5)


# --- Spots ----------------------------------------------------------------


func _find_spots(arena: Node3D) -> void:
	for x in range(-REACH, REACH + 1):
		for z in range(-REACH, REACH + 1):
			var from := Vector3(x * _grid, TOP, z * _grid)
			while true:
				var floor_below := _ray(from, Vector3(from.x, BOTTOM, from.z))
				if floor_below.is_empty():
					break
				from = floor_below.position + Vector3.DOWN * 0.05
				if (floor_below.normal.y >= PlayerMover.WALKABLE
						and DeadlyPlace.kind_at(floor_below.position, arena) == DeadlyPlace.Kind.NONE):
					_try_spot(Vector2i(x, z), floor_below.position)


## Drops somebody onto the floor there and sees whether they come to rest.
func _try_spot(column: Vector2i, at: Vector3) -> void:
	if not _has_room(at + Vector3.UP * 0.45) or _is_in_a_gate(at) or _is_on_the_brink(at):
		return
	var s := MoveState.new()
	_mover.place(s, at + Vector3.UP * 0.45)
	var idle := MoveCommand.new()
	for i in 40:
		_mover.step(s, idle, TICK)
		if s.on_ground():
			break
	if s.on_ground() and Vector2(s.position.x - at.x, s.position.z - at.z).length() < 0.05:
		_columns.get_or_add(column, []).append(_paths.spots.size())
		_paths.spots.append(s.position)


func _is_in_a_gate(at: Vector3) -> bool:
	return ArenaGate.in_space(root.get_world_3d().space).any(func(gate: ArenaGate) -> bool:
		var off := gate.to_local(at)
		return absf(off.z) < GATE_CLEAR and absf(off.x) < gate.size.x * 0.5 and absf(off.y) < gate.size.y)


func _is_on_the_brink(at: Vector3) -> bool:
	for i in 8:
		var beside := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * BRINK
		if _is_deadly_below(at + beside + Vector3.UP * 0.5):
			return true
	return false


func _has_room(feet: Vector3) -> bool:
	_hull.transform.origin = feet + Vector3.UP * (PlayerMover.STAND_HEIGHT * 0.5)
	return _space.intersect_shape(_hull, 1).is_empty()


# --- Links ----------------------------------------------------------------


func _link_neighbours() -> void:
	for column: Vector2i in _columns:
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			for from: int in _columns[column]:
				for to: int in _columns.get(column + step, []):
					if _can_walk(from, to) and _can_walk(to, from):
						_paths.add_link(from, to, Way.WALK)


func _can_walk(from: int, to: int) -> bool:
	var rise := absf(_paths.spots[to].y - _paths.spots[from].y)
	return rise < _grid * 1.6 and not _is_dangerous(from, to) and _try_out(from, to, Way.WALK, 0.6 * _grid)


func _link_pads(arena: Node3D) -> void:
	for pad: ArenaPad in arena.find_children("*", "ArenaPad", true, false):
		if pad.kind != ArenaPad.Kind.JUMP:
			continue
		# Run-ups from all around the pad. They only lead to goals straight ahead.
		_pad = pad.global_position
		var highest := MoveTuning.new().pad_height - 0.3
		for from in _paths.spots.size():
			var run_up := _paths.spots[from].distance_to(_pad)
			if run_up > pad.size.x * 0.5 + ArenaPad.MARGIN and run_up < LONGEST_RUN_UP:
				_link_shortcuts(from, _within(from, LONGEST_FLIGHT, 1.5, highest), Way.PAD)


func _link_jumps() -> void:
	for from in _paths.spots.size():
		if _paths._map.get_point_connections(from).size() < 8:
			_link_shortcuts(from, _within(from, LONGEST_JUMP, -DEEPEST_DROP, HIGHEST_JUMP), Way.JUMP)


func _within(from: int, reach: float, lowest: float, highest: float) -> Array[int]:
	var found: Array[int] = []
	var start := _paths.spots[from]
	var middle := Vector2i(roundi(start.x / _grid), roundi(start.z / _grid))
	var cells := ceili(reach / _grid)
	for x in range(-cells, cells + 1):
		for z in range(-cells, cells + 1):
			if Vector2(x, z).length() * _grid > reach:
				continue
			for to: int in _columns.get(middle + Vector2i(x, z), []):
				var rise := _paths.spots[to].y - start.y
				if to != from and rise >= lowest and rise <= highest:
					found.append(to)
	return found


## Tries the links that would save the most, until none is worth it any more.
func _link_shortcuts(from: int, targets: Array[int], way: Way) -> void:
	var worth := {}
	for to in targets:
		var direct := _paths.spots[from].distance_to(_paths.spots[to])
		# Looking for a way around takes much longer than seeing that nobody could fly there.
		var around := _paths.length(from, to) if _could_fly(from, to, way) else 0.0
		if around > direct * SHORTCUT + SHORTCUT_EXTRA:
			worth[to] = minf(around, 500.0) / direct
	targets.assign(worth.keys())
	targets.sort_custom(func(a: int, b: int) -> bool: return worth[a] > worth[b])
	for to in targets:
		var direct := _paths.spots[from].distance_to(_paths.spots[to])
		if _paths.length(from, to) <= direct * SHORTCUT + SHORTCUT_EXTRA:
			continue
		if way == Way.JUMP and _paths.spots[to].y < _paths.spots[from].y - 0.5 and _is_sure(from, to, Way.DROP):
			_paths.add_link(from, to, Way.DROP)
		elif _is_sure(from, to, way):
			_paths.add_link(from, to, way)


func _is_sure(from: int, to: int, way: Way) -> bool:
	if not _try_out(from, to, way, 3.0):
		return false
	return not _is_dangerous(from, to) or _try_out(from, to, way, 3.0, _clumsy)


## Whoever falls short there is dead.
func _is_dangerous(from: int, to: int) -> bool:
	var start := _paths.spots[from]
	var goal := _paths.spots[to]
	for i in range(1, ceili(start.distance_to(goal) * 2.0)):
		if _is_deadly_below(start.move_toward(goal, i * 0.5) + Vector3.UP * 0.1):
			return true
	return false


func _is_deadly_below(at: Vector3) -> bool:
	return (_deadly.any(func(place: DeadlyPlace) -> bool: return place.lies_below(at))
			and _ray(at, at + Vector3.DOWN * DEEPEST_DROP).is_empty())


## Rules out most links without trying them.
func _could_fly(from: int, to: int, way: Way) -> bool:
	var start := _paths.spots[from]
	var goal := _paths.spots[to]
	if way == Way.PAD:
		var crossing := Geometry3D.get_closest_point_to_segment(_pad, start, Vector3(goal.x, start.y, goal.z))
		if crossing.distance_to(_pad) > 0.8:
			return false
	var up := 8.4 if way == Way.JUMP else 17.0
	var time := (up + sqrt(maxf(up * up - 50.0 * (goal.y - start.y), 0.0))) / 25.0
	if Vector2(goal.x - start.x, goal.z - start.z).length() > 9.0 * time - 0.8:
		return false
	# Over the top and then down, or straight there.
	var high := maxf(start.y, goal.y) + (1.2 if way == Way.JUMP else 0.6)
	var above := Vector3(goal.x, high, goal.z)
	return (_ray(Vector3(start.x, high, start.z), above).is_empty()
			and _ray(above, goal + Vector3.UP * 0.3).is_empty())


## From a standstill.
func _try_out(from: int, to: int, way: Way, limit: float, mover := _mover) -> bool:
	var goal := _paths.spots[to]
	var s := MoveState.new()
	var cmd := MoveCommand.new()
	mover.place(s, _paths.spots[from] + Vector3.UP * 0.01)
	for i in roundi(limit / TICK):
		_pilot.steer(s, cmd, goal, way)
		mover.step(s, cmd, TICK)
		if way == Way.WALK:
			if not s.on_ground() and i > 3:
				return false
			if Vector2(s.position.x - goal.x, s.position.z - goal.z).length() < 0.2:
				return absf(s.position.y - goal.y) < 0.3
		elif _pilot.arrived(s, goal):
			return true
		elif s.on_ground() and i > 60 and s.position.y < goal.y - 1.0:
			return false
	return false


# --- Gates and launch pads ------------------------------------------------


## One way through each open side of each gate. It begins in front of the middle.
func _link_gates(arena: Node3D) -> void:
	for gate: ArenaGate in arena.find_children("*", "ArenaGate", true, false):
		for side: float in [-1.0, 1.0]:
			var from := _spot_near(gate.to_global(Vector3(0.0, 0.0, side * GATE_EXIT)), func(at: Vector3) -> bool:
				var before := gate.to_local(at) * Vector3(1.0, 1.0, side)
				return absf(before.x) < gate.size.x * 0.5 and before.z > ArenaGate.CLEAR and before.z < GATE_RUN_UP)
			var to := _spot_near(gate.partner.to_global(Vector3(0.0, 0.0, -side * GATE_EXIT)), func(at: Vector3) -> bool:
				return gate.partner.to_local(at).z * side < -ArenaGate.CLEAR)
			var aim := gate.to_global(Vector3(0.0, 0.0, -side * GATE_AIM))
			if from >= 0 and to >= 0 and _gets_there(from, to, Way.GATE, aim, aim):
				_paths.add_link(from, to, Way.GATE, aim)
			# Behind a mirror stands a wall.
			elif _ray(gate.to_global(Vector3.UP), gate.to_global(Vector3(0.0, 1.0, side * GATE_EXIT))).is_empty():
				push_warning("No way through %s from side %d" % [gate.name, side])


func _link_launch_pads(arena: Node3D) -> void:
	for pad: ArenaPad in arena.find_children("*", "ArenaPad", true, false):
		if pad.kind != ArenaPad.Kind.LAUNCH:
			continue
		var at := pad.global_position
		var to := _spot_near(pad.landing(), func(_at: Vector3) -> bool: return true)
		var edge := pad.size.x * 0.5 + ArenaPad.MARGIN
		var links := 0
		for from in _paths.spots.size():
			var run_up := _paths.spots[from].distance_to(at)
			if run_up > edge and run_up < LAUNCH_RUN_UP and _gets_there(from, to, Way.LAUNCH, at, at):
				_paths.add_link(from, to, Way.LAUNCH, at)
				links += 1
		if links == 0:
			push_warning("%s leads nowhere" % pad.name)


## The spot nearest to a place, out of those that will do. -1 if there is none.
func _spot_near(place: Vector3, will_do: Callable) -> int:
	var best := -1
	var least := 9.0
	for i in _paths.spots.size():
		var off := _paths.spots[i].distance_squared_to(place)
		if off < least and will_do.call(_paths.spots[i]):
			least = off
			best = i
	return best


## Tries out one single link, from a standstill and from a run towards its beginning.
func _gets_there(from: int, to: int, way: Way, aim: Vector3, beginning: Vector3) -> bool:
	var trial := ArenaPaths.new()
	trial.spots = [_paths.spots[from], _paths.spots[to]]
	trial.prepare()
	trial.add_link(0, 1, way, aim)
	var pilot := Pilot.new(root.get_world_3d().space, trial)
	for speed: float in [0.0, 9.0, 16.0] if way == Way.RAIL else [0.0, 9.0]:
		var s := MoveState.new()
		var cmd := MoveCommand.new()
		_mover.place(s, trial.spots[0] + Vector3.UP * 0.01)
		s.velocity = ((beginning - trial.spots[0]) * Vector3(1, 0, 1)).normalized() * speed
		pilot.take([0, 1])
		for i in roundi((9.0 if way == Way.RAIL else 5.0) / TICK):
			pilot.follow(s, cmd, TICK)
			if pilot.has_arrived():
				break
			if pilot.is_stuck() or _is_dead(s):
				return false
			_mover.step(s, cmd, TICK)
		if not pilot.has_arrived():
			return false
	return true


# --- Rails ----------------------------------------------------------------


func _link_rails() -> void:
	var rails := ArenaRail.in_space(root.get_world_3d().space)
	for number in rails.size():
		var links := 0
		for way: float in [1.0, -1.0]:
			var ends := _ways_off(rails[number], number, way)
			for beginning: Array in _ways_on(rails[number], way):
				links += _link_rides(rails[number], number, way, beginning, ends)
		if links == 0:
			push_warning("Nobody rides on %s" % rails[number].name)


## Where somebody who rides that way could let go and then lands: how far along the rail
## that is, and the spot.
func _ways_off(rail: ArenaRail, number: int, way: float) -> Array[Array]:
	var found: Array[Array] = []
	var s := MoveState.new()
	var cmd := MoveCommand.new()
	var at := 0.0 if way > 0.0 else rail.length
	_mover.place(s, rail.place(at))
	s.mode = MoveState.Mode.RAIL
	s.rail = number
	s.rail_at = at
	s.velocity = rail.way(at) * way * _mover.tuning.rail_speed
	var next := RAIL_EVERY
	var gone := 0.0
	while gone < rail.length:
		_mover.step(s, cmd, TICK)
		gone += s.velocity.length() * TICK
		if s.mode != MoveState.Mode.RAIL and gone < rail.length - 1.0:
			push_warning("Something stands in the way on %s, %.0f m along" % [rail.name, s.rail_at])
			break
		if gone < next:
			continue
		next += RAIL_EVERY
		var spot := _falls_onto(s)
		if spot >= 0:
			found.append([s.rail_at if s.mode == MoveState.Mode.RAIL else (rail.length if way > 0.0 else 0.0), spot])
	return found


## The spot where somebody lands who lets go there. -1 if there is none, or a deadly one.
func _falls_onto(rider: MoveState) -> int:
	var s := MoveState.new()
	s.become(rider)
	var cmd := MoveCommand.new()
	cmd.slide = true
	cmd.slide_pressed = true
	for i in roundi(2.0 / TICK):
		_mover.step(s, cmd, TICK)
		cmd.slide = false
		cmd.slide_pressed = false
		if _is_dead(s):
			return -1
		if s.on_ground():
			var spot := _spot_near(s.position, func(at: Vector3) -> bool: return absf(at.y - s.position.y) < 0.5)
			return spot if spot >= 0 and _paths.spots[spot].distance_to(s.position) < _grid else -1
	return -1


## Where somebody could come from to ride that way: how far along the rail they get on, and
## the spot.
func _ways_on(rail: ArenaRail, way: float) -> Array[Array]:
	var found: Array[Array] = []
	for i in floori(rail.length / RAIL_EVERY):
		var at := (i + 0.5) * RAIL_EVERY
		var there := rail.place(at)
		var heading := (rail.way(at) * way * Vector3(1, 0, 1)).normalized()
		var here: Array[Array] = []
		for spot in _paths.spots.size():
			var to := there - _paths.spots[spot]
			var far := Vector2(to.x, to.z).length()
			if (to.y < RAIL_BELOW or to.y > RAIL_ABOVE or far < RAIL_RUN_UP.x or far > RAIL_RUN_UP.y
					or Vector3(to.x, 0.0, to.z).dot(heading) < far * RAIL_ALONG):
				continue
			here.append([absf(far - 3.0), at, spot])
		here.sort()
		for place in here.slice(0, RUN_UPS):
			if _ray(_paths.spots[place[2]] + Vector3.UP, there + Vector3.UP).is_empty():
				found.append([place[1], place[2]])
	return found


## The rides from there that save the most, until none is worth it any more. Returns how many
## that are.
func _link_rides(rail: ArenaRail, number: int, way: float, beginning: Array, ends: Array[Array]) -> int:
	var from: int = beginning[1]
	var worth: Array[Array] = []
	for end in ends:
		var length: float = (end[0] - beginning[0]) * way
		if rail.is_loop:
			length = fposmod(length, rail.length)
		var to: int = end[1]
		var direct := _paths.spots[from].distance_to(_paths.spots[to])
		if (length <= 0.0 or direct <= ArenaPaths.FAR or length > direct * RAIL_DETOUR
				or rail.is_loop and length > rail.length * LOOP_SHARE):
			continue
		var saved := minf(_paths.length(from, to), 500.0) - direct * ArenaPaths.RAIL_SHARE
		if saved > RIDE_SAVES:
			worth.append([-saved, to, length])
	worth.sort()
	var links := 0
	var there: Array[Vector3] = []
	for ride in worth:
		var to: int = ride[1]
		if (links == RIDES or there.any(func(at: Vector3) -> bool: return at.distance_to(_paths.spots[to]) < RIDES_APART)
				or _paths.length(from, to) - _paths.spots[from].distance_to(_paths.spots[to]) * ArenaPaths.RAIL_SHARE < RIDE_SAVES):
			continue
		var aim := Vector3(number, beginning[0], beginning[0] + ride[2] * way)
		if _gets_there(from, to, Way.RAIL, aim, rail.place(beginning[0])):
			_paths.add_link(from, to, Way.RAIL, aim)
			there.append(_paths.spots[to])
			links += 1
	return links


func _is_dead(s: MoveState) -> bool:
	return _deadly.any(func(place: DeadlyPlace) -> bool: return place.holds(s.position))


# --- Cleaning up ----------------------------------------------------------


## Drops the links that only work from a standstill. Whoever takes them comes
## running from any side.
func _drop_shaky_links() -> void:
	var kept := PackedInt32Array()
	for i in range(0, _paths.links.size(), 3):
		if _paths.links[i + 2] == Way.WALK or _works_running(_paths.links[i], _paths.links[i + 1]):
			kept.append_array(_paths.links.slice(i, i + 3))
	_paths.links = kept


func _works_running(from: int, to: int) -> bool:
	var pilot := Pilot.new(root.get_world_3d().space, _paths)
	var speed := MoveTuning.new().run_speed
	for before in _paths._map.get_point_connections(from):
		if _paths.way(before, from) != Way.WALK or _paths.way(from, before) != Way.WALK:
			continue
		var s := MoveState.new()
		var cmd := MoveCommand.new()
		_mover.place(s, _paths.spots[before] + Vector3.UP * 0.01)
		s.velocity = _paths.spots[before].direction_to(_paths.spots[from]) * speed
		pilot.take([before, from, to])
		for i in roundi(2.5 / TICK):
			pilot.follow(s, cmd, TICK)
			_mover.step(s, cmd, TICK)
			if pilot.has_arrived():
				break
		if not pilot.has_arrived():
			return false
	return true


## Drops every spot that cannot be reached from the start, or that has no way back.
func _keep_what_connects(start: Vector3) -> void:
	var there := {}
	var back := {}
	for i in range(0, _paths.links.size(), 3):
		var from := _paths.links[i]
		var to := _paths.links[i + 1]
		there.get_or_add(from, []).append(to)
		back.get_or_add(to, []).append(from)
		if _paths.links[i + 2] == Way.WALK:
			there.get_or_add(to, []).append(from)
			back.get_or_add(from, []).append(to)
	var first := _paths.nearest(start)
	var reached := _spread(first, there)
	var returning := _spread(first, back)

	var kept := ArenaPaths.new()
	var numbers := {}
	for i in _paths.spots.size():
		if reached.has(i) and returning.has(i):
			numbers[i] = kept.spots.size()
			kept.spots.append(_paths.spots[i])
	for i in range(0, _paths.links.size(), 3):
		var from := _paths.links[i]
		var to := _paths.links[i + 1]
		if numbers.has(from) and numbers.has(to):
			kept.links.append_array([numbers[from], numbers[to], _paths.links[i + 2]])
			if ArenaPaths.needs_aim(_paths.links[i + 2]):
				kept.aims.append(_paths.aim(from, to))
	_paths = kept


func _spread(first: int, next: Dictionary) -> Dictionary:
	var found := {first: true}
	var open := [first]
	while open:
		for to: int in next.get(open.pop_back(), []):
			if not found.has(to):
				found[to] = true
				open.append(to)
	return found


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, PlayerMover.WORLD_LAYER))
