extends SceneTree
## Movement tests. Run from the project folder with:
##   godot --headless -s tests/run_tests.gd
## Add "-- jump" to run only the tests with "jump" in their name.

const Sim := preload("res://tests/sim.gd")
const Event := PlayerMover.Event
const Mode := MoveState.Mode

var _failures: Array[String] = []
var _checks := 0
var _next_plot := 0


func _initialize() -> void:
	var only := "".join(OS.get_cmdline_user_args())
	var names: Array[String] = []
	for method in get_method_list():
		if method.name.begins_with("test_") and (only.is_empty() or only in method.name):
			names.append(method.name)

	for test_name in names:
		var before := _failures.size()
		await call(test_name)
		print("%s %s" % ["ok  " if _failures.size() == before else "FAIL", test_name.trim_prefix("test_")])

	print("\n%d checks in %d tests, %d failed" % [_checks, names.size(), _failures.size()])
	for failure in _failures:
		print("  ", failure)
	quit(0 if _failures.is_empty() else 1)


# --- Ground ---------------------------------------------------------------


func test_stands_still_on_the_floor() -> void:
	var sim := await _on_floor()
	sim.run(1.0)
	_near(sim.s.position.y - _origin().y, 0.0, 0.01, "height")
	_check(sim.s.velocity == Vector3.ZERO, "not moving")
	_check(sim.grounded(), "on the ground")


func test_run_reaches_top_speed_quickly_and_stops_quickly() -> void:
	var sim := await _on_floor()
	sim.forward()
	_check(sim.run_until(func() -> bool: return sim.speed() > 8.9), "reaches 9 m/s")
	_between(sim.time, 0.08, 0.25, "seconds to top speed")
	sim.run(0.5)
	_near(sim.speed(), 9.0, 0.01, "top speed")
	sim.forward(0.0)
	var from := sim.s.position.x
	sim.run_until(func() -> bool: return sim.speed() < 0.01)
	_between(sim.s.position.x - from, 0.3, 1.3, "metres to stop")


func test_diagonal_running_is_not_faster() -> void:
	var sim := await _on_floor()
	sim.cmd.move = Vector2(1.0, 1.0)
	sim.run(1.0)
	_near(sim.speed(), 9.0, 0.01, "diagonal speed")


func test_extra_speed_fades_instead_of_vanishing() -> void:
	var sim := await _on_floor()
	sim.forward()
	sim.run(0.3)
	sim.s.velocity = Vector3.RIGHT * 16.0
	sim.run(0.1)
	_between(sim.speed(), 14.0, 15.9, "speed a tenth of a second later")
	sim.run(2.0)
	_near(sim.speed(), 9.0, 0.1, "speed in the end")


func test_steps_and_seams_do_not_slow_you_down() -> void:
	var sim := await _on_floor()
	_block(Vector3(10, 0, 0), Vector3(4, 0.4, 6))
	_block(Vector3(16, 0, 0), Vector3(4, 0.05, 6))
	await _settle()
	sim.forward()
	sim.run(0.5)
	var slowest := 9.0
	while sim.s.position.x < _origin().x + 22.0 and sim.time < 5.0:
		sim.tick()
		slowest = minf(slowest, sim.speed())
	_check(sim.time < 5.0, "gets across")
	_near(slowest, 9.0, 0.3, "slowest moment")


func test_knee_high_blocks_stop_you() -> void:
	var sim := await _on_floor()
	_block(Vector3(6, 0, 0), Vector3(2, 0.7, 6))
	await _settle()
	sim.forward()
	sim.run(2.0)
	_near(sim.s.position.x - _origin().x, 4.6, 0.02, "stopped at the block")


