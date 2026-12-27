extends "res://tests/fight_case.gd"
## The dash of a dodgeball match: how it moves you, and which rockets it sends back.

const FAR := 12.0
const SECONDS := 0.24

var _used: Array[AbilityUse] = []
var _turned: Array[Vector3] = []


func _surge(sim: Sim, way: Vector3) -> Vector3:
	var from := sim.s.position
	sim.mover.surge(sim.s, way.normalized(), FAR, SECONDS, 1.0 / sim.hz)
	sim.run(SECONDS)
	return sim.s.position - from


func _at(x: float, y := 0.0, z := 0.0) -> Vector3:
	return _origin() + Vector3(x, y, z)


## Both have it, and the shooter looks along +x at the target.
func _duel(distance := 30.0) -> void:
	await _face_off(distance)
	_used.clear()
	_turned.clear()
	for who: Dummy in [_shooter, _target]:
		who.rules.mode = MatchRules.Mode.DODGEBALL
		who.carry([BAT])
		who.equip([SLIPSTREAM])
	_shooter.used.connect(_used.append)
	_shooter.shot_turned.connect(func(_shot: Projectile, _number: int, _at_place: Vector3, velocity: Vector3) -> void:
		_turned.append(velocity))
	_shooter.look_at_point(_at(distance, 1.62))


func _dash() -> void:
	_shooter.hold_ability(0)
	await _physics_ticks(1)
	_shooter.hold_ability(0, false)


## One that is after the shooter, from that far away and that high.
func _coming(from: Vector3, speed: float) -> DodgeRocket:
	var rocket := _dodge_rocket(_target, _shooter, speed)
	rocket.place(_origin() + from, _origin() + from)
	rocket.velocity = (_origin() + from).direction_to(_shooter.middle()) * speed
	rocket._is_on_to_them = true
	rocket._age = 0.0
	return rocket


## Waits until something becomes of it. Tells whether it was sent back.
func _comes_back(rocket: DodgeRocket, limit := 2.0) -> bool:
	for i in ceili(limit / TICK):
		if not is_instance_valid(rocket) or rocket.has_struck or rocket.target != _shooter:
			break
		await _physics_ticks(1)
	return is_instance_valid(rocket) and rocket.target == _target


# --- The way --------------------------------------------------------------


func test_it_goes_exactly_where_you_look() -> void:
	var sim := await _high_up()
	for way: Vector3 in [Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(-1, -1, 0.5), Vector3(0, 1, 0.02), Vector3(0.02, -1, 0)]:
		sim.at(_origin() + Vector3.UP * 40.0)
		sim.s.velocity = Vector3(8, -6, 0)
		sim.cmd.move = Vector2.LEFT
		var gone := _surge(sim, way)
		_near(gone.length(), FAR, 0.05, "metres towards %v" % way)
		_check(gone.normalized().dot(way.normalized()) > 0.999, "that way: %v" % gone.normalized())
		_check(sim.count(Event.DASH) == 1, "and everybody hears of it")
		sim.events.clear()


func test_it_goes_just_as_far_at_any_tick_rate() -> void:
	for hz: float in [60.0, 120.0, 250.0]:
		var sim := await _high_up()
		sim.hz = hz
		_near(_surge(sim, Vector3.RIGHT).x, FAR, 0.05, "metres at %.0f ticks a second" % hz)
		_check(sim.s.dash_left <= 0.0, "and it is over")


func test_on_the_ground_only_a_way_up_takes_you_off_it() -> void:
	for degrees: float in [0.0, -20.0, -89.0]:
		var sim := await _on_floor()
		_block(Vector3(5, 0, 0), Vector3(3, 0.3, 10))
		await _settle()
		var gone := _surge(sim, Vector3.RIGHT.rotated(Vector3.BACK, deg_to_rad(degrees)))
		_near(gone.x, FAR, 0.15, "metres over the floor and a step, looking %.0f degrees up" % degrees)
		_check(sim.grounded(), "on the ground")
	var sim := await _on_floor()
	_near(_surge(sim, Vector3.RIGHT.rotated(Vector3.BACK, deg_to_rad(20.0))).y, FAR * sin(deg_to_rad(20.0)), 0.1, "metres up")
	_check(not sim.grounded(), "in the air")
	_block(Vector3(8, 0, 0), Vector3(12, 5, 6), ArenaBlock.Shape.RAMP)
	await _settle()
	sim.at(_at(0, 0.01))
	sim.run(0.1)
	_check(_surge(sim, Vector3.RIGHT).y > 3.0 and sim.grounded(), "up a ramp, to a height of %.1f m" % (sim.s.position.y - _origin().y))


