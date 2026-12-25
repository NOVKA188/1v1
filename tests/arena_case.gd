extends "res://tests/test_case.gd"
## What the tests of the arenas share: simulated players who run, jump and steer
## through the real scene.

const EYES := Vector3.UP * 1.62

var _arena: Node3D
## Where the opponent can go in it.
var _paths: ArenaPaths


## Loaded by path: the scripts of an arena use the Settings autoload, which does
## not exist yet while the tests are being compiled.
func _open(title: String) -> void:
	_arena = load("res://scenes/arena/%s.tscn" % title).instantiate()
	stage.add_child(_arena)
	await _settle()
	_paths = load("res://scenes/arena/%s_paths.res" % title)
	_paths.prepare()


# --- Checks ---------------------------------------------------------------


## Whoever gets above the outer walls slides off again, also in the corners. They are
## cut off where |x| + |z| reaches the last number.
func _check_nobody_can_sit_on_the_walls(half_length: float, half_width: float, corner := INF) -> void:
	for degrees in range(0, 360, 5):
		var out := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees))
		var reach := minf(half_length / maxf(absf(out.x), 0.001), half_width / maxf(absf(out.z), 0.001))
		reach = minf(reach, corner / (absf(out.x) + absf(out.z)))
		var sim := _player(out * (reach - 6.0) + Vector3.UP * 12.0, out * 100.0)
		sim.s.velocity = out * 14.0
		sim.forward()
		sim.run(2.5)
		_check(sim.s.position.y < 9.9, "somebody sits up at %v" % sim.s.position)


## Everything in the arena has a twin when it is turned by half a circle.
func _check_both_sides_are_equal(kind: String, values: Array[StringName], least: int) -> void:
	var things := _arena.find_children("*", kind, true, false)
	_check(things.size() >= least, "found %d of kind %s" % [things.size(), kind])
	for thing: Node3D in things:
		var at := thing.global_position
		var opposite := Vector3(-at.x, at.y, -at.z)
		var matched := things.any(func(other: Node3D) -> bool:
			return (other.global_position.distance_to(opposite) < 0.01
					and values.all(func(value: StringName) -> bool: return other.get(value) == thing.get(value))))
		_check(matched, "%s has a twin on the other side" % thing.name)


func _check_the_starts() -> void:
	var eyes: Array[Vector3] = []
	for spawn: Marker3D in tree.get_nodes_in_group(&"spawns"):
		var sim := _player(spawn.global_position, Vector3.ZERO)
		sim.run(0.5)
		_check(sim.grounded(), "%s has ground under it" % spawn.name)
		_near(sim.s.position.distance_to(spawn.global_position), 0.0, 0.02, "drift at %s" % spawn.name)
	for spawn in _starts():
		eyes.append(spawn.global_position + EYES)
	_check(_blocked(eyes[0], eyes[1]), "something stands between the two starts")


## Puts a plug into the map, big enough to fill a door, and looks what it cuts off.
func _check_every_place_has_a_second_way() -> void:
	var next := {}
	var before := {}
	for i in range(0, _paths.links.size(), 3):
		var from := _paths.links[i]
		var to := _paths.links[i + 1]
		next.get_or_add(from, []).append(to)
		before.get_or_add(to, []).append(from)
		if _paths.links[i + 2] == ArenaPaths.Way.WALK:
			next.get_or_add(to, []).append(from)
			before.get_or_add(from, []).append(to)
	for i in range(0, _paths.spots.size(), 12):
		var at := _paths.spots[i]
		var plugged := {}
		for other in _paths.spots.size():
			var gap := _paths.spots[other] - at
			if absf(gap.y) < 1.5 and Vector2(gap.x, gap.z).length() < 2.1:
				plugged[other] = true
		var start := _paths.nearest(-at if at.length() > 10.0 else _starts()[0].global_position)
		for links: Dictionary in [next, before]:
			var cut_off := _paths.spots.size() - _reach(start, links, plugged)
			_check(cut_off < 12, "somebody at %v shuts off %d places" % [at, cut_off])


func _reach(start: int, links: Dictionary, plugged: Dictionary) -> int:
	var found := plugged.duplicate()
	found[start] = true
	var open := [start]
	while open:
		for to: int in links.get(open.pop_back(), []):
			if not found.has(to):
				found[to] = true
				open.append(to)
	return found.size()


