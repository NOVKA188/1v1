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
		seed(1)
		await _meet(level)
		var total := 0.0
		for i in 80:
			await _wait(0.1)
			total += _bot.position.distance_to(_target.position)
		_check(total / 80.0 > 8.0, "%s was %.1f m away on average" % [Level.find_key(level), total / 80.0])


func test_it_hits_whoever_comes_too_close() -> void:
	seed(1)
	await _meet(Level.EXTRA_HARD)
	_target.rules.health = 1000.0
	_target.health = 1000.0
	for i in 500:
		_stand(_target, _bot.position + _bot.look() * Vector3(1, 0, 1) * 1.8)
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
			_stand(_target, _bot.position + _bot.look() * Vector3(1, 0, 1) * 1.8)
		await _physics_ticks(1)
	_check(swings.size() == 1 and swings[0] < 6.0, "though you stand next to it: %s" % [swings])


func test_it_sends_it_to_whoever_it_fights() -> void:
	seed(3)
	var right := 0
	var met := 0
	for i in TRIES:
		await _meet(Level.EXTRA_HARD)
		var others: Array[Fighter] = [_target, _fighter(Vector3(FAR * 0.8, 0, FAR * 0.7))]
		await _wait(0.3)
		var rocket := _send(25.0, others[i % 2])
		if await _is_met(rocket):
			met += 1
			right += int(rocket.target == _bot._enemy)
	_check(met > TRIES * 0.6 and right >= met * 0.7, "%d of %d rockets" % [right, met])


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
	var game := Dodgeball.new()
	game.launcher = _guns[ROCKETS]
	stage.add_child(game)
	game.begin(true, true)
	var most := 0
	var speed := 0.0
	for tick in 30 * 120:
		await _physics_ticks(1)
		if is_instance_valid(game.rocket) and game.rocket.velocity.length() > speed:
			most += 1
			speed = game.rocket.velocity.length()
	game.free()
	_check(most > 3, "in half a minute a rocket got faster %d times, up to %.0f m/s" % [most, speed])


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


## From somebody's eyes, as if they had just hit it.
func _send(speed: float, from := _target as Fighter) -> DodgeRocket:
	var first := DodgeRocket.Course.new()
	first.by = from
	first.after = _bot
	first.at = from.eyes()
	first.velocity = from.eyes().direction_to(_bot.eyes()) * speed
	var rocket := DodgeRocket.new(_guns[ROCKETS], first)
	stage.add_child(rocket)
	rocket.place(first.at, first.at)
	rocket._age = -rocket._hangs()
	return rocket


## Whether it sends it back before it is hit. Then the rocket is gone.
func _is_met(rocket: DodgeRocket) -> bool:
	while not rocket.has_struck and rocket.target == _bot:
		await _physics_ticks(1)
	var is_met := not rocket.has_struck
	rocket.queue_free()
	return is_met


func _stand(who: Fighter, at: Vector3) -> void:
	who._mover.place(who.state, at)
	who.position = at


func _look_away(who: Fighter) -> void:
	who.yaw = wrapf(who.yaw + PI, -PI, PI)