func test_a_wall_stops_it() -> void:
	for thick: float in [0.05, 1.0]:
		var sim := await _on_floor()
		_block(Vector3(6, 0, 0), Vector3(thick, 6, 20))
		await _settle()
		_near(_surge(sim, Vector3.RIGHT).x, 6.0 - thick * 0.5 - PlayerMover.RADIUS, 0.05, "metres to a wall of %.2f m" % thick)
	var sim := await _along_a_wall()
	sim.at(_at(-30, 3, -0.9))
	sim.cmd.latch = true
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 0.5), "hangs on a wall")
	sim.cmd.latch = false
	var gone := _surge(sim, Vector3(1, 0, -1))
	_check(gone.x > FAR * 0.95 and absf(gone.z) < 0.05, "and goes along it: %v" % gone)


func test_it_leaves_you_the_speed_of_a_dash_and_costs_nothing() -> void:
	for before: float in [0.0, 14.0, 21.0]:
		var sim := await _high_up()
		var tuning := sim.mover.tuning
		sim.s.velocity = Vector3(0, 0, before)
		sim.s.stamina = 0.3
		_surge(sim, Vector3.RIGHT)
		var least := maxf(before, tuning.run_speed)
		_near(sim.speed(), least + tuning.dash_boost * tuning.headroom(least), 0.1, "speed after %.0f m/s" % before)
		_check(sim.s.stamina >= 0.3 and sim.s.dashes_left == tuning.air_dashes, "no stamina, and a dash in the air is left")


## However fast you were before.
func test_nobody_flies_up_any_further_than_with_a_jump_after_it() -> void:
	for speed: float in [0.0, 22.0]:
		for degrees: float in [45.0, 89.0]:
			var sim := await _on_floor()
			sim.s.velocity = Vector3(speed, 0, 0)
			var up := _surge(sim, Vector3.RIGHT.rotated(Vector3.BACK, deg_to_rad(degrees))).y
			var highest := sim.s.position.y
			while sim.s.velocity.y > 0.0:
				sim.tick()
				highest = maxf(highest, sim.s.position.y)
			_near(up, FAR * sin(deg_to_rad(degrees)), 0.1, "metres up at %.0f degrees" % degrees)
			_between(highest - _origin().y - up, 0.5, sim.mover.tuning.jump_height + 0.1, "metres more after that")


# --- The rocket -----------------------------------------------------------


func test_a_rocket_that_you_meet_on_the_way_flies_where_you_look() -> void:
	for speed: float in [20.0, 60.0, 100.0]:
		await _duel()
		var rocket := _coming(Vector3(9.0, 1.5, 0.5), speed)
		await _dash()
		_check(await _comes_back(rocket), "sent back at %.0f m/s" % speed)
		_near(rocket.velocity.length(), minf(speed * BaseballBat.LIVELIER, BaseballBat.FASTEST), 0.1, "m/s, as after a light swing")
		_check(rocket.shooter == _shooter and rocket.is_in_their_hands(), "and still in your hands")
		while rocket.is_in_their_hands():
			await _physics_ticks(1)
		_check(rocket.velocity.normalized().dot(_shooter.look()) > 0.97, "then it leaves where you look: %v" % rocket.velocity.normalized())
		_check(_turned.size() == 1 and _shooter.health == 100.0, "only once")


func test_your_trail_sends_it_back_too() -> void:
	# From the side to where you started, a moment after you have left.
	for wait: float in [0.0, 0.1, 0.2]:
		await _duel()
		await _dash()
		await _wait(SECONDS)
		await _wait(wait)
		var rocket := _coming(Vector3(3.0, 1.0, 4.0), 40.0)
		rocket.velocity = Vector3(0, 0, -40.0)
		var is_back := await _comes_back(rocket, 0.16)
		_check(is_back == (wait < 0.2), "%.2f s after the dash" % wait)
		if is_back:
			_check(_turned[0].normalized().dot(_shooter.look()) > 0.99, "towards where you look")
			_check(rocket.global_position.distance_to(_shooter.middle()) > 7.0, "%.1f m away from you" % rocket.global_position.distance_to(_shooter.middle()))
		rocket.free()


func test_a_trail_that_a_wall_cut_short_stays_just_as_long() -> void:
	for wait: float in [0.1, 0.36, 0.48]:
		await _duel()
		_block(Vector3(3.5, 0, 0), Vector3(1, 6, 20))
		await _settle()
		await _dash()
		await _wait(wait)
		var rocket := _coming(Vector3(0.0, 1.0, 3.0), 40.0)
		_check(await _comes_back(rocket, 0.1) == (wait < 0.4), "%.2f s after the start" % wait)
		rocket.free()


func test_a_rocket_that_passes_far_from_the_trail_flies_on() -> void:
	await _duel()
	var rocket := _coming(Vector3(6.0, 5.0, 12.0), 30.0)
	rocket.velocity = Vector3(0, 0, -30.0)
	await _dash()
	await _wait(0.3)
	_check(rocket.target == _shooter and _turned.is_empty(), "it is still after you")


