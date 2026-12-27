extends "res://tests/fight_case.gd"
## How the computer plays dodgeball: which rockets it meets, and where it sends them.

const Level := MatchRules.Opponent
const PLAYING: Array[Level] = [Level.EASY, Level.MEDIUM, Level.HARD, Level.EXTRA_HARD]
const FAR := 14.0
const TRIES := 12

var _bot: Bot


func test_a_better_one_keeps_up_with_faster_rockets() -> void:
	var slow := await _meets_of(PLAYING, 20.0)
	var fast := await _meets_of(PLAYING, 50.0)
	_check(slow.min() >= TRIES * 0.5, "all of them meet a slow one: %s of %d" % [slow, TRIES])
	_check(slow[3] >= TRIES * 0.8, "the best one nearly always")
	_check(fast[0] <= TRIES * 0.6, "a fast one is too much for the easy one: %s of %d" % [fast, TRIES])
	_check(fast[3] >= TRIES * 0.7 and fast[3] > fast[0], "but not for the best one: %s of %d" % [fast, TRIES])


func test_a_target_and_a_dummy_leave_it_alone() -> void:
	for level: Level in [Level.TARGET, Level.DUMMY]:
		await _meet(level)
		var swings := [0]
		_bot.fired.connect(func(_gun: Gun) -> void: swings[0] += 1)
		_check(not await _is_met(_send(20.0)) and swings[0] == 0, "%s takes it" % Level.find_key(level))


func test_it_turns_around_for_a_rocket_from_behind() -> void:
	seed(1)
	var met := 0
	for i in TRIES:
		await _meet(Level.EXTRA_HARD)
		_look_away(_bot)
		met += int(await _is_met(_send(20.0)))
	_check(met >= TRIES * 0.7, "it met %d of %d" % [met, TRIES])


## Everybody has a bat in their hands all the time, and nobody wants to be chased with it.
func test_it_stays_away_instead_of_coming_for_you() -> void:
	for level in PLAYING:
		var total := 0.0
		for turn in 4:
			seed(turn)
			await _meet(level)
			for i in 40:
				await _wait(0.1)
				total += _bot.position.distance_to(_target.position)
		_check(total / 160.0 > 8.0, "%s was %.1f m away on average" % [Level.find_key(level), total / 160.0])


func test_it_hits_whoever_comes_too_close() -> void:
	seed(1)
	await _meet(Level.EXTRA_HARD)
	_target.rules.health = 1000.0
	_target.health = 1000.0
	for i in 500:
		_go_along_in_front()
		await _physics_ticks(1)
		if _hits:
			break
	_check(not _hits.is_empty() and _hits[0].gun == _guns[BAT], "with its bat")


## The next one is its own business, and a swing at somebody else would make it late.
func test_it_keeps_its_bat_for_the_rocket() -> void:
	seed(1)
	await _meet(Level.EXTRA_HARD)
	var swings: Array[float] = []
	var rocket := _send(12.0)
	_bot.fired.connect(func(_gun: Gun) -> void: swings.append(rocket.global_position.distance_to(_bot.eyes())))
	while is_instance_valid(rocket) and rocket.target == _bot and not rocket.has_struck:
		if _bot._batter.is_busy():
			_go_along_in_front()
		await _physics_ticks(1)
	_check(not swings.is_empty() and swings.max() < 6.0, "though you stand next to it: %s" % [swings])


## Somebody else sends every second one. A bat only turns them by so much.
func test_it_sends_it_to_whoever_it_fights() -> void:
	seed(3)
	var before := 0.0
	var after := 0.0
	var straight := 0
	for i in TRIES:
		await _meet(Level.EXTRA_HARD)
		var others: Array[Fighter] = [_target, _fighter(Vector3(FAR * 0.8, 0, FAR * 0.7))]
		await _wait(0.3)
		var rocket := _send(25.0, others[i % 2])
		if await _is_met(rocket) and not _bot._batter._aside:
			var them := _bot._enemy.middle() - _bot.eyes()
			before += rad_to_deg(them.angle_to(rocket.global_position - _bot.eyes()))
			after += rad_to_deg(them.angle_to(rocket.velocity))
			straight += 1
	_check(after < before * 0.75, "%d of them came from %.0f degrees beside them, and left %.0f degrees beside them on average"
			% [straight, before / maxi(straight, 1), after / maxi(straight, 1)])


