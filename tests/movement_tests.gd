extends "res://tests/test_case.gd"
## Checks every move on plain test floors, by simulating it tick by tick.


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


func test_running_into_a_wall_is_reported_once() -> void:
	var sim := await _on_floor()
	_block(Vector3(8, 0, 0), Vector3(1, 6, 60))
	await _settle()
	sim.forward()
	sim.run(1.5)
	_check(sim.count(Event.BUMP) == 1, "one bump, then only pushing")
	_near(sim.amount(Event.BUMP), 9.0, 0.1, "speed lost")

	# Brushing along it at a slant is not a bump.
	sim.at(_origin() + Vector3(6, 0.01, -20), -190.0)
	sim.forward()
	sim.run(1.5)
	_check(sim.count(Event.BUMP) == 0, "none for a light touch")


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
	_check(sim.count(Event.HOP) == 1, "second jump came out")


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


func test_hopping_straight_ahead_builds_speed() -> void:
	var sim := await _on_floor()
	sim.forward()
	sim.run(0.5)
	sim.cmd.jump = true
	sim.run(0.5)
	_near(sim.speed(), 9.0, 0.05, "the first jump adds nothing")
	_hop(sim, 5)
	_between(sim.speed(), 12.0, 13.5, "speed after five hops")
	_hop(sim, 20)
	_between(sim.speed(), 13.5, sim.mover.tuning.hop_cap, "speed after many hops")


func test_hopping_works_with_w_and_a_or_d_held_together() -> void:
	# Degrees per second the mouse turns, first with one key held all the time,
	# then swinging from side to side with the key to match.
	for side: float in [-1.0, 1.0]:
		for turning: float in [0.0, 60.0, 120.0]:
			var sim := await _on_floor()
			sim.forward()
			sim.run(0.5)
			sim.cmd.move = Vector2(side, 1.0)
			sim.cmd.jump = true
			for i in int(4.0 * sim.hz):
				sim.cmd.yaw -= deg_to_rad(turning * side) / sim.hz
				sim.tick()
			_check(sim.speed() > 12.5, "side %d, turning %d: %.1f" % [side, turning, sim.speed()])

	var sim := await _on_floor()
	sim.forward()
	sim.run(0.5)
	sim.cmd.jump = true
	for i in int(4.0 * sim.hz):
		var at := i / sim.hz
		sim.look_at_angle(-90.0 + 35.0 * sin(TAU * at / 1.4))
		sim.cmd.move = Vector2(-signf(cos(TAU * at / 1.4)), 1.0)
		sim.tick()
	_check(sim.speed() > 14.0, "swinging: %.1f" % sim.speed())


func test_hopping_without_pushing_adds_nothing() -> void:
	var sim := await _on_floor()
	sim.forward()
	sim.run(0.5)
	sim.cmd.move = Vector2.ZERO
	sim.cmd.jump = true
	_hop(sim, 3)
	_near(sim.speed(), 9.0, 0.05, "speed after three hops")


func test_a_low_ceiling_does_not_make_hopping_faster() -> void:
	var gains: Array[float] = []
	for ceiling: float in [10.0, 2.0]:
		var sim := await _on_floor()
		_block(Vector3(0, ceiling, 0), Vector3(200, 1, 20))
		await _settle()
		sim.forward()
		sim.run(0.5)
		sim.cmd.jump = true
		sim.run(1.5)
		gains.append(sim.speed() - 9.0)
	_check(gains[1] <= gains[0] * 1.2, "gained %.1f in the open, %.1f under a ceiling" % gains)


func test_holding_jump_hops_but_gives_no_edge_boost() -> void:
	var sim := await _on_ledge(3.0)
	sim.forward()
	sim.cmd.jump = true
	sim.run(3.0)
	_check(sim.count(Event.HOP) >= 1, "keeps hopping")
	_check(sim.edge_gain() == 0.0, "no free edge boost")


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


func test_forward_key_turns_you_in_the_air_and_builds_some_speed() -> void:
	var gains: Array[float] = []
	for keys in [Vector2(0, 1), Vector2(-1, 0)]:
		var sim := await _high_up()
		sim.s.velocity = Vector3.RIGHT * 10.0
		sim.cmd.move = keys
		_turn_while_running(sim, 80.0, 0.8)
		var heading := rad_to_deg(Vector3.RIGHT.angle_to(Vector3(sim.s.velocity.x, 0, sim.s.velocity.z)))
		_between(heading, 60.0, 90.0, "degrees turned")
		gains.append(sim.speed() - 10.0)
	_check(gains[0] > 0.8, "W gains speed too (%.1f)" % gains[0])
	_check(gains[1] > gains[0] * 1.3, "A or D alone gains more (%.1f)" % gains[1])