## How much of all pairs of places can see each other, in percent. Hardly any of them may
## be further apart than far, and none further than farthest.
func _check_the_views(least: float, most: float, far: float, farthest: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var seen := 0
	var from_afar := 0
	var longest := 0.0
	const TRIES := 20000
	for i in TRIES:
		var a := _paths.spots[rng.randi_range(0, _paths.spots.size() - 1)] + EYES
		var b := _paths.spots[rng.randi_range(0, _paths.spots.size() - 1)] + EYES
		if not _blocked(a, b):
			seen += 1
			from_afar += int(a.distance_to(b) > far)
			longest = maxf(longest, a.distance_to(b))
	_between(seen * 100.0 / TRIES, least, most, "percent of all pairs of places in sight")
	_check(from_afar < seen * 0.02, "%d of %d lines are longer than %.0f m" % [from_afar, seen, far])
	_check(longest < farthest, "the longest is %.0f m" % longest)


func _check_the_big_health_is_fair(farthest: float) -> void:
	var middle := _paths.nearest((_arena.get_node("BigHealth") as Node3D).global_position)
	var ways: Array[float] = []
	for spawn in _starts():
		ways.append(_paths.length(_paths.nearest(spawn.global_position), middle))
	_near(ways[0], ways[1], 1.5, "metres from the two starts")
	_check(ways[0] < farthest, "not far (%.0f m)" % ways[0])


## From that place, or from anywhere above the arena.
func _play_randomly(seed_value: int, seconds: float, start := Vector3.INF) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	while not _is_inside(start):
		start = Vector3(rng.randf_range(-22, 22), 9.0, rng.randf_range(-15, 15))
	var sim := _player(start, Vector3.ZERO)
	var label := "seed %d" % seed_value

	for command in _random_commands(seconds, seed_value):
		sim.cmd = command
		if rng.randf() < 0.004:
			sim.mover.blink(sim.s, sim.cmd.dash_way(), 9.0)
			_check(not _is_in_something(sim), "%s: jumped into something at %v" % [label, sim.s.position])
		sim.mover.step(sim.s, sim.cmd, 1.0 / Sim.HZ)
		var at := sim.s.position
		if not _is_inside(at) or sim.s.velocity.length() > 60.0:
			_check(false, "%s: out of bounds at %v, velocity %v" % [label, at, sim.s.velocity])
			return
		if DeadlyPlace.kind_at(at, _arena) != DeadlyPlace.Kind.NONE:
			_check(true, "%s: dead" % label)
			return
	_check(true, label)

	# Wherever that ended, the player must be able to walk or jump away.
	var end := sim.s.position
	var farthest := 0.0
	for direction in 8:
		sim.at(end, direction * 45.0)
		sim.forward()
		sim.cmd.jump = true
		for i in 120:
			sim.tick()
			farthest = maxf(farthest, sim.s.position.distance_to(end))
	_check(farthest > 2.0, "%s: stuck at %v" % [label, end])


## Does the body reach into something solid by more than a finger's width?
func _is_in_something(sim: Sim) -> bool:
	var body := CylinderShape3D.new()
	var height := PlayerMover.LOW_HEIGHT if sim.s.low else PlayerMover.STAND_HEIGHT
	body.radius = PlayerMover.RADIUS - 0.02
	body.height = height - 0.04
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = sim.s.position + Vector3.UP * height * 0.5
	query.collision_mask = PlayerMover.WORLD_LAYER
	return not tree.root.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Within the walls of this arena?
func _is_inside(_at: Vector3) -> bool:
	return false


# --- Helpers --------------------------------------------------------------


func _starts() -> Array[Marker3D]:
	return [_arena.get_node("SpawnA"), _arena.get_node("SpawnB")]


func _player(at: Vector3, towards: Vector3) -> Sim:
	var sim := Sim.new(tree.root.get_world_3d().space, MoveTuning.new())
	sim.at(at + Vector3.UP * 0.01)
	_face(sim, towards)
	sim.run(0.05)
	sim.events.clear()
	sim.time = 0.0
	return sim


func _face(sim: Sim, target: Vector3) -> void:
	var to := target - sim.s.position
	sim.cmd.yaw = atan2(-to.x, -to.z)


## In the air: pushes towards the target and stops pushing once over it.
func _steer_to(sim: Sim, target: Vector3) -> void:
	_face(sim, target)
	var to := target - sim.s.position
	sim.forward(1.0 if Vector2(to.x, to.z).length() > 0.8 else -1.0)


## Runs at the target and makes one plain jump from the last bit of ground, with
## no edge boost to help.
func _jump_to(sim: Sim, target: Vector3) -> void:
	sim.forward()
	var in_air := false
	for i in 480:
		_face(sim, target)
		var feet := sim.s.position + sim.cmd.wish() * 0.3 + Vector3.UP * 0.4
		var drop := not _blocked(feet, feet + Vector3.DOWN * 0.9)
		var wall := _blocked(feet, feet + sim.cmd.wish() * 1.2)
		sim.cmd.jump = not in_air and (drop or wall)
		sim.tick()
		in_air = in_air or not sim.grounded()
		if in_air and sim.grounded():
			break
	sim.cmd.jump = false
	sim.forward(0.0)
	sim.run(0.5)


func _blocked(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, PlayerMover.WORLD_LAYER)
	return not tree.root.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
