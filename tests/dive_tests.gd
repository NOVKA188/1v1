extends "res://tests/test_case.gd"
## The dash straight down, and how the karambit in hand makes you faster.


func test_a_dash_down_goes_as_far_as_any_dash_and_keeps_your_speed() -> void:
	var sim := await _high_up()
	for flat: float in [0.0, 9.0, 18.0]:
		for up: float in [8.0, 0.0, -10.0]:
			sim.at(_origin() + Vector3.UP * 60.0)
			sim.s.velocity = Vector3(flat, up, 0)
			sim.forward()
			var from := sim.s.position
			sim.press_dive()
			sim.run(sim.mover.tuning.dash_time)
			_check(sim.count(Event.DIVE) == 1, "dashes")
			_near(from.y - sim.s.position.y, sim.mover.tuning.dash_length, 0.05, "metres down at %.0f m/s" % flat)
			_near(sim.speed(), flat, 0.01, "speed over the ground")


func test_a_dash_down_is_as_long_at_any_tick_rate() -> void:
	var sim := await _high_up()
	for hz: float in [60.0, 120.0, 250.0]:
		sim.at(_origin() + Vector3.UP * 60.0)
		sim.hz = hz
		var from := sim.s.position.y
		sim.press_dive()
		sim.run_until(func() -> bool: return sim.time > 0.0 and sim.s.dash_left <= 0.0, 1.0)
		_near(from - sim.s.position.y, sim.mover.tuning.dash_length, 0.05, "metres at %.0f ticks a second" % hz)


func test_a_dash_down_costs_the_same_stamina_but_not_your_dash() -> void:
	var sim := await _high_up()
	var tuning := sim.mover.tuning
	sim.press_dive()
	sim.tick()
	_near(sim.s.stamina, 1.0 - tuning.dash_cost, 0.001, "stamina left")
	_check(sim.s.dashes_left == tuning.air_dashes, "the dash of this flight is still there")
	sim.run(0.2)
	sim.press_dash()
	sim.run(0.2)
	_check(sim.count(Event.DASH) == 1 and sim.s.velocity.y > -4.0, "and stops the fall")

	sim.at(_origin() + Vector3.UP * 60.0)
	sim.press_dash()
	sim.run(0.05)
	sim.press_dive()
	sim.run(0.2)
	_check(sim.count(Event.DIVE) == 1 and sim.s.velocity.y <= -tuning.dive_speed, "it also works during and after a dash")
	_near(sim.speed(), 11.0, 0.1, "with the speed that lasts")

	sim.at(_origin() + Vector3.UP * 60.0)
	sim.s.stamina = tuning.dash_cost - 0.05
	sim.press_dive()
	sim.tick()
	_check(sim.count(Event.DIVE) == 0 and sim.s.stamina > tuning.dash_cost - 0.06, "too little stamina: nothing happens")


func test_on_the_ground_there_is_no_dash_down() -> void:
	var sim := await _on_floor()
	sim.forward()
	sim.run(0.5)
	sim.hold_slide()
	sim.press_dive()
	sim.run(0.1)
	_check(sim.count(Event.DIVE) == 0 and sim.s.stamina == 1.0, "and it costs nothing")
	_check(sim.s.mode == Mode.SLIDE, "the slide goes on")


func test_you_go_on_falling_fast_until_you_land() -> void:
	var sim := await _on_floor()
	var tuning := sim.mover.tuning
	for height: float in [1.0, 4.0, 14.0]:
		sim.at(_origin() + Vector3.UP * height)
		sim.press_dive()
		sim.run_until(sim.grounded, 2.0)
		_check(sim.time < height / tuning.dive_speed, "down from %.0f m in %.2f s" % [height, sim.time])
		var fallen := maxf(height - tuning.dash_length, 0.0)
		_near(sim.amount(Event.LAND), sqrt(tuning.dive_speed ** 2 + 2.0 * tuning.gravity * fallen), 0.4, "speed of the landing")
		_check(sim.s.dash_left == 0.0 and not sim.s.diving, "and then it is over")