func test_forward_key_adds_nothing_without_turning() -> void:
	var sim := await _high_up()
	sim.s.velocity = Vector3.RIGHT * 14.0
	sim.forward()
	sim.run(1.0)
	_near(sim.speed(), 14.0, 0.01, "speed")


func test_turning_the_wrong_way_keeps_your_speed() -> void:
	var sim := await _high_up()
	sim.s.velocity = Vector3.RIGHT * 12.0
	sim.cmd.move = Vector2(1.0, 0.0)
	_turn_while_running(sim, 70.0, 0.67)
	_check(sim.speed() >= 11.9, "speed kept (%.1f)" % sim.speed())


func test_late_keys_still_gain_speed_while_hopping() -> void:
	# Swings the mouse from side to side, changing keys well after the turn.
	var sim := await _on_floor()
	sim.forward()
	sim.run(0.5)
	sim.cmd.jump = true
	var slowest := 9.0
	for i in int(4.0 * sim.hz):
		var at := i / sim.hz
		sim.look_at_angle(-90.0 + 35.0 * sin(TAU * at / 1.4))
		sim.cmd.move = Vector2(-signf(cos(TAU * (at - 0.25) / 1.4)), 0.0)
		sim.tick()
		slowest = minf(slowest, sim.speed())
	_check(sim.speed() > 12.0, "speed after four seconds (%.1f)" % sim.speed())
	_check(slowest > 8.9, "never slower than running (%.1f)" % slowest)


func test_strafe_keys_can_still_brake() -> void:
	var sim := await _high_up()
	sim.s.velocity = Vector3.RIGHT * 12.0
	# Looking to the side, one of the two keys points straight back.
	sim.look_at_angle(0.0)
	sim.cmd.move = Vector2(-1.0, 0.0)
	sim.run(0.3)
	_check(sim.speed() < 6.0, "slowed down to %.1f" % sim.speed())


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


func test_kick_goes_where_your_keys_point_if_you_like_that_better() -> void:
	# The wall is on the right, and you look along it. Straight away from it is to the left.
	for case: Array in [
		[Vector2(-1, 0), 90.0], [Vector2(-1, 1), 45.0], [Vector2(0, 1), 0.0], [Vector2(0, -1), 180.0],
		[Vector2.ZERO, 0.0],
	]:
		var sim := await _flying_at_wall()
		sim.cmd.kick_by_keys = true
		sim.cmd.latch = true
		sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 1.0)
		sim.run(0.2)
		sim.look_at_angle(0.0)
		sim.cmd.move = case[0]
		sim.press_jump()
		sim.tick()
		var heading := Vector3(sim.s.velocity.x, 0, sim.s.velocity.z).normalized()
		var wanted := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(case[1]))
		_check(sim.count(Event.KICK) == 1, "kicked")
		_check(heading.dot(wanted) > 0.92, "heads %d degrees to the left with the keys %s (%.2f)" % [case[1], case[0], heading.dot(wanted)])


func test_keys_into_the_wall_climb_it() -> void:
	var climbed := []
	for by_keys: bool in [true, false]:
		var sim := await _flying_at_wall()
		sim.cmd.kick_by_keys = by_keys
		sim.look_at_angle(0.0 if by_keys else -90.0)
		sim.cmd.move = Vector2.RIGHT if by_keys else Vector2.ZERO
		sim.run_until(func() -> bool: return sim.s.wall_time == 0.0, 1.0)
		var from := sim.s.position.y
		sim.press_jump()
		var top := from
		for i in 60:
			sim.tick()
			top = maxf(top, sim.s.position.y)
		climbed.append(top - from)
	_near(climbed[0], climbed[1], 0.05, "metres up, the same as when you look into it")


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


func test_a_wall_kick_always_takes_you_up() -> void:
	var plain := 0.0
	for pitch: float in [0.0, -30.0, -60.0, 40.0]:
		var sim := await _flying_at_wall()
		sim.look_at_angle(60.0, pitch)
		sim.run_until(func() -> bool: return sim.s.wall_time == 0.0, 1.0)
		var from := sim.s.position.y
		sim.press_jump()
		var top := from
		for i in 60:
			sim.tick()
			top = maxf(top, sim.s.position.y)
		_check(sim.count(Event.KICK) == 1, "kicked")
		if pitch == 0.0:
			plain = top - from
			_between(plain, 1.1, 1.5, "metres gained")
		elif pitch < 0.0:
			_near(top - from, plain, 0.05, "metres gained looking down %d degrees" % -pitch)
		else:
			_check(top - from > plain + 0.5, "looking up gains more: %.2f" % (top - from))


