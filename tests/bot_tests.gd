extends "res://tests/fight_case.gd"
## What the opponent notices, how it aims, and whether it finds its way.

const Level := MatchRules.Opponent
const PLAYING: Array[Level] = [Level.EASY, Level.MEDIUM, Level.HARD, Level.EXTRA_HARD]
const ARENAS: Array[String] = ["figure_eight", "playground", "octagon", "yin_yang"]

var _bot: Bot


# --- Finding a way --------------------------------------------------------


func test_the_ways_belong_to_the_arena_as_it_is_now() -> void:
	for title in ARENAS:
		var arena := await _open(title)
		_check(_paths_of(title).made_for == ArenaPaths.fingerprint(arena),
				"%s has changed, so run tools/write_paths.gd again" % title)
		arena.free()


func test_it_gets_wherever_it_wants() -> void:
	for title in ARENAS:
		var arena := await _open(title)
		var paths := _paths_of(title)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 25:
			var from := paths.spots[rng.randi_range(0, paths.spots.size() - 1)]
			var to := rng.randi_range(0, paths.spots.size() - 1)
			var time := _travel(paths, from, to)
			_check(time < 14.0, "%s: from %v to %v takes %.1f s" % [title, from, paths.spots[to], time])
		arena.free()


func _travel(paths: ArenaPaths, from: Vector3, to: int) -> float:
	var world := tree.root.get_world_3d()
	var mover := PlayerMover.new(world.space, MoveTuning.new())
	var pilot := Pilot.new(world.space, paths)
	var state := MoveState.new()
	var command := MoveCommand.new()
	mover.place(state, from + Vector3.UP * 0.01)
	pilot.go_to(from, to)
	var time := 0.0
	while not pilot.has_arrived() and time < 20.0:
		if pilot.is_stuck() and state.on_ground():
			pilot.go_to(state.position, to)
		pilot.follow(state, command, TICK)
		mover.step(state, command, TICK)
		time += TICK
	return time


# --- Seeing and hearing ---------------------------------------------------


func test_it_sees_what_is_in_front_but_not_through_walls() -> void:
	await _meet(12.0, Level.EXTRA_HARD)
	_bot.set_physics_process(false)
	_bot._find_enemy()
	for degrees: float in [0.0, 50.0, -50.0]:
		_bot.yaw = deg_to_rad(degrees - 90.0)
		_check(_bot._can_see(_target), "%d degrees off the middle of its view" % degrees)
	for degrees: float in [80.0, 180.0]:
		_bot.yaw = deg_to_rad(degrees - 90.0)
		_check(not _bot._can_see(_target), "not %d degrees off" % degrees)
	_bot.yaw = deg_to_rad(-90.0)
	_block(Vector3(6, 0, 0), Vector3(0.5, 4, 6))
	await _settle()
	_check(not _bot._can_see(_target), "not through a wall")


func test_it_notices_you_a_moment_late() -> void:
	for level in PLAYING:
		await _meet(12.0, level)
		_bot.yaw = deg_to_rad(-90.0)
		var time := 0.0
		while not _bot._sees and time < 2.0:
			_bot.yaw = deg_to_rad(-90.0)
			await tree.physics_frame
			time += TICK
		_near(time, _bot.skill.reaction, Bot.LOOK_TIME + 0.03, "%s: seconds" % Level.find_key(level))


func test_it_hears_shots_but_only_roughly_where() -> void:
	await _meet(20.0, Level.HARD)
	_block(Vector3(10, 0, 0), Vector3(0.5, 6, 60))
	await _settle()
	_check(_bot._unseen_for == INF, "knows nothing yet")
	_target.hold_fire()
	await _wait(_bot.skill.reaction * 0.8)
	_check(_bot._unseen_for == INF, "and it takes a moment")
	await _wait(_bot.skill.reaction * 0.3)
	_check(_bot._unseen_for < Bot.MEMORY, "a shot gives you away")
	_between(_bot._known.distance_to(_target.position), 0.01, 3.0, "metres off")


func test_it_hears_a_blade_only_from_nearby() -> void:
	for distance: float in [20.0, 7.0]:
		await _meet(distance, Level.HARD, 3)
		_block(Vector3(distance * 0.5, 0, 0), Vector3(0.5, 6, 60))
		await _settle()
		_target.take_out(KARAMBIT)
		# Until it has noticed how they came down there, too.
		await _wait(0.5)
		_bot._unseen_for = INF
		# It has not stood still all that time.
		_bot.state.position = _origin()
		await _physics_ticks(1)
		_target.hold_fire()
		await _physics_ticks(3)
		_target.hold_fire(false)
		await _wait(_bot.skill.reaction)
		_check(_target.guns.fired == 1, "one slash")
		_check((_bot._unseen_for < Bot.MEMORY) == (distance < 10.0), "%d m away, behind a wall" % distance)


## An easy one knows where they are, too, but takes its time.
func test_it_comes_for_somebody_who_is_given_away() -> void:
	for level: Level in [Level.MEDIUM, Level.HARD, Level.EXTRA_HARD]:
		var time := await _mostly_takes(10.0, func() -> Callable:
			await _meet(16.0, level, 41, Rect2(7, -7, 2, 14))
			_block(Vector3(8, 0, 0), Vector3(0.5, 6, 12))
			await _settle()
			# They keep looking at the wall that it is behind.
			_target.yaw = deg_to_rad(90.0)
			_target.is_revealed = true
			return func() -> bool: return _bot._sees)
		_check(time < 6.0, "%s mostly sees them after %.1f s" % [Level.find_key(level), time])


func test_it_comes_from_where_they_do_not_look() -> void:
	seed(1)
	await _meet(12.0, Level.EXTRA_HARD)
	_bot.set_physics_process(false)
	_bot._find_enemy()
	var behind := 0
	for i in 40:
		_target.yaw = randf_range(-PI, PI)
		_bot._known_yaw = _target.yaw
		var spot := _bot.paths.spots[_bot._way_to_get_at(_target.position, _bot.paths.nearest(_bot.position))]
		var out := (spot - _target.position) * Vector3(1, 0, 1)
		if Vector3.FORWARD.rotated(Vector3.UP, _target.yaw).dot(out.normalized()) < 0.2:
			behind += 1
		_check(out.length() < 20.0, "%.0f m away from them" % out.length())
	_check(behind >= 30, "%d of 40 times not from the front" % behind)


