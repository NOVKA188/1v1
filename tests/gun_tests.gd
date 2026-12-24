extends "res://tests/fight_case.gd"
## What guns do: how fast they fire, what they hit, and how they throw people.

var _shooter: Dummy
var _target: Dummy
## Every hit the target took, and every hit on the shooter.
var _hits: Array[Hit] = []
var _own_hits: Array[Hit] = []


func test_guns_fire_at_their_own_rate() -> void:
	for gun in _guns:
		var fired := _fire_for(gun, 2.0)
		var wanted := mini(floori(2.0 * gun.fire_rate) + 1, gun.shots)
		_near(fired, wanted, 1, "%s: shots in two seconds" % gun.title)


func test_an_empty_gun_clicks_and_then_loads_itself() -> void:
	for gun in _guns.slice(0, KARAMBIT):
		var handler := GunHandler.new([gun] as Array[Gun])
		var state := GunState.new()
		var trigger := GunCommand.new()
		var clicks := [0]
		handler.clicked.connect(func() -> void: clicks[0] += 1)
		handler.refill(state)
		state.loaded[0] = 0
		state.load_wait[0] = gun.reload_pause
		trigger.fire = true
		handler.step(state, trigger, TICK)
		_check(clicks[0] == 1 and state.fired == 0, "%s only clicks" % gun.title)

		trigger.fire = false
		_run(handler, state, trigger, gun.reload_pause + gun.reload_time * gun.shots + 0.1)
		_check(state.loaded[0] == gun.shots, "%s is full again (%d)" % [gun.title, state.loaded[0]])


func test_reloading_by_hand_skips_the_pause_but_not_the_loading() -> void:
	for gun in _guns:
		if gun is Karambit:
			continue
		var handler := GunHandler.new([gun] as Array[Gun])
		var state := GunState.new()
		var trigger := GunCommand.new()
		handler.refill(state)
		trigger.reload = true
		trigger.fire = true
		handler.step(state, trigger, TICK)
		_near(state.load_wait[0], gun.reload_pause + gun.reload_time, 0.02, "%s: seconds to the next shot while firing" % gun.title)
		trigger.fire = false
		handler.step(state, trigger, TICK)
		_near(state.load_wait[0], gun.reload_time, 0.02, "%s: seconds once you let go" % gun.title)


func test_guns_you_are_not_holding_load_too() -> void:
	var handler := GunHandler.new(_guns)
	var state := GunState.new()
	var trigger := GunCommand.new()
	handler.refill(state)
	trigger.fire = true
	handler.step(state, trigger, TICK)
	_check(state.loaded[RIFLE] == _guns[RIFLE].shots - 1, "one shot fired")
	trigger.fire = false
	trigger.choose = RAIL
	_run(handler, state, trigger, 1.0)
	_check(state.current == RAIL and state.loaded[RIFLE] == _guns[RIFLE].shots, "the rifle is full again")


func test_swapping_guns_takes_a_moment() -> void:
	var handler := GunHandler.new(_guns)
	var state := GunState.new()
	var trigger := GunCommand.new()
	handler.refill(state)
	trigger.choose = SHOTGUN
	trigger.fire = true
	_run(handler, state, trigger, GunHandler.SWAP_TIME - 0.03)
	_check(state.fired == 0, "nothing fires on the way up")
	_run(handler, state, trigger, 0.05)
	_check(state.fired == 1, "then it does")
	_check(state.last == RIFLE, "the gun before is remembered")


func test_ray_guns_hit_bodies_and_heads() -> void:
	await _face_off(10.0)
	for case: Array in [[RIFLE, false], [RIFLE, true], [RAIL, false], [RAIL, true]]:
		var gun: Gun = _guns[case[0]]
		var hit := _shoot(case[0], _target.head() if case[1] else _target.middle())
		_check(hit != null, "%s hits" % gun.title)
		if hit:
			var wanted: float = gun.damage * (gun.head_bonus if case[1] else 1.0)
			_near(hit.amount, wanted, 0.01, "%s damage, head: %s" % [gun.title, case[1]])
			_check(hit.is_special == case[1], "tells heads from bodies")
	_check(_shoot(RAIL, _target.middle() + Vector3.BACK * 0.6) == null, "a shot beside them misses")
	_check(_shoot(RAIL, _target.position + Vector3.UP * 2.1) == null, "and one above them")


func test_crouching_makes_you_smaller() -> void:
	await _face_off(10.0)
	_target._command.slide = true
	await _wait(0.5)
	_check(_target.state.low, "crouches")
	_check(_shoot(RAIL, _target.position + Vector3.UP * 1.45) == null, "a shot at chest height misses")
	_check(_shoot(RAIL, _target.head()) != null, "a shot at the head does not")