func test_a_wall_kick_on_the_way_up_adds_to_it() -> void:
	for facing: float in [90.0, -90.0]:
		for rising: float in [2.0, 8.0, 17.0]:
			var sim := await _flying_at_wall()
			sim.look_at_angle(facing)
			sim.run_until(func() -> bool: return sim.s.wall_time == 0.0, 1.0)
			sim.s.velocity.y = rising
			sim.press_jump()
			sim.tick()
			_check(sim.count(Event.KICK) == 1, "kicked")
			_check(sim.s.velocity.y > minf(rising + 1.0, 16.5), "from %.0f to %.1f m/s up" % [rising, sim.s.velocity.y])
			_check(sim.s.velocity.y < maxf(rising, 12.1), "but no endless climb (%.1f)" % sim.s.velocity.y)


func test_one_jump_and_one_kick_get_you_onto_a_balcony() -> void:
	var sim := await _on_floor()
	# A wall on the left, and a floor three metres up on the right.
	_block(Vector3(0, 0, -2.4), Vector3(12, 8, 1))
	_block(Vector3(0, 0, 3.0), Vector3(12, 3, 4))
	await _settle()
	sim.at(_origin() + Vector3(0, 0.01, -1.4), 180.0)
	sim.run(0.1)
	sim.press_jump()
	sim.run(0.3)
	sim.press_jump()
	sim.forward()
	_check(sim.run_until(sim.grounded, 1.5), "lands")
	_check(sim.count(Event.KICK) == 1, "after one kick")
	_near(sim.s.position.y - _origin().y, 3.0, 0.05, "metres up")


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
	_check(sim.count(Event.HOP) == 1 and sim.count(Event.KICK) == 0, "hops instead of kicking")


# --- Wall runs ------------------------------------------------------------


func test_jumping_along_a_wall_runs_on_it() -> void:
	var sim := await _along_a_wall()
	_check(_start_wall_run(sim), "starts running")
	var began := sim.s.position
	sim.run(1.0)
	_check(sim.s.mode == Mode.WALL_RUN, "still running after a second")
	_between(sim.speed(), 10.9, 11.1, "speed")
	_between(sim.s.position.y - began.y, -0.8, 1.4, "height gained")
	sim.run_until(func() -> bool: return sim.s.mode != Mode.WALL_RUN)
	_between(sim.s.position.x - began.x, 18.0, 25.0, "metres run")
	_check(sim.run_until(sim.grounded, 1.0), "then falls to the floor")
	_check(sim.count(Event.WALL_RUN) == 1, "without grabbing on again")


func test_a_wall_run_keeps_the_speed_you_arrive_with() -> void:
	var sim := await _along_a_wall()
	_check(_start_wall_run(sim, 16.0), "starts running")
	sim.run(0.3)
	_between(sim.speed(), 15.0, 16.1, "speed")


func test_hopping_beside_a_wall_does_not_grab_it() -> void:
	var sim := await _along_a_wall()
	sim.s.position.z = _origin().z - 0.8
	sim.forward()
	sim.cmd.jump = true
	sim.run(3.0)
	_check(sim.count(Event.WALL_RUN) == 0, "keeps hopping")
	_check(sim.count(Event.HOP) >= 3, "never stops hopping")


func test_no_wall_run_on_pillars_thin_edges_or_low_blocks() -> void:
	for case in [
		["pillar", Vector3(0, 0, -2), Vector3(3.2, 6, 3.2), ArenaBlock.Shape.PILLAR],
		["edge", Vector3(0, 1.6, -2), Vector3(20, 0.6, 3), ArenaBlock.Shape.BOX],
		["block", Vector3(0, 0, -2), Vector3(20, 1.5, 3), ArenaBlock.Shape.BOX],
	]:
		var sim := await _on_floor()
		_block(case[1], case[2], case[3])
		await _settle()
		sim.at(_origin() + Vector3(-6, 0.01, 1.2), -70.0)
		sim.forward()
		sim.run(0.2)
		sim.press_jump()
		sim.run(1.2)
		_check(sim.count(Event.WALL_RUN) == 0, "none on a %s" % case[0])


