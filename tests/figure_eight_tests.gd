extends "res://tests/arena_case.gd"
## Checks the duel map: fair for both sides, no dead ends, no endless sightlines,
## and routes on three levels that all lead through the middle.

const HALF_LENGTH := 32.0
const HALF_WIDTH := 18.0
## The corners are cut off where |x| + |z| reaches this.
const CORNER := 44.39
const EYES := Vector3.UP * 1.62

var _paths: ArenaPaths


func prepare() -> void:
	await _open("res://scenes/arena/figure_eight.tscn")
	_paths = load("res://scenes/arena/figure_eight_paths.res")
	_paths.prepare()


# --- Layout ---------------------------------------------------------------


func test_both_sides_are_equal() -> void:
	_check_both_sides_are_equal("ArenaBlock", [&"size", &"shape"], 60)
	_check_both_sides_are_equal("ArenaPad", [&"size", &"kind"], 8)
	_check_both_sides_are_equal("HealthPack", [&"amount", &"most", &"back_after"], 5)


func test_spawns_are_solid_and_hidden_from_each_other() -> void:
	_check_the_starts()


func test_nobody_can_sit_on_top_of_the_outer_walls() -> void:
	_check_nobody_can_sit_on_the_walls(HALF_LENGTH, HALF_WIDTH)


func test_every_place_has_a_second_way_in_and_out() -> void:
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
	# Puts a plug into the map, big enough to fill a door, and looks what it cuts off.
	for i in range(0, _paths.spots.size(), 12):
		var at := _paths.spots[i]
		var plugged := {}
		for other in _paths.spots.size():
			var gap := _paths.spots[other] - at
			if absf(gap.y) < 1.5 and Vector2(gap.x, gap.z).length() < 2.1:
				plugged[other] = true
		var start := _paths.nearest(-at if at.length() > 10.0 else Vector3(-30, 0, -2))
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


func test_nobody_sees_across_the_whole_map() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var seen := 0
	var far := 0
	var farthest := 0.0
	const TRIES := 20000
	for i in TRIES:
		var a := _paths.spots[rng.randi_range(0, _paths.spots.size() - 1)] + EYES
		var b := _paths.spots[rng.randi_range(0, _paths.spots.size() - 1)] + EYES
		if not _blocked(a, b):
			seen += 1
			far += int(a.distance_to(b) > 40.0)
			farthest = maxf(farthest, a.distance_to(b))
	_between(seen * 100.0 / TRIES, 15.0, 32.0, "percent of all pairs of places in sight")
	_check(far < seen * 0.02, "%d of %d lines are longer than 40 m" % [far, seen])
	_check(farthest < 60.0, "the longest is %.0f m" % farthest)


func test_both_reach_the_big_health_at_the_same_time() -> void:
	var middle := _paths.nearest(Vector3.ZERO)
	var ways: Array[float] = []
	for spawn: Marker3D in [_arena.get_node("SpawnA"), _arena.get_node("SpawnB")]:
		ways.append(_paths.length(_paths.nearest(spawn.global_position), middle))
	_near(ways[0], ways[1], 1.5, "metres from the two starts")
	_check(ways[0] < 40.0, "not far (%.0f m)" % ways[0])


# --- Routes ---------------------------------------------------------------


func test_the_middle_has_a_way_in_on_every_level() -> void:
	var low := _player(Vector3(-15, 0, 6.5), Vector3(-4, 0, 6.5))
	for stop: Vector3 in [Vector3(-4, 0, 6.5), Vector3(0, 0, 4.5), Vector3.ZERO]:
		_check(_walk_to(low, stop), "through the wide gate to %v" % stop)

	var bridge := _player(Vector3(-20, 3, -4.5), Vector3(0, 3, -4.5))
	_check(_walk_to(bridge, Vector3(0, 3, -4)), "over the bridge")
	_near(bridge.s.position.y, 3.0, 0.02, "height of the bridge")
	bridge.run_until(func() -> bool:
		_face(bridge, Vector3.ZERO)
		bridge.forward(0.4)
		return bridge.s.position.y < 0.1, 3.0)
	_check(bridge.s.position.length() < 1.2, "down through the hole in it, to %v" % bridge.s.position)


func test_only_sliding_gets_you_from_the_alley_into_the_middle() -> void:
	var sim := _player(Vector3(-4.7, 0, -17), Vector3(-4.7, 0, 0))
	sim.forward()
	sim.run(2.0)
	_check(sim.s.position.z < -12.0, "running stops at the gate")

	sim = _player(Vector3(-4.7, 0, -17), Vector3(-4.7, 0, 0))
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.z > -13.5)
	sim.hold_slide()
	_check(sim.run_until(func() -> bool: return sim.s.position.z > -7.5, 2.0), "sliding gets through")
	_check(sim.speed() > 7.0, "and keeps its speed (%.1f)" % sim.speed())