func test_ramps_keep_your_speed_and_your_feet_down() -> void:
	var sim := await _on_floor()
	_block(Vector3(10, 0, 0), Vector3(8, 3, 6), ArenaBlock.Shape.RAMP)
	_block(Vector3(17, 0, 0), Vector3(6, 3, 6))
	_block(Vector3(24, 0, 0), Vector3(8, 3, 6), ArenaBlock.Shape.RAMP, 180.0)
	await _settle()
	sim.forward()
	sim.run(0.4)
	var airborne := 0
	var slowest := 9.0
	while sim.s.position.x < _origin().x + 31.0 and sim.time < 6.0:
		sim.tick()
		airborne += 0 if sim.grounded() else 1
		slowest = minf(slowest, sim.s.velocity.length())
	_check(sim.time < 6.0, "gets over")
	_check(airborne == 0, "never leaves the ground (%d ticks in the air)" % airborne)
	_near(slowest, 9.0, 0.1, "slowest moment")


func test_inside_corner_is_a_dead_stop() -> void:
	var sim := await _on_floor()
	_block(Vector3(5, 0, 0), Vector3(1, 4, 12))
	_block(Vector3(0, 0, 5), Vector3(12, 4, 1))
	await _settle()
	sim.look_at_angle(-135.0)
	sim.forward()
	sim.run(1.5)
	var held := sim.s.position
	sim.run(0.5)
	_near(sim.s.position.distance_to(held), 0.0, 0.001, "jitter in the corner")
	_near(held.x - _origin().x, 4.1, 0.02, "resting x")
	_near(held.z - _origin().z, 4.1, 0.02, "resting z")


func test_running_along_a_wall_slides_along_it() -> void:
	var sim := await _on_floor()
	_block(Vector3(15, 0, 3), Vector3(30, 4, 1))
	await _settle()
	sim.look_at_angle(-110.0)
	sim.forward()
	sim.run(2.0)
	_between(sim.speed(), 8.0, 9.01, "speed along the wall")
	_check(sim.s.position.x > _origin().x + 12.0, "kept moving")


func test_fast_players_do_not_go_through_thin_walls() -> void:
	var sim := await _on_floor()
	_block(Vector3(8, 0, 0), Vector3(0.1, 6, 60))
	await _settle()
	for angle in [0.0, 20.0, 45.0, 70.0]:
		for height in [0.0, 1.0]:
			sim.at(_origin() + Vector3(4, height, 0))
			sim.s.velocity = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(angle)) * 45.0
			sim.run(0.4)
			_check(sim.s.position.x < _origin().x + 8.0, "held at %d degrees" % angle)


# --- Jumping --------------------------------------------------------------


func test_jump_height_is_the_same_at_any_tick_rate() -> void:
	for rate: float in [60.0, 120.0, 240.0]:
		var sim := await _on_floor()
		sim.hz = rate
		sim.press_jump()
		var top := 0.0
		for i in int(rate):
			sim.tick()
			top = maxf(top, sim.s.position.y - _origin().y)
		_near(top, 1.4, 0.02, "height at %d Hz" % rate)


func test_jump_pressed_early_still_counts() -> void:
	var sim := await _on_floor()
	sim.press_jump()
	sim.tick()
	sim.run_until(func() -> bool:
		return sim.s.velocity.y < 0.0 and sim.s.position.y - _origin().y < 0.4)
	sim.press_jump()
	sim.run(0.15)
	_check(sim.count(Event.JUMP) == 2, "second jump came out")


func test_timed_hops_keep_all_your_speed() -> void:
	var sim := await _on_floor()
	sim.forward()
	sim.run(0.3)
	sim.s.velocity = Vector3.RIGHT * 16.0
	for hop in 4:
		sim.press_jump()
		sim.tick()
		sim.run_until(func() -> bool:
			return sim.s.velocity.y < 0.0 and sim.s.position.y - _origin().y < 0.3)
	_near(sim.speed(), 16.0, 0.05, "speed after four hops")


func test_holding_jump_hops_but_gives_no_edge_boost() -> void:
	var sim := await _on_ledge(3.0)
	sim.forward()
	sim.cmd.jump = true
	sim.run(3.0)
	_check(sim.count(Event.JUMP) >= 2, "keeps hopping")
	_check(sim.count(Event.EDGE) == 0, "no free edge boost")


