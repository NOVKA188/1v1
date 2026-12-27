extends "res://tests/fight_case.gd"
## How the computer fights on the ring of a sumo match: where it goes, where it throws you, and
## how it gets back once you have thrown it off.

const Level := MatchRules.Opponent
const PLAYING: Array[Level] = [Level.EASY, Level.MEDIUM, Level.HARD, Level.EXTRA_HARD]
const TRIES := 12

var _paths: ArenaPaths
var _rim: BreakingRim
var _bot: Bot


func prepare() -> void:
	stage.add_child(load("res://scenes/arena/sky_pillar.tscn").instantiate())
	await _settle()
	_paths = load("res://scenes/arena/sky_pillar_paths.res")
	_paths.prepare()
	_rim = tree.get_first_node_in_group(BreakingRim.GROUP)


func test_on_its_own_it_never_falls_off() -> void:
	for level: Level in [Level.EASY, Level.EXTRA_HARD]:
		_clear()
		_bot = _add_bot(level, Vector3(7.0, 0, 0))
		_rim.begin()
		for ring: Array in BreakingRim.RINGS:
			_rim._go_to(ring[2] - BreakingRim.SHAKES)
			await _wait(BreakingRim.SHAKES + 1.0)
			_check(not _bot.down and _bot.position.length() < ring[0], "%s is on what is left after %.0f s" % [Level.find_key(level), ring[2]])


func test_it_comes_for_you_and_throws_you_off() -> void:
	for level in PLAYING:
		seed(level)
		await _meet(level, Vector3(-3.5, 0, 0), Vector3(3.5, 0, 0))
		var took := await _until(func() -> bool: return _target.down, 20.0)
		_check(took < 20.0, "%s needs %.1f s for somebody who does nothing" % [Level.find_key(level), took])


## Whoever is hit flies to where the bat goes.
func test_it_strikes_you_towards_the_nearest_rim() -> void:
	await _meet(Level.EXTRA_HARD, Vector3(3.0, 0, 1.8), Vector3(5.0, 0, 0))
	_put(Vector3(3.0, 0, 1.8))
	_bot._wrestler.them = _target.position
	var straight := (_target.position - _bot.position).normalized()
	var turned := _bot._wrestler.aim(straight)
	_check(turned.angle_to(Vector3.RIGHT) < straight.angle_to(Vector3.RIGHT) - 0.3, "not just away from itself")
	_check(rad_to_deg(turned.angle_to(straight)) < _guns[BAT].width, "but it still meets you")
	_bot._wrestler.them = Vector3(-6.0, 0, 0)
	_near(_bot._wrestler.aim(Vector3.LEFT).angle_to(Vector3.LEFT), 0.0, 0.001, "from far away it looks at you")


func test_it_gets_between_you_and_the_middle() -> void:
	for i in TRIES:
		seed(i)
		var level := PLAYING[i % PLAYING.size()]
		await _meet(level, Vector3(-6.5, 0, 0), Vector3(4.5, 0, 0))
		_put(Vector3(6.6, 0, 0))
		_bot._firing = false
		_bot._burst_left = 3.0
		var took := await _until(func() -> bool: return _bot.position.length() < 3.5, 2.0)
		_check(took < 2.0, "%s gets there from the outside in %.1f s" % [Level.find_key(level), took])


func test_a_better_one_gets_back_more_often() -> void:
	var saved: Array[int] = []
	for level: Level in [Level.EASY, Level.EXTRA_HARD]:
		saved.append(0)
		for i in TRIES:
			seed(i)
			await _meet(level, Vector3(5.0, 0, 0), Vector3(-1.0, 0, 0))
			_put(Vector3(5.0, 0, 0))
			_push(Vector3(14.0, 6.0, 0))
			await _until(func() -> bool: return _bot.down or (_bot.state.on_ground() and _bot.position.length() < 8.0), 5.0)
			saved[-1] += int(not _bot.down)
	_check(saved[1] >= TRIES * 0.8, "the best one %d of %d times" % [saved[1], TRIES])
	_check(saved[0] <= TRIES * 0.7 and saved[0] > 0, "the easy one %d of %d times" % [saved[0], TRIES])


## Nobody knows at once that they fly.
func test_it_goes_on_as_it_was_until_it_notices_a_hit() -> void:
	await _meet(Level.EASY, Vector3(-5.0, 0, 0), Vector3(3.0, 0, 0))
	_put(Vector3(-5.0, 0, 0))
	_push(Vector3(-14.0, 6.0, 0))
	await _wait(_bot.skill.reaction * 0.8)
	_check(not _bot._climbs_back and _bot._command.move == Vector2.ZERO, "it does not know yet")
	await _wait(_bot.skill.reaction * 0.4)
	_check(_bot._climbs_back, "then it wants to get back")


func test_a_good_one_makes_use_of_what_it_sees_you_do() -> void:
	for level: Level in [Level.EASY, Level.EXTRA_HARD]:
		await _meet(level, Vector3(-6.5, 0, 0), Vector3(6.0, 0, 0))
		_put(Vector3(-5.0, 0, 0))
		_bot._handler.refill(_bot.guns)
		var brain := _bot._wrestler
		var knows := level == Level.EXTRA_HARD
		var title: String = Level.find_key(level)
		brain._mood_left = 10.0
		brain._goes_in = false
		_target.hold_second()
		await _physics_ticks(4)
		_target.hold_second(false)
		_check(brain._wants() == Wrestler.WAITING, "%s: it has not seen it yet" % title)
		await _wait(_bot.skill.reaction)
		_check((brain._wants() == Wrestler.AWAY) == knows, "%s: whether it gets away from a hard strike" % title)
		await _wait(_guns[BAT].heavy_delay)
		_check((brain._wants() == Wrestler.CLOSE) == knows, "%s: whether it comes for you after that" % title)