func test_a_wall_run_ends_when_you_stop_pushing() -> void:
	for ending in ["let go", "back", "away", "slide"]:
		var sim := await _along_a_wall()
		_check(_start_wall_run(sim), "starts running")
		sim.run(0.2)
		match ending:
			"let go": sim.cmd.move = Vector2.ZERO
			"back": sim.cmd.move = Vector2(0, -1)
			"away": sim.cmd.move = Vector2(1, 0)
			"slide": sim.hold_slide()
		sim.run(0.05)
		_check(sim.s.mode == Mode.AIR, "ends with: %s" % ending)


func test_the_same_wall_gives_no_second_run_but_another_does() -> void:
	var sim := await _along_a_wall(3.4)
	_check(_start_wall_run(sim), "starts running")
	sim.run(0.6)
	sim.look_at_angle(-90.0)
	sim.press_jump()
	sim.tick()
	_check(sim.count(Event.KICK) == 1, "jumps off")
	sim.look_at_angle(-110.0)
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.WALL_RUN, 1.0), "runs on the wall opposite")
	_check(sim.s.run_time < 0.1, "with a fresh start")

	sim = await _along_a_wall()
	_check(_start_wall_run(sim), "starts running")
	sim.run(0.6)
	sim.look_at_angle(-85.0)
	sim.press_jump()
	sim.run(0.2)
	sim.look_at_angle(-50.0)
	sim.run_until(func() -> bool: return sim.count(Event.WALL_RUN) == 2, 3.0)
	_check(sim.count(Event.KICK) == 1 and sim.s.run_time > 0.6, "goes on where it was on the same wall")
	sim.run_until(sim.grounded, 3.0)
	_between(sim.time, 2.0, 3.3, "seconds in all")


func test_jumping_off_a_wall_run_goes_where_you_look() -> void:
	var sim := await _along_a_wall()
	_check(_start_wall_run(sim, 13.0), "starts running")
	sim.run(0.3)
	sim.look_at_angle(-130.0)
	sim.press_jump()
	sim.tick()
	_check(sim.count(Event.KICK) == 1, "kicked off")
	_check(sim.speed() > 13.0, "faster than before (%.1f)" % sim.speed())
	var heading := Vector3(sim.s.velocity.x, 0, sim.s.velocity.z).normalized()
	_check(heading.dot(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-130.0))) > 0.99, "towards the view")


func test_a_wall_run_off_the_end_of_a_wall() -> void:
	# Running straight off keeps the speed. A jump right at the corner is an edge boost.
	for timed in [false, true]:
		var sim := await _along_a_wall(0.0, 12.0)
		_check(_start_wall_run(sim), "starts running")
		var corner := _origin().x - 40.0 + 12.0
		sim.run_until(func() -> bool: return sim.s.position.x > corner - 0.2)
		_check(sim.s.mode == Mode.WALL_RUN, "reaches the end")
		if timed:
			sim.press_jump()
		sim.run(0.2)
		if timed:
			_check(sim.edge_gain() > 3.0, "edge boost of %.1f" % sim.edge_gain())
		else:
			_check(sim.s.mode == Mode.AIR and sim.speed() > 10.8, "flies on at %.1f" % sim.speed())


func test_grabbing_during_a_wall_run_latches() -> void:
	var sim := await _along_a_wall()
	_check(_start_wall_run(sim), "starts running")
	sim.run(0.2)
	sim.cmd.latch = true
	sim.run(0.4)
	_check(sim.s.mode == Mode.LATCH and sim.speed() < 0.5, "stops and hangs on")


# --- Dashes and stamina ---------------------------------------------------


func test_a_dash_goes_where_the_keys_point() -> void:
	var sim := await _high_up()
	for try: Array in [
			# keys, facing, looking up, and which way that is
			[Vector2(0, 1), -90.0, 0.0, Vector3.RIGHT], [Vector2(0, -1), -90.0, 60.0, Vector3.LEFT],
			[Vector2(1, 0), 0.0, -80.0, Vector3.RIGHT], [Vector2(-1, 0), 0.0, 20.0, Vector3.LEFT],
			[Vector2(1, 1), 0.0, 85.0, Vector3(1, 0, -1)], [Vector2(-1, -1), 0.0, -30.0, Vector3(-1, 0, 1)],
			[Vector2.ZERO, 0.0, 0.0, Vector3.FORWARD], [Vector2.ZERO, 180.0, 70.0, Vector3.BACK]]:
		sim.at(_origin() + Vector3.UP * 60.0)
		sim.s.velocity = Vector3(8, -6, 0)
		sim.look_at_angle(try[1], try[2])
		sim.cmd.move = try[0]
		var from := sim.s.position
		sim.press_dash()
		sim.run(sim.mover.tuning.dash_time)
		var way := sim.s.position - from
		_check(sim.count(Event.DASH) == 1, "dashes")
		_check(way.normalized().dot(try[3].normalized()) > 0.999, "keys %v, facing %.0f: %v" % [try[0], try[1], way])
		_near(way.length(), sim.mover.tuning.dash_length, 0.05, "metres")
		_near(way.y, 0.0, 0.01, "metres up, looking %.0f degrees up" % try[2])