func test_late_jump_after_walking_off_still_works() -> void:
	var sim := await _on_ledge(3.0)
	sim.forward()
	sim.run_until(func() -> bool: return not sim.grounded())
	sim.run(0.05)
	sim.press_jump()
	sim.tick()
	_check(sim.s.velocity.y > 7.0, "jumped")

	sim = await _on_ledge(3.0)
	sim.forward()
	sim.run_until(func() -> bool: return not sim.grounded())
	sim.run(0.2)
	sim.press_jump()
	sim.tick()
	_check(sim.s.velocity.y < 0.0, "too late")


func test_just_missing_a_ledge_still_catches_it() -> void:
	for case in [[1.8, true], [2.2, false]]:
		var sim := await _on_floor()
		_block(Vector3(8, 0, 0), Vector3(6, case[0], 6))
		await _settle()
		sim.forward()
		sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 2.2)
		sim.press_jump()
		sim.run(0.8)
		var up: bool = sim.s.position.y - _origin().y > case[0] - 0.05
		_check(up == case[1], "%.1f m ledge %s" % [case[0], "is reached" if case[1] else "is too high"])


# --- Air ------------------------------------------------------------------


func test_strafing_in_the_air_builds_speed() -> void:
	var sim := await _high_up()
	sim.s.velocity = Vector3.RIGHT * 10.0
	sim.cmd.move = Vector2(-1.0, 0.0)
	_turn_while_running(sim, 90.0, 0.67)
	_between(sim.speed(), 11.0, 13.0, "speed after turning 90 degrees")


func test_strafing_never_passes_the_soft_cap() -> void:
	var sim := await _high_up()
	sim.s.velocity = Vector3.RIGHT * 10.0
	sim.cmd.move = Vector2(-1.0, 0.0)
	for i in 40:
		sim.s.position.y = _origin().y + 60.0
		sim.s.velocity.y = 0.0
		_turn_while_running(sim, 100.0, 0.5)
	_between(sim.speed(), 17.0, 22.5, "speed after 20 seconds")


func test_forward_key_steers_in_the_air_without_adding_speed() -> void:
	var sim := await _high_up()
	sim.s.velocity = Vector3.RIGHT * 14.0
	sim.look_at_angle(0.0)
	sim.forward()
	sim.run(0.5)
	var heading := rad_to_deg(Vector3.RIGHT.angle_to(Vector3(sim.s.velocity.x, 0, sim.s.velocity.z)))
	_between(heading, 50.0, 90.0, "degrees turned")
	_check(sim.speed() <= 14.01, "no extra speed (%.2f)" % sim.speed())


func test_standing_jump_can_still_move() -> void:
	var sim := await _on_floor()
	sim.press_jump()
	sim.tick()
	sim.forward()
	sim.run(0.5)
	_between(sim.speed(), 6.0, 9.01, "speed picked up in the air")


# --- Slides ---------------------------------------------------------------


func test_slide_pushes_then_slows_down() -> void:
	var sim := await _running()
	sim.hold_slide()
	sim.tick()
	_check(sim.s.mode == Mode.SLIDE and sim.s.low, "sliding low")
	_near(sim.speed(), 13.5, 0.1, "slide speed")
	sim.run(1.0)
	_between(sim.speed(), 7.0, 10.0, "speed a second later")
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.GROUND, 6.0), "comes to an end")


func test_slide_push_needs_a_rest() -> void:
	var sim := await _running()
	sim.hold_slide()
	sim.run(0.2)
	sim.hold_slide(false)
	sim.run(0.1)
	var before := sim.speed()
	sim.hold_slide()
	sim.tick()
	_check(sim.s.mode == Mode.SLIDE, "slides again")
	_check(sim.speed() <= before, "with no second push")