func test_a_dash_down_into_a_slide_gives_speed() -> void:
	var gained := {}
	for dives: bool in [false, true]:
		var sim := await _on_floor()
		sim.forward()
		sim.run(0.5)
		sim.press_jump()
		sim.run(0.3)
		sim.hold_slide()
		if dives:
			sim.press_dive()
		sim.run_until(sim.grounded, 1.0)
		sim.run(0.02)
		_check(sim.s.mode == Mode.SLIDE, "slides on")
		gained[dives] = sim.speed() - 9.0
	_between(gained[true] - gained[false], 2.5, 4.5, "m/s more than after a plain jump")


## Even somebody who never runs out of stamina.
func test_dashing_down_again_and_again_never_passes_the_soft_cap() -> void:
	var sim := await _on_floor()
	var tuning := sim.mover.tuning
	tuning.stamina_refill = 0.5
	var top := 0.0
	var sum := 0.0
	sim.forward()
	sim.run(0.5)
	while sim.time < 60.0:
		sim.s.position.x = _origin().x + fposmod(sim.s.position.x - _origin().x + 60.0, 120.0) - 60.0
		if sim.grounded() and sim.s.land_time > 0.15:
			sim.press_jump()
		elif not sim.grounded() and sim.s.air_time > 0.2 and sim.s.velocity.y > -5.0:
			sim.hold_slide(false)
			sim.hold_slide()
			sim.press_dive()
		sim.tick()
		top = maxf(top, sim.speed())
		sum += sim.speed() / sim.hz
	_check(sim.count(Event.DIVE) > 60, "%d times" % sim.count(Event.DIVE))
	_between(top, 15.0, tuning.soft_cap, "top speed, on average %.1f" % (sum / 60.0))


func test_a_dash_down_lets_go_of_walls() -> void:
	var sim := await _on_floor()
	_block(Vector3(6, 0, 0), Vector3(1, 14, 30))
	await _settle()
	sim.at(_origin() + Vector3(4, 11, 0))
	sim.s.velocity = Vector3(8, 0, 0)
	sim.cmd.latch = true
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 1.0), "hangs on the wall")
	var from := sim.s.position.y
	sim.press_dive()
	sim.run(sim.mover.tuning.dash_time)
	_near(from - sim.s.position.y, sim.mover.tuning.dash_length, 0.1, "metres down along it")
	sim.run(0.3)
	_check(sim.s.mode == Mode.LATCH, "whoever goes on holding the key grabs it again")

	sim = await _along_a_wall()
	sim.at(_origin() + Vector3(-38, 6, 0))
	_check(_start_wall_run(sim), "runs along a wall")
	sim.press_dive()
	sim.run(0.1)
	_check(sim.s.mode == Mode.AIR and sim.s.diving and sim.speed() > 8.0, "goes down with that speed")
	sim.at(_origin() + Vector3(-38, 12, 0))
	_check(_start_wall_run(sim), "runs along it again")
	var runs := sim.count(Event.WALL_RUN)
	sim.press_dive()
	sim.run_until(sim.grounded, 2.0)
	_check(sim.count(Event.WALL_RUN) == runs and sim.amount(Event.LAND) > 20.0, "no new wall run stops the fall")


func test_one_dash_down_is_enough_for_one_fall() -> void:
	var sim := await _high_up()
	for i in 5:
		sim.press_dive()
		sim.run(0.25)
	_check(sim.count(Event.DIVE) == 1 and sim.s.stamina >= 0.5, "more of them cost nothing")
	sim.press_dash()
	sim.run(0.2)
	sim.s.stamina = 1.0
	sim.press_dive()
	sim.tick()
	_check(sim.count(Event.DIVE) == 2, "after a dash there can be another")


func test_pads_catch_a_dash_down() -> void:
	var sim := await _on_floor()
	_pad(Vector3(0, 0, 0), ArenaPad.Kind.JUMP)
	_pad(Vector3(20, 0, 0), ArenaPad.Kind.SPEED, Vector2(6, 6))
	await _settle()
	for height: float in [2.0, 9.0]:
		sim.at(_origin() + Vector3.UP * height)
		sim.press_dive()
		sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 0, 1.0)
		var top := 0.0
		for i in 120:
			sim.tick()
			top = maxf(top, sim.s.position.y - _origin().y)
		_near(top, sim.mover.tuning.pad_height, 0.1, "metres up again after %.0f m" % height)

	sim.at(_origin() + Vector3(19, 4, 0))
	sim.s.velocity = Vector3(9, 0, 0)
	sim.press_dive()
	sim.run_until(sim.grounded, 1.0)
	_check(sim.amount(Event.SPEED_TILE) > 5.0 and sim.speed() > 15.0, "a speed tile pushes on (%.1f)" % sim.speed())


