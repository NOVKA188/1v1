extends "res://tests/fight_case.gd"
## How soon the computer does something about what it could not see coming. Every moment is
## played twice with the same luck, once with the surprise and once without it. As soon as
## it does anything else than it did without, it has reacted.

const Level := MatchRules.Opponent
const LEVELS: Array[Level] = [Level.TARGET, Level.EASY, Level.MEDIUM, Level.HARD, Level.EXTRA_HARD]
const BEST := Level.EXTRA_HARD
## Somebody drops in so close in front of it. Down there nobody sees them.
const IN_FRONT := 1.7
const OUT_OF_SIGHT := Vector3(0, -20, 0)
## The best one has to do something within so many seconds, or a surprise is none. It has
## better things to do now and then, so it gets a few tries.
const SOON := 1.0
const TRIES := 3

var _bot: Bot
var _other: Dummy
var _ways: ArenaPaths
var _tick := 0
var _luck := 0
## It makes a new plan in every tick, or else it could take a while until one shows.
var _is_restless := false


func test_nobody_is_quicker_than_people() -> void:
	for level in LEVELS:
		_check(BotSkill.of(level).reaction >= 0.1, "%s needs %.2f s" % [Level.find_key(level), BotSkill.of(level).reaction])
	var skill := BotSkill.new()
	skill.reaction = 0.01
	_check(skill.reaction == BotSkill.QUICKEST, "and nobody can make one quicker")


func test_what_it_knows_is_a_moment_old() -> void:
	var late := Late.new(1)
	late.tell(1, 1.0)
	late.tell(2, 2.0)
	late.tell(3, 3.0)
	_check(late.at(1.5) == 1 and late.at(2.0) == 2 and late.at(2.9) == 2 and late.at(9.0) == 3, "one after the other")
	late.start_over(null)
	_check(late.at(0.0) == null, "or at once, if it has to")


## They land right in its crosshair, and none of its guns is any good that close. Sometimes
## the kick of its last shot has already taken it out of reach.
func test_whoever_drops_in_front_of_it_gets_no_knife_at_once() -> void:
	var soon := 0
	for level: Level in [Level.EASY, Level.MEDIUM, Level.HARD, BEST]:
		for before: Callable in [_lost_sight_of_them, _fights_another]:
			await _begin(level)
			_let_it_stand_about()
			await before.call()
			_bot.carry([RAIL, ROCKETS, GRENADES, KARAMBIT])
			_drop_in()
			var times: Array[float] = [INF, INF]
			_bot.fired.connect(func(gun: Gun) -> void:
				if gun is Blade:
					times[1] = minf(times[1], times[2]))
			times.append(0.0)
			while times[2] < SOON * 2.0:
				_bot._likes_blade = true
				await _go_on(TICK)
				times[2] += TICK
				if _bot._trigger.choose == KARAMBIT:
					times[0] = minf(times[0], times[2])
			var who := "%s, %s" % [Level.find_key(level), before.get_method()]
			_check(times[0] > _bot.skill.reaction - TICK, "%s takes out its knife after %.2f s" % [who, times[0]])
			_check(times[1] > _bot.skill.reaction + GunHandler.SWAP_TIME - TICK, "%s cuts after %.2f s" % [who, times[1]])
			soon += int(times[0] < SOON)
	_check(soon > 4, "%d of 8 take it out soon" % soon)


func test_it_needs_a_moment_for_whoever_drops_in() -> void:
	await _check_it_takes_a_moment(_fights_another, {"next to the one it fights": _drop_in})
	await _check_it_takes_a_moment(_lost_sight_of_them, {"though it was looking for them": _drop_in})
	await _check_it_takes_a_moment(_knows_nobody, {"out of nowhere": _drop_in})
	await _check_it_takes_a_moment(_has_its_blade_out, {"in front of its blade": _drop_in})