func test_slide_goes_under_a_low_gap_and_stays_low_inside() -> void:
	var sim := await _on_floor()
	_block(Vector3(9, 1.15, 0), Vector3(5, 2, 8))
	await _settle()
	sim.forward()
	sim.run(0.4)
	sim.hold_slide()
	sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 9.0)
	sim.hold_slide(false)
	sim.run(0.1)
	_check(sim.s.low, "cannot stand up inside")
	_check(sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 13.0), "comes out")
	sim.run(0.1)
	_check(not sim.s.low, "stands up again")


func test_slide_gains_speed_downhill_and_loses_it_uphill() -> void:
	var sim := await _on_ledge(5.0)
	_block(Vector3(15.5, 0, 0), Vector3(11, 5, 8), ArenaBlock.Shape.RAMP, 180.0)
	await _settle()
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 9.0)
	sim.hold_slide()
	sim.run_until(func() -> bool: return sim.s.position.y - _origin().y < 0.05)
	_between(sim.s.velocity.length(), 17.0, 21.0, "speed at the bottom")

	sim = await _on_floor()
	_block(Vector3(12, 0, 0), Vector3(14, 6, 8), ArenaBlock.Shape.RAMP)
	await _settle()
	sim.forward()
	sim.run(0.4)
	sim.hold_slide()
	sim.run(1.0)
	_between(sim.s.velocity.length(), 5.0, 11.0, "speed after a second going up")


func test_slide_off_a_ramp_top_launches_you() -> void:
	var sim := await _on_floor()
	_block(Vector3(10, 0, 0), Vector3(7, 3, 8), ArenaBlock.Shape.RAMP)
	_block(Vector3(20, 0, 0), Vector3(13, 3, 8))
	await _settle()
	sim.forward()
	sim.run(0.55)
	sim.s.velocity = Vector3.RIGHT * 16.0
	sim.hold_slide()
	var top := 0.0
	for i in 150:
		sim.tick()
		top = maxf(top, sim.s.position.y - _origin().y)
	_between(top, 3.4, 5.0, "peak height")


func test_slide_jump_adds_speed() -> void:
	var sim := await _running()
	sim.hold_slide()
	sim.run(0.1)
	var before := sim.speed()
	sim.press_jump()
	sim.tick()
	_check(sim.count(Event.SLIDE_JUMP) == 1, "slide jump")
	_between(sim.speed() - before, 0.8, 2.0, "speed gained")
	_check(sim.s.velocity.y > 7.0, "goes up")


func test_dropping_into_a_slide_turns_height_into_speed() -> void:
	var speeds: Array[float] = []
	for height in [0.5, 5.0]:
		var sim := await _on_floor()
		sim.at(_origin() + Vector3.UP * height)
		sim.s.velocity = Vector3.RIGHT * 9.0
		sim.forward()
		sim.hold_slide()
		sim.run_until(sim.grounded)
		sim.tick()
		speeds.append(sim.speed())
	_check(speeds[1] > speeds[0] + 1.5, "higher drop is faster (%.1f and %.1f)" % speeds)


# --- Walls ----------------------------------------------------------------


func test_latch_grabs_holds_then_slips() -> void:
	var sim := await _flying_at_wall()
	sim.cmd.latch = true
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 1.0), "grabs the wall")
	sim.run(0.4)
	var held := sim.s.position
	sim.run(0.5)
	_near(sim.s.position.distance_to(held), 0.0, 0.01, "hangs still")
	sim.run(1.0)
	_check(sim.s.position.y < held.y - 0.5, "slips once the grip runs out")
	_check(sim.s.mode == Mode.LATCH, "still on the wall")


func test_letting_go_of_a_latch_drops_you() -> void:
	var sim := await _flying_at_wall()
	sim.cmd.latch = true
	sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 1.0)
	sim.run(0.3)
	sim.cmd.latch = false
	sim.run(0.2)
	_check(sim.s.mode == Mode.AIR and sim.s.velocity.y < -3.0, "falling")


func test_no_latch_from_the_ground() -> void:
	var sim := await _on_floor()
	_block(Vector3(2, 0, 0), Vector3(1, 6, 8))
	await _settle()
	sim.forward()
	sim.cmd.latch = true
	sim.run(1.0)
	_check(sim.s.mode == Mode.GROUND, "stays on foot")