# --- Fighting -------------------------------------------------------------


func test_everyone_can_beat_somebody_who_stands_still() -> void:
	for level in PLAYING:
		var time := await _mostly_takes(30.0, func() -> Callable:
			await _meet(12.0, level)
			return func() -> bool: return _target.down)
		_check(time < 30.0, "%s mostly takes %.1f s" % [Level.find_key(level), time])


func test_it_does_not_run_circles_around_somebody_without_firing() -> void:
	# With these it used to do that for 7 s and more.
	for roll: int in [1, 16, 19]:
		seed(roll)
		await _meet(12.0, Level.MEDIUM)
		var quiet := [0.0]
		_bot.fired.connect(func(_gun: Gun) -> void: quiet[0] = 0.0)
		var longest := 0.0
		for tick in 12 * 120:
			await tree.physics_frame
			_target.health = _target.rules.health
			quiet[0] = 0.0 if _bot.guns.is_loading or not _bot._can_see(_target) else quiet[0] + TICK
			longest = maxf(longest, quiet[0])
		_check(longest < 4.5, "it has them in view for %.1f s without a shot" % longest)


func test_a_target_runs_but_never_fires() -> void:
	seed(3)
	await _meet(12.0, Level.TARGET)
	var walked := 0.0
	for i in 720:
		await tree.physics_frame
		walked += _bot.state.flat_speed() * TICK
	_check(_bot.guns.fired == 0 and _target.health == _target.rules.health, "you are safe from it")
	_check(walked > 20.0, "it keeps moving (%.0f m)" % walked)


func test_a_shot_throws_its_aim_up_as_far_as_yours() -> void:
	await _face_to_face([EAGLE, SHOTGUN, ROCKETS])
	_bot.set_physics_process(false)
	_bot.guns.current = EAGLE
	var pitches: Array[float] = []
	for i in 120:
		if i == 60:
			_bot._on_fired(_guns[EAGLE], 0)
		_bot._now += TICK
		_bot._steady_aim(TICK)
		_bot._aim(TICK)
		pitches.append(rad_to_deg(_bot.pitch))
	_near(pitches.max() - pitches[59], _guns[EAGLE].recoil, 1.0, "degrees up")
	_near(pitches[-1] - pitches[59], 0.0, 1.5, "degrees left once it has pulled the gun down")


func test_its_aim_is_no_faster_than_a_hand() -> void:
	for level in PLAYING:
		seed(level)
		await _meet(6.0, level)
		var most := 0.0
		var before := _bot.yaw
		for i in 480:
			await tree.physics_frame
			# What its own shots do to its aim is not its hand.
			if not _bot.down and _bot._throw.length() + _bot._thrown.length() < 0.001:
				most = maxf(most, absf(angle_difference(before, _bot.yaw)))
			before = _bot.yaw
		_check(rad_to_deg(most) / TICK <= _bot.skill.turning + 0.1,
				"%s turns %.0f degrees per second" % [Level.find_key(level), rad_to_deg(most) / TICK])


func test_it_takes_three_guns_that_go_well_together() -> void:
	await _meet(12.0, Level.EXTRA_HARD)
	_bot.set_physics_process(false)
	var sets := {}
	for i in 80:
		_bot.appear_at(_bot.spawn)
		var three := _bot.carried.slice(0, -1)
		three.sort()
		sets[three] = true
		_check(three.size() == Loadout.SIZE and _bot.carried[-1] in BLADES, "three guns and a blade: %s" % [_bot.carried])
		_check(_bot.guns.current in _bot.carried, "it holds one of them")
	_check(sets.size() > 8, "%d different sets in 80 lives" % sets.size())
	for three: Array in sets:
		for distance: float in [5.0, 12.0, 24.0]:
			_check(three.any(func(which: int) -> bool:
				return _guns[which].best_from <= distance and distance <= _guns[which].best_to),
				"%s have nothing for %d m" % [three.map(func(which: int) -> String: return _guns[which].title), distance])


func test_it_only_uses_what_it_carries_and_not_always_the_same() -> void:
	await _meet(12.0, Level.EXTRA_HARD)
	_target.rules.health = 100000.0
	_target.health = 100000.0
	var used := {}
	_bot.fired.connect(func(gun: Gun) -> void:
		used[gun.title] = true
		_check(_guns.find(gun) in _bot.carried, "%s is not with it" % gun.title))
	for i in 8:
		await _wait(3.0)
		_bot.appear_at(_bot.spawn)
	_check(used.size() >= 3, "guns used: %s" % [used.keys()])


# --- Its blade ------------------------------------------------------------


func test_with_nothing_loaded_it_slashes_whoever_is_close() -> void:
	for level in PLAYING:
		var time := await _mostly_takes(8.0, func() -> Callable:
			await _meet(3.0, level, 3)
			_bot.carry(_bot.carried.slice(0, -1) + ([KARAMBIT] as Array[int]))
			_look_at_each_other()
			_target.was_hit.connect(func(hit: Hit) -> void: _check(hit.gun is Blade, "with its blade"))
			return func() -> bool:
				_unload(_bot)
				return _target.down)
		_check(time < 8.0, "%s mostly takes %.1f s" % [Level.find_key(level), time])


func test_a_good_one_strikes_hard_from_behind() -> void:
	for case: Array in [[Level.HARD, KARAMBIT], [Level.EXTRA_HARD, KARAMBIT], [Level.EXTRA_HARD, KATANA], [Level.EXTRA_HARD, BUTTERFLY], [Level.EXTRA_HARD, BAT]]:
		var level: Level = case[0]
		var quick := 0
		for i in 20:
			seed(level * 10 + i)
			await _meet(3.0, level, 3)
			_bot.carry(_bot.carried.slice(0, -1) + ([case[1]] as Array[int]))
			_look_at_each_other()
			var hits := _hits_on(_target)
			var time := 0.0
			while hits.is_empty() and time < 3.0:
				_look_away(_target)
				await tree.physics_frame
				time += TICK
			if hits and hits[0].gun is Blade and hits[0].is_special and _target.down:
				quick += 1
		_check(quick >= 4, "%s killed %d of 20 with one strike, %s" % [Level.find_key(level), quick, _guns[case[1]].title])