func test_a_dash_down_onto_a_ramp_gives_no_more_than_the_fall_that_lasts() -> void:
	var sim := await _on_floor()
	_block(Vector3(0, 0, 0), Vector3(12, 5, 8), ArenaBlock.Shape.RAMP)
	await _settle()
	var after := {}
	for dives: bool in [false, true]:
		sim.at(_origin() + Vector3(1, 6, 0))
		sim.s.velocity = Vector3(0, 0 if dives else -sim.mover.tuning.dive_speed, 0)
		if dives:
			sim.press_dive()
		sim.run_until(sim.grounded, 1.0)
		after[dives] = sim.s.velocity.length()
	_between(after[true], after[false] * 0.7, after[false], "speed on the ramp")


func test_a_dash_down_stops_at_a_thin_floor() -> void:
	var sim := await _on_floor()
	_block(Vector3(0, 3, 0), Vector3(6, 0.1, 6))
	await _settle()
	sim.at(_origin() + Vector3.UP * 30.0)
	sim.s.velocity.y = -40.0
	sim.press_dive()
	sim.run_until(sim.grounded, 2.0)
	_near(sim.s.position.y - _origin().y, 3.1, 0.02, "height of the landing")


func test_a_dash_down_past_a_ledge_lands_on_it_or_slips_off() -> void:
	var sim := await _on_floor()
	_block(Vector3(0, 0, 0), Vector3(6, 4, 6))
	await _settle()
	for i in 12:
		var side := 2.7 + i * 0.07
		sim.at(_origin() + Vector3(side, 9, 0))
		sim.press_dive()
		sim.run_until(sim.grounded, 2.0)
		sim.run(0.2)
		var height := sim.s.position.y - _origin().y
		_check(sim.grounded() and minf(absf(height), absf(height - 4.0)) < 0.05, "%.2f m from the middle: stands at %.2f m" % [side, height])
		_check(height > 1.0 or sim.s.position.x - _origin().x > 3.0 + PlayerMover.RADIUS - 0.05, "and not inside the block")


func test_dashing_down_on_one_spot_still_counts_as_camping() -> void:
	var sim := await _on_floor()
	var watch := CampWatch.new()
	var rules := MatchRules.new()
	while sim.time < 9.0:
		sim.s.stamina = 1.0
		if sim.grounded():
			sim.press_jump()
		elif sim.s.velocity.y < 2.0:
			sim.press_dive()
		sim.tick()
		watch.step(sim.s.position, sim.s.flat_speed(), sim.mover.tuning.run_speed, rules.reveal_circle, 1.0 / sim.hz)
	_check(sim.count(Event.DIVE) > 10, "%d times" % sim.count(Event.DIVE))
	_near(watch.stayed, 9.0, 0.1, "seconds in one spot")


func test_a_jump_pressed_on_the_way_down_comes_right_after_the_landing() -> void:
	var sim := await _on_floor()
	sim.at(_origin() + Vector3.UP * 3.0)
	sim.press_dive()
	sim.tick()
	sim.press_jump()
	sim.run(sim.mover.tuning.dash_time + 0.03)
	_check(sim.count(Event.LAND) == 1 and sim.count(Event.JUMP) + sim.count(Event.HOP) == 1, "jumps")


# --- The key ----------------------------------------------------------------


func test_two_quick_presses_off_the_ground_count() -> void:
	for try: Array in [
			# seconds between the two, first and second in the air, and whether it counts
			[0.05, true, true, true], [0.28, true, true, true], [0.35, true, true, false],
			[0.1, false, true, false], [0.1, false, false, false]]:
		var key := DoublePress.new()
		_check(not key.step(true, try[1], 0.01), "one press is not enough")
		for i in roundi(try[0] * 100.0) - 1:
			_check(not key.step(false, try[1], 0.01), "waiting")
		_check(key.step(true, try[2], 0.01) == try[3], "two presses: %s" % [try])
		_check(not (try[3] and key.step(true, true, 0.01)), "a third one starts over")