func test_nothing_changes_a_dash_on_its_way() -> void:
	var sim := await _high_up()
	sim.cmd.move = Vector2.RIGHT
	var from := sim.s.position
	sim.press_dash()
	sim.tick()
	sim.cmd.move = Vector2.UP
	sim.look_at_angle(70.0, 50.0)
	sim.run(sim.mover.tuning.dash_time)
	_near(sim.s.position.z - from.z, sim.mover.tuning.dash_length, 0.1, "metres to the right of where you looked")
	_near(sim.s.position.x, from.x, 0.05, "and nowhere else")


func test_a_dash_is_as_long_at_any_tick_rate() -> void:
	for hz: float in [60.0, 120.0, 250.0]:
		var sim := await _high_up()
		sim.hz = hz
		var from := sim.s.position.x
		sim.press_dash()
		sim.run_until(func() -> bool: return sim.time > 0.0 and sim.s.dash_left <= 0.0, 1.0)
		_near(sim.s.position.x - from, sim.mover.tuning.dash_length, 0.05, "metres at %.0f ticks a second" % hz)


func test_you_dash_once_until_you_land_again() -> void:
	var sim := await _high_up()
	for i in 3:
		sim.s.stamina = 1.0
		sim.press_dash()
		sim.run(0.25)
	_check(sim.count(Event.DASH) == 1, "one dash in the air (%d)" % sim.count(Event.DASH))
	sim.at(_origin() + Vector3.UP * 0.5)
	sim.run_until(sim.grounded)
	sim.s.stamina = 1.0
	sim.press_jump()
	sim.run(0.1)
	sim.press_dash()
	sim.run(0.25)
	_check(sim.count(Event.DASH) == 1, "another one after landing")

	# Hanging on a wall is not landing.
	sim = await _flying_at_wall()
	sim.cmd.latch = true
	sim.press_dash()
	sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 1.0)
	sim.look_at_angle(90.0)
	sim.s.stamina = 1.0
	sim.press_dash()
	sim.run(0.3)
	_check(sim.count(Event.DASH) == 1, "none from the wall after one in the air")


func test_a_dash_pressed_just_before_landing_still_comes() -> void:
	var sim := await _on_floor()
	sim.press_jump()
	sim.run(0.1)
	sim.press_dash()
	sim.run(0.2)
	sim.run_until(func() -> bool: return sim.s.velocity.y < 0.0 and sim.s.position.y - _origin().y < 0.3)
	sim.cmd.move = Vector2.RIGHT
	sim.press_dash()
	sim.tick()
	sim.cmd.move = Vector2.LEFT
	sim.run(0.1)
	_check(sim.count(Event.DASH) == 2, "on landing")
	_check(sim.s.velocity.z > 20.0, "the way of the keys at the press (%v)" % sim.s.velocity)


func test_dashing_keeps_your_speed_and_adds_a_little() -> void:
	for before: float in [0.0, 9.0, 14.0, 21.0, 30.0]:
		var sim := await _high_up()
		sim.s.velocity = Vector3(0, 0, before)
		sim.press_dash()
		sim.run(sim.mover.tuning.dash_time + 0.02)
		var tuning := sim.mover.tuning
		var least := maxf(before, tuning.run_speed)
		_near(sim.speed(), least + tuning.dash_boost * tuning.headroom(least), 0.1, "speed after a turn at %.0f m/s" % before)
		_check(sim.s.velocity.x > sim.speed() * 0.99, "all of it the new way")


func test_a_dash_stops_a_fall_and_a_climb() -> void:
	var sim := await _high_up()
	for before: float in [-30.0, 8.0]:
		sim.at(_origin() + Vector3.UP * 60.0)
		sim.s.velocity = Vector3(0, before, 0)
		sim.press_dash()
		sim.run(sim.mover.tuning.dash_time + 0.02)
		_between(sim.s.velocity.y, -1.0, 0.0, "falling speed after %.0f" % before)