## Anywhere else it has better things to do.
func test_a_good_one_bats_you_off_an_edge() -> void:
	const HIGH := 20.0
	for where: String in ["next to an edge", "next to a wall", "in the middle"]:
		var fallen := 0
		var swings: Array[int] = [0]
		for i in 6:
			seed(i)
			if where == "in the middle":
				await _meet(4.5, Level.EXTRA_HARD)
			else:
				await _on_a_plate(HIGH, [])
				_target = _fighter(Vector3(4.5, HIGH, 0))
			if where == "next to a wall":
				await _put_up_a_wall(HIGH)
			var height := _target.position.y
			_target.set_physics_process(true)
			_bot.carry([SHOTGUN, BAT])
			_look_at_each_other()
			_bot.fired.connect(func(gun: Gun) -> void: swings[0] += int(gun is Blade))
			var time := 0.0
			while _target.position.y > height - 2.0 and time < 3.0:
				await tree.physics_frame
				time += TICK
				_target.look_at_point(_bot.middle())
				_target.health = 1000.0
				_bot.guns.loaded[SHOTGUN] = 6
			fallen += int(time < 3.0)
		if where == "next to an edge":
			_check(fallen >= 3, "%s, %d of 6 fell within 3 s" % [where, fallen])
		else:
			_check(swings[0] <= 6, "%s, it swung %d times in 18 s" % [where, swings[0]])


func test_an_easy_one_never_strikes_hard() -> void:
	seed(2)
	await _meet(3.0, Level.EASY, 3)
	_look_at_each_other()
	_target.rules.health = 100000.0
	_target.health = 100000.0
	var hard := [0]
	_bot.wound_up.connect(func() -> void: hard[0] += 1)
	for tick in 6 * 120:
		_unload(_bot)
		await tree.physics_frame
	_check(hard[0] == 0 and _target.health < 100000.0, "it only slashes")


func test_it_brings_no_knife_to_a_gunfight() -> void:
	for i in 3:
		seed(i)
		await _meet(16.0, Level.EXTRA_HARD)
		_look_at_each_other()
		_bot.rules.health = 100000.0
		_bot.health = 100000.0
		# Until it has noticed anybody it runs with its blade.
		await _wait(0.5)
		var farthest := 0.0
		for tick in 5 * 120:
			_target.look_at_point(_bot.middle())
			_target.hold_fire()
			_target.health = 100.0
			await tree.physics_frame
			if _bot.position.y < -1.0:
				# Over the edge of the floor. After that it begins with its blade again.
				break
			if _bot.gun() is Blade:
				farthest = maxf(farthest, _bot.position.distance_to(_target.position))
		_check(farthest < 11.0, "its blade was out %.1f m away" % farthest)


# --- Dashing --------------------------------------------------------------


# --- Loading --------------------------------------------------------------


func test_alone_a_good_one_loads_every_gun_it_carries() -> void:
	for level in PLAYING:
		await _meet(20.0, level)
		_target.down = true
		_target.set_physics_process(false)
		for which in _bot.carried.slice(0, -1):
			_bot.guns.loaded[which] = 1
		await _wait(14.0)
		var full := _bot.carried.slice(0, -1).filter(func(which: int) -> bool:
			return _bot.guns.loaded[which] >= _bot.arsenal[which].shots * Bot.ENOUGH)
		_check((full.size() == Loadout.SIZE) == (level != Level.EASY),
				"%s has loaded %d of them" % [Level.find_key(level), full.size()])


func test_in_a_fight_it_takes_out_another_gun_instead() -> void:
	await _face_to_face([RIFLE, SHOTGUN, ROCKETS])
	_bot.guns.current = RIFLE
	_bot.guns.loaded[RIFLE] = 0
	await _wait(0.8)
	_check(_bot.guns.current != RIFLE, "it holds %s" % _bot.gun().title)
	_check(_bot.guns.loaded[RIFLE] == 0, "and the other one stays empty")


func test_with_nothing_loaded_it_loads_and_hides() -> void:
	await _face_to_face([RIFLE, RAIL, PLASMA])
	_unload(_bot)
	_bot.guns.current = RIFLE
	for tick in 360:
		# Out of reach for any blade.
		_target.position = _bot.position + Vector3(12, 0, 0)
		_target.state.position = _target.position
		await tree.physics_frame
		if tick == 60:
			_check(_bot.guns.is_loading, "it loads")
			_check(_bot._would_rather_hide(), "and would rather not be seen")
	_check(_bot._carried_guns().any(_bot._is_loaded), "it does not stop halfway")


func test_a_good_one_comes_for_you_while_you_load() -> void:
	for level: Level in [Level.EASY, Level.EXTRA_HARD]:
		await _meet(6.0, level, 9)
		_block(Vector3(5, 0, 0), Vector3(0.5, 6, 60))
		await _settle()
		await _wait(0.5)
		_bot._unseen_for = INF
		_target.take_out(RIFLE)
		_target.guns.loaded[RIFLE] = 0
		await _wait(1.0)
		_check(_target.guns.is_loading, "they load")
		_check((_bot._unseen_for < Bot.MEMORY) == (level == Level.EXTRA_HARD), "%s %s it" % [
				Level.find_key(level), "hears" if level == Level.EXTRA_HARD else "does not make use of"])


func test_it_aims_lower_at_somebody_who_slides() -> void:
	await _face_to_face([RIFLE, SHOTGUN, ROCKETS])
	_bot.guns.current = RIFLE
	var standing := _bot._aim_height()
	_bot._known_low = true
	_check(_bot._aim_height() < standing - 0.3, "%.2f m instead of %.2f m up" % [_bot._aim_height(), standing])


func test_a_good_one_aims_at_the_head_if_that_is_enough() -> void:
	for level: Level in [Level.HARD, Level.EXTRA_HARD]:
		await _meet(12.0, level)
		_bot.guns.current = EAGLE
		_check((_bot._aim_height() > 1.4) == (level == Level.EXTRA_HARD), "%s aims %.2f m up with the Desert Eagle" % [
				Level.find_key(level), _bot._aim_height()])
		_bot.guns.current = RIFLE
		_check(_bot._aim_height() < 1.4, "but not with the rifle")


