extends "res://tests/fight_case.gd"
## What the abilities do to whoever uses them and to others. How they show up in the games of
## friends and in replays is tested there.

var _used: Array[AbilityUse] = []
var _stopped: Array[AbilityUse] = []


## Both can use these two.
func _duel(distance: float, first: int, second := OVERDRIVE) -> void:
	await _face_off(distance)
	_used.clear()
	_stopped.clear()
	for who: Dummy in [_shooter, _target]:
		who.equip([first, second])
	_shooter.used.connect(_used.append)
	_shooter.stopped_using.connect(_stopped.append)


## Presses the key and lets go of it right away.
func _use(at: Vector3, place := 0) -> void:
	_shooter.look_at_point(at)
	_shooter.hold_ability(place)
	await _physics_ticks(1)
	_shooter.hold_ability(place, false)
	await _physics_ticks(1)


func _at(x: float, y := 0.0, z := 0.0) -> Vector3:
	return _origin() + Vector3(x, y, z)


# --- All of them ----------------------------------------------------------


func test_after_each_use_an_ability_has_to_rest() -> void:
	await _duel(40.0, BLINK)
	var ready: Array[int] = []
	_shooter.ready_again.connect(ready.append)
	await _use(_at(20, 1.6))
	_check(_used.size() == 1 and _used[0].ability == _abilities[BLINK], "used once")
	_between(_shooter.uses.share_left(BLINK), 0.95, 1.0, "of the wait is left")
	await _use(_at(20, 1.6))
	_check(_used.size() == 1, "not twice")
	await _wait(_abilities[BLINK].cooldown - 0.2)
	_check(_shooter.uses.share_left(BLINK) > 0.0 and ready.is_empty(), "not a moment too soon")
	await _wait(0.2)
	_check(_shooter.uses.share_left(BLINK) == 0.0 and ready == [BLINK], "ready again")
	await _use(_at(-20, 1.6))
	_check(_used.size() == 2, "used again")


func test_a_press_a_moment_too_early_counts() -> void:
	await _duel(40.0, BLINK)
	await _use(_at(20, 1.6))
	await _wait(_abilities[BLINK].cooldown - 0.15)
	await _use(_at(20, 1.6))
	_check(_used.size() == 1, "still resting")
	await _wait(0.2)
	_check(_used.size() == 2, "as soon as it is ready")


func test_only_those_you_chose_can_be_used_and_only_with_a_key() -> void:
	await _duel(40.0, OVERDRIVE, CLOAK)
	await _wait(0.5)
	_check(_used.is_empty(), "nothing happens by itself")
	await _use(_at(20, 1.6), 1)
	_check(_used.size() == 1 and _used[0].number == CLOAK, "the second key is for the second one")
	_shooter.equip([])
	_check(_shooter.uses.running.is_empty(), "gone as soon as you do not have it any more")
	await _use(_at(20, 1.6))
	_check(_used.size() == 1, "without any, the keys do nothing")


func test_everything_is_over_with_a_life_and_ready_in_the_next() -> void:
	await _duel(6.0, OVERDRIVE, CLOAK)
	await _use(_at(6, 1), 0)
	await _use(_at(6, 1), 1)
	_check(_shooter.uses.running.size() == 2, "both go on")
	var hit := Hit.new()
	hit.amount = 500.0
	hit.shooter = _target
	hit.gun = _guns[RIFLE]
	hit.from = _target.eyes()
	_shooter.take(hit)
	_check(_shooter.down and _shooter.uses.running.is_empty() and _stopped.size() == 2, "nothing is left of them")
	await _wait(Fighter.RESPAWN_TIME + 0.1)
	_check(not _shooter.down and _shooter.uses.share_left(OVERDRIVE) == 0.0 and _shooter.uses.share_left(CLOAK) == 0.0,
			"ready again in the next life")


func test_none_of_them_kills_anybody() -> void:
	for i in _abilities.size():
		await _duel(3.0, i, (i + 1) % _abilities.size())
		_target.health = 4.0
		await _use(_target.middle())
		await _wait(0.6)
		_check(not _target.down and _target.health >= 1.0, "%s leaves them %.0f health" % [_abilities[i].title, _target.health])