func test_walls_stop_shots() -> void:
	await _face_off(10.0)
	_block(Vector3(5, 0, 0), Vector3(0.4, 4, 4))
	await _settle()
	for which: int in [RIFLE, SHOTGUN, RAIL]:
		_check(_shoot(which, _target.middle()) == null, "%s" % _guns[which].title)
	_shoot(ROCKETS, _target.middle())
	await _wait(0.5)
	_check(_hits.is_empty(), "rockets")


func test_ray_guns_get_weaker_far_away() -> void:
	for case: Array in [[10.0, 1.0], [20.0, 1.0], [40.0, 0.5]]:
		await _face_off(case[0])
		_near(_shoot(RIFLE, _target.middle()).amount / _guns[RIFLE].damage, case[1], 0.03, "rifle at %d m" % case[0])
		_near(_shoot(RAIL, _target.middle()).amount / _guns[RAIL].damage, 1.0, 0.01, "rail gun at %d m" % case[0])


func test_the_shotgun_is_one_big_hit_up_close() -> void:
	var most: float = _guns[SHOTGUN].damage * _guns[SHOTGUN].pellets
	await _face_off(2.5)
	_near(_shoot(SHOTGUN, _target.middle()).amount, most, 0.01, "all pellets land at 2.5 m")
	_check(_hits.size() == 1, "as one hit")
	await _face_off(6.0)
	_between(_shoot(SHOTGUN, _target.middle()).amount, most * 0.35, most * 0.9, "most of them at 6 m")
	await _face_off(16.0)
	_between(_shoot(SHOTGUN, _target.middle()).amount, 0.0, most * 0.2, "hardly any at 16 m")


func test_rockets_and_bolts_take_time_to_arrive() -> void:
	for which: int in [ROCKETS, PLASMA]:
		await _face_off(20.0)
		var gun: Launcher = _guns[which]
		_shoot(which, _target.middle())
		var time := await _until_hit(3.0)
		_near(time, 20.0 / gun.flight_speed, 0.05, "%s: seconds for 20 m" % gun.title)
		_near(_hits[0].amount, gun.damage, 0.01, "%s: a direct hit" % gun.title)
		_check(_hits.size() == 1, "%s: the blast does not count on top" % gun.title)


func test_blasts_fade_and_stop_at_walls() -> void:
	await _face_off(10.0)
	var gun: Launcher = _guns[ROCKETS]
	var side := _target.nearest_point(_target.middle() + Vector3.LEFT)
	var amounts: Array[float] = []
	for gap: float in [0.2, 1.0, 2.0, 3.0, 4.0]:
		_hits.clear()
		_target.health = 100.0
		gun.burst(side + Vector3.LEFT * gap, _shooter)
		amounts.append(_hits[0].amount if _hits else 0.0)
		if _hits:
			_check(_hits[0].push.x > 0.0, "pushes away from the blast")
	_near(amounts[0], gun.blast_damage, 5.0, "right beside it")
	for i in 4:
		_check(amounts[i + 1] < amounts[i], "less further away: %s" % [amounts])
	_check(amounts[4] == 0.0, "nothing out of its reach")

	_block(Vector3(9.2, 0, 0), Vector3(0.2, 4, 4))
	await _settle()
	_hits.clear()
	gun.burst(_target.position + Vector3(-1.4, 0.5, 0), _shooter)
	_check(_hits.is_empty(), "nothing through a wall")


func test_a_rocket_jump_flies_higher_than_a_jump_and_costs_health() -> void:
	await _face_off(30.0)
	var start := _shooter.position.y
	_shooter.jump()
	await _physics_ticks(4)
	_shoot(ROCKETS, _shooter.position)
	var top := 0.0
	for i in 200:
		await tree.physics_frame
		top = maxf(top, _shooter.position.y - start)
	_between(top, 4.0, 8.0, "metres high")
	_check(_own_hits.size() == 1, "hurts once")
	_between(_shooter.rules.health - _shooter.health, 5.0, 20.0, "health it costs")


func test_grenades_bounce_and_go_off_in_time() -> void:
	await _face_off(40.0)
	_target.appear_at(_shooter)
	_target.position = _shooter.position + Vector3(12, 0, 0)
	_target._mover.place(_target.state, _target.position)
	var gun: Launcher = _guns[GRENADES]
	_shoot(GRENADES, _shooter.eyes() + Vector3(1, -0.4, 0.9))
	var shot: Projectile = tree.get_nodes_in_group(Projectile.GROUP)[0]
	var bounces := 0
	var time := 0.0
	var up := false
	while is_instance_valid(shot) and time < 3.0:
		if shot.velocity.y > 0.0 and not up:
			bounces += 1
		up = shot.velocity.y > 0.0
		await tree.physics_frame
		time += TICK
	_near(time, gun.fuse, 0.05, "seconds until it goes off")
	_check(bounces >= 2, "bounces on the way (%d)" % bounces)

	_hits.clear()
	_shoot(GRENADES, _target.middle() + Vector3.UP * 0.5)
	time = await _until_hit(1.4)
	_check(time < 0.8, "but goes off at once when it hits somebody (%.2f s)" % time)
	_near(_hits[0].amount, gun.damage, 0.01, "for full damage")