func test_it_gets_more_bullets_ready_for_somebody_close() -> void:
	seed(3)
	var most := {}
	for distance: float in [4.0, 24.0]:
		await _face_to_face([REVOLVER, REVOLVER, REVOLVER], distance)
		var bursts: Array[int] = []
		var keep := func(_gun: Gun) -> void: bursts.append(_bot.guns.burst)
		_bot.fired.connect(keep)
		for i in 480:
			_target.health = 10000.0
			_bot.position = _bot.spawn.global_position
			_bot.state.position = _bot.position
			await tree.physics_frame
		_check(bursts.size() > 1, "%d shots from %.0f m away" % [bursts.size(), distance])
		most[distance] = bursts.max()
	_check(most[4.0] >= 4 and most[24.0] < most[4.0], "up to %d bullets at once, and up to %d from far away" % [most[4.0], most[24.0]])


func test_it_keeps_hold_of_a_revolver_until_it_sees_somebody() -> void:
	await _face_to_face([REVOLVER, REVOLVER, REVOLVER], 6.0)
	_bot.guns.charged = 3
	_bot._sees = false
	for unseen: float in [0.2, 3.0]:
		_bot._unseen_for = unseen
		_bot._shoot(TICK)
		_check(_bot._trigger.fire, "%.1f s after it saw them last" % unseen)


func test_alone_a_good_one_runs_with_its_blade() -> void:
	for level: Level in [Level.EASY, Level.EXTRA_HARD]:
		await _meet(20.0, level)
		_target.down = true
		_target.set_physics_process(false)
		await _wait(Bot.ALONE + 1.0)
		_check((_bot.gun() is Blade) == (level == Level.EXTRA_HARD), "%s holds %s" % [
				Level.find_key(level), _bot.gun().title])


func test_a_better_one_dashes_more() -> void:
	var times: Array[int] = []
	for level in PLAYING:
		times.append(0)
		for i in 3:
			seed(level * 10 + i)
			await _meet(20.0, level, 3)
			var dashes := _count(_bot, Event.DASH)
			await _under_fire(12.0)
			times[-1] += dashes[0]
	_check(times[0] <= 1, "an easy one hardly ever (%d)" % times[0])
	_check(times[1] + times[2] > 3 and times[3] > maxi(times[1], times[2]), "the others more: %s in 36 s" % [times])


func test_it_does_not_have_to_look_where_it_dashes() -> void:
	seed(4)
	await _meet(20.0, Level.EXTRA_HARD, 3)
	var off: Array[float] = []
	# A press right before it can dash still counts, and goes where the keys pointed then.
	var asked := [0.0]
	var note_press := func() -> void:
		if _bot._command.dash_pressed:
			asked[0] = _bot._command.yaw
	tree.physics_frame.connect(note_press)
	_bot.happened.connect(func(event: Event, _amount: float) -> void:
		if event == Event.DASH:
			note_press.call()
			var way := _bot.state.velocity * Vector3(1, 0, 1)
			off.append(rad_to_deg(Vector3.FORWARD.rotated(Vector3.UP, asked[0]).angle_to(way))))
	await _under_fire(12.0)
	tree.physics_frame.disconnect(note_press)
	_check(off.any(func(degrees: float) -> bool: return degrees > 60.0),
			"degrees between its look and its dashes: %s" % [off])
	_check(off.all(func(degrees: float) -> bool: return absf(degrees - snappedf(degrees, 45.0)) < 1.0),
			"it only has the keys for that")


func test_it_gets_out_of_the_way_of_rockets() -> void:
	var hurt: Array[float] = [0.0, 0.0]
	for round in 10:
		var dashes := round % 2
		seed(8 + round / 2)
		await _meet(20.0, Level.EXTRA_HARD, 3)
		# So slow that nothing but a dash saves it.
		_bot._runner.ideas = 1
		_bot.skill.dashes = dashes
		await _under_fire(12.0)
		hurt[dashes] += 100000.0 - _bot.health
	_check(hurt[1] < hurt[0] * 0.8, "rockets took %.0f health without dashes, %.0f with them" % hurt)


func test_it_does_not_dash_off_edges() -> void:
	const HIGH := 20.0
	var dashes: Array[int] = []
	var fallen := 0
	for i in 3:
		seed(5 + i)
		await _on_a_plate(HIGH, [])
		_bot.running.dashes = 0.5
		var times := _count(_bot, Event.DASH)
		var lowest := INF
		for tick in 12 * 120:
			await tree.physics_frame
			lowest = minf(lowest, _bot.position.y)
		dashes.append(times[0])
		fallen += int(lowest < HIGH - 0.5)
	_check(dashes.max() > 0, "it dashes up there (%s times)" % [dashes])
	_check(fallen <= 1, "and falls in %d of 3 tries" % fallen)


func test_a_dash_saves_a_jump_that_falls_short() -> void:
	# Too far even with a perfect edge boost, which gets it over 9 m.
	for dashes: float in [0.0, 1.0]:
		seed(6)
		await _empty_floor()
		_block(Vector3(-4, 3, 0), Vector3(8, 1, 4))
		_block(Vector3(14, 3, 0), Vector3(6, 1, 4))
		await _settle()
		var paths := ArenaPaths.new()
		for x: float in [-7.0, -4.0, -0.5, 11.8, 15.0]:
			paths.spots.append(_origin() + Vector3(x, 4, 0))
		paths.links = [0, 1, ArenaPaths.Way.WALK, 1, 2, ArenaPaths.Way.WALK, 2, 3, ArenaPaths.Way.JUMP, 3, 4, ArenaPaths.Way.WALK]
		paths.prepare()
		_bot = BOT.instantiate()
		_bot.paths = paths
		_bot.skill = BotSkill.of(Level.EXTRA_HARD)
		_bot.skill.ideas = 1
		_bot.skill.dashes = dashes
		_enter(_bot, Vector3(-7, 4, 0))
		_bot._runner.go_to(4)
		_bot._plan_left = 5.0
		await _wait(2.5)
		_check((_bot.position.y > 3.5) == (dashes > 0.0), "with %d dashes it ends up at %v" % [dashes, _bot.position - _origin()])