func test_each_has_a_help_text_for_every_number_and_starts_on_a_step() -> void:
	for ability in _abilities:
		var help := ability.help()
		var known := 0
		for property in ability.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_EDITOR:
				known += 1
				_check(help.has(property.name), "%s: %s has a text" % [ability.title, property.name])
				var limits: PackedStringArray = property.hint_string.split(",")
				var steps: float = (ability.get(property.name) - limits[0].to_float()) / limits[2].to_float()
				_near(steps, roundf(steps), 0.001, "steps up to %s of %s" % [property.name, ability.title])
		_check(known == help.size(), "%s: %d values, %d texts" % [ability.title, known, help.size()])
		_check(ability.facts().length() < 70 and not ability.facts().is_empty(), "%s: %s" % [ability.title, ability.facts()])
		_check(ability.sound != null and not ability.role.is_empty(), "%s has a sound and a role" % ability.title)


# --- Grapple --------------------------------------------------------------


func test_the_grapple_pulls_you_to_a_wall_as_long_as_you_hold_the_key() -> void:
	await _duel(90.0, GRAPPLE)
	_block(Vector3(28, 0, 0), Vector3(2, 14, 20))
	await _settle()
	_shooter.look_at_point(_at(27, 9))
	_shooter.hold_ability(0)
	await _wait(0.5)
	_check(_shooter.state.mode == Mode.HOOK, "on the line")
	_near(_used[0].to.x, _at(27).x, 0.01, "is where the wall begins")
	_between(_shooter.state.velocity.length(), 23.0, 24.1, "m/s")
	await _wait(1.0)
	_check(_shooter.state.mode != Mode.HOOK and _stopped.size() == 1, "there")
	_between(_shooter.position.x - _origin().x, 24.0, 27.0, "metres away from the start")


func test_whoever_lets_go_of_the_grapple_flies_on() -> void:
	await _duel(90.0, GRAPPLE)
	_block(Vector3(28, 0, 0), Vector3(2, 14, 20))
	await _settle()
	_shooter.look_at_point(_at(27, 9))
	_shooter.hold_ability(0)
	await _wait(0.4)
	var before := _shooter.state.velocity
	_shooter.hold_ability(0, false)
	await _physics_ticks(2)
	_check(_shooter.state.mode == Mode.AIR and _stopped.size() == 1, "flying")
	_near(_shooter.state.velocity.x, before.x, 0.5, "m/s ahead")
	_near(_shooter.state.velocity.y, before.y, 0.6, "m/s up")


func test_the_grapple_needs_something_to_hold_on_to() -> void:
	await _duel(90.0, GRAPPLE)
	_block(Vector3(33, 0, 0), Vector3(2, 14, 20))
	await _settle()
	await _use(_at(32, 1.6))
	_check(_used.size() == 1 and not _used[0].found and _shooter.uses.running.is_empty(), "too far away")
	await _wait(AbilityHandler.MISSED + 0.05)
	_check(_shooter.uses.share_left(GRAPPLE) == 0.0, "ready again soon")
	_block(Vector3(20, 6, 0), Vector3(1, 1, 1))
	await _settle()
	# A bit beside the edge of it.
	await _use(_at(19.5, 7.3))
	_check(_used.size() == 2 and _used[1].found, "a near miss counts")


func test_the_grapple_takes_you_onto_a_roof() -> void:
	await _duel(90.0, GRAPPLE)
	_block(Vector3(24, 0, 0), Vector3(20, 8, 20))
	await _settle()
	for x: float in [0.0, 6.0, 13.0]:
		_shooter.appear_at(_shooter.spawn)
		_shooter.put_at(_at(x))
		await _physics_ticks(2)
		_shooter.look_at_point(_at(14, 7.6))
		_shooter.hold_ability(0)
		var fastest_up := 0.0
		for i in 240:
			await _physics_ticks(1)
			if _shooter.state.mode == Mode.AIR and _shooter.position.y > _at(0, 8).y:
				fastest_up = maxf(fastest_up, _shooter.state.velocity.y)
			if _shooter.state.on_ground() and _shooter.position.y > _at(0, 7.9).y:
				break
		_shooter.hold_ability(0, false)
		_near(_shooter.position.y - _origin().y, 8.0, 0.1, "metres up from %.0f m away" % (14.0 - x))
		_between(fastest_up, 0.0, 5.0, "m/s up at the end")
		_check(_shooter.state.on_ground(), "standing on it with %.1f m/s, %.1f m from the edge" % [_shooter.state.flat_speed(), _shooter.position.x - _at(14).x])


# --- Shockwave ------------------------------------------------------------