func test_the_alley_leads_up_to_the_far_balcony_at_full_speed() -> void:
	var sim := _player(Vector3(-24, 0, -16), Vector3(0, 0, -16))
	sim.forward()
	_check(sim.run_until(func() -> bool: return sim.count(Event.SPEED_TILE) > 0, 2.0), "crosses the tile")
	_check(sim.run_until(func() -> bool: return sim.s.position.x > 6.0, 3.0), "comes up the ramp")
	_check(sim.s.position.y > 2.99, "at the height of the balcony (%.1f)" % sim.s.position.y)
	_check(sim.time < 3.2, "in %.1f s" % sim.time)


func test_a_wall_run_passes_the_screen_on_the_balcony() -> void:
	var sim := _player(Vector3(-27, 3, 16.6), Vector3(0, 3, 16.6))
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > -17.5)
	_check(sim.count(Event.SPEED_TILE) > 0, "fast from the tile")
	_face(sim, sim.s.position + Vector3(3, 0, 1))
	sim.press_jump()
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.WALL_RUN, 1.0), "grabs on to the outer wall")
	_face(sim, sim.s.position + Vector3.RIGHT)
	sim.run_until(func() -> bool: return sim.s.mode != Mode.WALL_RUN)
	_check(sim.s.position.x > -5.0, "gets past the screen (x = %.1f)" % sim.s.position.x)
	sim.run_until(func() -> bool: return sim.grounded(), 3.0)
	_check(sim.s.position.x > 2.0, "and comes down beyond the ramp (x = %.1f)" % sim.s.position.x)


func test_jump_pads_lead_to_the_high_ground() -> void:
	var by_the_roof := Vector3(-10.8, 0, -9.8)
	var by_the_balcony := Vector3(-10.8, 0, 10)
	for route: Array in [
		# from, over this pad, to, height there
		[Vector3(-15.5, 0, -9.8), by_the_roof, Vector3(-5, 5, -10), 5.0],
		[Vector3(-11, 0, -12.2), by_the_roof, Vector3(-11.5, 3, -4.5), 3.0],
		[Vector3(-15.5, 0, 9), by_the_balcony, Vector3(-5, 5, 10), 5.0],
		[Vector3(-11.4, 0, 6), by_the_balcony, Vector3(-10.5, 3, 14), 3.0],
	]:
		var sim := _player(route[0], route[1])
		sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 0, 2.0), "steps on the pad")
		sim.run_until(func() -> bool:
			_steer_to(sim, route[2])
			return sim.grounded(), 3.0)
		_near(sim.s.position.y, route[3], 0.02, "height reached from %v" % route[0])


func test_high_ground_is_connected_by_running_jumps() -> void:
	var table := Vector3(-19.5, 3, 0.5)
	var stone := Vector3(-20, 3, 7)
	var roof_step := Vector3(-7, 4, 12.6)
	for leap: Array in [
		[table, stone], [stone, table], [stone, Vector3(-19.5, 3, 13)], [Vector3(-19, 3, 12.6), stone],
		[Vector3(-7, 3, 15), roof_step], [roof_step, Vector3(-6.5, 5, 10)],
		# Along the narrow top of the gate from roof to roof.
		[Vector3(-7.5, 5, 5), Vector3(-7.5, 5, 9)], [Vector3(-7.5, 5, 0), Vector3(-7.5, 5, -7.2)],
	]:
		var sim := _player(leap[0], leap[1])
		_jump_to(sim, leap[1])
		_near(sim.s.position.y, leap[1].y, 0.02, "height after %v to %v" % leap)


func test_the_opponent_can_get_to_every_health_pack() -> void:
	for pack: Node3D in tree.get_nodes_in_group(&"health_packs"):
		var spot := _paths.spots[_paths.nearest(pack.global_position)]
		_check(spot.distance_to(pack.global_position) < 0.6, "%s has a place on it" % pack.name)


# --- Chaos ----------------------------------------------------------------


func test_random_play_never_breaks_out_or_gets_stuck() -> void:
	for seed_value in 12:
		_play_randomly(seed_value, 30.0)


func _is_inside(at: Vector3) -> bool:
	const SLACK := 0.05
	var limit := PlayerMover.RADIUS - SLACK
	return (at.is_finite() and at.y > -SLACK and at.y < 50.0
			and absf(at.x) < HALF_LENGTH - limit and absf(at.z) < HALF_WIDTH - limit
			# Two of the corners are open below the balcony.
			and (absf(at.x) + absf(at.z) < CORNER - limit or (at.y < 1.0 and at.x * at.z < 0.0)))


## Runs there and back until it stands on it. Returns false if it takes too long.
func _walk_to(sim: Sim, target: Vector3) -> bool:
	return sim.run_until(func() -> bool:
		_steer_to(sim, target)
		return Vector2(sim.s.position.x - target.x, sim.s.position.z - target.z).length() < 0.6, 4.0)