func test_it_fetches_health_when_it_is_hurt() -> void:
	await _meet(12.0, Level.EXTRA_HARD)
	_block(Vector3(6, 0, 0), Vector3(0.5, 6, 60))
	var pack := HealthPack.new()
	pack.position = _origin() + Vector3(-12, 0, 4)
	stage.add_child(pack)
	await _settle()
	_check(_bot._pack_worth_a_detour(0) == null, "not while it is fine")
	_bot.health = 30.0
	_bot._plan_left = 0.0
	var time := 0.0
	while pack.wait_left == 0.0 and time < 5.0:
		await tree.physics_frame
		time += TICK
	_check(_bot.health > 30.0, "it is there in %.1f s" % time)

	_bot.health = 30.0
	var here := _bot.paths.nearest(_bot.position)
	pack.wait_left = 15.0
	_check(_bot._pack_worth_a_detour(here) == null, "it does not wait for one that is gone")
	pack.wait_left = 1.0
	_check(_bot._pack_worth_a_detour(here) == pack, "unless it will be back in a moment")
	_bot.skill = BotSkill.of(Level.EASY)
	_check(_bot._pack_worth_a_detour(here) == null, "an easy one does not know that")


# --- Abilities ------------------------------------------------------------


func test_in_the_ability_mode_it_brings_one_gun_and_two_abilities() -> void:
	await _meet(12.0, Level.HARD)
	_check(_bot.equipped.is_empty(), "none with three guns")
	_bot.rules.mode = MatchRules.Mode.ABILITIES
	var seen := {}
	for i in 40:
		_bot.appear_at(_bot.spawn)
		_check(_bot.carried.size() == 2 and not _guns[_bot.carried[0]] is Blade, "one gun and its blade")
		_check(_bot.equipped.size() == 2 and _abilities[_bot.equipped[0]].moves_you
				and not _abilities[_bot.equipped[1]].moves_you, "one to get around, and another one")
		for number in _bot.equipped:
			seen[number] = true
	_check(seen.size() == SLIPSTREAM, "sooner or later all that are for it (%d)" % seen.size())
	_bot.skill = BotSkill.of(Level.DUMMY)
	_bot.appear_at(_bot.spawn)
	_check(_bot.equipped.is_empty(), "a dummy has none")


func test_a_better_one_misses_fewer_chances() -> void:
	var taken: Array[int] = []
	for level in PLAYING:
		seed(4)
		await _face_with(OVERDRIVE, 10.0, level)
		_abilities[OVERDRIVE].cooldown = 0.1
		# Until there is a chance that it can miss.
		for tick in 240:
			_bot._tell_wits()
			if _bot._wits.idea_for(_abilities[OVERDRIVE]) != Vector3.ZERO:
				break
			await tree.physics_frame
		var used: Array[int] = [0]
		_bot.used.connect(func(_use: AbilityUse) -> void: used[0] += 1)
		for i in 200:
			_bot._idea_wait = 0.0
			_bot._missed_left.fill(0.0)
			_bot.uses.wait.fill(0.0)
			_bot.uses.running.clear()
			_bot._use_abilities(TICK)
			used[0] += int(_bot._keys.pressed[0])
		taken.append(used[0])
	_abilities[OVERDRIVE].cooldown = Overdrive.new().cooldown
	_check(taken[0] > 20 and taken[3] < 200, "none takes all, and none takes no chance (%s of 200)" % [taken])
	for i in 3:
		_check(taken[i] < taken[i + 1], "%s: %d, %s: %d" % [Level.find_key(PLAYING[i]), taken[i], Level.find_key(PLAYING[i + 1]), taken[i + 1]])


func test_it_blinks_out_of_the_way_of_rockets() -> void:
	var hurt: Array[float] = [0.0, 0.0]
	for round in 12:
		var blinks := round % 2
		seed(8 + round / 2)
		await _meet(20.0, Level.EXTRA_HARD, 3)
		_bot._runner.ideas = 1
		_bot.skill.dashes = 0.0
		_bot.skill.looks_away = false
		_bot.carry([RAIL, KARAMBIT])
		if blinks:
			_bot.equip([BLINK])
		await _under_fire(12.0)
		hurt[blinks] += 100000.0 - _bot.health
	_check(hurt[1] < hurt[0] * 0.7, "rockets took %.0f health without a blink, %.0f with it" % hurt)


## Not even if it runs or jumps some other way at that moment, and then lets go of all keys.
func test_it_never_blinks_off_an_edge() -> void:
	seed(5)
	const HIGH := 20.0
	await _on_a_plate(HIGH, [BLINK])
	var metres: float = (_abilities[BLINK] as Blink).distance
	var mover := PlayerMover.new(tree.root.get_world_3d().space, _bot.tuning)
	var blinks := 0
	var fallen := 0
	for i in 400:
		var state := MoveState.new()
		mover.place(state, _origin() + Vector3(randf_range(-8.0, 8.0), HIGH + 0.01, randf_range(-8.0, 8.0)))
		mover.step(state, MoveCommand.new(), TICK)
		state.velocity = Vector3.FORWARD.rotated(Vector3.UP, randf_range(-PI, PI)) * randf_range(0.0, 16.0)
		if i % 2:
			state.velocity.y = randf_range(0.0, 8.0)
			state.mode = MoveState.Mode.AIR
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf_range(-PI, PI))
		if _bot._pilot.has_room_to_blink(state, way, metres):
			blinks += 1
			mover.blink(state, way, metres)
			for tick in 180:
				mover.step(state, MoveCommand.new(), TICK)
			fallen += int(state.position.y < HIGH - 0.5)
	_check(blinks > 10, "there is room for %d blinks up there" % blinks)
	_check(fallen == 0, "and it falls after %d of them" % fallen)


func test_it_goes_back_in_time_once_it_is_hurt() -> void:
	await _face_with(REWIND, 12.0)
	_bot.skill.abilities = 1.0
	_target.set_physics_process(false)
	await _wait(1.0)
	_check(_uses_of(_bot).is_empty(), "not while it is fine")
	var used := _uses_of(_bot)
	_bot.health = 40.0
	await _wait(1.0)
	_check(used.size() == 1, "used %d times" % used.size())
	_near(_bot.health, 80.0, 0.5, "health afterwards")


