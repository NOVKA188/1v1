extends "res://tests/fight_case.gd"
## What a baseball bat does with shots that come flying at you.

const FLYING: Array[int] = [ROCKETS, GRENADES, PLASMA]
## Every shot that flies at you is this one of theirs.
const NUMBER := 7

var _bat: BaseballBat = _guns[BAT]


## So that a shot gets to where it is meant to go, whatever it is.
func prepare() -> void:
	_guns[GRENADES].drop = 0.0
	_guns[GRENADES].lift = 0.0


# --- When a swing meets a shot --------------------------------------------


func test_a_swing_sends_shots_back_to_where_you_aim() -> void:
	for which in FLYING:
		for heavy: bool in [false, true]:
			var title := "%s, heavy: %s" % [_guns[which].title, heavy]
			await _at_bat(20.0)
			var shot := _fire_at_you(which, 0.05 + _delay(heavy))
			await _swing(heavy)
			await _wait(0.1)
			_check(shot.shooter == _shooter and shot.number < 0, "%s: now it is yours" % title)
			_check(shot.velocity.angle_to(_shooter.look()) < 0.01, "and flies where you look")
			_shooter.look_at_point(_shooter.eyes() + Vector3.BACK)
			await _wait(1.2)
			_check(not is_instance_valid(shot) and _hits.size() == 1 and _hits[0].gun == _guns[which], "it hits whoever fired it")
			_check(_hits.size() == 1 and _hits[0].shooter == _shooter and _own_hits.is_empty(), "and that is your doing")


func test_a_swing_meets_what_comes_in_the_next_moment() -> void:
	for case: Array in [[-0.08, false], [-0.03, true], [0.0, true], [0.1, true], [0.17, true], [0.24, false], [0.5, false]]:
		await _at_bat(40.0)
		var shot := _fire_at_you(ROCKETS, 0.2)
		await _wait(0.2 - case[0])
		await _swing(false)
		await _wait(maxf(case[0], 0.0) + 0.1)
		_check(_is_yours(shot) == case[1], "a swing %.2f s before it is within reach (%.1f m): %s" % [case[0], _bat.reach, case[1]])
		_check(_own_hits.is_empty() == case[1], "and it hurts you if not")


func test_a_hard_swing_takes_a_moment_to_begin() -> void:
	for case: Array in [[0.05, false], [0.3, false], [0.45, true], [0.55, true], [0.7, false]]:
		await _at_bat(40.0)
		var shot := _fire_at_you(ROCKETS, case[0])
		await _swing(true)
		await _wait(case[0] + 0.1)
		_check(_is_yours(shot) == case[1], "%.2f s after you pressed the button: %s" % case)


func test_a_swing_only_meets_shots_ahead_of_you() -> void:
	for case: Array in [[0.0, true], [40.0, true], [-40.0, true], [80.0, false], [180.0, false]]:
		await _at_bat(40.0)
		var shot := _fire_at_you(ROCKETS, 0.05)
		_shooter.look_at_point(_shooter.eyes() + Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(case[0])))
		await _swing(false)
		await _wait(0.15)
		_check(_is_yours(shot) == case[1], "%.0f degrees aside: %s" % case)


func test_a_swing_does_not_reach_shots_that_pass_far_away_or_behind_a_wall() -> void:
	for case: Array in [[1.0, false, true], [4.0, false, false], [1.0, true, false]]:
		await _at_bat(40.0)
		if case[1]:
			_block(Vector3(0, 0, 0.6), Vector3(12, 4, 0.2))
			await _settle()
		var shot := _fire_at_you(ROCKETS, 0.05, Vector3.BACK * case[0])
		await _swing(false)
		await _wait(0.1)
		_check(_is_yours(shot) == case[2], "%.0f m aside, a wall: %s" % [case[0], case[1]])


func test_one_swing_meets_all_that_comes_but_nothing_twice() -> void:
	await _at_bat(40.0)
	var turned: Array[int] = []
	_shooter.shot_turned.connect(func(shot: Projectile, _new_number: int, _at: Vector3, _velocity: Vector3) -> void:
		turned.append(shot.number))
	var shots: Array[Projectile] = []
	for i in 3:
		shots.append(_fire_at_you(PLASMA, 0.03 + i * 0.06, Vector3.ZERO, i + 1))
	await _swing(false)
	await _wait(0.25)
	_check(turned == [1, 2, 3], "of three bolts it met %s" % [turned])
	_check(shots.all(_is_yours), "and all of them are yours")


func test_only_a_bat_sends_shots_back() -> void:
	for which: int in [KARAMBIT, KATANA, BUTTERFLY]:
		await _at_bat(40.0, which)
		var shot := _fire_at_you(ROCKETS, 0.05)
		await _swing(false)
		await _wait(0.1)
		_check(not _is_yours(shot) and _own_hits.size() == 1, "not a %s" % _guns[which].title)