func test_kick_goes_where_you_look() -> void:
	for facing: float in [90.0, 45.0, 0.0, 180.0]:
		var sim := await _flying_at_wall()
		sim.cmd.latch = true
		sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 1.0)
		sim.run(0.2)
		sim.look_at_angle(facing)
		sim.press_jump()
		sim.tick()
		var heading := Vector3(sim.s.velocity.x, 0, sim.s.velocity.z).normalized()
		var wanted := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(facing))
		_check(sim.count(Event.KICK) == 1, "kicked")
		_check(heading.x < -0.3, "leaves the wall when facing %d" % facing)
		_check(heading.dot(wanted) > 0.92, "heads where you look when facing %d (%.2f)" % [facing, heading.dot(wanted)])


func test_quick_kick_keeps_the_speed_you_arrived_with() -> void:
	var sim := await _flying_at_wall(18.0)
	sim.look_at_angle(90.0)
	sim.run_until(func() -> bool: return sim.s.wall_time == 0.0, 1.0)
	sim.press_jump()
	sim.run(0.05)
	_check(sim.count(Event.KICK) == 1, "kicked without latching")
	_between(sim.speed(), 17.5, 19.5, "speed leaving")

	sim = await _flying_at_wall(18.0)
	sim.look_at_angle(90.0)
	sim.cmd.latch = true
	sim.run(1.2)
	sim.press_jump()
	sim.run(0.05)
	_between(sim.speed(), 11.0, 13.5, "speed after a long hang")


func test_facing_the_wall_climbs_it() -> void:
	var sim := await _on_floor()
	_block(Vector3(4, 0, 0), Vector3(1, 12, 10))
	await _settle()
	sim.forward()
	sim.cmd.latch = true
	sim.run(0.5)
	sim.press_jump()
	sim.run(0.35)
	var top := 0.0
	for kick in 5:
		sim.press_jump()
		for i in 60:
			sim.tick()
			top = maxf(top, sim.s.position.y - _origin().y)
	_check(sim.count(Event.KICK) == 3, "three kicks, then no more (%d)" % sim.count(Event.KICK))
	_between(top, 4.0, 7.5, "height climbed")


func test_jump_near_a_wall_and_the_floor_waits_for_the_floor() -> void:
	var sim := await _on_floor()
	_block(Vector3(20, 0, 1.2), Vector3(40, 6, 1))
	await _settle()
	sim.forward()
	sim.run(0.4)
	sim.press_jump()
	sim.tick()
	sim.run_until(func() -> bool:
		return sim.s.velocity.y < 0.0 and sim.s.position.y - _origin().y < 0.4)
	sim.press_jump()
	sim.run(0.1)
	_check(sim.count(Event.JUMP) == 2 and sim.count(Event.KICK) == 0, "hops instead of kicking")


# --- Edge boosts ----------------------------------------------------------


func test_edge_boost_rewards_timing_at_a_ledge() -> void:
	# Metres the body still has to go before its feet leave the ledge.
	var gains := {}
	for left: float in [2.0, 0.9, 0.6, 0.4, 0.1]:
		var sim := await _on_ledge(3.0)
		sim.forward()
		sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 10.4 - left)
		sim.press_jump()
		sim.tick()
		gains[left] = sim.amount(Event.EDGE)
	_near(gains[2.0], 0.0, 0.0, "far from the edge")
	_between(gains[0.9], 1.5, 3.5, "early")
	_near(gains[0.4], 5.0, 0.01, "on time")
	_near(gains[0.1], 5.0, 0.01, "at the last moment")
	_check(gains[0.6] > gains[0.9], "closer is better")


func test_edge_boost_works_just_after_leaving_the_ledge() -> void:
	var sim := await _on_ledge(3.0)
	sim.forward()
	sim.run_until(func() -> bool: return not sim.grounded())
	sim.run(0.03)
	sim.press_jump()
	sim.tick()
	_near(sim.amount(Event.EDGE), 5.0, 0.01, "boost")


