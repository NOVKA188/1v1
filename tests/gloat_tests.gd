extends "res://tests/fight_case.gd"
## What some of the computers do to you after they have killed you in a duel.

const Level := MatchRules.Opponent
const PLAYING: Array[Level] = [Level.EASY, Level.MEDIUM, Level.HARD, Level.EXTRA_HARD]
const CROUCHING := Gloater.How.CROUCHING
const SHOWING_OFF := Gloater.How.SHOWING_OFF
## Seconds until you are back.
const BREAK := 5.0

var _bot: Bot
var _twirls := 0


func test_some_do_it_often_some_now_and_then_and_some_never() -> void:
	await _meet()
	var tempers: Array[float] = []
	var show_offs := 0
	for i in 400:
		_bot.start_over()
		if _bot._gloater.temper not in tempers:
			tempers.append(_bot._gloater.temper)
		show_offs += int(_bot._gloater.likes == SHOWING_OFF)
	tempers.sort()
	_check(tempers == Gloater.TEMPERS and tempers[0] == 0.0, "another one in every match: %s" % [tempers])
	_between(show_offs, 50, 110, "of 400 show off something. The others crouch")
	_target.stay_down(BREAK)
	for temper in tempers:
		var times := 0
		for i in 200:
			_bot._gloater.temper = temper
			_bot._gloater.has_killed(_target)
			for is_down: bool in [false, true]:
				_bot._gloater.look_out(is_down, true)
			times += int(_bot.is_gloating())
		_check(absf(times / 200.0 - temper) < 0.12, "%.2f: after %d of 200 kills" % [temper, times])


func test_it_comes_over_and_crouches_on_you() -> void:
	for level in PLAYING:
		await _meet(12.0, level)
		_get_killed(CROUCHING)
		await _wait(_bot.skill.reaction * 0.9)
		_check(not _bot.is_gloating(), "%s has not noticed yet" % Level.find_key(level))
		while _apart() > 0.7 and _target.down:
			await tree.physics_frame
		# It may come so fast that it goes a little too far.
		await _wait(0.4)
		var times := 0
		var was_low := true
		var furthest := 0.0
		while _bot.is_gloating():
			await tree.physics_frame
			times += int(_bot.state.low and not was_low)
			was_low = _bot.state.low
			furthest = maxf(furthest, _apart())
		_check(times > 1, "%s crouches %d times" % [Level.find_key(level), times])
		_check(furthest < 0.8, "right on you (%.2f m)" % furthest)
		_check(not _bot.is_gloating(), "and stops before you are back")


## Hardly anybody stands still when they die.
func test_it_comes_to_where_your_body_ends_up() -> void:
	for velocity: Vector3 in [Vector3(0, 6, 14), Vector3(-9, 2, -9), Vector3(12, 0, 0)]:
		await _meet(6.0)
		# Without any tricks, or it may be far away before it notices.
		_bot._runner.ideas = 1
		_target.state.position.y = 3.0
		_target.state.velocity = velocity
		await _physics_ticks(1)
		_get_killed(CROUCHING)
		var died_at := _target.position
		await _wait(BREAK - 1.0)
		var flew := (_target.lies_at() - died_at) * Vector3(1, 0, 1)
		_check(flew.length() > 2.0, "it lies %.1f m further on" % flew.length())
		_check(_bot.is_gloating() and _apart() < 0.8, "and there they crouch (%.2f m away)" % _apart())


## Up in the air you still get further away from it.
func test_it_waits_to_see_where_you_come_down() -> void:
	await _meet(6.0)
	_target.state.velocity = Vector3(0, 10, 14)
	await _physics_ticks(1)
	_get_killed(CROUCHING)
	var height := INF
	while not _bot._gloater._is_worth_it and _target.down_time < 3.0:
		height = _target.lies_at().y - _origin().y
		await tree.physics_frame
	_check(height < 1.2, "you are %.1f m up when it decides that it will get there" % height)