func test_it_needs_a_moment_for_what_it_hears() -> void:
	await _check_it_takes_a_moment(_behind_a_wall, {
		"a shot": func() -> void: _target.hold_fire(),
		"a jump": func() -> void: _target.jump(),
		"they are given away": func() -> void: _target.is_revealed = true,
	})


func test_it_needs_a_moment_for_a_hit() -> void:
	await _check_it_takes_a_moment(_looks_for_somebody, {
		"in the back": func() -> void: _hurt_by(_target, 20.0),
		"from somebody else": func() -> void: _hurt_by(_other, 20.0),
	})
	await _check_it_takes_a_moment(_fights.bind(REWIND), {
		"and goes back in time later": func() -> void: _hurt_by(_target, 70.0),
	})


func test_it_needs_a_moment_for_what_it_sees() -> void:
	await _check_it_takes_a_moment(_fights, {
		"somebody dashes aside": func() -> void: _target.state.velocity = Vector3(0, 0, 14),
		"somebody cloaks": func() -> void:
			_target.equip([CLOAK])
			_target.hold_ability(0),
	})
	await _check_it_takes_a_moment(_has_its_blade_at_them, {"somebody dies in front of its blade": _kill})


## It has been in the air for a while before anybody could see it.
func test_it_needs_a_moment_for_a_rocket_from_around_a_corner() -> void:
	for with: Array in [["a dash", _watches_them], ["Blink", _watches_them.bind(BLINK)],
			["Shockwave", _watches_them.bind(SHOCKWAVE)], ["a bat", _watches_them.bind(-1, BAT)]]:
		await _check_it_takes_a_moment(with[1], {"with %s" % with[0]: _rocket_from_around_a_corner})


func test_it_needs_a_moment_for_the_rocket_of_a_dodgeball_match() -> void:
	await _check_it_takes_a_moment(_plays_dodgeball, {"that turns to it": func() -> void: _dodge_rocket(_target, _bot, 20.0)})


## It may not dash or hook back up right away, and it aims past them until it has noticed
## that it is somewhere else.
func test_a_blast_throws_it_off_for_a_moment() -> void:
	for level: Level in [Level.EASY, Level.MEDIUM, Level.HARD, BEST]:
		await _begin(level)
		_let_it_stand_about()
		_bot.skill.looks_away = false
		_bot.equip([GRAPPLE, BLINK])
		_bot.skill.abilities = 0.0
		await _go_on(1.0)
		_bot.skill.abilities = 1.0
		_bot.skill.dashes = 1.0
		_push(_bot, Vector3(0, 5, 15))
		var tricks := 0
		var off := 0.0
		for i in roundi(_bot.skill.reaction / TICK) - 1:
			await _go_on(TICK)
			tricks += int(_bot._command.dash_pressed or true in _bot._keys.pressed)
			off = _off_by()
		_check(tricks == 0, "%s cannot save itself yet" % Level.find_key(level))
		_check(off > 5.0, "%s aims %.1f degrees past them" % [Level.find_key(level), off])
		await _go_on(0.4)
		_check(_off_by() < off * 0.7, "%s aims better again: %.1f degrees after %.1f" % [Level.find_key(level), _off_by(), off])


# --- The moments ----------------------------------------------------------


func _knows_nobody() -> void:
	_put(_target, OUT_OF_SIGHT)
	await _go_on(0.5)


func _fights(with := -1) -> void:
	_give(with)
	await _go_on(1.0)


## So far away that somebody next to it matters more.
func _fights_another() -> void:
	_put(_target, Vector3(26, 0.05, 0))
	_other = _sturdy(Vector3(3, 0, 0))
	_put(_other, OUT_OF_SIGHT)
	await _go_on(0.8)


func _lost_sight_of_them() -> void:
	await _go_on(0.8)
	_put(_target, OUT_OF_SIGHT)
	await _go_on(0.3 + _bot.skill.reaction + Bot.LOOK_TIME)