func test_whoever_puts_the_bat_away_stops_swinging() -> void:
	await _at_bat(40.0)
	var shot := _fire_at_you(ROCKETS, 0.12)
	await _swing(false)
	_shooter.take_out(RIFLE)
	await _wait(0.25)
	_check(not _is_yours(shot) and _own_hits.size() == 1, "the rocket hits you")


# --- How it flies back ----------------------------------------------------


func test_a_hard_swing_makes_a_shot_faster_and_harder() -> void:
	for which in FLYING:
		var launcher: Launcher = _guns[which]
		for heavy: bool in [false, true]:
			await _at_bat(12.0)
			_target.health = 1000.0
			var shot := _fire_at_you(which, 0.02 + _delay(heavy))
			await _swing(heavy)
			await _wait(0.03)
			var title := "%s, heavy: %s" % [launcher.title, heavy]
			var gain := shot.velocity.length() / launcher.flight_speed
			_near(gain, _bat.home_run if heavy else BaseballBat.LIVELIER, 0.01, "%s: how many times as fast" % title)
			await _wait(1.0)
			_near(_hits[0].amount, launcher.damage * (_bat.home_run if heavy else 1.0), 0.01, "%s: health it takes" % title)


## So a hard swing at a rocket is worth waiting for.
func test_a_rocket_kills_if_it_was_sent_back_hard() -> void:
	for heavy: bool in [false, true]:
		await _at_bat(12.0)
		_fire_at_you(ROCKETS, 0.02 + _delay(heavy))
		await _swing(heavy)
		await _wait(0.5)
		_check(_target.down == heavy, "heavy: %s" % heavy)


func test_every_swing_makes_it_faster_up_to_a_limit() -> void:
	for heavy: bool in [false, true]:
		await _at_bat(40.0)
		var shot := _fire_at_you(ROCKETS, 0.05)
		var speeds: Array[float] = [shot.velocity.length()]
		for i in 9:
			# It comes back each time.
			shot.shooter = _target
			shot.global_position = _shooter.eyes() + Vector3.RIGHT * 2.0
			_shooter.guns.is_heavy = heavy
			_bat.send_back(_shooter, _shooter.look())
			speeds.append(shot.velocity.length())
			if speeds[-1] < BaseballBat.FASTEST:
				_check(speeds[-1] > speeds[-2] * 1.05, "from %.0f to %.0f m/s" % [speeds[-2], speeds[-1]])
		_near(speeds[-1], BaseballBat.FASTEST, 0.01, "after many of them, m/s")
		shot.free()


func test_a_grenade_starts_anew() -> void:
	await _at_bat(40.0)
	var grenades: GrenadeLauncher = _guns[GRENADES]
	var shot := _fire_at_you(GRENADES, 0.0)
	shot.velocity = Vector3.ZERO
	shot.global_position = _shooter.position + Vector3(1.4, 0.1, 0)
	await _wait(grenades.fuse - 0.1)
	_check(is_instance_valid(shot), "one that is about to go off in front of your feet")
	await _swing(false)
	await _wait(grenades.fuse - 0.1)
	_check(_is_yours(shot) and _own_hits.is_empty(), "flies for just as long as a new one")
	_check(shot.global_position.distance_to(_shooter.position) > 12.0, "far enough away from you")
	await _wait(0.2)
	_check(not is_instance_valid(shot), "and then it goes off")


## It is thrown a little higher than where you aim, like one of your own.
func test_a_grenade_flies_like_one_of_yours() -> void:
	await _at_bat(40.0)
	var grenades := GrenadeLauncher.new()
	_guns[GRENADES].lift = grenades.lift
	var shot := _fire_at_you(GRENADES, 0.05)
	await _swing(false)
	await _wait(0.05)
	_guns[GRENADES].lift = 0.0
	_near(rad_to_deg(asin(shot.velocity.normalized().y)), grenades.lift, 0.1, "degrees above where you look")


## It starts from your eyes, and those are never inside a wall.
func test_a_shot_that_is_sent_back_does_not_pass_a_wall() -> void:
	await _at_bat(40.0)
	_block(Vector3(0, 0, -1.2), Vector3(12, 4, 0.4))
	await _settle()
	var shot := _fire_at_you(ROCKETS, 0.05)
	_shooter.look_at_point(_shooter.eyes() + Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(50.0)))
	var ends: Array[Vector3] = []
	_shooter.shot_burst.connect(func(_number: int, at: Vector3) -> void: ends.append(at - _origin()))
	await _swing(false)
	await _wait(0.2)
	_check(ends.size() == 1 and ends[0].z > -1.0, "it goes off in front of the wall that you look at (%s)" % [ends])


