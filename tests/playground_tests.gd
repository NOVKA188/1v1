extends "res://tests/arena_case.gd"
## Sends simulated players through the playground to prove its routes work.

const HALF_LENGTH := 30.0
const HALF_WIDTH := 21.0
## The corners are cut off where |x| + |z| reaches this.
const CORNER := 46.0

var _paths: ArenaPaths


func prepare() -> void:
	await _open("res://scenes/arena/playground.tscn")
	_paths = load("res://scenes/arena/playground_paths.res")
	_paths.prepare()


# --- Layout ---------------------------------------------------------------


func test_both_sides_are_equal() -> void:
	_check_both_sides_are_equal("ArenaBlock", [&"size", &"shape"], 30)
	_check_both_sides_are_equal("ArenaPad", [&"size", &"kind"], 8)
	_check_both_sides_are_equal("HealthPack", [&"amount", &"most", &"back_after"], 5)


func test_spawns_are_solid_and_hidden_from_each_other() -> void:
	_check_the_starts()


func test_nobody_can_sit_on_top_of_the_outer_walls() -> void:
	_check_nobody_can_sit_on_the_walls(HALF_LENGTH, HALF_WIDTH)


# --- Health packs ---------------------------------------------------------


func test_both_reach_the_big_health_at_the_same_time() -> void:
	var middle := _paths.nearest(_pack("BigHealth"))
	var ways: Array[float] = []
	for spawn: Marker3D in [_arena.get_node("SpawnA"), _arena.get_node("SpawnB")]:
		ways.append(_paths.length(_paths.nearest(spawn.global_position), middle))
	_near(ways[0], ways[1], 1.5, "metres from the two starts")
	_check(ways[0] < 50.0, "not far (%.0f m)" % ways[0])


func test_the_opponent_can_get_to_every_health_pack() -> void:
	for pack: Node3D in tree.get_nodes_in_group(&"health_packs"):
		var spot := _paths.nearest(pack.global_position)
		_check(_paths.spots[spot].distance_to(pack.global_position) < 0.6, "%s has a place on it" % pack.name)
		for spawn: Marker3D in [_arena.get_node("SpawnA"), _arena.get_node("SpawnB")]:
			var there := _paths.length(_paths.nearest(spawn.global_position), spot)
			var back := _paths.length(spot, _paths.nearest(spawn.global_position))
			_between(there, 20.0, 70.0, "metres to %s from %s" % [pack.name, spawn.name])
			_check(back < 70.0, "and back out (%.0f m)" % back)


## You have to jump for the ones up high, and a flight past the kicker ends on the other.
func test_moves_take_you_to_the_health_packs() -> void:
	var big := _pack("BigHealth")
	var sim := _player(Vector3(-3, 3, 0), big)
	sim.forward()
	sim.run(0.5)
	_check(not _reaches(sim, big, 1.0), "running past the crate is not enough")
	sim = _player(Vector3(-3, 3, 0), big)
	_check(_takes(sim, big, 1.0, func() -> void: _hop_to(sim, big)), "a jump up from the deck is")

	var stone := _pack("HalfA/StoneHealth")
	sim = _player(Vector3(-3, 3, 2.5), stone)
	_check(_takes(sim, stone, 0.8, func() -> void: _hop_to(sim, stone)), "one leap from the deck to the stone")

	var alley := _pack("HalfB/AlleyHealth")
	sim = _player(Vector3(-25.5, 5, -18.5), Vector3(0, 5, -18.7))
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > -17.4)
	sim.hold_slide()
	_check(_takes(sim, alley, 0.8, func() -> void: pass), "down the slide lane and over the kicker")


func _pack(path: String) -> Vector3:
	return (_arena.get_node(path) as Node3D).global_position


## Just as a health pack looks at it.
func _reaches(sim: Sim, pack: Vector3, width: float) -> bool:
	var gap := sim.s.position - pack
	return Vector2(gap.x, gap.z).length() < width * 0.5 + PlayerMover.RADIUS and gap.y > -1.5 and gap.y < width


func _takes(sim: Sim, pack: Vector3, width: float, act: Callable) -> bool:
	return sim.run_until(func() -> bool:
		act.call()
		return _reaches(sim, pack, width), 6.0)


func _hop_to(sim: Sim, to: Vector3) -> void:
	_face(sim, to)
	sim.forward()
	if sim.grounded() and sim.speed() > 6.0:
		sim.press_jump()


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
	sim.run_until(func() -> bool: return sim.s.mode != Mode.WALL_RUN or sim.s.position.x > 1.0)
	_check(sim.s.mode == Mode.WALL_RUN, "gets past the lane (x = %.1f)" % sim.s.position.x)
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


func _is_inside(at: Vector3) -> bool:
	const SLACK := 0.05
	var limit := PlayerMover.RADIUS - SLACK
	return (at.is_finite() and at.y > -SLACK and at.y < 50.0
			and absf(at.x) < HALF_LENGTH - limit and absf(at.z) < HALF_WIDTH - limit
			# Under the towers the corners are open.
			and (absf(at.x) + absf(at.z) < CORNER - limit or at.y < 5.0))