## Speed that leads nowhere is fine in a fight. Now only getting there counts.
func test_it_makes_no_detours_when_it_is_in_a_hurry() -> void:
	await _empty_floor()
	var paths := _open_floor()
	await _settle()
	var space := tree.root.get_world_3d().space
	var goal := paths.nearest(_origin() + Vector3(10, 0, 0))
	var detours := 0
	for luck in 100:
		seed(luck)
		var mover := PlayerMover.new(space, MoveTuning.new())
		var runner := Runner.new(space, MoveTuning.new(), paths)
		runner.ideas = BotSkill.of(Level.HARD).ideas
		runner.mouse = BotSkill.of(Level.HARD).turning
		runner.taste = Runner.hurrying()
		var state := MoveState.new()
		var command := MoveCommand.new()
		mover.place(state, _origin())
		state.velocity = Vector3(0, 0, -9)
		runner.start_over(0.0)
		runner.go_to(goal)
		for tick in roundi(0.4 / TICK):
			runner.follow(state, command, TICK)
			mover.step(state, command, TICK)
		detours += int(state.position.distance_to(paths.spots[goal]) > 8.0)
	_check(detours < 3, "%d of 100 times it is hardly any closer after 0.4 s" % detours)


func test_it_forgets_the_dash_that_it_was_about_to_do() -> void:
	await _meet(6.0)
	_get_killed(CROUCHING)
	while not _bot.is_gloating() or not _bot._gloater._is_open:
		await tree.physics_frame
	var dashes := [0]
	_bot.happened.connect(func(event: PlayerMover.Event, _amount: float) -> void:
		dashes[0] += int(event == PlayerMover.Event.DASH))
	_bot._command.dash_pressed = true
	await _wait(3.0)
	_check(dashes[0] == 0, "and dashes %d times while it is at it" % dashes[0])


## You can only slide through below that, so it has to find another way.
func test_it_does_not_run_its_head_against_a_gate() -> void:
	for room: float in [0.0, 1.3, 2.2]:
		await _meet(10.0)
		if room:
			_block(Vector3(5, room, 0), Vector3(0.6, 2.0, 6.0))
			await _settle()
		var is_open := _bot._pilot.is_open(_bot.global_position, _target.global_position)
		_check(is_open == (room != 1.3), "%.1f m of room below: %s" % [room, is_open])


func test_it_shows_off_its_weapon_to_you() -> void:
	for level in PLAYING:
		for weapons: Array in [[RIFLE, BUTTERFLY], [KATANA]]:
			await _meet(10.0, level)
			_bot.carry(Array(weapons, TYPE_INT, &"", null))
			_bot.guns.current = weapons[0]
			_get_killed(SHOWING_OFF)
			while _twirls == 0 and _target.down:
				await tree.physics_frame
			var title: String = _guns[weapons[0]].title
			_check(_twirls == 1 and _bot.gun().title == title, "%s shows off its %s" % [Level.find_key(level), title])
			_check(_apart() < 0.8, "where you are (%.2f m)" % _apart())
			_check(_bot.look().dot(_target.look()) < -0.9, "and looks at you")


func test_an_empty_gun_is_nothing_to_show_off() -> void:
	await _meet(10.0)
	_bot.guns.loaded[RIFLE] = 0
	_get_killed(SHOWING_OFF)
	while _twirls == 0 and _target.down:
		await tree.physics_frame
	_check(_twirls == 1 and _bot.gun() is ButterflyKnife, "so it takes out its blade")


func test_its_hands_go_on_while_it_crouches() -> void:
	await _meet(5.0)
	_bot.guns.loaded[RIFLE] = 1
	var shots := [0]
	_bot.fired.connect(func(_which: Gun) -> void: shots[0] += 1)
	_get_killed(CROUCHING)
	await _wait(3.5)
	_check(_bot.is_gloating() and _bot.guns.loaded[RIFLE] > 1, "it loads its gun")
	_check(shots[0] == 0, "but does not shoot at what is left of you")


