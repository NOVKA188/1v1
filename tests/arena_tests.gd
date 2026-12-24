extends "res://tests/test_case.gd"
## Sends simulated players through the real arena to prove its routes work.

const HALF_LENGTH := 30.0
const HALF_WIDTH := 21.0
## The corners are cut off where |x| + |z| reaches this.
const CORNER := 46.0

var _arena: Node3D


func prepare() -> void:
	# Loaded here, not at the top: its scripts use the Settings autoload, which
	# does not exist yet while this file is being compiled.
	_arena = load("res://scenes/arena/arena.tscn").instantiate()
	stage.add_child(_arena)
	await _settle()


# --- Layout ---------------------------------------------------------------


func test_both_sides_are_equal() -> void:
	var blocks := _arena.find_children("*", "ArenaBlock", true, false)
	_check(blocks.size() > 30, "found the blocks")
	for block: ArenaBlock in blocks:
		var opposite := Vector3(-block.global_position.x, block.global_position.y, -block.global_position.z)
		var matched := blocks.any(func(other: ArenaBlock) -> bool:
			return (other.global_position.distance_to(opposite) < 0.01
					and other.size.is_equal_approx(block.size) and other.shape == block.shape))
		_check(matched, "%s has a twin on the other side" % block.name)

	var pads := _arena.find_children("*", "ArenaPad", true, false)
	_check(pads.size() == 8, "found the pads")
	for pad: ArenaPad in pads:
		var opposite := Vector3(-pad.global_position.x, pad.global_position.y, -pad.global_position.z)
		var matched := pads.any(func(other: ArenaPad) -> bool:
			return (other.global_position.distance_to(opposite) < 0.01
					and other.size == pad.size and other.kind == pad.kind))
		_check(matched, "%s has a twin on the other side" % pad.name)


func test_spawns_are_solid_and_hidden_from_each_other() -> void:
	var eyes: Array[Vector3] = []
	for spawn: Marker3D in [_arena.get_node("SpawnA"), _arena.get_node("SpawnB")]:
		var sim := _player(spawn.global_position, Vector3.ZERO)
		sim.run(0.5)
		_check(sim.grounded(), "%s has ground under it" % spawn.name)
		_near(sim.s.position.distance_to(spawn.global_position), 0.0, 0.02, "drift at %s" % spawn.name)
		eyes.append(sim.s.position + Vector3.UP * 1.62)
	_check(_blocked(eyes[0], eyes[1]), "something stands between the spawns")


# --- Routes ---------------------------------------------------------------


func test_tower_slide_lane_flows_into_the_far_side() -> void:
	var sim := _player(Vector3(-25.5, 5, -18.5), Vector3(0, 5, -18.7))
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > -17.4)
	sim.hold_slide()
	_check(sim.run_until(func() -> bool: return sim.s.position.x > -4.6, 3.0), "reaches the bottom")
	_between(sim.speed(), 14.0, 20.0, "speed at the bottom")
	_check(sim.run_until(func() -> bool: return sim.count(Event.SPEED_TILE) > 0, 1.0), "crosses the tile")
	_check(sim.run_until(func() -> bool: return sim.s.position.x > 6.0, 2.0), "crosses the kicker")
	_check(not sim.grounded(), "flies off the kicker")
	var from := sim.s.position.x
	sim.run_until(func() -> bool: return sim.grounded())
	_between(sim.s.position.x - from, 5.0, 14.0, "metres of flight")
	_check(sim.speed() > 10.0, "lands with speed left (%.1f)" % sim.speed())


