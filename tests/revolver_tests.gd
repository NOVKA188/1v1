extends "res://tests/fight_case.gd"
## The revolver: hold the trigger to get bullets ready, and let go to fire all of them.

var _gun: Revolver = _guns[REVOLVER]


func test_one_bullet_after_the_other_gets_ready() -> void:
	var g := Hands.new([_gun])
	var when: Array[float] = []
	g.trigger.fire = true
	for i in 360:
		var before := g.state.charged
		g.wait(TICK)
		if g.state.charged > before:
			when.append(i * TICK)
	_check(when.size() == Revolver.CHAMBERS, "%d of them, and no more however long you hold it" % when.size())
	_check(when[0] == 0.0, "the first one at once")
	for i in when.size() - 1:
		_near(when[i + 1] - when[i], _gun.charge_time, TICK, "seconds until number %d" % (i + 2))
	_check(g.state.fired == 0 and g.state.loaded[0] == _gun.shots, "and nothing has left it yet")


func test_letting_go_fires_all_of_them_at_once() -> void:
	for bullets in range(1, Revolver.CHAMBERS + 1):
		var g := Hands.new([_gun])
		g.pull(_gun.charge_time * (bullets - 0.5))
		_check(g.state.charged == bullets and g.state.fired == 0, "%d ready" % bullets)
		g.wait(0.0)
		_check(g.state.fired == 1 and g.state.burst == bullets, "%d in one shot" % g.state.burst)
		_check(g.state.loaded[0] == _gun.shots - bullets and g.state.charged == 0, "and gone from the cylinder")


func test_only_loaded_bullets_get_ready() -> void:
	var g := Hands.new([_gun])
	g.state.loaded[0] = 2
	g.pull(2.0)
	_check(g.state.charged == 2, "two")
	g.wait(0.0)
	_check(g.state.burst == 2 and g.state.loaded[0] == 0, "both leave")
	g.wait(1.0 / _gun.fire_rate + 0.02)
	_check(g.state.is_loading, "and the empty gun loads by itself")


func test_a_click_that_comes_too_early_still_counts() -> void:
	var g := Hands.new([_gun])
	g.pull(0.03)
	g.wait(0.1)
	g.pull(0.03)
	g.wait(0.03)
	_check(g.state.fired == 1, "the first shot")
	g.wait(1.0 / _gun.fire_rate)
	_check(g.state.fired == 2 and g.state.burst == 1, "the second one follows as soon as it can")
	g.wait(1.0)
	_check(g.state.fired == 2 and g.state.loaded[0] == _gun.shots - 2, "and that is all")


func test_another_gun_or_loading_drops_what_was_ready() -> void:
	var g := Hands.new([_gun, _guns[RIFLE]])
	g.pull(0.0)
	g.wait(0.5)
	g.pull(0.5)
	_check(g.state.charged > 1, "%d ready" % g.state.charged)
	g.take_out(1)
	g.take_out(0)
	g.wait(0.5)
	_check(g.state.fired == 1 and g.state.loaded[0] == _gun.shots - 1, "swapping guns does not fire it")
	g.trigger.fire = true
	g.wait(0.5)
	g.press_reload()
	_check(g.state.is_loading and g.state.charged == 0, "loading comes first")
	g.trigger.fire = false
	g.wait(_gun.reload_time + 0.1)
	_check(g.state.fired == 1 and g.state.loaded[0] == _gun.shots, "and does not fire it either")


func test_a_slide_pays_for_all_of_them() -> void:
	var g := Hands.new([_gun])
	g.pull(2.0)
	g.trigger.is_free = true
	g.wait(0.0)
	_check(g.state.burst == Revolver.CHAMBERS and g.state.loaded[0] == _gun.shots, "six fired, and six left")


func test_the_first_bullet_goes_where_you_aim_and_the_others_around_it() -> void:
	await _face_off(30.0)
	var widest: Array[float] = [0.0]
	for bullets in range(1, Revolver.CHAMBERS + 1):
		var ways := _ways(bullets, 0.0)
		_check(ways.size() == bullets and ways[0] < 0.01, "%d, the first of them exactly" % ways.size())
		_check(bullets == 1 or ways.max() > widest[-1], "up to %.1f degrees away" % ways.max())
		widest.append(ways.max())
	_check(widest[-1] <= _gun.spread, "never further than the spread says")
	_near(_ways(Revolver.CHAMBERS, 1.0).max() / widest[-1], _gun.zoom_spread, 0.02, "of that when zoomed in")


func test_all_bullets_together_are_one_hit() -> void:
	await _face_off(2.5)
	_shooter.guns.burst = 4
	var hit := _shoot(REVOLVER, _target.middle())
	_check(_hits.size() == 1, "one hit")
	_near(hit.amount, _gun.damage * 4.0, 0.01, "with the damage of all four")


func test_the_more_bullets_the_harder_it_throws_you_back() -> void:
	var back: Array[float] = []
	for bullets: int in [1, Revolver.CHAMBERS]:
		await _face_off(30.0)
		_shooter.look_at_point(_target.middle())
		_shooter.take_out(REVOLVER)
		await _wait(0.4)
		_shooter.hold_fire()
		await _wait(_gun.charge_time * (bullets - 0.5))
		_shooter.jump()
		await _physics_ticks(4)
		_shooter.hold_fire(false)
		await _physics_ticks(2)
		back.append(-_shooter.state.velocity.x)
	_near(back[0], _gun.kickback, 0.3, "m/s from a single one")
	_near(back[1], _gun.kickback * Revolver.CHAMBERS, 0.5, "m/s from all of them")


## Degrees between where the shooter aims and where each bullet goes.
func _ways(bullets: int, zoomed: float) -> Array[float]:
	var ways: Array[float] = []
	var keep := func(_by: Gun, where: Trace) -> void:
		ways.append(rad_to_deg((where.point - _shooter.eyes()).normalized().angle_to(Vector3.LEFT)))
	_shooter.zoomed = zoomed
	_shooter.guns.burst = bullets
	_shooter.shot_landed.connect(keep)
	_gun.shoot(_shooter, _shooter.eyes(), Vector3.LEFT, 1)
	_shooter.shot_landed.disconnect(keep)
	return ways
