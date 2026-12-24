extends "res://tests/test_case.gd"
## What the tests of the arenas share: simulated players who run, jump and steer
## through the real scene.

var _arena: Node3D


## Loaded by path: the scripts of an arena use the Settings autoload, which does
## not exist yet while the tests are being compiled.
func _open(scene: String) -> void:
	_arena = load(scene).instantiate()
	stage.add_child(_arena)
	await _settle()


# --- Checks ---------------------------------------------------------------


## Whoever gets above the outer walls slides off again, also in the corners.
func _check_nobody_can_sit_on_the_walls(half_length: float, half_width: float) -> void:
	for degrees in range(0, 360, 5):
		var out := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees))
		var reach := minf(half_length / maxf(absf(out.x), 0.001), half_width / maxf(absf(out.z), 0.001))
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
	for spawn: Marker3D in [_arena.get_node("SpawnA"), _arena.get_node("SpawnB")]:
		eyes.append(spawn.global_position + Vector3.UP * 1.62)
	_check(_blocked(eyes[0], eyes[1]), "something stands between the two starts")


func _play_randomly(seed_value: int, seconds: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var start := Vector3(rng.randf_range(-22, 22), 9.0, rng.randf_range(-15, 15))
	var sim := _player(start, Vector3.ZERO)
	var label := "seed %d" % seed_value

	for command in _random_commands(seconds, seed_value):
		sim.cmd = command
		sim.mover.step(sim.s, sim.cmd, 1.0 / Sim.HZ)
		var at := sim.s.position
		if not _is_inside(at) or sim.s.velocity.length() > 60.0:
			_check(false, "%s: out of bounds at %v, velocity %v" % [label, at, sim.s.velocity])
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


## Within the walls of this arena?
func _is_inside(_at: Vector3) -> bool:
	return false


# --- Helpers --------------------------------------------------------------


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