func test_a_dash_on_the_ground_stays_on_it() -> void:
	for pitch: float in [0.0, -70.0, 45.0, 85.0]:
		var sim := await _on_floor()
		_block(Vector3(3, 0, 0), Vector3(3, 0.3, 10))
		await _settle()
		sim.look_at_angle(-90.0, pitch)
		sim.press_dash()
		sim.run(sim.mover.tuning.dash_time)
		_check(sim.grounded(), "on the ground looking %.0f degrees up" % pitch)
		_near(sim.s.position.x, sim.mover.tuning.dash_length, 0.1, "metres, over a step")
	var sim := await _on_floor()
	_block(Vector3(6, 0, 0), Vector3(10, 4, 6), ArenaBlock.Shape.RAMP)
	await _settle()
	sim.at(_origin() + Vector3(0.0, 0.01, 0))
	sim.press_dash()
	sim.run(sim.mover.tuning.dash_time)
	_check(sim.grounded() and sim.s.position.y - _origin().y > 1.0, "up a ramp, to a height of %.1f m" % (sim.s.position.y - _origin().y))


func test_a_dash_off_a_wall_goes_along_it_or_away_from_it() -> void:
	for try: Array in [
			# keys while facing the wall at a slant, and which way that takes you
			[Vector2(0, -1), Vector3(-1, 0, -0.5)], [Vector2(0, 1), Vector3(0, 0, 1)], [Vector2(1, 0), Vector3(-0.5, 0, 1)]]:
		var sim := await _flying_at_wall()
		sim.cmd.latch = true
		sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 1.0)
		sim.run(0.1)
		sim.cmd.latch = false
		sim.look_at_angle(rad_to_deg(atan2(-1.0, -0.5)))
		sim.cmd.move = try[0]
		var from := sim.s.position
		sim.press_dash()
		sim.run(sim.mover.tuning.dash_time)
		var way := sim.s.position - from
		_check(sim.count(Event.DASH) == 1 and way.normalized().dot(try[1].normalized()) > 0.99, "keys %v: %v" % [try[0], way])
		_near(way.length(), sim.mover.tuning.dash_length, 0.1, "metres")

	var sim := await _flying_at_wall()
	sim.cmd.latch = true
	sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 1.0)
	sim.press_dash()
	sim.run(0.2)
	_check(sim.count(Event.DASH) == 0 and sim.s.mode == Mode.LATCH, "straight into it there is none, and it costs nothing")


func test_a_jump_during_a_dash_comes_right_after() -> void:
	var sim := await _on_floor()
	sim.press_dash()
	sim.tick()
	sim.press_jump()
	sim.run(sim.mover.tuning.dash_time + 0.03)
	_check(sim.count(Event.JUMP) + sim.count(Event.HOP) == 1, "jumps")
	_check(sim.s.position.x > sim.mover.tuning.dash_length - 0.1, "but not before the end (%.1f m)" % sim.s.position.x)
	_check(sim.speed() < 12.0, "and does not take the dash along (%.1f m/s)" % sim.speed())


func test_dashing_at_a_wall_can_grab_it() -> void:
	var sim := await _flying_at_wall(9.0)
	sim.cmd.latch = true
	sim.press_dash()
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 0.2), "grabs it")
	sim.look_at_angle(90.0)
	sim.run(0.05)
	sim.press_jump()
	sim.run(0.05)
	_check(sim.count(Event.KICK) == 1, "and kicks off")
	_between(sim.speed(), 11.0, 14.5, "speed, without the dash's own")


func test_a_dash_into_a_wall_is_no_harder_than_a_run() -> void:
	var sim := await _flying_at_wall(9.0)
	sim.press_dash()
	sim.run(0.4)
	_check(sim.count(Event.BUMP) == 1, "one bump")
	_between(sim.amount(Event.BUMP), 8.0, 13.0, "speed lost")


func test_pads_still_work_during_a_dash() -> void:
	for kind: ArenaPad.Kind in [ArenaPad.Kind.JUMP, ArenaPad.Kind.SPEED]:
		var sim := await _on_floor()
		_pad(Vector3(2.5, 0, 0), kind)
		await _settle()
		sim.press_dash()
		sim.run(0.3)
		if kind == ArenaPad.Kind.JUMP:
			_check(sim.count(Event.JUMP_PAD) == 1 and sim.s.velocity.y > 8.0, "throws you up")
			_check(sim.s.dashes_left == 1, "with a new dash")
			_between(sim.speed(), 9.0, 12.0, "speed")
		else:
			_check(sim.amount(Event.SPEED_TILE) > 5.0, "adds %.1f m/s" % sim.amount(Event.SPEED_TILE))


