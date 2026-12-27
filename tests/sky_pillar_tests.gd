extends "res://tests/arena_case.gd"
## Checks the map for sumo: a round pillar that is the same from all sides, a void around it, and
## nothing to hold on to but the posts of the gate above.

## Every way out leads over the same edge, except for the corners of its 16 sides.
const EDGE := 8.0
const CORE := 3.5
const POST := Vector3(0.0, 0.0, -15.5)


func prepare() -> void:
	await _open("sky_pillar")


# --- Layout ---------------------------------------------------------------


func test_both_sides_are_equal() -> void:
	_check_both_sides_are_equal("ArenaBlock", [&"size", &"shape", &"corners", &"solid"], 100)
	_check_both_sides_are_equal("DeadlyPlace", [&"size", &"kind"], 1)


func test_everybody_starts_behind_a_line_and_looks_at_the_middle() -> void:
	_check(_spawns().size() == 8, "%d of them" % _spawns().size())
	for spawn: Node3D in _spawns():
		var at := spawn.global_position
		var sim := _player(at, Vector3.ZERO)
		sim.run(0.5)
		_check(sim.grounded() and sim.s.position.distance_to(at) < 0.02, "%s has ground under it" % spawn.name)
		_near(at.length(), CORE, 0.01, "metres from the middle to %s" % spawn.name)
		_check((-spawn.global_basis.z).dot(-at.normalized()) > 0.999, "%s looks there" % spawn.name)
	var starts := _starts()
	_near(starts[0].global_position.distance_to(starts[1].global_position), 2.0 * CORE, 0.01, "metres between the two of a duel")


func test_it_is_as_far_to_the_void_on_every_side() -> void:
	for turn in 32:
		var way := _towards(turn / 32.0)
		var sim := _player(Vector3.ZERO, way * 100.0)
		sim.s.velocity = way * 9.0
		sim.forward()
		_check(sim.run_until(func() -> bool: return not sim.grounded(), 2.0), "there is an edge")
		_between(sim.s.position.length(), EDGE * cos(PI / BreakingRim.SIDES), EDGE + 0.6, "metres to it, towards %d of 32" % turn)


## Nobody gets out of reach of a bat up there.
func test_nothing_is_above_the_ring_to_stand_on() -> void:
	for turn in 8:
		for far: float in [0.0, 3.0, 6.0]:
			var at := _towards(turn / 8.0) * far
			_check(not _blocked(at + Vector3.UP * 0.2, at + Vector3.UP * 30.0), "it is open above %v" % at)


func test_only_the_two_posts_of_the_gate_are_in_reach_beside_it() -> void:
	var solid := _all("ArenaBlock").filter(func(block: ArenaBlock) -> bool: return block.solid)
	var names := solid.map(func(block: Node) -> String: return block.name)
	names.sort()
	_check(names == ["Pillar", "Post", "Post", "Ring"], "%s" % [names])


# --- The void -------------------------------------------------------------


func test_whoever_runs_over_the_edge_is_lost() -> void:
	for turn in 16:
		for speed: float in [5.0, 9.0, 16.0]:
			var way := _towards(turn / 16.0)
			var sim := _fall(way, speed)
			sim.run_until(func() -> bool: return _kills(sim) != Kind.NONE or sim.grounded(), 4.0)
			_check(_kills(sim) == Kind.VOID, "towards %d of 16 at %.0f m/s to %v" % [turn, speed, sim.s.position])


func test_a_dash_brings_you_back() -> void:
	for turn in 8:
		var way := _towards((turn + 0.25) / 8.0)
		var sim := _fall(way, 9.0)
		sim.run(0.15)
		_face(sim, way * -100.0)
		sim.press_dash()
		sim.run_until(func() -> bool: return sim.grounded() or _kills(sim) != Kind.NONE, 3.0)
		_check(sim.grounded() and sim.s.position.y > -0.1, "towards %d of 8 (%v)" % [turn, sim.s.position])


## Only if you turn around right away.
func test_kicks_off_the_pillar_bring_you_back() -> void:
	for turn in 8:
		for late: float in [0.0, 0.5]:
			var way := _towards((turn + 0.25) / 8.0)
			var sim := _fall(way, 5.0)
			sim.run(late)
			_face(sim, way * -100.0)
			sim.run_until(func() -> bool:
				if sim.s.velocity.y < 0.0 and _flat(sim) < EDGE + 0.6:
					sim.press_jump()
				return sim.grounded() or _kills(sim) != Kind.NONE, 3.0)
			_check((_kills(sim) == Kind.NONE) == (late == 0.0), "%.1f s late, towards %d of 8 (%v)" % [late, turn, sim.s.position])