func test_jump_pads_lead_to_the_high_ground() -> void:
	var north := Vector3(-13, 0, -13)
	var canyon := Vector3(-14.5, 0, 7.5)
	for route: Array in [
		# from, over this pad, to, height there
		[Vector3(-8, 0, -13.4), north, Vector3(-18.5, 5, -15), 5.0],
		[Vector3(-18, 0, -12.6), north, Vector3(-5.5, 4.5, -11.6), 4.5],
		[Vector3(-14.5, 0, -14.5), north, Vector3(-10.5, 4, -8.5), 4.0],
		[Vector3(-10.5, 0, 4.8), canyon, Vector3(-21.5, 4.5, 12), 4.5],
		[Vector3(-19.5, 0, 7.8), canyon, Vector3(-9, 3.6, 7.4), 3.6],
	]:
		var sim := _player(route[0], route[1])
		sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 0, 2.0), "steps on the pad")
		sim.run_until(func() -> bool:
			_steer_to(sim, route[2])
			return sim.grounded(), 3.0)
		_near(sim.s.position.y, route[3], 0.02, "height reached from %v" % route[0])


func test_the_canyon_pad_leads_into_a_wall_run() -> void:
	var sim := _player(Vector3(-9.5, 0, 5.2), Vector3(-14.5, 0, 7.4))
	sim.forward()
	sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 0, 2.0)
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.WALL_RUN, 1.0), "grabs on to the canyon wall")
	_check(sim.s.position.y > 3.0, "high up (%.1f)" % sim.s.position.y)


func test_the_gate_tile_speeds_you_through_the_middle() -> void:
	var sim := _player(Vector3(-16.5, 0, -0.5), Vector3(10, 0, -0.5))
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > -6.0)
	_check(sim.speed() > 14.0, "fast after the tile (%.1f)" % sim.speed())
	sim.hold_slide()
	_check(sim.run_until(func() -> bool: return sim.s.position.x > 5.0, 2.0), "slides under the gate")
	_check(sim.speed() > 12.0, "still fast on the other side (%.1f)" % sim.speed())


func test_a_wall_run_leads_from_the_tower_past_the_kicker() -> void:
	var sim := _player(Vector3(-25, 5, -18.5), Vector3(-15, 5, -20.6))
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > -17.4)
	sim.press_jump()
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.WALL_RUN, 1.0), "grabs on to the outer wall")
	_face(sim, sim.s.position + Vector3.RIGHT)
	sim.run_until(func() -> bool: return sim.s.mode != Mode.WALL_RUN)
	_check(sim.s.position.x > 1.0, "gets past the lane (x = %.1f)" % sim.s.position.x)
	_check(sim.s.position.y > 4.5, "still high up (%.1f)" % sim.s.position.y)


func test_wall_runs_cross_over_inside_the_canyon() -> void:
	var sim := _player(Vector3(-5, 0, 13), Vector3(-10, 0, 11.4))
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x < -8.2)
	sim.press_jump()
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.WALL_RUN, 1.0), "runs on the inner wall")
	sim.look_at_angle(90.0)
	sim.run(0.25)
	var height := sim.s.position.y
	sim.look_at_angle(140.0)
	sim.press_jump()
	sim.tick()
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.WALL_RUN, 1.0), "then on the outer wall")
	_check(sim.s.position.y > height, "higher than before (%.1f, then %.1f)" % [height, sim.s.position.y])


func test_only_sliding_gets_you_under_the_deck() -> void:
	var sim := _player(Vector3(-13, 0, -1), Vector3(10, 0, -1))
	sim.forward()
	sim.run(3.0)
	_check(sim.s.position.x < 0.0, "running stops at the gate")

	sim = _player(Vector3(-13, 0, -1), Vector3(10, 0, -1))
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > -5.0)
	sim.hold_slide()
	_check(sim.run_until(func() -> bool: return sim.s.position.x > 5.0, 2.0), "sliding gets through")
	_check(sim.speed() > 7.0, "and keeps its speed (%.1f)" % sim.speed())