func _has_its_blade_out() -> void:
	_bot.skill.runs_light = true
	_bot._trigger.choose = KARAMBIT
	await _knows_nobody()


func _has_its_blade_at_them() -> void:
	_put(_target, Vector3(1.6, 0.05, 0))
	for which in _bot.guns.loaded.size():
		_bot.guns.loaded[which] = 0 if which != KARAMBIT else 1
	await _go_on(0.8)


## It takes every chance to use what it has against a rocket: an ability, a dash or its bat.
func _watches_them(with := -1, blade := KARAMBIT) -> void:
	_let_it_stand_about()
	_bot.skill.looks_away = false
	_bot.skill.abilities = 1.0
	_bot.skill.bats_back = 1.0
	_bot.carry([RAIL, blade])
	_give(with)
	await _go_on(0.8)
	_bot.skill.dashes = float(with < 0 and blade != BAT)
	_bot.state.stamina = 1.0


## Nobody can see anybody, but they hear each other.
func _behind_a_wall() -> void:
	_block(Vector3(6, 0, 0), Vector3(0.5, 6, 60))
	_is_restless = true
	await _go_on(0.5)


func _looks_for_somebody() -> void:
	_block(Vector3(6, 0, 0), Vector3(0.5, 6, 60))
	_other = _sturdy(Vector3(16, 0, 6))
	await _go_on(0.5)


func _plays_dodgeball() -> void:
	_put(_target, Vector3(24, 0.05, 0))
	_bot.rules.mode = MatchRules.Mode.DODGEBALL
	for who: Fighter in [_bot, _target]:
		who.carry([BAT])
	await _go_on(0.8)


# --- The surprises --------------------------------------------------------


## Whoever it does not see falls into its crosshair.
func _drop_in() -> void:
	var who := _other if is_instance_valid(_other) else _target
	var ahead := (_bot.look() * Vector3(1, 0, 1)).normalized()
	_put(who, _bot.position - _origin() + ahead * IN_FRONT + Vector3.UP * 0.4)
	who.state.velocity = Vector3.DOWN * 6.0
	who.state.mode = MoveState.Mode.AIR
	who.set_physics_process(true)


func _kill() -> void:
	var hit := _hit_by(_target, 0.0)
	_target.die(hit)
	_target.stay_down(100.0)


func _rocket_from_around_a_corner() -> void:
	var from := _bot.eyes() + (_bot.look() * Vector3(1, 0, 1)).normalized() * 28.0
	var speed: float = _guns[ROCKETS].flight_speed
	var there := _bot.middle() + _bot.state.velocity * Vector3(1, 0, 1) * 28.0 / speed
	var rocket := Projectile.new(_guns[ROCKETS], _target, from.direction_to(there) * speed)
	rocket._age = 1.0
	stage.add_child(rocket)
	rocket.place(from, from)


# --- Helpers --------------------------------------------------------------


## It hardly gets anywhere.
func _let_it_stand_about() -> void:
	_bot.tuning.run_speed = 1.0
	_bot.skill.dashes = 0.0
	_bot._runner.ideas = 1


func _give(ability: int) -> void:
	var only: Array[int] = [ability]
	if ability >= 0:
		_bot.equip(only)


## None of them does anything about it any sooner than after its reaction time, and the best
## one does something soon after.
func _check_it_takes_a_moment(before: Callable, surprises: Dictionary) -> void:
	for level in LEVELS:
		var least := BotSkill.of(level).reaction
		var seconds := SOON if level == BEST else least
		var soonest := {}
		for turn in TRIES if level == BEST else 1:
			_luck = turn * 100000
			var calm := await _what_it_does(level, before, func() -> void: pass, seconds)
			for surprise: String in surprises:
				var startled := await _what_it_does(level, before, surprises[surprise], seconds)
				var found := _first_difference(calm, startled)
				_check(found[0] > least - TICK, "%s, %s: %s after %.0f ms" % [
						Level.find_key(level), surprise, found[1], found[0] * 1000.0])
				soonest[surprise] = minf(soonest.get(surprise, INF), found[0])
		_luck = 0
		for surprise: String in surprises if level == BEST else {}:
			_check(soonest[surprise] < SOON, "%s: it does something about it" % surprise)


