extends "res://tests/arena_case.gd"
## Checks the smallest map: fair for both sides, no dead ends, and a tower in the middle
## that you can get up on in many ways.

## From the middle to every one of the eight outer walls.
const REACH := 22.0
const CORNER := 31.11
const ROOF := 5.5
const GALLERY := 3.0


func prepare() -> void:
	await _open("octagon")


# --- Layout ---------------------------------------------------------------


func test_both_sides_are_equal() -> void:
	_check_both_sides_are_equal("ArenaBlock", [&"size", &"shape"], 60)
	_check_both_sides_are_equal("ArenaPad", [&"size", &"kind"], 8)
	_check_both_sides_are_equal("HealthPack", [&"amount", &"most", &"back_after"], 5)


func test_spawns_are_solid_and_hidden_from_each_other() -> void:
	_check_the_starts()


func test_nobody_can_sit_on_top_of_the_outer_walls() -> void:
	_check_nobody_can_sit_on_the_walls(REACH, REACH, CORNER)


func test_every_place_has_a_second_way_in_and_out() -> void:
	_check_every_place_has_a_second_way()


func test_nobody_sees_across_the_whole_map() -> void:
	_check_the_views(20.0, 40.0, 38.0, 45.0)


func test_both_reach_the_big_health_at_the_same_time() -> void:
	_check_the_big_health_is_fair(32.0)


func test_the_opponent_can_get_to_every_health_pack() -> void:
	for pack: Node3D in tree.get_nodes_in_group(&"health_packs"):
		var spot := _paths.spots[_paths.nearest(pack.global_position)]
		_check(spot.distance_to(pack.global_position) < 0.6, "%s has a place on it" % pack.name)


# --- The tower ------------------------------------------------------------


func test_the_big_health_lies_at_the_bottom_of_the_tower() -> void:
	var sim := _player(_starts()[0].global_position, Vector3.ZERO)
	_check(_walk(sim, [Vector3(-7.6, 0, 7.8), Vector3(0, 0, 6), Vector3.ZERO]), "through the tunnel to it")
	_check(sim.time < 3.5, "in %.1f s from the start" % sim.time)
	_near(sim.s.position.y, 0.0, 0.02, "height of the floor there")


func test_ramps_wind_around_the_tower_up_to_the_roof() -> void:
	var sim := _player(Vector3(-5.5, 0, 8), Vector3(-5.5, 0, 0))
	_check(_walk(sim, [Vector3(-5.5, GALLERY, -5.5)]), "up the first one")
	_near(sim.s.position.y, GALLERY, 0.02, "height of the landing")
	_check(_walk(sim, [Vector3(4.6, ROOF, -5.5), Vector3(4.6, ROOF, -3), Vector3(2.8, ROOF, 2.8)]), "and around the corner")
	_near(sim.s.position.y, ROOF, 0.02, "height of the roof")
	_check(sim.time < 4.5, "in %.1f s all in all" % sim.time)


func test_a_dive_down_the_shaft_ends_on_the_big_health() -> void:
	var sim := _player(Vector3(2.8, ROOF, 2.8), Vector3.ZERO)
	sim.forward()
	sim.run_until(func() -> bool:
		_steer_to(sim, Vector3.ZERO)
		return sim.s.position.y < ROOF - 0.5, 2.0)
	sim.press_dive()
	sim.run_until(func() -> bool:
		_steer_to(sim, Vector3.ZERO)
		return sim.grounded(), 2.0)
	_near(sim.s.position.y, 0.0, 0.02, "height of the floor")
	_check(Vector2(sim.s.position.x, sim.s.position.z).length() < 1.4, "right on it (%v)" % sim.s.position)
	_check(sim.time < 1.2, "in %.1f s" % sim.time)


func test_wall_kicks_lead_up_the_shaft() -> void:
	var sim := _player(Vector3(0, 0, 0.6), Vector3(-1.6, 0, 0.4))
	sim.forward()
	sim.cmd.latch = true
	sim.run(0.02)
	sim.press_jump()
	var side := 1.0
	while sim.time < 5.0 and sim.s.position.y < ROOF:
		sim.tick()
		if sim.s.mode == Mode.LATCH and sim.s.latch_time > 0.05:
			sim.look_at_angle(-80.0 * side, 45.0)
			sim.press_jump()
			sim.tick()
			side = -side
	_check(sim.s.position.y >= ROOF - 0.1, "up to %.1f m" % sim.s.position.y)
	_between(sim.count(Event.KICK), 2, 3, "kicks")