## The rocket turns along with it for a moment, and it takes that chance.
func test_it_looks_where_it_has_to_fly_until_it_has_left() -> void:
	seed(4)
	var when_hit := 0.0
	var when_gone := 0.0
	var met := 0
	var aside := 0
	for i in TRIES:
		await _meet(Level.EXTRA_HARD)
		var other := _fighter(Vector3(FAR * 0.3, 0, FAR * 0.9))
		await _wait(0.3)
		# It comes from somewhere else than it has to go.
		var rocket := _send(25.0, other if _bot._enemy == _target else _target)
		while not rocket.has_struck and rocket.target == _bot:
			await _physics_ticks(1)
		if rocket.has_struck:
			rocket.queue_free()
			continue
		met += 1
		aside += int(_bot._batter._aside != Vector2.ZERO)
		when_hit += _looks_past_its_way()
		while rocket.is_in_their_hands():
			await _physics_ticks(1)
		when_gone += _looks_past_its_way()
		rocket.queue_free()
	_check(met >= TRIES * 0.7 and aside > 1 and aside < met, "%d of them, %d around a corner" % [met, aside])
	_check(when_gone < when_hit * 0.6, "it looks %.0f degrees past that on average when it hits them, and %.0f when they leave"
			% [when_hit / met, when_gone / met])


## The faster the rocket is for it, the more often it does that.
func test_it_dashes_past_a_fast_rocket_that_then_flies_into_its_trail() -> void:
	seed(5)
	await _meet(Level.EXTRA_HARD)
	var slow := await _dashes_at(20.0)
	var fast := await _dashes_at(80.0)
	_check(slow[0] <= TRIES * 0.6 and fast[0] >= TRIES * 0.6, "%d of %d times at a slow one, %d times at a fast one" % [slow[0], TRIES, fast[0]])
	_check(slow[1] + fast[1] >= (slow[0] + fast[0]) * 0.8, "and sends %d of those %d back" % [slow[1] + fast[1], slow[0] + fast[0]])


## Walls all around it stop a dash, but no rocket from above.
func test_it_swings_where_there_is_no_room_for_a_dash() -> void:
	seed(5)
	await _meet(Level.EXTRA_HARD)
	for side in 4:
		var way := Vector3.RIGHT.rotated(Vector3.UP, side * PI * 0.5)
		_block(way * 4.0, Vector3(9, 7, 0.4) if absf(way.z) > 0.5 else Vector3(0.4, 7, 9))
	await _settle()
	var swings := [0]
	_bot.fired.connect(func(_gun: Gun) -> void: swings[0] += 1)
	var found := await _dashes_at(80.0, Vector3(0.5, 14.0, 0.0))
	_check(found[0] == 0 and swings[0] > TRIES * 0.5, "it dashed %d times and swung %d times" % [found[0], swings[0]])