func test_the_shockwave_throws_everybody_near_you_away() -> void:
	await _duel(3.0, SHOCKWAVE)
	await _use(_at(3, 1.2))
	_check(_hits.size() == 1 and _hits[0].ability == _abilities[SHOCKWAVE] and _hits[0].gun == null, "hit by it")
	_near(_target.health, 90.0, 0.01, "health is left")
	_between(_target.state.flat_speed(), 10.0, 17.0, "m/s away")
	_check(_target.state.velocity.x > 0.0 and _target.state.velocity.y > 3.0, "away from you and up")
	_check(_own_hits.is_empty() and _shooter.state.velocity.length() < 0.5, "you stay where you are")
	await _face_off(9.0)
	_shooter.equip([SHOCKWAVE, BLINK])
	await _use(_at(9, 1.2))
	_check(_hits.is_empty(), "not from far away")


func test_a_wall_stops_the_shockwave() -> void:
	await _duel(4.0, SHOCKWAVE)
	_block(Vector3(3.2, 0, 0), Vector3(0.4, 4, 8))
	await _settle()
	await _use(_at(-20, 1.6))
	_check(_hits.is_empty(), "nobody is hit behind it")


func test_the_shockwave_turns_shots_around() -> void:
	await _duel(30.0, SHOCKWAVE)
	var turned: Array[int] = []
	_shooter.shot_turned.connect(func(shot: Projectile, new_number: int, _where: Vector3, _velocity: Vector3) -> void:
		turned.append_array([shot.number, new_number]))
	_target.look_at_point(_shooter.middle())
	_guns[ROCKETS].shoot(_target, _target.eyes(), (_shooter.middle() - _target.eyes()).normalized(), 7)
	await _wait(0.52)
	_check(_own_hits.is_empty(), "on its way")
	await _use(_target.middle())
	_check(turned == [7, -1], "%s are its old and its new number" % [turned])
	await _wait(1.0)
	_check(_own_hits.is_empty() and _hits.size() == 1 and _hits[0].shooter == _shooter and _hits[0].gun == _guns[ROCKETS],
			"it hits whoever fired it")


func test_the_shockwave_lifts_you_off_the_floor_you_aim_at() -> void:
	await _duel(40.0, SHOCKWAVE)
	await _use(_shooter.eyes() + Vector3(0.01, -1.0, 0))
	var highest := 0.0
	for i in 90:
		await _physics_ticks(1)
		highest = maxf(highest, _shooter.position.y - _origin().y)
	_between(highest, 2.8, 3.6, "metres up")
	await _duel(40.0, SHOCKWAVE)
	await _use(_at(40, 1.6))
	await _wait(0.1)
	_check(_shooter.state.on_ground(), "but not if you look ahead")


# --- Blink ----------------------------------------------------------------


func test_blink_goes_where_your_keys_point_or_else_where_you_look() -> void:
	await _duel(40.0, BLINK)
	await _use(_at(20, 1.6))
	_near(_shooter.position.x - _origin().x, 9.0, 0.3, "metres ahead")
	_near(_used[0].to.distance_to(_used[0].from), 9.0, 0.1, "metres, as others hear of it")
	await _duel(40.0, BLINK)
	_shooter.walk(Vector2(-1, 0))
	await _physics_ticks(1)
	await _use(_at(20, 1.6))
	_near(_shooter.position.z - _origin().z, -9.0, 0.4, "metres to the left")


# --- Rewind ---------------------------------------------------------------


func test_rewind_takes_you_back_to_where_you_were_and_heals_you() -> void:
	await _duel(60.0, REWIND)
	_shooter.look_at_point(_at(60, 1.6))
	_shooter.walk(Vector2(0, 1))
	await _wait(1.0)
	var then := _shooter.position
	_shooter.health = 90.0
	await _wait(3.0)
	_shooter.health = 20.0
	var far := _shooter.position.distance_to(then)
	await _use(_at(60, 1.6))
	_check(_used.size() == 1 and _used[0].found and _shooter.is_safe(), "on the way back")
	var middle := _shooter.position
	_guns[RIFLE].shoot(_target, _target.eyes(), (_shooter.middle() - _target.eyes()).normalized(), 1)
	_check(_own_hits.is_empty(), "nothing hits you on the way")
	await _wait(_abilities[REWIND].flight)
	_check(not _shooter.is_safe() and _stopped.size() == 1, "there")
	_between(_shooter.position.distance_to(then), 0.0, 1.0, "metres from where you were, after %.1f m" % far)
	_check(middle.distance_to(then) > 2.0, "not all at once")
	_near(_shooter.health, 60.0, 0.01, "health")
	_near(_shooter.state.flat_speed(), 9.0, 0.5, "m/s, as you had then")