func test_the_karambit_reaches_whoever_is_close_enough() -> void:
	for case: Array in [[1.0, true], [2.5, true], [3.2, false]]:
		await _face_off(case[0])
		_check((_cut(_target.middle()) != null) == case[1], "%.1f m away" % case[0])
	await _face_off(1.6)
	for case: Array in [[0.0, true, true], [45.0, true, false], [80.0, false, false], [180.0, false, false]]:
		var aside := _shooter.eyes() + (_target.eyes() - _shooter.eyes()).rotated(Vector3.UP, deg_to_rad(case[0]))
		_check((_cut(aside) != null) == case[1], "a slash %d degrees aside" % case[0])
		_check((_cut(aside, true) != null) == case[2], "a heavy strike %d degrees aside" % case[0])
	_block(Vector3(0.8, 0, 0), Vector3(0.1, 4, 4))
	await _settle()
	_check(_cut(_target.middle()) == null, "not through a wall")


func test_the_karambit_hurts_twice_as_much_from_behind() -> void:
	var blade: Karambit = _guns[KARAMBIT]
	for case: Array in [[90.0, false], [0.0, false], [-90.0, true], [-60.0, true]]:
		await _face_off(1.5)
		_target.rules.health = 1000.0
		_target.appear_at(_target.spawn)
		_target.yaw = deg_to_rad(case[0])
		var times := blade.behind_bonus if case[1] else 1.0
		_near(_cut(_target.middle()).amount, blade.damage * times, 0.01, "a slash while they look %d degrees around" % case[0])
		_near(_cut(_target.middle(), true).amount, blade.heavy_damage * times, 0.01, "a heavy strike")
		_check(_hits[-1].is_special == case[1], "and it says so")


func test_a_heavy_strike_lands_after_a_moment() -> void:
	var blade: Karambit = _guns[KARAMBIT]
	var handler := GunHandler.new(_guns)
	var state := GunState.new()
	var trigger := GunCommand.new()
	var seen: Array[String] = []
	handler.wound_up.connect(func() -> void: seen.append("wind-up"))
	handler.fired.connect(func(_gun: Gun, _number: int) -> void: seen.append("heavy" if state.is_heavy else "slash"))
	handler.refill(state)
	trigger.second = true
	_run(handler, state, trigger, 0.5)
	_check(state.fired == 0 and seen.is_empty(), "a gun does nothing with the right mouse button")

	trigger.choose = KARAMBIT
	_run(handler, state, trigger, GunHandler.SWAP_TIME + 0.02)
	trigger.second = false
	_run(handler, state, trigger, blade.heavy_delay - 0.05)
	_check(seen == ["wind-up"], "first it only winds up (%s)" % [seen])
	_run(handler, state, trigger, 0.05)
	_check(seen == ["wind-up", "heavy"], "then it lands (%s)" % [seen])
	trigger.fire = true
	_run(handler, state, trigger, blade.heavy_pause - blade.heavy_delay - 0.05)
	_check(state.fired == 1, "after that you have to wait")
	_run(handler, state, trigger, 0.1)
	_check(seen[-1] == "slash", "until you can slash again")

	trigger.fire = false
	_run(handler, state, trigger, 1.0)
	trigger.second = true
	_run(handler, state, trigger, 0.1)
	trigger.second = false
	trigger.choose = RIFLE
	_run(handler, state, trigger, 0.5)
	_check(seen[-1] == "wind-up" and state.fired == 2, "swapping to a gun calls it off")


func test_the_karambit_never_runs_out() -> void:
	var fired := _fire_for(_guns[KARAMBIT], 10.0)
	_near(fired, 10.0 * _guns[KARAMBIT].fire_rate + 1.0, 1.0, "slashes in ten seconds")


func test_showing_off_with_the_karambit_stops_for_a_fight() -> void:
	var handler := GunHandler.new(_guns)
	var state := GunState.new()
	var trigger := GunCommand.new()
	var twirls := [0]
	handler.twirled.connect(func() -> void: twirls[0] += 1)
	handler.refill(state)
	trigger.choose = KARAMBIT
	trigger.reload = true
	_run(handler, state, trigger, GunHandler.SWAP_TIME + GunHandler.TWIRL_TIME * 2.0 + 0.1)
	_check(twirls[0] == 3, "it goes on as long as you hold the key (%d)" % twirls[0])
	_check(state.twirl_left > 0.0, "the third time")
	trigger.reload = false
	trigger.fire = true
	_run(handler, state, trigger, TICK)
	_check(state.fired == 1 and state.twirl_left == 0.0, "a slash comes right away")