## Thrown that way, you can hang there for a moment and kick off again.
func test_a_post_of_the_gate_can_save_you() -> void:
	var sim := _player(Vector3(0.0, 3.0, -9.0), POST * 100.0)
	sim.s.velocity = Vector3(0.0, 4.0, -16.0)
	sim.cmd.latch = true
	_check(sim.run_until(func() -> bool: return sim.s.mode == MoveState.Mode.LATCH, 1.0), "you hang on it")
	sim.run(0.2)
	_face(sim, Vector3.ZERO)
	sim.cmd.latch = false
	sim.press_jump()
	sim.run(0.1)
	sim.forward()
	sim.press_dash()
	sim.run_until(func() -> bool: return sim.grounded() or _kills(sim) != Kind.NONE, 3.0)
	_check(sim.grounded() and sim.s.position.length() < EDGE + 0.6, "and are back at %v" % sim.s.position)


func test_nobody_can_wait_on_a_post_for_ever() -> void:
	for side: float in [-1.0, 1.0]:
		var sim := _player(Vector3(0.0, 3.0, side * 9.0), Vector3(0.0, 3.0, side * 100.0))
		sim.s.velocity = Vector3(0.0, 4.0, side * 16.0)
		sim.cmd.latch = true
		var gone := sim.run_until(func() -> bool:
			# Up again each time it lets go.
			sim.cmd.jump = sim.s.mode != MoveState.Mode.LATCH
			return _kills(sim) != Kind.NONE, 15.0)
		_check(gone, "it has them after %.1f s" % sim.time)


func test_the_void_begins_below_the_clouds() -> void:
	var sim := _fall(Vector3.RIGHT, 9.0)
	_check(sim.run_until(func() -> bool: return _kills(sim) != Kind.NONE, 3.0), "it has you")
	_between(sim.time, 0.6, 1.3, "seconds after you fell")


# --- The opponent ---------------------------------------------------------


func test_the_opponent_knows_the_whole_ring_and_nothing_else() -> void:
	var furthest := 0.0
	for spot in _paths.spots:
		furthest = maxf(furthest, (spot * Vector3(1, 0, 1)).length())
		_near(spot.y, 0.0, 0.02, "height of %v" % spot)
	_between(furthest, 6.8, EDGE, "metres from the middle to the last place it knows")
	for i in range(0, _paths.links.size(), 3):
		if _paths.links[i + 2] != Way.WALK:
			_check(false, "there is nothing to jump over from %v to %v" % [_paths.spots[_paths.links[i]], _paths.spots[_paths.links[i + 1]]])
			return
	_check(true, "it only has to walk")


func test_the_opponent_gets_everywhere_alive() -> void:
	_check_the_opponent_gets_everywhere_alive(3.0)


func test_a_good_opponent_does_not_fall_off_by_itself() -> void:
	_check_a_good_opponent_does_not_fall_in(Rect2(-EDGE, -EDGE, 2.0 * EDGE, 2.0 * EDGE), 40.0)


# --- Looks ----------------------------------------------------------------


func test_the_sky_never_changes() -> void:
	_check_the_sky_never_changes()


# --- Chaos ----------------------------------------------------------------


func test_random_play_never_breaks_out_or_gets_stuck() -> void:
	for seed_value in 14:
		_play_randomly(seed_value, 30.0, Vector3(0.0, 1.0, 0.0))


func _is_inside(at: Vector3) -> bool:
	return at.is_finite() and at.y > -14.0 and at.y < 50.0 and (at * Vector3(1, 0, 1)).length() < 120.0


# --- Helpers --------------------------------------------------------------


func _flat(sim: Sim) -> float:
	return Vector2(sim.s.position.x, sim.s.position.z).length()


## Somebody who has just run over the edge at that speed.
func _fall(way: Vector3, speed: float) -> Sim:
	var sim := _player(way * 6.5, way * 100.0)
	sim.s.velocity = way * speed
	sim.forward()
	sim.run_until(func() -> bool: return not sim.grounded(), 3.0)
	sim.time = 0.0
	return sim