func test_stamina_comes_back_slowly_and_not_by_landing() -> void:
	var sim := await _on_floor()
	var tuning := sim.mover.tuning
	for i in 2:
		sim.press_dash()
		sim.run(0.25)
	var left := sim.s.stamina
	_check(sim.count(Event.DASH) == 2 and left < 0.1, "two dashes use it up (%.2f)" % left)
	sim.press_jump()
	sim.run(0.2)
	sim.run_until(sim.grounded)
	_check(sim.s.stamina < 0.3, "landing does not bring it back (%.2f)" % sim.s.stamina)
	sim.press_dash()
	sim.run(0.2)
	_check(sim.count(Event.DASH) == 2, "too little for a third")
	sim.run_until(func() -> bool: return sim.s.stamina >= 1.0, 20.0)
	_near(sim.time, tuning.stamina_refill + 0.5, 0.4, "seconds until it is full")


func test_hanging_and_wall_runs_use_stamina() -> void:
	var sim := await _flying_at_wall()
	sim.s.position.y += 5.0
	sim.cmd.latch = true
	sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 1.0)
	var tuning := sim.mover.tuning
	sim.run(tuning.latch_time * 0.5)
	_near(sim.s.stamina, 0.5, 0.02, "left after half the time on a wall")
	sim.run(tuning.latch_time)
	_check(sim.s.stamina == 0.0 and sim.s.velocity.y < -1.0, "then you slip")
	sim.cmd.latch = false
	sim.run(0.2)
	sim.cmd.latch = true
	sim.run(0.1)
	_check(sim.s.mode == Mode.AIR, "too tired to grab it again")

	sim = await _along_a_wall()
	sim.at(_origin() + Vector3(-38, 5, 0))
	_check(_start_wall_run(sim), "starts running")
	sim.run_until(func() -> bool: return sim.s.mode != Mode.WALL_RUN, 6.0)
	_near(sim.time, tuning.wall_run_time, 0.3, "seconds on the wall")
	_check(sim.s.stamina < 0.05, "until there is none left")


# --- Pads -----------------------------------------------------------------


func test_a_jump_pad_throws_you_up_and_keeps_your_speed() -> void:
	for approach in ["walk", "hop", "land with jump held", "slide", "fall on it"]:
		var sim := await _on_floor()
		_pad(Vector3(8, 0, 0), ArenaPad.Kind.JUMP)
		await _settle()
		sim.forward()
		if approach == "fall on it":
			sim.at(_origin() + Vector3(8, 9, 0))
		elif approach == "land with jump held":
			sim.at(_origin() + Vector3(8, 1, 0))
			sim.cmd.jump = true
		elif approach == "hop":
			# Passes 0.4 m above the near edge, on the way down.
			sim.at(_origin() + Vector3(5.6, 1.0, 0))
			sim.forward()
			sim.s.velocity = Vector3(12, -2, 0)
		if approach == "slide":
			sim.run(0.4)
			sim.hold_slide()
		var before := [0.0]
		_check(sim.run_until(func() -> bool:
			if sim.count(Event.JUMP_PAD) == 0:
				before[0] = sim.speed()
			return sim.count(Event.JUMP_PAD) > 0, 3.0), "%s: it works" % approach)
		_near(sim.speed(), before[0], 0.3, "%s: speed along the floor" % approach)

		var top := 0.0
		while sim.s.velocity.y > 0.0:
			sim.tick()
			top = maxf(top, sim.s.position.y)
		_near(top, sim.mover.tuning.pad_height, 0.12, "%s: metres up" % approach)
		_check(sim.count(Event.JUMP_PAD) == 1, "%s: works once" % approach)


func test_a_jump_pad_gives_back_kicks_and_grabs() -> void:
	var sim := await _on_floor()
	_pad(Vector3(0, 0, 0), ArenaPad.Kind.JUMP)
	await _settle()
	sim.at(_origin() + Vector3(0, 3, 0))
	sim.s.kicks_left = 0
	sim.s.dashes_left = 0
	sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 0)
	_check(sim.s.kicks_left == sim.mover.tuning.wall_kicks, "wall kicks")
	_check(sim.s.dashes_left == sim.mover.tuning.air_dashes, "and the dash")
	_check(sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 1), "throws you again when you come back")