func test_edge_boost_needs_a_real_drop() -> void:
	var sim := await _running()
	sim.press_jump()
	sim.tick()
	_check(sim.count(Event.EDGE) == 0, "not on flat ground")

	sim = await _on_ledge(0.6)
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 10.0)
	sim.press_jump()
	sim.tick()
	_check(sim.count(Event.EDGE) == 0, "not on a low kerb")

	sim = await _on_ledge(4.0)
	_block(Vector3(15.5, 0, 0), Vector3(11, 4, 8), ArenaBlock.Shape.RAMP, 180.0)
	await _settle()
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 9.9)
	sim.press_jump()
	sim.tick()
	_check(sim.count(Event.EDGE) == 0, "not at the top of a ramp down")


func test_edge_boost_stacks_with_a_slide_jump() -> void:
	var sim := await _on_ledge(3.0)
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 6.0)
	sim.hold_slide()
	sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 10.0)
	sim.press_jump()
	sim.tick()
	_check(sim.count(Event.SLIDE_JUMP) == 1 and sim.count(Event.EDGE) == 1, "both boosts")
	_between(sim.speed(), 15.5, 19.0, "speed")


func test_edge_boost_off_the_corner_of_a_wall() -> void:
	# Fly past a wall that ends at x = 10 and kick off at different points.
	var gains := {}
	for at: float in [6.0, 9.8, 10.2]:
		var sim := await _on_floor()
		_block(Vector3(5, 0, 1.2), Vector3(10, 20, 1))
		await _settle()
		sim.at(_origin() + Vector3(1, 14, 0))
		sim.s.velocity = Vector3(13, 4, 0)
		sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + at)
		sim.press_jump()
		sim.tick()
		_check(sim.count(Event.KICK) == 1, "kicked at %.1f" % at)
		gains[at] = sim.amount(Event.EDGE)
		if at > 9.0:
			_check(sim.s.velocity.x > 16.0, "keeps going forward (%.1f)" % sim.s.velocity.x)
	_near(gains[6.0], 0.0, 0.0, "middle of the wall")
	_check(gains[9.8] > 2.0, "just before the corner (%.1f)" % gains[9.8])
	_check(gains[10.2] > 2.0, "just past the corner (%.1f)" % gains[10.2])


# --- Replay ---------------------------------------------------------------


func test_same_input_gives_exactly_the_same_run() -> void:
	var sim := await _obstacle_course()
	var commands := _random_commands(20.0, 7)
	var start := sim.s.copy()
	var middle: MoveState
	for i in commands.size():
		if i == commands.size() / 2:
			middle = sim.s.copy()
		sim.mover.step(sim.s, commands[i], 1.0 / sim.hz)
	var end := sim.s.copy()
	_check(start.position.distance_to(end.position) > 1.0, "the run goes somewhere")

	sim.s.become(start)
	for command in commands:
		sim.mover.step(sim.s, command, 1.0 / sim.hz)
	_check(sim.s.same_as(end), "replayed from the start")

	sim.s.become(middle)
	for i in range(commands.size() / 2, commands.size()):
		sim.mover.step(sim.s, commands[i], 1.0 / sim.hz)
	_check(sim.s.same_as(end), "rewound to the middle and replayed")


func test_every_tuning_value_is_explained() -> void:
	var names := []
	for property in MoveTuning.new().get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names.append(property.name)
			_check(MoveTuning.HELP.has(property.name), "%s has help text" % property.name)
	for name in MoveTuning.HELP:
		_check(name in names, "%s still exists" % name)


# --- Setup ----------------------------------------------------------------


## Each test gets its own patch of floor, far from the others.
func _origin() -> Vector3:
	return Vector3(0, 0, _next_plot * 100.0)


func _on_floor() -> Sim:
	_next_plot += 1
	_block(Vector3(0, -1, 0), Vector3(200, 1, 60))
	await _settle()
	var sim := Sim.new(root.get_world_3d().space, MoveTuning.new())
	sim.at(_origin() + Vector3.UP * 0.01)
	sim.run(0.1)
	sim.events.clear()
	sim.time = 0.0
	return sim