func test_it_does_not_go_back_if_it_was_hurt_then_already() -> void:
	await _face_with(REWIND, 12.0)
	_target.set_physics_process(false)
	_bot.health = 40.0
	await _wait(_abilities[REWIND].back + 0.5)
	var used := _uses_of(_bot)
	await _wait(1.0)
	_check(used.is_empty(), "nothing to win")


func test_it_raises_a_wall_to_load_behind() -> void:
	const TRIES := 6
	var raised := 0
	var hidden := 0.0
	for i in TRIES:
		seed(i)
		await _face_with(BARRIER, 14.0)
		_target.set_physics_process(false)
		_bot.skill.abilities = 1.0
		var used := _uses_of(_bot)
		await _wait(0.4)
		_check(used.is_empty(), "not while it can shoot")
		_unload(_bot)
		for tick in 240:
			await tree.physics_frame
			hidden += TICK * float(not Trace.is_clear(_target, _target.eyes(), _bot.eyes()))
		raised += used.size()
	_check(raised > 1, "it raises %d walls in %d tries" % [raised, TRIES])
	_check(hidden > 0.5, "and you do not see it for %.1f s in all" % hidden)


func test_it_sends_rockets_back_to_you() -> void:
	seed(2)
	await _meet(16.0, Level.EXTRA_HARD, 3)
	_bot._runner.ideas = 1
	_bot.skill.dashes = 0.0
	_bot.equip([SHOCKWAVE])
	var hits := _hits_on(_target)
	await _under_fire(6.0)
	var own := hits.filter(func(hit: Hit) -> bool: return hit.gun is RocketLauncher and hit.shooter == _bot)
	_check(own.size() > 0, "%d of your rockets came back" % own.size())


func test_a_good_one_bats_rockets_back_to_you() -> void:
	for bats: float in [0.0, 1.0]:
		seed(2)
		await _meet(36.0, Level.EXTRA_HARD, 3)
		_bot._runner.ideas = 1
		_bot.skill.dashes = 0.0
		_bot.skill.bats_back = bats
		_bot.carry([RAIL, BAT])
		var hits := _hits_on(_target)
		await _under_fire(25.0)
		var back := hits.filter(func(hit: Hit) -> bool: return hit.is_sent_back() and hit.shooter == _bot).size()
		_check(back > 2 if bats else back == 0, "bats back %.0f of them: %d rockets hit you" % [bats, back])


func test_it_only_takes_out_its_bat_if_there_is_time() -> void:
	for case: Array in [[36.0, true], [9.0, false]]:
		seed(3)
		await _meet(case[0], Level.EXTRA_HARD, 3)
		_bot.skill.dashes = 0.0
		_bot.skill.bats_back = 1.0
		_bot.skill.looks_away = false
		_bot.skill.runs_light = false
		_bot.skill.knifes = 0.0
		# So slow that it stays that far away.
		_bot.tuning.run_speed = 1.0
		_bot._runner.ideas = 1
		_bot.carry([RAIL, BAT])
		_look_at_each_other()
		var taken: Array[Gun] = []
		_bot.swapped.connect(func(gun: Gun) -> void: taken.append(gun))
		await _under_fire(3.0)
		_check((_guns[BAT] in taken) == case[1], "rockets from %.0f m away: it took out %d weapons" % [case[0], taken.size()])


func test_it_throws_you_off_an_edge() -> void:
	const HIGH := 20.0
	await _on_a_plate(HIGH, [SHOCKWAVE])
	_target = _fighter(Vector3(4.5, HIGH, 0))
	_bot.position = _origin()
	_target.set_physics_process(true)
	_bot.carry([SHOTGUN, KARAMBIT])
	_look_at_each_other()
	var time := 0.0
	while _target.position.y > HIGH - 2.0 and time < 6.0:
		await tree.physics_frame
		time += TICK
		_target.health = 100.0
	_check(time < 6.0, "you fall after %.1f s" % time)


func test_it_keeps_its_shockwave_if_a_wall_would_stop_you() -> void:
	const HIGH := 20.0
	await _on_a_plate(HIGH, [SHOCKWAVE])
	_target = _fighter(Vector3(4.5, HIGH, 0))
	await _put_up_a_wall(HIGH)
	_bot.carry([SHOTGUN, KARAMBIT])
	_look_at_each_other()
	var used := _uses_of(_bot)
	for tick in 3 * 120:
		await tree.physics_frame
		_target.health = 100.0
		_bot.guns.loaded[SHOTGUN] = 6
	_check(used.is_empty(), "%d uses in 3 s" % used.size())


func test_it_trades_places_with_somebody_who_looks_at_it() -> void:
	for is_watched: bool in [true, false]:
		seed(1)
		await _meet(14.0, Level.EXTRA_HARD)
		_bot.skill.abilities = 1.0
		_bot.equip([SWAP])
		_look_at_each_other()
		if not is_watched:
			_target.yaw += PI
		var used := _uses_of(_bot)
		await _wait(1.0)
		_check(used.size() == int(is_watched), "used %d times, watched: %s" % [used.size(), is_watched])


func test_after_a_swap_it_goes_on_shooting_at_your_back() -> void:
	var off := 0.0
	var hit_soon := 0
	for i in 6:
		seed(i)
		await _meet(14.0, Level.EXTRA_HARD)
		_bot.skill.abilities = 1.0
		_bot.equip([SWAP])
		_bot.uses.wait[SWAP] = 0.6
		_look_at_each_other()
		var used := _uses_of(_bot)
		while used.is_empty():
			await tree.physics_frame
		_check(_bot.position.x > _target.position.x, "you have traded places")
		var hits := _hits_on(_target)
		for tick in 60:
			await tree.physics_frame
			off += _past_you() / 360.0
		await _wait(1.5)
		hit_soon += int(not hits.is_empty())
	_check(off < 15.0, "it looks %.0f degrees past you on average" % off)
	_check(hit_soon >= 5, "its next shots hit you %d times out of 6" % hit_soon)