func test_no_rocket_flies_back_through_a_wall() -> void:
	for wall: bool in [false, true]:
		await _duel()
		if wall:
			_block(Vector3(6.0, 0, 0.8), Vector3(30, 4, 0.1))
			await _settle()
		var rocket := _coming(Vector3(9.0, 1.0, 1.3), 20.0)
		rocket.velocity = Vector3(-20.0, 0, 0)
		await _dash()
		await _wait(0.2)
		_check(_turned.is_empty() == wall, "with a wall in between: %s" % wall)


func test_only_a_rocket_that_is_after_you_flies_back() -> void:
	await _duel()
	var third := _fighter(Vector3(6.0, 0, -8.0))
	var rocket := _dodge_rocket(_target, third, 20.0)
	rocket.place(_at(6.0, 1.0, 3.0), _at(6.0, 1.0, 3.0))
	rocket.velocity = Vector3(0, 0, -20.0)
	rocket._age = 0.0
	await _dash()
	await _wait(0.3)
	_check(_turned.is_empty() and rocket.target == third, "right through your trail")


func test_one_dash_sends_a_rocket_back_only_once() -> void:
	await _duel()
	_target.free()
	# Alone, the rocket is after you again as soon as you have sent it away.
	var first := DodgeRocket.Course.new()
	first.by = _shooter
	first.after = _shooter
	first.at = _at(8.0, 1.0)
	first.velocity = Vector3(-20, 0, 0)
	first.is_turned = true
	first.age = 1.0
	var rocket := DodgeRocket.new(_guns[ROCKETS], first)
	stage.add_child(rocket)
	rocket.place(first.at, first.at)
	await _dash()
	await _wait(0.5)
	_check(_turned.size() == 1, "%d times" % _turned.size())


func test_it_has_to_rest_after_each_use() -> void:
	await _duel()
	await _dash()
	await _wait(1.0)
	await _dash()
	_check(_used.size() == 1, "not twice in a row")
	_near(_shooter.uses.wait[SLIPSTREAM], _abilities[SLIPSTREAM].cooldown - 1.0, 0.05, "seconds to wait")


# --- What can be seen of it -----------------------------------------------


func test_everybody_sees_the_trail_for_as_long_as_it_works() -> void:
	await _duel()
	await _dash()
	await _wait(SECONDS + 0.1)
	var trail: SlipTrail = _shooter.uses.running[0].sight
	_near(trail.length(), FAR, 0.6, "metres long")
	var glow := func() -> float: return trail.get_child(0).material_override.get_shader_parameter(&"age")
	_between(glow.call(), Effects.BAND_AGE, 0.9, "it still glows")
	await _wait(_abilities[SLIPSTREAM].stays - 0.07)
	_check(glow.call() == 1.0, "and no longer once it does nothing any more")
	await _wait(Slipstream.LATE + 0.05)
	_check(not is_instance_valid(trail) and _shooter.uses.running.is_empty(), "then it is gone")


func test_running_on_does_not_make_the_trail_any_longer() -> void:
	await _duel()
	_shooter.walk(Vector2(0, 1))
	await _dash()
	await _wait(SECONDS + 0.02)
	var trail: SlipTrail = _shooter.uses.running[0].sight
	var before := trail.length()
	await _wait(0.15)
	_check(_shooter.position.x - _origin().x > before + 1.0, "you are further away by now")
	_near(trail.length(), before, 0.1, "metres")


func test_a_flash_shows_where_the_trail_has_met_a_rocket() -> void:
	await _duel()
	var rocket := _coming(Vector3(9.0, 1.2, 0.0), 30.0)
	var before := stage.find_children("*", "AudioStreamPlayer3D", true, false)
	await _dash()
	_check(await _comes_back(rocket), "sent back")
	_check(_sounds_in(stage, "slip_back.wav", before) == 1, "with a sound of its own")
	_check(_sounds_in(stage, "bat_shot.wav", before) == 0, "and not that of the bat")


# --- Who has it -----------------------------------------------------------


func test_everybody_has_it_in_dodgeball_and_nobody_anywhere_else() -> void:
	for mode: MatchRules.Mode in MatchRules.Mode.values():
		var is_there: bool = Loadout.new().equipped(_abilities, mode).has(SLIPSTREAM)
		_check(is_there == (mode == MatchRules.Mode.DODGEBALL), "in %s: %s" % [MatchRules.Mode.find_key(mode), is_there])
	var chosen := Loadout.new()
	chosen.abilities = ["Slipstream", "Blink"]
	chosen.mend(_guns, _abilities)
	_check(not "Slipstream" in chosen.abilities, "nor can you choose it: %s" % chosen.abilities)