func test_canyon_kicks_reach_the_perch() -> void:
	# Run in along the inner wall, then kick from side to side towards the perch.
	var sim := _player(Vector3(-6, 0, 13.5), Vector3(-14, 0, 11))
	sim.forward()
	sim.cmd.latch = true
	sim.run(0.35)
	sim.press_jump()
	var side := 1.0
	while sim.s.position.y < 4.4 and sim.time < 6.0:
		sim.tick()
		if sim.s.mode == Mode.LATCH and sim.s.latch_time > 0.05:
			sim.look_at_angle(90.0 + 55.0 * side, 25.0)
			sim.press_jump()
			sim.tick()
			side = -side
	sim.cmd.latch = false
	_face(sim, Vector3(-22.5, 0, 13.5))
	sim.run_until(func() -> bool: return sim.grounded(), 2.0)
	_near(sim.s.position.y, 4.5, 0.02, "height reached")
	_check(sim.count(Event.KICK) <= 3, "within the kick limit")


func test_plain_jumps_lead_up_to_the_perch() -> void:
	var sim := _player(Vector3(-28.4, 0, 3.5), Vector3(-28.4, 0, 8))
	for stop: Vector3 in [Vector3(-28.4, 1.5, 8), Vector3(-28.4, 3, 13), Vector3(-23, 4.5, 13)]:
		_jump_to(sim, stop)
		_near(sim.s.position.y, stop.y, 0.02, "height of the next step")


func test_deck_can_be_climbed_from_the_floor() -> void:
	var sim := _player(Vector3(-8, 0, -1.5), Vector3(0, 0, -1.5))
	sim.forward()
	sim.run(0.15)
	sim.press_jump()
	sim.run_until(func() -> bool: return sim.s.wall_time == 0.0 and sim.s.velocity.y < 1.0, 2.0)
	sim.press_jump()
	sim.run(0.7)
	_near(sim.s.position.y, 3.0, 0.02, "standing on the deck")


func test_high_ground_is_connected_by_running_jumps() -> void:
	var tower := Vector3(-21.5, 5, -17.5)
	var north_stone := Vector3(-10.5, 4, -8.5)
	var corner_wall := Vector3(-4, 4.5, -11.5)
	var deck := Vector3(-3, 3, -2.5)
	var south_stone := Vector3(-9, 3.6, 7.4)
	var far_stone := Vector3(9, 3.6, -7.4)
	for leap: Array in [
		[tower, north_stone], [north_stone, deck], [north_stone, corner_wall],
		[Vector3(-3, 3, 2.5), south_stone], [Vector3(0.9, 4.5, -11.9), far_stone],
	]:
		var sim := _player(leap[0], leap[1])
		_jump_to(sim, leap[1])
		_near(sim.s.position.y, leap[1].y, 0.02, "height after %v to %v" % leap)


func test_a_timed_edge_boost_reaches_the_corner_wall_from_the_tower() -> void:
	var start := Vector3(-23.5, 5, -16.2)
	var wall := Vector3(-5, 4.5, -11.6)
	var sim := _player(start, wall)
	_jump_to(sim, wall)
	_check(sim.s.position.y < 4.0, "a plain jump falls short")

	sim = _player(start, wall)
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > -16.9)
	sim.press_jump()
	sim.run_until(func() -> bool: return sim.count(Event.LAND) > 0, 2.0)
	_near(sim.s.position.y, 4.5, 0.02, "height after an edge boost")


# --- Chaos ----------------------------------------------------------------


func test_random_play_never_breaks_out_or_gets_stuck() -> void:
	for seed_value in 12:
		_play_randomly(seed_value, 30.0)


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


func _is_inside(at: Vector3) -> bool:
	const SLACK := 0.05
	var limit := PlayerMover.RADIUS - SLACK
	return (at.is_finite() and at.y > -SLACK and at.y < 50.0
			and absf(at.x) < HALF_LENGTH - limit and absf(at.z) < HALF_WIDTH - limit
			# Under the towers the corners are open.
			and (absf(at.x) + absf(at.z) < CORNER - limit or at.y < 5.0))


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
