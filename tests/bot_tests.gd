extends "res://tests/fight_case.gd"
## What the opponent notices, how it aims, and whether it finds its way.

const BOT := preload("res://scenes/bot.tscn")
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
	var pilot := Pilot.new(world.direct_space_state, paths)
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
		_near(time, _bot.skill.reaction, Bot.LOOK_TIME + 0.03, "%s: seconds" % Level.keys()[level])


func test_it_hears_shots_but_only_roughly_where() -> void:
	await _meet(20.0, Level.HARD)
	_block(Vector3(10, 0, 0), Vector3(0.5, 6, 60))
	await _settle()
	_check(_bot._unseen_for == INF, "knows nothing yet")
	_target.hold_fire()
	await _physics_ticks(3)
	_check(_bot._unseen_for < Bot.MEMORY, "a shot gives you away")
	_between(_bot._known.distance_to(_target.position), 0.01, 3.0, "metres off")


func test_it_hears_a_blade_only_from_nearby() -> void:
	for distance: float in [20.0, 7.0]:
		await _meet(distance, Level.HARD, 3)
		_block(Vector3(distance * 0.5, 0, 0), Vector3(0.5, 6, 60))
		await _settle()
		_target.take_out(KARAMBIT)
		await _wait(0.3)
		_bot._unseen_for = INF
		_target.hold_fire()
		await _physics_ticks(3)
		_check(_target.guns.fired == 1, "one slash")
		_check((_bot._unseen_for < Bot.MEMORY) == (distance < 10.0), "%d m away, behind a wall" % distance)


func test_it_comes_for_somebody_who_is_given_away() -> void:
	for level in PLAYING:
		seed(level)
		await _meet(16.0, level, 41, Rect2(7, -7, 2, 14))
		_block(Vector3(8, 0, 0), Vector3(0.5, 6, 12))
		await _settle()
		# They keep looking at the wall that it is behind.
		_target.yaw = deg_to_rad(90.0)
		_target.is_revealed = true
		var time := 0.0
		while not _bot._sees and time < 10.0:
			await tree.physics_frame
			time += TICK
		_check(time < 6.0, "%s sees them after %.1f s" % [Level.keys()[level], time])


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
		seed(level)
		await _meet(12.0, level)
		var time := 0.0
		while not _target.down and time < 30.0:
			await tree.physics_frame
			time += TICK
		_check(_target.down, "%s took %.1f s" % [Level.keys()[level], time])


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
				"%s turns %.0f degrees per second" % [Level.keys()[level], rad_to_deg(most) / TICK])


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
	_check(used.size() >= 4, "guns used: %s" % [used.keys()])


# --- Its blade ------------------------------------------------------------


func test_with_nothing_loaded_it_slashes_whoever_is_close() -> void:
	for level in PLAYING:
		seed(level)
		await _meet(3.0, level, 3)
		_look_at_each_other()
		var hits := _hits_on(_target)
		var time := 0.0
		while not _target.down and time < 8.0:
			_unload(_bot)
			await tree.physics_frame
			time += TICK
		_check(_target.down, "%s took %.1f s" % [Level.keys()[level], time])
		_check(hits.all(func(hit: Hit) -> bool: return hit.gun is Blade), "with its blade alone")