## They press it once for every hop, at any moment of it.
func test_slide_hoppers_never_dash_down() -> void:
	for ceiling: float in [0.0, 2.1]:
		var sim := await _on_floor()
		if ceiling > 0.0:
			_block(Vector3(0, ceiling, 0), Vector3(200, 1, 20))
			await _settle()
		for moment: float in [0.0, 0.05, 0.12, 0.3, 0.5]:
			var key := DoublePress.new()
			sim.at(_origin() + Vector3(-60, 0.01, 0))
			sim.forward()
			sim.cmd.jump = true
			var hops := 0
			while hops < 12 and sim.time < 12.0:
				sim.s.position.x = _origin().x - 60.0
				var before := sim.count(Event.HOP) + sim.count(Event.JUMP) + sim.count(Event.SLIDE_JUMP)
				var pressed := not sim.grounded() and sim.s.air_time >= moment and not sim.cmd.slide
				if pressed or sim.grounded():
					sim.hold_slide(pressed)
				_check(not key.step(sim.cmd.slide_pressed, not sim.grounded(), 1.0 / sim.hz), "pressed %.2f s after every jump" % moment)
				sim.tick()
				hops += sim.count(Event.HOP) + sim.count(Event.JUMP) + sim.count(Event.SLIDE_JUMP) - before
			_check(hops == 12, "%d hops" % hops)


# --- Faster with the karambit -----------------------------------------------


func test_the_karambit_in_hand_makes_you_run_faster() -> void:
	var sim := await _on_floor()
	var tuning := sim.mover.tuning
	sim.forward()
	sim.run(0.5)
	_near(sim.speed(), tuning.run_speed, 0.05, "speed with a gun")
	sim.cmd.light = true
	var most := _biggest_change(sim, 0.6)
	_near(sim.speed(), tuning.run_speed * tuning.blade_speed, 0.05, "with the karambit")
	_check(most < 0.15, "it comes smoothly (at most %.2f m/s in a tick)" % most)
	sim.cmd.light = false
	most = _biggest_change(sim, 0.2)
	_check(sim.speed() > tuning.run_speed + 0.3 and most < 0.15, "and fades with a gun (%.1f)" % sim.speed())
	sim.run(1.5)
	_near(sim.speed(), tuning.run_speed, 0.15, "until you run as fast as before")

	sim.cmd.light = true
	sim.hold_slide()
	sim.run(3.0)
	_near(sim.speed(), tuning.crouch_speed * tuning.blade_speed, 0.05, "crouched")


func test_the_karambit_in_hand_raises_the_limits_of_hops_and_slides() -> void:
	var top := {}
	for light: bool in [false, true]:
		var sim := await _on_floor()
		sim.cmd.light = light
		sim.forward()
		sim.cmd.jump = true
		sim.run_until(func() -> bool:
			sim.s.position.x = _origin().x
			return sim.time > 14.0, 15.0)
		top[light] = sim.speed()
	var tuning := MoveTuning.new()
	_between(top[false], tuning.hop_cap - 1.0, tuning.hop_cap + 0.1, "hopping with a gun")
	_between(top[true], tuning.hop_cap * tuning.blade_speed - 1.2, tuning.hop_cap * tuning.blade_speed + 0.1, "with the karambit")
	_check(tuning.slide_headroom(17.0) == 0.0 and tuning.slide_headroom(17.0, tuning.blade_speed) > 0.2, "slides still push at 17 m/s")
	_check(tuning.slide_headroom(tuning.soft_cap, 2.0) == 0.0 and tuning.hop_headroom(tuning.soft_cap, 2.0) == 0.0, "but nothing passes the soft cap")


func _biggest_change(sim: Sim, seconds: float) -> float:
	var most := 0.0
	for i in roundi(seconds * sim.hz):
		var before := sim.speed()
		sim.tick()
		most = maxf(most, absf(sim.speed() - before))
	return most