func test_rewind_gives_back_no_more_than_you_have_lost() -> void:
	await _duel(60.0, REWIND)
	await _wait(3.2)
	_shooter.health -= 15.0
	await _use(_at(60, 1.6))
	await _wait(0.5)
	_near(_shooter.health, 100.0, 0.01, "health")
	await _duel(60.0, REWIND)
	_shooter.health = 30.0
	await _wait(3.2)
	await _use(_at(60, 1.6))
	await _wait(0.5)
	_near(_shooter.health, 30.0, 0.01, "health, if you had no more then")


func test_right_after_a_start_there_is_nothing_to_go_back_to() -> void:
	await _duel(60.0, REWIND)
	_shooter.appear_at(_shooter.spawn)
	await _use(_at(60, 1.6))
	_check(_used.size() == 1 and not _used[0].found, "nothing")


# --- Barrier --------------------------------------------------------------


func _walls() -> Array[Node]:
	return Nearby.all(RaisedWall.GROUP, _shooter)


func test_a_wall_rises_where_you_look_and_sinks_again() -> void:
	await _duel(20.0, BARRIER)
	await _use(_at(8, 0.0))
	_check(_walls().size() == 1, "there is one")
	var wall: RaisedWall = _walls()[0]
	_near(wall.position.x, _at(8).x, 0.05, "is where it stands")
	await _wait(0.2)
	_check(not Trace.is_clear(_shooter, _shooter.eyes(), _target.eyes()), "it is in the way")
	_check(not Trace.is_clear(_shooter, _at(4, 1, 2.3), _at(12, 1, 2.3)) and not Trace.is_clear(_shooter, _at(4, 1, -2.3), _at(12, 1, -2.3)),
			"5 m wide")
	_check(Trace.is_clear(_shooter, _at(4, 1, 2.7), _at(12, 1, 2.7)) and Trace.is_clear(_shooter, _at(4, 3.1), _at(12, 3.1)),
			"no wider and no higher than 3 m")
	await _wait(_abilities[BARRIER].seconds)
	_check(_walls().is_empty() and _stopped.size() == 1 and not _stopped[0].landed, "gone after its time")
	_check(Trace.is_clear(_shooter, _shooter.eyes(), _target.eyes()), "and nothing is in the way any more")


func test_a_wall_goes_with_whoever_raised_it() -> void:
	await _duel(20.0, BARRIER)
	await _use(_at(8, 0.0))
	_check(_walls().size() == 1, "there is one")
	_shooter.free()
	_shooter = _target
	await _physics_ticks(2)
	_check(_walls().is_empty(), "gone, like whoever raised it")


func test_enough_damage_breaks_a_wall() -> void:
	await _duel(20.0, BARRIER)
	await _use(_at(8, 0.0))
	await _wait(0.2)
	_check(_shoot(RAIL, _target.middle()) == null, "it stops a shot")
	_check(_walls().size() == 1, "one is not enough")
	_shoot(RAIL, _target.middle())
	_guns[RAIL].shoot(_target, _target.eyes(), (_shooter.middle() - _target.eyes()).normalized(), 1)
	await _physics_ticks(1)
	_check(_walls().is_empty() and _stopped.size() == 1 and _stopped[0].landed, "three of 60 are")
	_check(_shoot(RAIL, _target.middle()) != null, "the next one goes through")


func test_blasts_break_a_wall_too() -> void:
	await _duel(20.0, BARRIER)
	await _use(_at(8, 0.0))
	await _wait(0.2)
	for i in 2:
		_check(_walls().size() == 1, "still there before rocket %d" % (i + 1))
		_shoot(ROCKETS, _at(8, 1.5))
		await _wait(0.4)
	_check(_walls().is_empty(), "broken")
	await _duel(20.0, BARRIER)
	await _use(_at(8, 0.0))
	await _wait(0.2)
	for i in 4:
		_check(_walls().size() == 1, "still there before rocket %d beside it" % (i + 1))
		RaisedWall.take_blast(_shooter, _at(7.0, 1.0), _guns[ROCKETS])
		await _physics_ticks(1)
	_check(_walls().is_empty(), "broken, too")