func test_a_good_one_strikes_hard_from_behind() -> void:
	for case: Array in [[Level.HARD, KARAMBIT], [Level.EXTRA_HARD, KARAMBIT], [Level.EXTRA_HARD, KATANA], [Level.EXTRA_HARD, BUTTERFLY]]:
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
		_check(quick >= 4, "%s killed %d of 20 with one strike, %s" % [Level.keys()[level], quick, _guns[case[1]].title])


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
		var farthest := 0.0
		for tick in 5 * 120:
			_target.look_at_point(_bot.middle())
			_target.hold_fire()
			_target.health = 100.0
			await tree.physics_frame
			if _bot.gun() is Blade:
				farthest = maxf(farthest, _bot.position.distance_to(_target.position))
		_check(farthest < 9.0, "its blade was out %.1f m away" % farthest)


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
		await _meet(12.0, level)
		_block(Vector3(6, 0, 0), Vector3(0.5, 6, 60))
		await _settle()
		await _wait(0.3)
		_bot._sightings.clear()
		_bot._unseen_for = INF
		_target.take_out(RIFLE)
		_target.guns.loaded[RIFLE] = 0
		await _physics_ticks(30)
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
		seed(level)
		await _meet(20.0, level, 3)
		var dashes := _count(_bot, Event.DASH)
		await _under_fire(15.0)
		times.append(dashes[0])
	_check(times[0] <= 1, "an easy one hardly ever (%d)" % times[0])
	_check(times[0] <= times[1] and times[1] < times[2] and times[2] >= 3, "the others more: %s in 15 s" % [times])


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
	_check(off.size() >= 3 and off.any(func(degrees: float) -> bool: return degrees > 60.0),
			"degrees between its look and its dashes: %s" % [off])
	_check(off.all(func(degrees: float) -> bool: return absf(degrees - snappedf(degrees, 45.0)) < 1.0),
			"it only has the keys for that")


func test_it_gets_out_of_the_way_of_rockets() -> void:
	var hurt: Array[float] = [0.0, 0.0]
	for round in 6:
		var dashes := round % 2
		seed(8 + round / 2)
		await _meet(20.0, Level.EXTRA_HARD, 3)
		# So slow that nothing but a dash saves it.
		_bot._runner.ideas = 1
		_bot.skill.dashes = dashes
		await _under_fire(12.0)
		hurt[dashes] += 100000.0 - _bot.health
	_check(hurt[1] < hurt[0] * 0.8, "rockets took %.0f health without dashes, %.0f with them" % hurt)


func test_it_never_dashes_off_an_edge() -> void:
	seed(5)
	await _empty_floor()
	const HIGH := 20.0
	_block(Vector3(0, HIGH - 1.0, 0), Vector3(17, 1, 17))
	await _settle()
	_bot = BOT.instantiate()
	_bot.paths = _open_floor(17, 17, HIGH)
	_bot.skill = BotSkill.of(Level.EXTRA_HARD)
	_enter(_bot, Vector3(0, HIGH, 0))
	_bot.running.dashes = 0.5
	var dashes := _count(_bot, Event.DASH)
	var lowest := INF
	for tick in 25 * 120:
		await tree.physics_frame
		lowest = minf(lowest, _bot.position.y)
	_check(dashes[0] > 2, "it dashes up there (%d times)" % dashes[0])
	_check(lowest > HIGH - 0.5, "and stays there (%.1f m)" % lowest)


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


## The opponent on an open floor, and somebody that many metres along +x.
## In less room, it stays closer. There may be a hole in the ways it knows.
func _meet(distance: float, level: Level, room := 41, hole := Rect2()) -> void:
	await _empty_floor()
	_target = _fighter(Vector3(distance, 0, 0))
	_bot = BOT.instantiate()
	_bot.paths = _open_floor(room, mini(room, 21), 0.0, hole)
	_bot.skill = BotSkill.of(level)
	_enter(_bot, Vector3.ZERO)


## Every metre of the floor, with a way to each neighbour. There may be a hole in it.
func _open_floor(length := 41, width := 21, height := 0.0, hole := Rect2()) -> ArenaPaths:
	var paths := ArenaPaths.new()
	for x in length:
		for z in width:
			paths.spots.append(_origin() + Vector3(x - length / 2, height, z - width / 2))
	for x in length:
		for z in width:
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
				var to := Vector2i(x, z) + step
				var is_free := not hole.has_point(Vector2(x - length / 2, z - width / 2))\
						and not hole.has_point(Vector2(to.x - length / 2, to.y - width / 2))
				if to.x < length and to.y >= 0 and to.y < width and is_free:
					paths.links.append_array([x * width + z, to.x * width + to.y, ArenaPaths.Way.WALK])
	paths.prepare()
	return paths


## They fire rockets at its feet, and it has the stamina for every dash it wants.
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