func test_nobody_vanishes_while_they_do_it() -> void:
	for temper: float in [0.0, 1.0]:
		var vanished := 0
		for luck in 6:
			await _meet(10.0)
			seed(luck)
			_bot.equip([CLOAK])
			_get_killed(CROUCHING, BREAK, temper)
			while _target.down_left > 0.5 and not _bot.is_hidden():
				await tree.physics_frame
			vanished += int(_bot.is_hidden())
		_check((vanished > 0) == (temper == 0.0), "%s: %d of 6 vanish" % ["gloating" if temper else "hunting", vanished])


func test_it_stops_as_soon_as_it_notices_that_you_are_back() -> void:
	await _meet(4.0)
	_get_killed(CROUCHING)
	await _wait(2.0)
	_check(_bot.is_gloating() and _apart() < 0.8, "it is at it (%.2f m away)" % _apart())
	_target.appear_at(_target.spawn)
	await _wait(_bot.skill.reaction * 0.8)
	_check(_bot.is_gloating(), "that takes a moment, too")
	await _wait(_bot.skill.reaction * 0.4)
	_check(not _bot.is_gloating(), "and then it fights again")


func test_your_last_shot_can_end_the_fun() -> void:
	await _meet(4.0)
	_get_killed(CROUCHING)
	await _wait(1.0)
	_check(_bot.is_gloating(), "it is at it")
	var hit := Hit.new()
	hit.shooter = _target
	hit.gun = _guns[GRENADES]
	_bot.die(hit)
	_check(not _bot.is_gloating(), "nobody makes fun of you who is down themselves")


func test_it_does_not_mix_up_two_kills_in_a_row() -> void:
	for falls_for: float in [0.4, 1.0]:
		await _meet(4.0)
		_get_killed(CROUCHING)
		await _wait(falls_for)
		_target.appear_at(_target.spawn)
		await _physics_ticks(3)
		_get_killed(CROUCHING)
		await _wait(_bot.skill.reaction + 0.05)
		_check(_bot.is_gloating(), "somebody who was only back for a moment is down again")


func test_it_has_better_things_to_do() -> void:
	for reason: String in ["none", "too far away", "you fell off", "a free for all"]:
		await _meet(18.0 if reason == "too far away" else 6.0)
		match reason:
			"you fell off":
				# Beside the floor.
				_target.state.position = _origin() + Vector3(6, 0, 35)
				_target.position = _target.state.position
			"a free for all":
				_fighter(Vector3(-30, 0, 20))
		await _physics_ticks(2)
		_get_killed(CROUCHING, 2.6 if reason == "too far away" else BREAK)
		await _wait(Gloater.FALLS + 0.05)
		_check(_bot.is_gloating() == (reason == "none"), "%s: %s" % [reason, _bot.is_gloating()])


# --- Helpers --------------------------------------------------------------


func _meet(distance := 10.0, level := Level.HARD) -> void:
	seed(1)
	await _empty_floor()
	_target = _fighter(Vector3(distance, 0, 0))
	_bot = BOT.instantiate()
	_bot.paths = _open_floor()
	_bot.skill = BotSkill.of(level)
	_enter(_bot, Vector3.ZERO)
	_bot.yaw = deg_to_rad(-90.0)
	# How far a body flies depends on the gun.
	_bot.carry([RIFLE, BUTTERFLY])
	_bot.guns.current = RIFLE
	_twirls = 0
	_bot.twirled.connect(func() -> void: _twirls += 1)
	await _settle()


## It gets you, and it is in the mood, unless you say otherwise.
func _get_killed(how: Gloater.How, away := BREAK, temper := 1.0) -> void:
	_bot._gloater.temper = temper
	_bot._gloater.likes = how
	var hit := Hit.new()
	hit.shooter = _bot
	hit.gun = _bot.gun()
	_target.die(hit)
	_target.stay_down(away)


## From where you lie, on the flat.
func _apart() -> float:
	return ((_bot.global_position - _target.lies_at()) * Vector3(1, 0, 1)).length()