func test_whoever_stands_there_goes_up_with_the_wall_or_aside() -> void:
	for x: float in [8.0, 8.2, 8.5, 7.4]:
		await _duel(x, BARRIER)
		_target.position = _at(x)
		await _use(_at(8, 0.0))
		await _wait(0.3)
		var wall: RaisedWall = _walls()[0]
		var at := wall.to_local(_target.position)
		_check(at.y > wall.size.y - 0.05 or absf(at.z) > RaisedWall.THICK * 0.5 + PlayerMover.RADIUS - 0.01,
				"from %.1f m: %.2f m beside it, %.2f m up" % [x, absf(at.z), at.y - RaisedWall.FOOT])


func test_you_can_run_along_a_raised_wall_and_nothing_holds_you_once_it_is_gone() -> void:
	await _duel(60.0, BARRIER)
	await _use(_at(4, 0.0))
	await _wait(0.3)
	var wall: RaisedWall = _walls()[0]
	_shooter.put_at(wall.to_global(Vector3(0.0, 1.8, 0.75)))
	_shooter.hold_latch()
	await _wait(0.3)
	_check(_shooter.state.mode == Mode.LATCH, "holding on to it")
	_shooter.stop_using(_shooter.uses.running[0])
	await _wait(0.1)
	_check(_shooter.state.mode == Mode.AIR, "falling")


# --- Swap -----------------------------------------------------------------


func test_you_trade_places_with_whoever_is_closest_to_your_crosshair() -> void:
	await _duel(15.0, SWAP)
	var other := _fighter(Vector3(10, 0, 3))
	await _physics_ticks(2)
	var here := _shooter.position
	var there := _target.position
	await _use(_at(15, 1.0, 1.2))
	_check(_used.size() == 1 and _used[0].found, "looking about their way is enough")
	_check(_shooter.position.distance_to(there) < 0.1 and _target.position.distance_to(here) < 0.1, "you have traded places")
	_check(other.position.distance_to(_at(10, 0, 3)) < 0.1, "somebody else was further away from it")
	_near(_target.health, 100.0, 0.01, "health")


func test_a_head_over_a_wall_or_a_shoulder_around_a_corner_is_enough_to_trade_places() -> void:
	for wall: Array in [[Vector3(14, 0, 0), Vector3(1, 1.7, 4)], [Vector3(14, 0, -1.85), Vector3(1, 4, 4)]]:
		await _duel(15.0, SWAP)
		_block(wall[0], wall[1])
		await _settle()
		_check(not Trace.is_clear(_shooter, _shooter.eyes(), _target.middle()), "the middle is hidden")
		await _use(_target.middle())
		_check(_hits.size() == 1, "behind a wall of %v" % wall[1])


func test_they_stay_where_they_were_in_your_sights_but_look_the_other_way() -> void:
	for up: float in [0.0, 5.0]:
		await _duel(15.0, SWAP)
		if up:
			_block(Vector3(15, 0, 0), Vector3(4, up, 4))
			await _settle()
			_target.put_at(_at(15, up))
		_target.look_at_point(_shooter.eyes())
		var beside := _target.middle() + Vector3(0, 0.3, 0.8)
		_shooter.look_at_point(beside)
		var before := _off_their_middle()
		await _use(beside)
		_check(_hits.size() == 1, "%.0f m further up" % up)
		_check(_off_their_middle().distance_to(before) < deg_to_rad(0.5), "they are as far from your crosshair as before")
		var angle := rad_to_deg(_target.look().angle_to(_shooter.eyes() - _target.eyes()))
		_check(angle > 130.0, "they look away from you by %.0f degrees" % angle)


## How far you look past them, to the left and up, in radians.
func _off_their_middle() -> Vector2:
	var way := (_target.middle() - _shooter.eyes()).normalized()
	return Vector2(angle_difference(atan2(-way.x, -way.z), _shooter.yaw), _shooter.pitch - asin(way.y))