func test_you_can_only_take_out_what_you_carry() -> void:
	await _face_off(10.0)
	_check(_shooter.carried == [RIFLE, SHOTGUN, ROCKETS, RAIL, GRENADES, PLASMA, EAGLE, KARAMBIT], "everything, if nobody says otherwise")
	_shooter.take_out(SHOTGUN)
	await _wait(0.3)
	_shooter.guns.loaded[RAIL] = 1
	_shooter.carry([RAIL, PLASMA, GRENADES] as Array[int])
	_check(_shooter.carried == [RAIL, PLASMA, GRENADES, KARAMBIT], "three guns and always the karambit")
	_check(_shooter.guns.current == PLASMA, "what takes the place of the shotgun is in hand now")
	_check(_shooter.guns.last == RAIL, "and there is one to swap back to")
	_check(_shooter.guns.loaded[RAIL] == 1, "nothing gets loaded by it")
	_shooter.take_out(KARAMBIT)
	await _wait(0.3)
	_shooter.carry([RIFLE, PLASMA, GRENADES] as Array[int])
	_check(_shooter.gun() is Karambit and _shooter.guns.last == PLASMA, "the karambit stays in hand")


func test_kickback_only_moves_you_in_the_air() -> void:
	await _face_off(30.0)
	_shooter.look_at_point(_target.middle())
	_shooter.take_out(SHOTGUN)
	await _wait(0.4)
	_shooter.hold_fire()
	await _physics_ticks(2)
	_near(_shooter.state.flat_speed(), 0.0, 0.01, "speed on the ground")
	_shooter.hold_fire(false)
	await _wait(1.0)
	_shooter.jump()
	await _physics_ticks(4)
	_shooter.hold_fire()
	await _physics_ticks(2)
	_near(_shooter.state.velocity.x, -_guns[SHOTGUN].kickback, 0.3, "speed backwards in the air")


func test_dying_breaks_you_apart_and_you_come_back() -> void:
	await _face_off(20.0)
	var near := _spawn(Vector3(4, 0, 0))
	var far := _spawn(Vector3(-60, 0, 10))
	_shoot(RAIL, _target.middle())
	_shoot(RAIL, _target.middle())
	_check(_target.down, "two rail shots are enough")
	_check(not _target.get_node("Body").visible, "the figure is gone")
	var pieces := stage.find_children("*", "Remains", true, false)
	var parts := _target.get_node("Body").find_children("*", "MeshInstance3D").size()
	_check(pieces.size() >= parts, "its %d parts fly apart in %d pieces" % [parts, pieces.size()])
	_check(_shoot(RAIL, _target.middle()) == null, "and cannot be hit")
	await _wait(Fighter.RESPAWN_TIME + 0.1)
	_check(not _target.down and _target.health == _target.rules.health, "back with full health")
	_near(_target.position.distance_to(far.global_position), 0.0, 0.1, "metres from the far spawn")
	await _wait(1.0)
	_check(stage.find_children("*", "Remains", true, false).is_empty(), "the parts are cleared away")
	near.free()
	far.free()


## How often a gun fires while the button is held.
func _fire_for(gun: Gun, seconds: float) -> int:
	var handler := GunHandler.new([gun] as Array[Gun])
	var state := GunState.new()
	var trigger := GunCommand.new()
	handler.refill(state)
	trigger.fire = true
	_run(handler, state, trigger, seconds)
	return state.fired


func _run(handler: GunHandler, state: GunState, trigger: GunCommand, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		handler.step(state, trigger, TICK)


## Two fighters on an open floor, the second one that many metres along +x.
func _face_off(distance: float) -> void:
	await _empty_floor()
	_shooter = _fighter(Vector3.ZERO)
	_target = _fighter(Vector3(distance, 0, 0))
	_hits.clear()
	_own_hits.clear()
	_target.was_hit.connect(_hits.append)
	_shooter.was_hit.connect(_own_hits.append)
	await _wait(0.1)


## One shot at a point. Returns the hit if it landed at once.
func _shoot(which: int, at: Vector3) -> Hit:
	var before := _hits.size()
	_guns[which].shoot(_shooter, _shooter.eyes(), (at - _shooter.eyes()).normalized(), 0)
	return _hits[-1] if _hits.size() > before else null


## The same with the karambit.
func _cut(at: Vector3, heavy := false) -> Hit:
	_shooter.guns.is_heavy = heavy
	return _shoot(KARAMBIT, at)


func _until_hit(limit: float) -> float:
	var time := 0.0
	while _hits.is_empty() and time < limit:
		await tree.physics_frame
		time += TICK
	return time