func test_a_target_runs_away_but_never_strikes() -> void:
	seed(2)
	await _meet(Level.TARGET, Vector3(1.5, 0, 0), Vector3(-0.5, 0, 0))
	var swings := [0]
	_bot.fired.connect(func(_gun: Gun) -> void: swings[0] += 1)
	await _wait(1.5)
	_check(_bot.position.distance_to(_target.position) > 4.0, "%.1f m away" % _bot.position.distance_to(_target.position))
	_target.appear_at(_spawn(_bot.position * 0.5))
	await _wait(4.0)
	_check(swings[0] == 0 and not _bot.down, "it keeps out of the way")


func test_the_best_one_beats_the_easy_one() -> void:
	seed(1)
	var won := 0
	for i in 6:
		_clear()
		_bot = _add_bot(Level.EXTRA_HARD, Vector3(-3.5, 0, 0))
		var them := _add_bot(Level.EASY, Vector3(3.5, 0, 0))
		_rim.begin()
		await _until(func() -> bool: return _bot.down or them.down, 40.0)
		won += int(them.down)
	_rim.mend()
	_check(won >= 5, "%d of 6 rounds" % won)


## You look on from there.
func test_it_makes_fun_of_you_at_the_rim_where_you_fell() -> void:
	var where := Vector3(9.0, -8.5, 9.0)
	for level in PLAYING:
		seed(level)
		await _meet(level, Vector3(-2.0, 0, 0), Vector3(3.0, 0, 0))
		_bot._gloater.temper = 1.0
		_bot._gloater.likes = Gloater.How.CROUCHING
		var hit := Hit.new()
		hit.shooter = _bot
		hit.gun = _bot.gun()
		hit.place = DeadlyPlace.Kind.VOID
		_target._mover.place(_target.state, where)
		_target.position = where
		_target.die(hit)
		_target.stay_down(MatchRules.BETWEEN_ROUNDS)
		var times := 0
		var was_low := true
		var aside := 0.0
		for tick in roundi((MatchRules.BETWEEN_ROUNDS - Gloater.OVER_BEFORE) * Sim.HZ):
			await _physics_ticks(1)
			times += int(_bot.state.low and not was_low)
			was_low = _bot.state.low
			if was_low:
				aside = maxf(aside, _rim.towards(_bot.position).angle_to(_rim.towards(where)))
		var title: String = Level.find_key(level)
		_check(times > 1 and not _bot.down, "%s crouches %d times" % [title, times])
		_check(aside < deg_to_rad(25.0) and _bot.position.length() > 5.0, "%s: right where you fell, at %v" % [title, _bot.position])
		_check(_bot.look().dot(_rim.towards(where)) > 0.8, "%s looks at you" % title)


func test_without_a_ring_it_goes_for_you_all_the_same() -> void:
	seed(1)
	_rim.remove_from_group(BreakingRim.GROUP)
	await _meet(Level.HARD, Vector3(-3.5, 0, 0), Vector3(3.5, 0, 0))
	_check(not _bot._wrestler.is_on(), "there is no ring for it")
	var took := await _until(func() -> bool: return not _hits.is_empty(), 5.0)
	_check(took < 5.0, "it hits you after %.1f s" % took)
	_rim.add_to_group(BreakingRim.GROUP)


# --- Helpers --------------------------------------------------------------


## A whole ring with nobody on it.
func _clear() -> void:
	for who in tree.get_nodes_in_group(Fighter.GROUP):
		who.free()
	_rim.mend()


## One of the computer's and somebody who does nothing, both with a bat.
func _meet(level: Level, at: Vector3, you: Vector3) -> void:
	_clear()
	_target = _fighter(you)
	_prepare(_target)
	_hits.clear()
	_own_hits.clear()
	_target.was_hit.connect(_hits.append)
	_bot = _add_bot(level, at)
	_bot.was_hit.connect(_own_hits.append)
	_target.look_at_point(_bot.eyes())
	await _wait(_bot.skill.reaction + 0.15)


func _add_bot(level: Level, at: Vector3) -> Bot:
	var bot: Bot = BOT.instantiate()
	bot.paths = _paths
	bot.skill = BotSkill.of(level)
	_enter(bot, at)
	_prepare(bot)
	return bot


func _prepare(who: Fighter) -> void:
	who.rules.mode = MatchRules.Mode.SUMO
	who.carry([BAT])


## It stands there and does not hold any key.
func _put(at: Vector3) -> void:
	_bot._mover.place(_bot.state, at)
	_bot.position = at
	_bot._command = MoveCommand.new()


func _push(push: Vector3) -> void:
	var hit := Hit.new()
	hit.push = push
	hit.shooter = _target
	hit.gun = _guns[BAT]
	_bot.take(hit)


## Seconds until that is so. The limit if it never is.
func _until(is_so: Callable, limit: float) -> float:
	for tick in roundi(limit * Sim.HZ):
		if is_so.call():
			return tick / Sim.HZ
		await _physics_ticks(1)
	return limit
