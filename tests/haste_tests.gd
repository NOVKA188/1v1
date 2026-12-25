extends "res://tests/fight_case.gd"
## Being faster for a while, as the ability Overdrive makes you: on your feet, through the
## air and with your guns.

const HASTE := 1.25


func test_you_run_and_crouch_faster_and_it_fades_afterwards() -> void:
	var sim := await _on_floor()
	var tuning := sim.mover.tuning
	sim.forward()
	sim.run(0.5)
	sim.cmd.haste = HASTE
	sim.run(1.0)
	_near(sim.speed(), tuning.run_speed * HASTE, 0.05, "running")
	sim.cmd.light = true
	sim.run(1.0)
	_near(sim.speed(), tuning.run_speed * HASTE * tuning.blade_speed, 0.05, "with a blade in hand")
	sim.cmd.light = false
	sim.hold_slide()
	sim.run(3.0)
	_near(sim.speed(), tuning.crouch_speed * HASTE, 0.05, "crouched")
	sim.hold_slide(false)
	sim.cmd.haste = 1.0
	sim.run(2.0)
	_near(sim.speed(), tuning.run_speed, 0.15, "and as fast as before once it is over")


func test_hops_get_faster_and_so_does_the_highest_speed() -> void:
	var tuning := MoveTuning.new()
	for haste: float in [1.0, HASTE]:
		var sim := await _on_floor()
		sim.cmd.haste = haste
		sim.forward()
		sim.cmd.jump = true
		sim.run_until(func() -> bool:
			sim.s.position.x = _origin().x
			return sim.time > 14.0, 15.0)
		_between(sim.speed(), tuning.hop_cap * haste - 1.5, tuning.hop_cap * haste + 0.1, "hopping")
	for speed: float in [9.0, 15.0, 22.0]:
		_near(tuning.headroom(speed * HASTE, HASTE), tuning.headroom(speed), 0.001, "boosts at %.0f m/s" % speed)
		_near(tuning.slide_headroom(speed * HASTE, HASTE, HASTE), tuning.slide_headroom(speed), 0.001, "slides")
		_near(tuning.hop_headroom(speed * HASTE, HASTE, HASTE), tuning.hop_headroom(speed), 0.001, "hops")


func test_no_boost_takes_you_past_the_higher_limit() -> void:
	for seed_value in 12:
		var sim := await _on_floor()
		_block(Vector3(0, 0, -14), Vector3(120, 12, 1))
		_block(Vector3(0, 0, 14), Vector3(120, 12, 1))
		await _settle()
		var fastest := 0.0
		for command in _random_commands(20.0, seed_value):
			sim.cmd = command
			sim.cmd.haste = HASTE
			sim.mover.step(sim.s, sim.cmd, 1.0 / Sim.HZ)
			sim.s.position.x = clampf(sim.s.position.x, _origin().x - 50.0, _origin().x + 50.0)
			if sim.s.dash_left <= 0.0:
				fastest = maxf(fastest, sim.speed())
		_check(fastest < sim.mover.tuning.soft_cap * HASTE + 1.0, "at most %.1f m/s" % fastest)


func test_guns_fire_and_load_and_change_faster() -> void:
	for haste: float in [1.0, HASTE]:
		var g := Hands.new([_guns[RIFLE], _guns[SHOTGUN]])
		g.trigger.haste = haste
		g.trigger.fire = true
		g.wait(1.0)
		_near(g.state.fired, _guns[RIFLE].fire_rate * haste, 1.0, "shots in a second")
		g.trigger.fire = false
		g.press_reload()
		_near(_until(g, func() -> bool: return not g.state.is_loading), _guns[RIFLE].reload_time / haste, 0.02, "seconds to load")
		g.take_out(1)
		_near(_until(g, func() -> bool: return g.state.raise_left <= 0.0), GunHandler.SWAP_TIME / haste, 0.02, "seconds to change")


func test_a_revolver_gets_its_bullets_ready_faster() -> void:
	var gun: Revolver = _guns[REVOLVER]
	var g := Hands.new([gun])
	g.trigger.haste = HASTE
	g.trigger.fire = true
	_near(_until(g, func() -> bool: return g.state.charged == 4), gun.charge_time * 3.0 / HASTE, 0.02, "seconds until four are ready")


func _until(g: Hands, check: Callable) -> float:
	for i in 1200:
		if check.call():
			return i / 120.0
		g.wait(0.0)
	return INF
