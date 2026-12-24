extends SceneTree
## Finds out where one can stand, walk, jump and fly in the arenas, and saves it
## for the opponent. Every link is tried out with the real movement. Run it after
## changing an arena:
##   godot --headless --path . -s tools/write_paths.gd

const Way := ArenaPaths.Way

const TICK := 1.0 / 120.0
## Metres between two spots.
const GRID := 1.0
const TOP := 30.0
const LONGEST_JUMP := 8.0
const LONGEST_FLIGHT := 13.0
const LONGEST_RUN_UP := 3.5
const HIGHEST_JUMP := 1.3
const DEEPEST_DROP := 12.0
## A link has to save this much compared to going around.
const SHORTCUT := 1.5
const SHORTCUT_EXTRA := 2.0

var _paths: ArenaPaths
var _mover: PlayerMover
var _pilot: Pilot
var _space: PhysicsDirectSpaceState3D
var _hull := PhysicsShapeQueryParameters3D.new()
## The pad whose links are being looked for.
var _pad := Vector3.ZERO
## The spots above each place on the grid.
var _columns := {}


func _initialize() -> void:
	await process_frame
	var files := OS.get_cmdline_user_args()
	for file in files if files else PackedStringArray(["figure_eight", "playground", "octagon"]):
		await _write("res://scenes/arena/%s.tscn" % file)
	# It has probes in the physics server, which is gone soon.
	_mover = null
	quit()


func _write(file: String) -> void:
	var started := Time.get_ticks_msec()
	var arena: Node3D = load(file).instantiate()
	root.add_child(arena)
	await physics_frame
	await physics_frame
	_space = root.get_world_3d().direct_space_state
	_mover = PlayerMover.new(root.get_world_3d().space, MoveTuning.new())
	_pilot = Pilot.new(_space)
	var body := CylinderShape3D.new()
	body.radius = PlayerMover.RADIUS - 0.02
	body.height = PlayerMover.STAND_HEIGHT - 0.1
	_hull.shape = body
	_hull.collision_mask = PlayerMover.WORLD_LAYER | PlayerMover.BOUNDS_LAYER

	_paths = ArenaPaths.new()
	_columns.clear()
	_find_spots()
	_paths.prepare()
	_link_neighbours()
	_link_pads(arena)
	_link_jumps()
	_drop_shaky_links()
	_keep_what_connects(arena.get_node("SpawnA").global_position)
	_paths.made_for = ArenaPaths.fingerprint(arena)
	var target := file.replace(".tscn", "_paths.res")
	ResourceSaver.save(_paths, target, ResourceSaver.FLAG_COMPRESS)

	var ways := [0, 0, 0, 0]
	for i in range(2, _paths.links.size(), 3):
		ways[_paths.links[i]] += 1
	print("%s: %d spots, links to walk %d, drop %d, jump %d, fly %d, in %.0f s" % [
			target, _paths.spots.size(), ways[0], ways[1], ways[2], ways[3],
			(Time.get_ticks_msec() - started) / 1000.0])
	arena.free()


# --- Spots ----------------------------------------------------------------


func _find_spots() -> void:
	var size := 40
	for x in range(-size, size + 1):
		for z in range(-size, size + 1):
			var from := Vector3(x * GRID, TOP, z * GRID)
			while true:
				var floor_below := _ray(from, Vector3(from.x, -1.0, from.z))
				if floor_below.is_empty():
					break
				from = floor_below.position + Vector3.DOWN * 0.05
				if floor_below.normal.y >= PlayerMover.WALKABLE:
					_try_spot(Vector2i(x, z), floor_below.position)


## Drops somebody onto the floor there and sees whether they come to rest.
func _try_spot(column: Vector2i, at: Vector3) -> void:
	if not _has_room(at + Vector3.UP * 0.45):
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
	return rise < GRID * 1.6 and _try_out(from, to, Way.WALK, 0.6)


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
	var middle := Vector2i(roundi(start.x / GRID), roundi(start.z / GRID))
	var cells := ceili(reach / GRID)
	for x in range(-cells, cells + 1):
		for z in range(-cells, cells + 1):
			if Vector2(x, z).length() * GRID > reach:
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
		var around := _paths.length(from, to)
		if around > direct * SHORTCUT + SHORTCUT_EXTRA and _could_fly(from, to, way):
			worth[to] = minf(around, 500.0) / direct
	targets.assign(worth.keys())
	targets.sort_custom(func(a: int, b: int) -> bool: return worth[a] > worth[b])
	for to in targets:
		var direct := _paths.spots[from].distance_to(_paths.spots[to])
		if _paths.length(from, to) <= direct * SHORTCUT + SHORTCUT_EXTRA:
			continue
		if way == Way.JUMP and _paths.spots[to].y < _paths.spots[from].y - 0.5 and _try_out(from, to, Way.DROP, 3.0):
			_paths.add_link(from, to, Way.DROP)
		elif _try_out(from, to, way, 3.0):
			_paths.add_link(from, to, way)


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
func _try_out(from: int, to: int, way: Way, limit: float) -> bool:
	var goal := _paths.spots[to]
	var s := MoveState.new()
	var cmd := MoveCommand.new()
	_mover.place(s, _paths.spots[from] + Vector3.UP * 0.01)
	for i in roundi(limit / TICK):
		_pilot.steer(s, cmd, goal, way)
		_mover.step(s, cmd, TICK)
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
	var pilot := Pilot.new(_space, _paths)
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
		if numbers.has(_paths.links[i]) and numbers.has(_paths.links[i + 1]):
			kept.links.append_array([
				numbers[_paths.links[i]], numbers[_paths.links[i + 1]], _paths.links[i + 2]])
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