## Nobody sees it jump to there.
func test_a_shot_is_drawn_from_where_the_bat_met_it() -> void:
	await _at_bat(40.0)
	var shot := _fire_at_you(ROCKETS, 0.25, Vector3(0, 0.5, 1.0))
	await _wait(0.2)
	var seen: Array[Vector3] = []
	_shooter.shot_turned.connect(func(which: Projectile, _new_number: int, _at: Vector3, _velocity: Vector3) -> void:
		seen.append(_look_of(which).global_position))
	await _swing(false)
	while seen.is_empty() and is_instance_valid(shot):
		await _physics_ticks(1)
	await _physics_ticks(2)
	var after := _look_of(shot).global_position
	_check(seen.size() == 1 and seen[0].distance_to(after) < 1.0, "it is %.2f m further right after" % seen[0].distance_to(after))
	await _wait(Projectile.JOIN_TIME)
	_check(_look_of(shot).position.length() < 0.01, "and soon it is where you aim")


# --- Your own -------------------------------------------------------------


func test_you_can_bat_your_own_grenade() -> void:
	for case: Array in [[0.1, false], [0.5, true]]:
		await _at_bat(40.0)
		var shot := _fire_at_you(GRENADES, 0.0, Vector3.LEFT, NUMBER, _shooter)
		shot.velocity = Vector3.ZERO
		await _wait(case[0])
		await _swing(false)
		await _wait(0.05)
		_check((shot.number < 0) == case[1], "%.1f s after you threw it: %s" % case)
		if case[1]:
			_check(shot.velocity.length() > 20.0 and shot.shooter == _shooter, "it flies off and is still yours")


# --- What others make of it -----------------------------------------------


## Then nobody can bat them any more, not even at the same moment.
func test_whoever_leaves_takes_their_shots_along() -> void:
	for which in FLYING:
		await _at_bat(20.0)
		var shot := _fire_at_you(which, 0.5)
		_check(shot in tree.get_nodes_in_group(Projectile.GROUP), "%s: it is on its way" % _guns[which].title)
		_target.free()
		_check(not shot in tree.get_nodes_in_group(Projectile.GROUP), "now it is gone")
		await _physics_ticks(2)
		_check(not is_instance_valid(shot), "for good")


func test_a_hit_with_a_shot_that_was_sent_back_is_special() -> void:
	await _at_bat(12.0)
	_guns[ROCKETS].shoot(_shooter, _shooter.eyes(), Vector3.RIGHT, 1)
	await _wait(0.5)
	_check(_hits.size() == 1 and not _hits[0].is_special and not _hits[0].is_sent_back(), "an ordinary rocket is not")
	_target.health = 100.0
	_fire_at_you(ROCKETS, 0.02)
	await _swing(false)
	await _wait(0.6)
	_check(_hits.size() == 2 and _hits[1].is_special and _hits[1].is_sent_back(), "one that was theirs is")
	_guns[KARAMBIT].shoot(_shooter, _shooter.eyes(), Vector3.RIGHT, 0)
	var stab := Hit.new()
	stab.gun = _guns[KARAMBIT]
	stab.is_special = true
	_check(not stab.is_sent_back(), "and a stab from behind is something else")


# --- Helpers --------------------------------------------------------------


## You hold a bat and look at somebody that many metres away.
func _at_bat(distance: float, which := BAT) -> void:
	for shot in tree.get_nodes_in_group(Projectile.GROUP):
		shot.free()
	await _face_off(distance)
	_shooter.take_out(which)
	await _wait(GunHandler.SWAP_TIME + 0.05)
	_shooter.look_at_point(_target.eyes())


## A shot at your eyes, or that far aside. So many seconds from now it is within reach.
func _fire_at_you(which: int, seconds: float, aside := Vector3.ZERO, number := NUMBER, by: Fighter = _target) -> Projectile:
	var launcher: Launcher = _guns[which]
	var from := _shooter.eyes() + Vector3.RIGHT * (_bat.reach + launcher.flight_speed * seconds) + aside
	launcher.shoot(by, from, Vector3.LEFT, number)
	return tree.get_nodes_in_group(Projectile.GROUP)[-1]


func _swing(heavy: bool) -> void:
	if heavy:
		_shooter.hold_second()
	else:
		_shooter.hold_fire()
	await _physics_ticks(1)
	_shooter.hold_second(false)
	_shooter.hold_fire(false)
	await _wait(_delay(heavy))


func _delay(heavy: bool) -> float:
	return _bat.heavy_delay if heavy else 0.0


func _is_yours(shot: Variant) -> bool:
	return is_instance_valid(shot) and shot.shooter == _shooter


func _look_of(shot: Projectile) -> Node3D:
	return shot.get_child(0)