func test_you_keep_your_speed_and_they_lose_theirs() -> void:
	await _duel(20.0, SWAP)
	_shooter.look_at_point(_target.middle())
	_shooter.walk(Vector2(0, 1))
	_target.look_at_point(_at(20, 1.6, 20))
	_target.walk(Vector2(0, 1))
	await _wait(0.5)
	var yours := _shooter.state.velocity
	var theirs := _target.state.velocity
	_check(yours.x > 5.0 and theirs.z > 5.0, "both run")
	await _use(_target.middle())
	_near(_shooter.state.velocity.x, -yours.x, 0.5, "m/s, still at them")
	_check(_target.state.velocity.length() < theirs.length() * 0.5, "they have to start again")
	await _wait(0.2)
	_near(_shooter.state.velocity.length(), yours.length(), 0.5, "m/s, and your keys mean the same")


func test_what_was_about_to_hit_you_hits_them() -> void:
	await _duel(15.0, SWAP)
	_guns[ROCKETS].shoot(_target, _target.eyes(), (_shooter.middle() - _target.eyes()).normalized(), 1)
	var rocket: Projectile = tree.get_first_node_in_group(Projectile.GROUP)
	while rocket.global_position.distance_to(_shooter.middle()) > 4.0:
		await tree.physics_frame
	await _use(_target.middle())
	await _wait(0.4)
	_check(_own_hits.is_empty(), "nothing hit you")
	_check(_hits.any(func(hit: Hit) -> bool: return hit.gun is RocketLauncher), "their own rocket got them")


func test_nothing_happens_if_you_see_nobody_there_and_you_can_soon_try_again() -> void:
	for why: String in ["too far away", "too far from your crosshair", "behind a wall", "cloaked", "on their way back in time"]:
		await _duel(35.0 if why == "too far away" else 15.0, SWAP, REWIND if "time" in why else CLOAK)
		var at := _target.middle()
		match why:
			"too far from your crosshair":
				at = _at(15, 1.0, 10)
			"behind a wall":
				_block(Vector3(10, 0, 0), Vector3(1, 4, 8))
				await _settle()
			"cloaked", "on their way back in time":
				await _wait(1.0)
				_target.hold_ability(1)
				await _physics_ticks(1)
				_check(_target.is_hidden() or _target.is_safe(), why)
		await _use(at)
		_check(_used.size() == 1 and not _used[0].found and _shooter.position.distance_to(_at(0)) < 0.1, why)
		_check(not _hits.any(func(hit: Hit) -> bool: return hit.ability is Swap), "they are where they were")
		_between(_shooter.uses.wait[SWAP], 0.5, 1.0, "s until the next try")


func test_whoever_falls_because_of_a_swap_was_killed_by_it() -> void:
	await _duel(15.0, SWAP)
	await _use(_target.middle())
	_check(_hits.size() == 1, "swapped")
	var deaths: Array[Hit] = []
	_target.died.connect(deaths.append)
	_target._perish(DeadlyPlace.Kind.VOID)
	_check(deaths.size() == 1 and deaths[0].shooter == _shooter and deaths[0].ability == _abilities[SWAP] and deaths[0].gun == null,
			"the void only did the rest")


# --- Cloak ----------------------------------------------------------------


func test_a_cloak_hides_you_until_its_time_is_over() -> void:
	await _duel(15.0, CLOAK)
	_check(not _shooter.is_hidden(), "to be seen")
	await _use(_target.middle())
	await _wait(0.1)
	_check(_shooter.is_hidden() and _shooter._body.clearness < 0.2, "%.2f of you is left to see" % _shooter._body.clearness)
	await _wait(_abilities[CLOAK].seconds)
	_check(not _shooter.is_hidden() and _shooter._body.clearness == 1.0 and _stopped.size() == 1, "to be seen again")


func test_whoever_attacks_or_uses_the_other_ability_is_seen() -> void:
	await _duel(15.0, CLOAK, BLINK)
	await _use(_target.middle())
	await _wait(0.1)
	_shooter.hold_fire()
	await _physics_ticks(2)
	_shooter.hold_fire(false)
	_check(not _shooter.is_hidden(), "after a shot")
	await _duel(15.0, CLOAK, BLINK)
	await _use(_target.middle())
	await _use(_target.middle(), 1)
	_check(not _shooter.is_hidden() and _used.size() == 2, "after a blink")