func _running() -> Sim:
	var sim := await _on_floor()
	sim.forward()
	sim.run(0.5)
	return sim


## On a platform that ends at x = 10.
func _on_ledge(height: float) -> Sim:
	var sim := await _on_floor()
	_block(Vector3(5, 0, 0), Vector3(10, height, 8))
	await _settle()
	sim.at(_origin() + Vector3(1.0, height + 0.01, 0))
	sim.run(0.1)
	sim.events.clear()
	return sim


func _high_up() -> Sim:
	var sim := await _on_floor()
	sim.at(_origin() + Vector3.UP * 60.0)
	return sim


func _flying_at_wall(speed := 12.0) -> Sim:
	var sim := await _on_floor()
	_block(Vector3(6, 0, 0), Vector3(1, 12, 30))
	await _settle()
	sim.at(_origin() + Vector3(2, 5, 0))
	sim.s.velocity = Vector3(speed, 2.0, 0)
	return sim


func _obstacle_course() -> Sim:
	var sim := await _on_floor()
	for i in 24:
		var where := Vector3((i % 6) * 7.0 - 17.0, 0, (i / 6) * 7.0 - 10.0)
		_block(where, Vector3(2.0 + i % 3, 0.4 + (i * 7 % 5), 2.0 + i % 4),
				[ArenaBlock.Shape.BOX, ArenaBlock.Shape.RAMP, ArenaBlock.Shape.PILLAR][i % 3], i * 35.0)
	await _settle()
	return sim


func _random_commands(seconds: float, seed_value: int) -> Array[MoveCommand]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var commands: Array[MoveCommand] = []
	var last := MoveCommand.new()
	for i in int(seconds * Sim.HZ):
		var next := MoveCommand.new()
		next.move = last.move
		next.jump = last.jump
		next.slide = last.slide
		next.latch = last.latch
		if rng.randf() < 0.03:
			next.move = Vector2(rng.randi_range(-1, 1), rng.randi_range(-1, 2)).clampf(-1, 1)
		if rng.randf() < 0.06:
			next.jump = not last.jump
		if rng.randf() < 0.02:
			next.slide = not last.slide
		if rng.randf() < 0.02:
			next.latch = not last.latch
		next.yaw = last.yaw + rng.randfn(0.0, 0.05)
		next.pitch = clampf(last.pitch + rng.randfn(0.0, 0.03), -1.5, 1.5)
		next.jump_pressed = next.jump and not last.jump
		next.slide_pressed = next.slide and not last.slide
		commands.append(next)
		last = next
	return commands


func _turn_while_running(sim: Sim, degrees: float, seconds: float) -> void:
	var ticks := roundi(seconds * sim.hz)
	for i in ticks:
		sim.cmd.yaw += deg_to_rad(degrees) / ticks
		sim.tick()


func _block(at: Vector3, size: Vector3, shape := ArenaBlock.Shape.BOX, turned := 0.0) -> void:
	var block := ArenaBlock.new()
	block.shape = shape
	block.size = size
	block.position = _origin() + at
	block.rotation_degrees.y = turned
	root.add_child(block)


## New blocks only exist for the physics engine after a tick.
func _settle() -> void:
	await physics_frame
	await physics_frame


# --- Checks ---------------------------------------------------------------


func _check(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		_failures.append("%s: %s" % [_caller(), what])


func _near(value: float, wanted: float, slack: float, what: String) -> void:
	_check(absf(value - wanted) <= slack, "%s is %.3f, wanted %.3f" % [what, value, wanted])


func _between(value: float, low: float, high: float, what: String) -> void:
	_check(value >= low and value <= high, "%s is %.3f, wanted %.2f to %.2f" % [what, value, low, high])


func _caller() -> String:
	for frame in get_stack():
		if frame.function.begins_with("test_"):
			return frame.function.trim_prefix("test_")
	return "?"