## Seconds until the first thing that it does differently, and what that is.
func _first_difference(calm: Array[Dictionary], startled: Array[Dictionary]) -> Array:
	for tick in calm.size():
		for deed: String in calm[tick]:
			if calm[tick][deed] != startled[tick][deed]:
				return [(tick + 1) * TICK, deed]
	return [INF, "nothing"]


## Everything it asks for in each tick after the surprise.
func _what_it_does(level: Level, before: Callable, surprise: Callable, seconds: float) -> Array[Dictionary]:
	await _begin(level)
	await before.call()
	surprise.call()
	var deeds: Array[Dictionary] = []
	for i in roundi(seconds / TICK):
		await _go_on(TICK)
		deeds.append(_deeds())
	return deeds


func _deeds() -> Dictionary:
	var legs := _bot._command
	var hands := _bot._trigger
	return {
		walks = legs.move, jumps = legs.jump_pressed, slides = legs.slide, holds_on = legs.latch,
		dashes = legs.dash_pressed, dives = legs.dive_pressed, turns = _bot.yaw, looks_up = _bot.pitch,
		fires = hands.fire, strikes_hard = hands.second, loads = hands.reload, shows_off = hands.show_off,
		takes_out = hands.choose, uses = _bot._keys.pressed.duplicate(), zooms = _bot.zoomed,
		goes_to = _bot._runner.goal,
	}


## With the same luck every time, no matter what goes on around it.
func _go_on(seconds: float) -> void:
	for i in roundi(seconds / TICK):
		await tree.physics_frame
		_tick += 1
		seed(_luck + _tick)
		if _is_restless:
			_bot._plan_left = 0.0
		_bot._physics_process(TICK)


## It looks at somebody who stands 14 m away and does nothing, always at the same place and
## with the same luck.
func _begin(level: Level) -> void:
	for thing in stage.get_children():
		thing.free()
	_other = null
	_is_restless = false
	_next_plot = 0
	_tick = 0
	seed(_luck)
	await _empty_floor()
	_target = _sturdy(Vector3(14, 0, 0))
	_bot = BOT.instantiate()
	if _ways == null:
		_ways = _open_floor()
	_bot.paths = _ways
	_bot.skill = BotSkill.of(level)
	_enter(_bot, Vector3.ZERO)
	_bot.set_physics_process(false)
	_bot._noise.seed = 1
	_bot.carry([RIFLE, SHOTGUN, RAIL, KARAMBIT])
	_bot.yaw = deg_to_rad(-90.0)
	_target.yaw = deg_to_rad(90.0)


## Somebody that it cannot kill before the surprise.
func _sturdy(at: Vector3) -> Dummy:
	var who := _fighter(at)
	who.health = 1e6
	return who


## There from one moment to the next. Until somebody lets them go they stay there.
func _put(who: Fighter, at: Vector3) -> void:
	who.set_physics_process(false)
	who.position = _origin() + at
	who.state.position = who.position
	who.state.velocity = Vector3.ZERO


func _hit_by(who: Fighter, amount: float) -> Hit:
	var hit := Hit.new()
	hit.shooter = who
	hit.gun = _guns[RIFLE]
	hit.amount = amount
	hit.from = who.eyes()
	return hit


func _hurt_by(who: Fighter, amount: float) -> void:
	_bot.take(_hit_by(who, amount))


func _push(who: Fighter, push: Vector3) -> void:
	var hit := _hit_by(_target, 0.0)
	hit.push = push
	who.take(hit)


## Degrees between where it looks and the middle of whoever it fights.
func _off_by() -> float:
	return rad_to_deg(_bot.look().angle_to(_target.middle() - _bot.eyes()))