func test_whoever_dies_cloaked_can_be_seen() -> void:
	for which: int in [RIFLE, KATANA]:
		await _duel(1.6, CLOAK)
		await _use(_target.middle())
		await _wait(0.1)
		_check(_shooter.is_hidden(), "cloaked")
		_shooter.health = 1.0
		var hit := Hit.new()
		hit.shooter = _target
		hit.gun = _guns[which]
		hit.from = _target.eyes()
		hit.amount = 50.0
		_target.look_at_point(_shooter.middle())
		_shooter.take(hit)
		await _physics_ticks(2)
		var body: DeadBody = stage.find_children("*", "DeadBody", true, false).back()
		var looks := body.find_children("*", "MeshInstance3D", true, false).filter(
				func(look: MeshInstance3D) -> bool: return look.mesh is CapsuleMesh)
		_check(looks.size() > 5 and looks.all(func(look: MeshInstance3D) -> bool: return look.material_override == body.skin),
				"%s: the dead body is not made of glass" % _guns[which].title)
		_check(body.skin.get_shader_parameter(&"is_painted") != null, "and it is painted like they were")


# --- Overdrive ------------------------------------------------------------


func test_others_see_whoever_is_in_overdrive() -> void:
	await _duel(60.0, OVERDRIVE)
	await _use(_target.middle())
	await _wait(1.0)
	var lines := func() -> int:
		return stage.get_children().filter(func(thing: Node) -> bool: return thing is MeshInstance3D).size()
	_check(lines.call() == 0, "not while they stand")
	_shooter.walk(Vector2(0, -1))
	await _wait(0.6)
	_check(lines.call() > 6, "while they run, %d lines hang behind them" % lines.call())


func test_overdrive_makes_feet_and_hands_faster() -> void:
	await _duel(80.0, OVERDRIVE)
	_shooter.state.stamina = 0.0
	_shooter.walk(Vector2(0, 1))
	await _use(_at(80, 1.6))
	_check(_shooter.state.stamina > 0.95, "not tired")
	await _wait(1.0)
	_near(_shooter.state.flat_speed(), 9.0 * 1.25, 0.1, "m/s")
	var before := _shooter.guns.fired
	_shooter.hold_fire()
	await _wait(1.5)
	_shooter.hold_fire(false)
	_between(_shooter.guns.fired - before, 19, 20.5, "shots of the rifle in 1.5 s")
	await _wait(1.6)
	_check(_stopped.size() == 1, "over")
	await _wait(2.0)
	_near(_shooter.state.flat_speed(), 9.0, 0.1, "m/s again")


# --- Your only gun --------------------------------------------------------


## The rifle and the rocket launcher stand for all guns here.
func test_a_gun_can_be_better_where_it_is_your_only_one() -> void:
	await _duel(6.0, OVERDRIVE)
	var rifle := _guns[RIFLE]
	var rockets: Launcher = _guns[ROCKETS]
	for gun: Gun in [rifle, rockets]:
		gun.pace_alone = 1.5
		gun.might_alone = 1.2
	for mode: MatchRules.Mode in [MatchRules.Mode.GUNS, MatchRules.Mode.ABILITIES]:
		var is_alone := mode == MatchRules.Mode.ABILITIES
		var might := 1.2 if is_alone else 1.0
		_shooter.rules.mode = mode
		_target.health = 1000.0
		_shooter.look_at_point(_at(-20, 1.6))
		var before := _shooter.guns.fired
		_shooter.hold_fire()
		await _wait(1.0)
		_shooter.hold_fire(false)
		_near(_shooter.guns.fired - before, rifle.fire_rate * (1.5 if is_alone else 1.0), 1.0, "shots of the rifle in a second")

		_near(_shoot(RIFLE, _target.middle()).amount, rifle.damage * might, 0.01, "health for one of them")
		rockets.burst(_target.middle(), _shooter, _target)
		_near(_hits[-1].amount, rockets.damage * might, 0.01, "for a rocket")
		_shooter.health = 100.0
		rockets.burst(_shooter.middle(), _shooter)
		_near(_own_hits[-1].amount, rockets.blast_damage * _shooter.rules.self_damage / 100.0, 1.0, "and as much as ever for your own")
	for gun: Gun in [rifle, rockets]:
		gun.pace_alone = gun.get_script().new().pace_alone
		gun.might_alone = gun.get_script().new().might_alone


func test_the_desert_eagle_hits_as_hard_as_ever() -> void:
	_check(_guns[EAGLE].might_alone == 1.0, "two shots to the body, and one to the head has enough for three")


func test_no_blade_is_better_there() -> void:
	for which in BLADES:
		_check(_guns[which].pace_alone == 1.0 and _guns[which].might_alone == 1.0, "the %s is as it was" % _guns[which].title)