func test_whoever_trades_places_with_it_has_a_moment_before_it_turns_around() -> void:
	for level: Level in [Level.EASY, Level.EXTRA_HARD]:
		seed(1)
		await _face_with(OVERDRIVE, 14.0, level)
		_target.equip([SWAP])
		_target.look_at_point(_bot.middle())
		_target.hold_ability(0)
		await _physics_ticks(2)
		_check(_bot.position.x > _target.position.x, "you have traded places")
		var time := 0.0
		var lowest := 0.0
		while _past_you() > 30.0 and time < 3.0:
			await tree.physics_frame
			time += TICK
			lowest = minf(lowest, _bot.pitch)
		_between(time, _bot.skill.reaction + 0.3, _bot.skill.reaction + 1.3, "s until it looks at you")
		_check(lowest > deg_to_rad(-20.0), "it does not look for you at its own feet (%.0f degrees)" % rad_to_deg(lowest))


## So many degrees.
func _past_you() -> float:
	return rad_to_deg(_bot.look().angle_to(_target.middle() - _bot.eyes()))


func test_it_lets_you_have_your_own_rockets() -> void:
	seed(2)
	await _meet(20.0, Level.EXTRA_HARD, 3)
	_bot._runner.ideas = 1
	_bot.skill.dashes = 0.0
	# From here it has no reason of its own to trade places.
	_bot.carry([SHOTGUN, KARAMBIT])
	_bot.equip([SWAP])
	var hits := _hits_on(_target)
	await _under_fire(6.0)
	var own := hits.filter(func(hit: Hit) -> bool: return hit.gun is RocketLauncher and hit.shooter == _bot)
	_check(own.size() > 0, "%d of your rockets got yourself" % own.size())


func test_it_does_not_see_somebody_cloaked_unless_they_are_close() -> void:
	for distance: float in [12.0, 4.0]:
		await _meet(distance, Level.EXTRA_HARD)
		_bot.set_physics_process(false)
		_look_at_each_other()
		await _physics_ticks(2)
		_check(_bot._can_see(_target), "%d m" % distance)
		_target.equip([CLOAK])
		_target.hold_ability(0)
		await _physics_ticks(2)
		_check(_target.is_hidden(), "cloaked")
		_check(_bot._can_see(_target) == (distance < 5.0), "%d m, cloaked" % distance)


func test_cloaked_it_comes_close_before_it_gives_itself_away() -> void:
	var tries := 4
	var close := 0
	for turn in tries:
		await _sneak_up_from(18.0, true)
		var closest := INF
		var early := 0
		for tick in 300:
			var was_hidden := _bot.is_hidden()
			var before := _bot.guns.fired
			await tree.physics_frame
			var far := _bot.position.distance_to(_target.position)
			closest = minf(closest, far)
			early += int(was_hidden and _bot.guns.fired > before and far > _guns[SHOTGUN].best_to + 0.5)
		_check(early == 0, "no shot from too far away")
		close += int(closest < 7.0)
	_check(close >= tries - 1, "it comes close in %d of %d tries" % [close, tries])


func test_cloaked_it_stabs_whoever_looks_away() -> void:
	await _sneak_up_from(14.0, false)
	for tick in 6 * 120:
		if not _target.down:
			await tree.physics_frame
	_check(_target.down and _hits[-1].gun is Karambit, "with its blade, in the back")


## It has a shotgun, and hides from somebody who stands still.
func _sneak_up_from(distance: float, is_watched: bool) -> void:
	await _meet(distance, Level.EXTRA_HARD)
	_bot.skill.abilities = 1.0
	_bot.carry([SHOTGUN, KARAMBIT])
	_bot.equip([CLOAK])
	_look_at_each_other()
	if not is_watched:
		_target.yaw += PI
	_target.set_physics_process(false)
	_hits.clear()
	_target.was_hit.connect(_hits.append)
	var used := _uses_of(_bot)
	for tick in 60:
		await tree.physics_frame
		if used:
			break
	_check(_bot.is_hidden(), "it hides")


func test_it_hooks_onto_a_place_far_ahead_on_its_way() -> void:
	var closer: Array[float] = []
	for i in 9:
		seed(i)
		await _meet(12.0, Level.EXTRA_HARD)
		_target.position = _origin() + Vector3(0, 0, -200)
		_bot.equip([GRAPPLE])
		_bot.yaw = deg_to_rad(-90.0)
		_bot._runner.go_to(_bot.paths.nearest(_origin() + Vector3(19, 0, 0)))
		_bot._plan_left = 3.0
		_bot.used.connect(func(use: AbilityUse) -> void:
			var goal := _bot.paths.spots[_bot._runner.goal]
			closer.append(use.from.distance_to(goal) - use.to.distance_to(goal)))
		await _wait(1.3)
	_check(closer.size() > 4, "it uses its grapple %d times in 9 tries" % closer.size())
	_check(closer.min() > 5.0, "and always gets at least %.1f m closer to where it goes" % closer.min())


func test_it_saves_itself_from_a_fall() -> void:
	# Beside a tower without a floor below, and too far away to get back by itself.
	for case: Array in [[GRAPPLE, 7.5], [REWIND, 7.5], [SLIPSTREAM, 12.0], [-1, 7.5]]:
		var which: int = case[0]
		seed(3)
		await _above_nothing()
		if which >= 0:
			_bot.equip([which])
		await _wait(1.0)
		_bot.state.position = _origin() + Vector3(case[1], 0, 0)
		_bot.state.velocity = Vector3(3, -3, 0)
		_bot.state.mode = MoveState.Mode.AIR
		_bot.state.dashes_left = 0
		var life := _bot.life
		await _wait(3.0)
		var is_safe: bool = _bot.life == life and not _bot.down and _bot.position.y > _origin().y - 2.0
		_check(is_safe == (which >= 0), "with %s it is at %v" % [_abilities[which].title if which >= 0 else "nothing", _bot.position - _origin()])