func test_two_of_them_play_with_each_other() -> void:
	seed(2)
	await _meet(Level.EXTRA_HARD)
	_target.free()
	var other: Bot = BOT.instantiate()
	other.paths = _bot.paths
	other.skill = BotSkill.of(Level.EXTRA_HARD)
	_enter(other, Vector3(FAR, 0, 0))
	other.rules.mode = MatchRules.Mode.DODGEBALL
	other.carry([BAT])
	var silo := _spawn(Vector3(FAR * 0.5, 1.0, 0.0))
	silo.add_to_group(Dodgeball.PLACES)
	var game := Dodgeball.new()
	game.launcher = _guns[ROCKETS]
	stage.add_child(game)
	game.begin(true, true)
	var hits := [0]
	var rocket: DodgeRocket = null
	var fastest := 0.0
	for tick in 30 * 120:
		await _physics_ticks(1)
		if not is_instance_valid(game.rocket):
			continue
		if game.rocket != rocket:
			rocket = game.rocket
			rocket.sent_on.connect(func() -> void: hits[0] += 1)
		fastest = maxf(fastest, rocket.velocity.length())
	game.free()
	silo.free()
	_check(hits[0] > 5, "in half a minute they hit it %d times, up to %.0f m/s" % [hits[0], fastest])


# --- Helpers --------------------------------------------------------------


## How many of the rockets that fast each of them sends back.
func _meets_of(levels: Array[Level], speed: float) -> Array[int]:
	var all: Array[int] = []
	for level in levels:
		seed(level)
		var met := 0
		await _meet(level)
		for i in TRIES:
			_bot.start_over()
			_bot.carry([BAT])
			_bot.yaw = deg_to_rad(-90.0)
			await _wait(0.3)
			met += int(await _is_met(_send(speed)))
		all.append(met)
	return all


## How often it dashes at rockets that fast, and how many of those it sends back. They come from
## the other one, or from that place.
func _dashes_at(speed: float, from := Vector3.ZERO) -> Array[int]:
	var found: Array[int] = [0, 0]
	for i in TRIES:
		_bot.start_over()
		_bot.yaw = deg_to_rad(-90.0)
		await _wait(0.3)
		var uses := [0]
		var count := func(_use: AbilityUse) -> void: uses[0] += 1
		_bot.used.connect(count)
		var rocket := _send(speed)
		if from:
			rocket.place(_origin() + from, _origin() + from)
			rocket.velocity = Vector3.DOWN * speed
		var is_met := await _is_met(rocket)
		_bot.used.disconnect(count)
		found[0] += uses[0]
		found[1] += int(uses[0] and is_met)
	return found


## It has a bat, and somebody else stands that many metres along +x and does nothing.
func _meet(level: Level) -> void:
	await _empty_floor()
	_target = _fighter(Vector3(FAR, 0, 0))
	_bot = BOT.instantiate()
	_bot.paths = _open_floor(35, 21)
	_bot.skill = BotSkill.of(level)
	_enter(_bot, Vector3.ZERO)
	_bot.rules.mode = MatchRules.Mode.DODGEBALL
	for who: Fighter in [_bot, _target]:
		who.carry([BAT])
	_bot.yaw = deg_to_rad(-90.0)
	_hits.clear()
	_target.was_hit.connect(_hits.append)
	await _wait(0.3)


func _send(speed: float, from := _target as Fighter) -> DodgeRocket:
	return _dodge_rocket(from, _bot, speed)


## Whether it sends it back before it is hit. Then the rocket is gone.
func _is_met(rocket: DodgeRocket) -> bool:
	while not rocket.has_struck and rocket.target == _bot:
		await _physics_ticks(1)
	var is_met := not rocket.has_struck
	rocket.queue_free()
	return is_met


## Degrees between where the computer looks and where it wants the rocket to fly.
func _looks_past_its_way() -> float:
	return rad_to_deg(_bot.look().angle_to(_bot._batter._there(_bot._enemy.middle())))


## Whoever you fight runs along with it, right in front of its bat.
func _go_along_in_front() -> void:
	_stand(_target, _bot.position + _bot.look() * Vector3(1, 0, 1) * 1.8)
	_target.state.velocity = _bot.state.velocity


func _stand(who: Fighter, at: Vector3) -> void:
	who._mover.place(who.state, at)
	who.position = at


func _look_away(who: Fighter) -> void:
	who.yaw = wrapf(who.yaw + PI, -PI, PI)