func test_a_speed_tile_pushes_the_way_you_go() -> void:
	for facing: float in [-90.0, 90.0, 0.0, -45.0]:
		var sim := await _on_floor()
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(facing))
		_pad(ahead * -18.0, ArenaPad.Kind.SPEED, Vector2(4, 3))
		await _settle()
		sim.at(_origin() + ahead * -25.0 + Vector3.UP * 0.01, facing)
		sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.SPEED_TILE) > 0, 2.0), "it works")
		_near(sim.speed(), 9.0 + sim.mover.tuning.tile_boost, 0.1, "speed on the tile")
		_check(sim.s.velocity.normalized().dot(ahead) > 0.999, "straight ahead")
		sim.run(sim.mover.tuning.tile_glide * 0.9)
		_near(sim.speed(), 9.0 + sim.mover.tuning.tile_boost, 0.1, "speed while it still glides")
		sim.run(1.5)
		_near(sim.speed(), 9.0, 0.5, "speed long after it")
		_check(sim.count(Event.SPEED_TILE) == 1, "works once")


func test_a_speed_tile_carries_a_slide_and_never_passes_the_soft_cap() -> void:
	var sim := await _on_floor()
	_pad(Vector3(8, 0, 0), ArenaPad.Kind.SPEED, Vector2(4, 3))
	await _settle()
	sim.forward()
	sim.run(0.4)
	sim.hold_slide()
	sim.run_until(func() -> bool: return sim.count(Event.SPEED_TILE) > 0)
	var fast := sim.speed()
	sim.run(sim.mover.tuning.tile_glide * 0.9)
	_near(sim.speed(), fast, 0.1, "sliding on at full speed")

	sim.at(_origin() + Vector3(0, 0.01, 0))
	sim.forward()
	sim.run(0.1)
	sim.s.velocity = Vector3(21.5, 0, 0)
	sim.run_until(func() -> bool: return sim.count(Event.SPEED_TILE) > 0)
	_check(sim.speed() <= sim.mover.tuning.soft_cap + 0.01, "at most the soft cap (%.1f)" % sim.speed())


func test_a_speed_tile_waits_until_you_move() -> void:
	var sim := await _on_floor()
	_pad(Vector3(0, 0, 0), ArenaPad.Kind.SPEED)
	await _settle()
	sim.run(0.5)
	_check(sim.count(Event.SPEED_TILE) == 0, "nothing while you stand on it")
	sim.look_at_angle(0.0)
	sim.forward()
	sim.run(0.1)
	_check(sim.count(Event.SPEED_TILE) == 1, "a push as soon as you go")
	_check(sim.s.velocity.z < -8.0, "the way you want (%.1f)" % sim.s.velocity.z)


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
		gains[left] = sim.edge_gain()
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
	_near(sim.edge_gain(), 5.0, 0.01, "boost")


func test_edge_boost_needs_a_real_drop() -> void:
	var sim := await _running()
	sim.press_jump()
	sim.tick()
	_check(sim.edge_gain() == 0.0, "not on flat ground")

	sim = await _on_ledge(0.6)
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 10.0)
	sim.press_jump()
	sim.tick()
	_check(sim.edge_gain() == 0.0, "not on a low kerb")

	sim = await _on_ledge(4.0)
	_block(Vector3(15.5, 0, 0), Vector3(11, 4, 8), ArenaBlock.Shape.RAMP, 180.0)
	await _settle()
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 9.9)
	sim.press_jump()
	sim.tick()
	_check(sim.edge_gain() == 0.0, "not at the top of a ramp down")


func test_edge_boost_stacks_with_a_slide_jump() -> void:
	var sim := await _on_ledge(3.0)
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 6.0)
	sim.hold_slide()
	sim.run_until(func() -> bool: return sim.s.position.x > _origin().x + 10.0)
	sim.press_jump()
	sim.tick()
	_check(sim.count(Event.SLIDE_JUMP) == 1 and sim.edge_gain() > 0.0, "both boosts")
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
		gains[at] = sim.edge_gain()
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
		_pad(Vector3((i % 6) * 7.0 - 13.5, 0, (i / 6) * 7.0 - 6.5), i % 2 as ArenaPad.Kind)
		var where := Vector3((i % 6) * 7.0 - 17.0, 0, (i / 6) * 7.0 - 10.0)
		_block(where, Vector3(2.0 + i % 3, 0.4 + (i * 7 % 5), 2.0 + i % 4),
				[ArenaBlock.Shape.BOX, ArenaBlock.Shape.RAMP, ArenaBlock.Shape.PILLAR][i % 3], i * 35.0)
	await _settle()
	return sim


func _turn_while_running(sim: Sim, degrees: float, seconds: float) -> void:
	var ticks := roundi(seconds * sim.hz)
	for i in ticks:
		sim.cmd.yaw += deg_to_rad(degrees) / ticks
		sim.tick()