func test_it_never_stays_in_one_spot() -> void:
	# Nobody may stay slow within a circle of 3 m for 10 s, or the others see them.
	seed(8)
	await _empty_floor()
	var arena := await _open("figure_eight")
	var bots: Array[Bot] = []
	for side in 2:
		var bot: Bot = BOT.instantiate()
		bot.paths = _paths_of("figure_eight")
		bot.skill = BotSkill.of([Level.EASY, Level.EXTRA_HARD][side])
		bot.tuning = MoveTuning.new()
		bot.rules = MatchRules.new()
		bot.arsenal = _guns
		bot.spawn = arena.get_node(["SpawnA", "SpawnB"][side])
		stage.add_child(bot)
		bots.append(bot)
	var since: Array[float] = [0.0, 0.0]
	var from: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var longest := 0.0
	for tick in 45 * 120:
		await tree.physics_frame
		for side in 2:
			var bot := bots[side]
			if bot.down or bot.state.flat_speed() > bot.tuning.run_speed * 0.98 or bot.position.distance_to(from[side]) > 1.5:
				from[side] = bot.position
				since[side] = 0.0
			since[side] += TICK
			longest = maxf(longest, since[side])
	_check(longest < 6.0, "it stayed for %.1f s" % longest)
	for bot in bots:
		bot.free()
	arena.free()


# --- Helpers --------------------------------------------------------------


func _open(title: String) -> Node3D:
	# Loaded here, not at the top: its scripts use the Settings autoload, which
	# does not exist yet while this file is being compiled.
	var arena: Node3D = load("res://scenes/arena/%s.tscn" % title).instantiate()
	stage.add_child(arena)
	await _settle()
	return arena


func _paths_of(title: String) -> ArenaPaths:
	var paths: ArenaPaths = load("res://scenes/arena/%s_paths.res" % title)
	paths.prepare()
	return paths


## Seconds until something happens, or the most there are. It is the middle one of three tries,
## because chance plays a part in all of them. Each begins with a call that says what to wait for.
func _mostly_takes(most: float, begin: Callable) -> float:
	var times: Array[float] = []
	for i in 3:
		seed(i)
		var has_happened: Callable = await begin.call()
		var time := 0.0
		while time < most and not has_happened.call():
			await tree.physics_frame
			time += TICK
		times.append(time)
	times.sort()
	return times[1]


## The opponent on an open floor, and somebody that many metres along +x.
## In less room, it stays closer. There may be a hole in the ways it knows.
func _meet(distance: float, level: Level, room := 41, hole := Rect2()) -> void:
	await _empty_floor()
	_target = _fighter(Vector3(distance, 0, 0))
	_bot = BOT.instantiate()
	_bot.paths = _open_floor(room, mini(room, 21), 0.0, hole)
	_bot.skill = BotSkill.of(level)
	_enter(_bot, Vector3.ZERO)


## Both stand so far apart and see each other, and it has this ability.
func _face_with(which: int, distance: float, level := Level.EXTRA_HARD) -> void:
	await _meet(distance, level)
	_bot.equip([which])
	_look_at_each_other()
	await _wait(_bot.skill.reaction + 0.1)


## On a square of 17 m high up in the air, with these abilities.
func _on_a_plate(height: float, which: Array[int]) -> void:
	await _empty_floor()
	_block(Vector3(0, height - 1.0, 0), Vector3(17, 1, 17))
	await _settle()
	_bot = BOT.instantiate()
	_bot.paths = _open_floor(17, 17, height)
	_bot.skill = BotSkill.of(Level.EXTRA_HARD)
	_enter(_bot, Vector3(0, height, 0))
	_bot.equip(which)


## At the edge where the other one stands.
func _put_up_a_wall(height: float) -> void:
	_block(Vector3(9, height, 0), Vector3(1, 6, 17))
	await _settle()


## The same without any floor around it.
func _above_nothing() -> void:
	await _empty_floor()
	_next_plot += 1
	_block(Vector3(0, -4, 0), Vector3(9, 4, 9))
	await _settle()
	_bot = BOT.instantiate()
	_bot.paths = _open_floor(9, 9)
	_bot.skill = BotSkill.of(Level.EXTRA_HARD)
	_enter(_bot, Vector3.ZERO)


## Fills up with everything they use.
func _uses_of(fighter: Fighter) -> Array[AbilityUse]:
	var uses: Array[AbilityUse] = []
	fighter.used.connect(func(use: AbilityUse) -> void: uses.append(use))
	return uses


## They fire rockets at its feet, and it has the stamina for every dash it wants. Its
## abilities do not have to rest either.
func _under_fire(seconds: float) -> void:
	for fighter: Fighter in [_bot, _target]:
		fighter.rules.health = 100000.0
		fighter.health = 100000.0
	_target.take_out(ROCKETS)
	for tick in int(seconds * 120):
		var time: float = _bot.position.distance_to(_target.position) / _guns[ROCKETS].flight_speed
		_target.look_at_point(_bot.position + _bot.state.velocity * Vector3(1, 0, 1) * time)
		_target.hold_fire()
		_bot.state.stamina = 1.0
		_bot.uses.wait.fill(0.0)
		await tree.physics_frame


## A good one with these guns, in the middle of a fight.
func _face_to_face(three: Array[int], distance := 12.0) -> void:
	await _meet(distance, Level.EXTRA_HARD)
	_target.set_physics_process(false)
	_bot.carry(three)
	_look_at_each_other()
	await _wait(_bot.skill.reaction + 0.1)
	_check(_bot._sees, "it sees you")


## So that only its blade is left.
func _unload(fighter: Fighter) -> void:
	for which in fighter.guns.loaded.size():
		if which != KARAMBIT:
			fighter.guns.loaded[which] = 0


func _look_at_each_other() -> void:
	_bot.yaw = deg_to_rad(-90.0)
	_target.yaw = deg_to_rad(90.0)


func _look_away(from: Fighter) -> void:
	var way := from.position - _bot.position
	from.yaw = atan2(-way.x, -way.z)


## Fills up with every hit they take.
func _hits_on(fighter: Fighter) -> Array[Hit]:
	var hits: Array[Hit] = []
	fighter.was_hit.connect(func(hit: Hit) -> void: hits.append(hit))
	return hits


## Counts up in the first place of the list.
func _count(fighter: Fighter, wanted: Event) -> Array[int]:
	var times: Array[int] = [0]
	fighter.happened.connect(func(event: Event, _amount: float) -> void:
		if event == wanted:
			times[0] += 1)
	return times