# --- Around it ------------------------------------------------------------


func test_jump_pads_lead_to_the_high_ground() -> void:
	var court := Vector3(-11.3, 0, 5.2)
	var street := Vector3(0.8, 0, 9.6)
	for route: Array in [
		# from, over this pad, to, height there
		[Vector3(-16.5, 0, 5.6), court, Vector3(-5.5, 5.5, 4.4), ROOF],
		[Vector3(-11.3, 0, 1.0), court, Vector3(-10.5, 3, 15.6), GALLERY],
		[Vector3(-14.5, 0, 9.0), court, Vector3(-5.5, 3, -5.5), GALLERY],
		[Vector3(0, 0, 5.0), street, Vector3(-2.5, 3, 19.0), GALLERY],
		[Vector3(0.8, 0, 14), street, Vector3(-1, 5.5, 3), ROOF],
		[Vector3(4, 0, 10), street, Vector3(-5.2, 3, 12.2), GALLERY],
	]:
		var sim := _player(route[0], route[1])
		sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 0, 2.0), "steps on the pad")
		sim.run_until(func() -> bool:
			_steer_to(sim, route[2])
			return sim.grounded(), 3.0)
		_near(sim.s.position.y, route[3], 0.25, "height reached from %v towards %v" % [route[0], route[2]])


func test_the_kicker_throws_you_onto_the_gallery() -> void:
	var on := Vector3(-16.4, 0, -11.2)
	var way := Vector3(1, 0, -1).normalized()
	var sim := _player(Vector3(-19.3, 0, 0), Vector3(-19.3, 0, -8))
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.z < -7.4, 3.0)
	_check(sim.count(Event.SPEED_TILE) > 0, "fast from the tile")
	_face(sim, sim.s.position + way)
	sim.run_until(func() -> bool: return (sim.s.position - on).dot(way) > 2.7, 3.0)
	sim.press_jump()
	sim.run_until(func() -> bool: return not sim.grounded(), 0.5)
	sim.run_until(func() -> bool:
		_steer_to(sim, Vector3(-2, 3, -19.8))
		return sim.grounded(), 3.0)
	_near(sim.s.position.y, GALLERY, 0.02, "height where it ends")
	_check(sim.time < 2.6, "in %.1f s" % sim.time)


func test_the_gallery_slides_down_into_the_court() -> void:
	var sim := _player(_along_the_south_west_wall(-5.0, 3.0), _along_the_south_west_wall(7.0, 0.0))
	sim.forward()
	sim.run(0.35)
	sim.hold_slide()
	_check(sim.run_until(func() -> bool: return sim.s.position.y < 0.05, 3.0), "all the way down")
	_check(sim.speed() > 12.0, "and faster than you came (%.1f m/s)" % sim.speed())


# --- Chaos ----------------------------------------------------------------


func test_random_play_never_breaks_out_or_gets_stuck() -> void:
	for seed_value in 12:
		_play_randomly(seed_value, 30.0)


func _is_inside(at: Vector3) -> bool:
	const SLACK := 0.05
	var limit := REACH - PlayerMover.RADIUS + SLACK
	return (at.is_finite() and at.y > -SLACK and at.y < 50.0 and absf(at.x) < limit and absf(at.z) < limit
			and (absf(at.x) + absf(at.z)) * sqrt(0.5) < limit)


# --- Helpers --------------------------------------------------------------


## Runs from one stop to the next. Returns false if one of them takes too long.
func _walk(sim: Sim, stops: Array) -> bool:
	sim.forward()
	for stop: Vector3 in stops:
		var there := sim.run_until(func() -> bool:
			_face(sim, stop)
			return Vector2(sim.s.position.x - stop.x, sim.s.position.z - stop.z).length() < 0.8, 5.0)
		if not there:
			return false
	return true


## Metres from the middle of that wall, two and a half metres in front of it.
func _along_the_south_west_wall(along: float, height: float) -> Vector3:
	var out := Vector3(-1, 0, 1).normalized()
	return out * (REACH - 2.5) + out.rotated(Vector3.UP, -PI * 0.5) * along + Vector3.UP * height
