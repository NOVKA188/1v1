extends "res://tests/descent_case.gd"
## What there is to do on the floors below: carrying fuses, starting generators and throwing
## breakers, and what each of these things sets off.

const Kind := ErrandPlan.Kind
const State := Chore.State
const SEED := 4711

var _errand: Errand


## Right to the first floor that is about this. Returns everything that there is to do there.
func _start_errand(kind: Kind) -> Array[Chore]:
	for number in range(1, 4):
		if FloorPlan.of(SEED, number).errand.count_of(kind):
			await _start_floor(number, SEED)
	_errand = _descent.errand
	return _errand.chores


## Right where somebody does it, and a moment later.
func _go_to(who: Fighter, chore: Chore) -> void:
	who.put_at(chore.job.stand())
	await _wait(0.1)


# --- Fuses ----------------------------------------------------------------


func test_whoever_walks_over_a_fuse_carries_it() -> void:
	var chores := await _start_errand(Kind.FUSE)
	var fuse: Fuse = chores[0]
	_check(fuse.state == State.WAITS and fuse.position == fuse.job.at, "it lies there")
	await _go_to(_player, fuse)
	_check(fuse.state == State.HELD and fuse.holder == _player, "and then you have it")
	_check(_player.gun() is Burden, "in both hands")
	_player.put_at(_descent.plan.entry().middle)
	await _wait(0.1)
	_check(fuse.position.distance_to(_player.position) < 1.5, "it goes where you go")
	await _go_to(_player, chores[1])
	_check(chores[1].state == State.WAITS and _player.burden != null, "nobody can carry two")


func test_a_click_puts_it_down_and_the_gun_is_back() -> void:
	var friend: Variant = _join()
	var fuse: Fuse = (await _start_errand(Kind.FUSE))[0]
	var shots: Array[Gun] = []
	friend.fired.connect(shots.append)
	var held: Gun = friend.gun()
	await _go_to(friend, fuse)
	friend.hold_fire()
	await _wait(0.05)
	_check(fuse.state == State.WAITS and friend.gun() == held, "one click is enough")
	_check(shots.is_empty(), "but it does not fire")
	_near(fuse.position.distance_to(friend.position), 0.0, 0.1, "it lies at their feet")
	await _wait(GunHandler.SWAP_TIME + 0.2)
	_check(not shots.is_empty(), "then the gun works again")
	friend.hold_fire(false)
	_game._remove(friend)


func test_whoever_put_it_down_has_to_step_away_first() -> void:
	var friend: Variant = _join()
	var fuse: Fuse = (await _start_errand(Kind.FUSE))[0]
	await _go_to(friend, fuse)
	_errand.let_go(friend)
	await _wait(Errand.CALM + 0.5)
	_check(fuse.state == State.WAITS, "it stays there while they stand on it")
	_player.put_at(fuse.position)
	await _wait(0.1)
	_check(fuse.holder == _player, "somebody else can take it")
	_errand.let_go(_player)
	friend.put_at(_descent.plan.entry().middle)
	_player.put_at(_descent.plan.entry().middle)
	await _wait(0.1)
	await _go_to(friend, fuse)
	_check(fuse.holder == friend, "and so can they once they were somewhere else")
	_game._remove(friend)


func test_the_key_of_a_gun_puts_it_down_too() -> void:
	var friend: Variant = _join()
	var fuse: Fuse = (await _start_errand(Kind.FUSE))[0]
	await _go_to(friend, fuse)
	var other: int = friend.carried[1]
	friend.take_out(other)
	await _wait(0.05)
	friend.take_out(-1)
	_check(fuse.state == State.WAITS and friend.guns.current == other, "and that gun is in their hands")
	_game._remove(friend)


func test_nobody_picks_anything_up_in_the_middle_of_a_fight() -> void:
	var friend: Variant = _join()
	var fuse: Fuse = (await _start_errand(Kind.FUSE))[0]
	friend.put_at(_descent.plan.entry().middle)
	friend.hold_fire()
	await _wait(0.5)
	friend.hold_fire(false)
	await _go_to(friend, fuse)
	await _wait(Errand.CALM - 0.4)
	_check(friend.burden == null, "not right after a shot")
	await _wait(0.6)
	_check(fuse.holder == friend, "but a moment later")
	_game._remove(friend)


func test_a_fuse_belongs_into_the_box_next_to_the_elevator() -> void:
	var chores := await _start_errand(Kind.FUSE)
	_check(not _errand.board._signs[0].visible, "its socket is empty")
	await _go_to(_player, chores[0])
	_player.put_at(Switchboard.STANDS)
	await _wait(0.1)
	_check(chores[0].is_done() and _player.burden == null, "there it goes in by itself")
	_check(_errand.board._signs[0].visible and not _errand.board._signs[1].visible, "and everybody sees how many are missing")
	_check(_descent.what_to_do() == "Fuses 1 / %d" % chores.size(), "(%s)" % _descent.what_to_do())


func test_a_fuse_falls_where_its_carrier_goes_down() -> void:
	var friend := _join()
	var fuse: Fuse = (await _start_errand(Kind.FUSE))[0]
	await _go_to(friend, fuse)
	var place := _descent.plan.entry().middle
	friend.put_at(place)
	await _wait(0.2)
	_kill(friend)
	await _wait(0.1)
	_check(fuse.state == State.WAITS and friend.burden == null, "they do not have it any more")
	_near(fuse.position.distance_to(place), 0.0, 0.2, "it lies where they stood")
	_player.put_at(fuse.position)
	await _wait(0.1)
	_check(fuse.holder == _player, "somebody else can go on with it")
	_game._remove(friend)


func test_nobody_takes_a_fuse_along_into_the_next_run() -> void:
	var chores := await _start_errand(Kind.FUSE)
	await _go_to(_player, chores[0])
	_check(_player.burden != null, "you carry one")
	_game.restart()
	await _wait(0.1)
	_check(_player.burden == null and _player.gun() == _player.arsenal[_player.guns.current], "and then you do not")


# --- Generators -----------------------------------------------------------


func test_a_generator_takes_a_while_to_start() -> void:
	var chores := await _start_errand(Kind.GENERATOR)
	await _go_to(_player, chores[0])
	await _wait(Generator.SECONDS - 0.5)
	_check(not chores[0].is_done(), "you have to stay next to it")
	_between(chores[0].progress, 0.9, 0.99, "of the way")
	await _wait(0.5)
	_check(chores[0].is_done() and _descent.what_to_do() == "Generators 1 / %d" % chores.size(), "then it runs (%s)" % _descent.what_to_do())
	_player.put_at(_descent.plan.entry().middle)
	await _wait(1.0)
	_check(chores[0].is_done(), "and goes on by itself")


func test_it_goes_back_bit_by_bit_if_nobody_is_there() -> void:
	var chores := await _start_errand(Kind.GENERATOR)
	await _go_to(_player, chores[0])
	await _wait(Generator.SECONDS * 0.5)
	var before := chores[0].progress
	_player.put_at(_descent.plan.entry().middle)
	await _wait(2.0)
	_near(before - chores[0].progress, 2.0 / Generator.SECONDS * Generator.GOES_BACK, 0.01, "in two seconds")


func test_two_people_start_it_faster() -> void:
	var friend := _join()
	var chores := await _start_errand(Kind.GENERATOR)
	friend.put_at(chores[0].job.stand())
	await _go_to(_player, chores[0])
	await _wait(1.9)
	_near(chores[0].progress, 2.0 / Generator.SECONDS * (1.0 + Generator.MORE_HANDS), 0.02, "of it after two seconds")
	_game._remove(friend)


func test_everybody_around_hears_an_engine_that_does_not_want_to_start() -> void:
	var chores := await _start_errand(Kind.GENERATOR)
	var noises: Array[Vector3] = []
	_errand.heard.connect(func(at: Vector3, _how_far: float) -> void: noises.append(at))
	var sleeper := _descent.lair.bring(900, MonsterKind.CRAWLER, chores[0].job.room.middle)
	sleeper.position = _descent.plan.somewhere_in(chores[0].job.room)
	await _go_to(_player, chores[0])
	await _wait(3.2)
	_check(noises.size() == 3 and noises[0] == chores[0].job.at, "again and again (%d times)" % noises.size())
	_check(sleeper._wakes_in < INF, "nobody sleeps through that")


# --- Breakers -------------------------------------------------------------


func test_breakers_fall_back_if_nobody_is_fast_enough() -> void:
	var chores := await _start_errand(Kind.BREAKER)
	await _go_to(_player, chores[0])
	_check(chores[0].is_done() and _errand.time_left > Errand.EXTRA, "%.1f s for the others" % _errand.time_left)
	_check(_descent.what_to_do() == "Breakers 1 / %d, %d s" % [chores.size(), ceili(_errand.time_left)], "you see how long (%s)" % _descent.what_to_do())
	_player.put_at(_descent.plan.entry().middle)
	await _wait(_errand.time_left + 0.1)
	_check(_errand.count_done() == 0 and _errand.time_left == 0.0, "then it was for nothing")
	await _go_to(_player, chores[0])
	_check(not chores[0].is_done(), "nobody can move them for a moment")
	await _wait(Errand.RESTS)
	_check(chores[0].is_done(), "but then it goes on")


func test_all_of_them_in_time_hold_for_good() -> void:
	var chores := await _start_errand(Kind.BREAKER)
	for chore in chores:
		await _go_to(_player, chore)
	_check(_errand.is_done() and _errand.time_left == 0.0, "nothing ticks any more")
	await _wait(1.0)
	_check(_errand.is_done() and _descent.phase == Phase.CLEAR, "and that is it")


## Nobody stands around and thinks, but nobody has to be perfect either.
func test_there_is_time_to_run_from_one_to_the_next() -> void:
	for seed_number in 6:
		for number in range(2, FloorPlan.FLOORS + 1):
			var plan := FloorPlan.of(seed_number, number)
			if plan.errand.count_of(Kind.BREAKER) == 0:
				continue
			var ways := Ways.new(plan)
			ways.build_all()
			var errand := Errand.new(plan, ways, true)
			while not errand.is_finished():
				errand.build_next()
			var open := errand._open_breakers()
			for first in open:
				var others: Array[int] = open.filter(func(one: int) -> bool: return one != first)
				var runs: float = errand._tour(first, others) / _player.tuning.run_speed
				_between(errand.time_for(first, others, 1) - runs, 3.0, 15.0, "s to spare on floor %d after %.1f s" % [number, runs])
			errand.free()


# --- What it sets off -----------------------------------------------------


func test_whoever_gets_there_reads_what_there_is_to_do() -> void:
	var said := {Kind.FUSE: "Bring %d fuses to the elevator", Kind.GENERATOR: "Start %d generators", Kind.BREAKER: "Throw %d breakers in one go"}
	for kind: Kind in said:
		var chores := await _start_errand(kind)
		_check(_descent.orders() == said[kind] % chores.size(), _descent.orders())
	await _start_floor(FloorPlan.FLOORS, SEED)
	_check(_descent.orders().count("\n") == 1 and _descent.what_to_do().count("\n") == 1, "one line for each kind (%s)" % _descent.orders())
	await _start_floor(FloorPlan.FLOORS + 1)
	_check(_descent.orders() == "Kill the Giant" and _descent.what_to_do() == "The Giant", "at the bottom")


func test_each_thing_brings_the_light_of_some_rooms_back() -> void:
	var chores := await _start_errand(Kind.GENERATOR)
	var lamps := _descent.built.lamps
	var rooms := lamps.keys()
	_check(rooms.all(func(room: RoomPlan) -> bool: return lamps[room].power == (1.0 if room.part == RoomPlan.ALONE else 0.0)), "only a few lamps work")
	_errand.turn(chores[0], State.DONE, null, chores[0].position)
	await _wait(0.1)
	_check(rooms.all(func(room: RoomPlan) -> bool: return lamps[room].power == 0.0), "for a moment all of them go out")
	await _wait(Descent.DARK)
	_check(rooms.any(func(room: RoomPlan) -> bool: return room.part == 0), "some hang on this one")
	_check(rooms.all(func(room: RoomPlan) -> bool: return lamps[room].power == (1.0 if room.part in [0, RoomPlan.ALONE] else 0.0)), "and only those are back")


func test_each_thing_brings_more_of_them_out_of_the_dark() -> void:
	var chores := await _start_errand(Kind.BREAKER)
	var lair := _descent.lair
	lair._is_open = true
	await _wait(0.05)
	var spots := _descent.plan.monsters
	var here := spots.filter(func(spot: FloorPlan.Spot) -> bool: return spot.wave == 0).size()
	_check(lair.monsters.size() == here and here < spots.size(), "%d of %d are there" % [here, spots.size()])
	_errand.turn(chores[0], State.DONE, null, chores[0].position)
	await _physics_ticks(1)
	var next := spots.filter(func(spot: FloorPlan.Spot) -> bool: return spot.wave == 1).size()
	_check(next > 0 and lair.monsters.size() == here + next, "%d more come" % next)
	_errand.time_left = 0.01
	await _physics_ticks(3)
	_check(_errand.count_done() == 0, "it falls back")
	_errand.turn(chores[0], State.DONE, null, chores[0].position)
	await _physics_ticks(1)
	_check(lair.monsters.size() == here + next, "the second time it brings nobody")


func test_whoever_sits_around_is_found() -> void:
	await _start_errand(Kind.FUSE)
	var lair := _descent.lair
	var before := lair.monsters.size()
	lair._is_open = true
	lair._dawdled = Lair.DAWDLED - 0.1
	await _wait(0.2)
	_check(lair.monsters.size() == before + Lair.STRAGGLERS, "%d have found you" % (lair.monsters.size() - before))
	_check(lair.left() == _descent.plan.monsters.size(), "but they do not belong there")


func test_the_elevator_goes_dark_once_you_are_there() -> void:
	await _start_errand(Kind.FUSE)
	_check(_descent.elevator.has_power, "at first there is light")
	_descent.lair._is_open = true
	await _wait(Descent.GOES_DARK + 1.0)
	_check(not _descent.elevator.has_power and _descent.elevator._light.light_energy < 0.05, "and then there is not")
	await _start_floor(FloorPlan.FLOORS + 1)
	_descent.lair._is_open = true
	await _wait(Descent.GOES_DARK + 0.5)
	_check(_descent.elevator.has_power, "nobody has to come back from the bottom")


func test_with_power_the_elevator_takes_a_while_until_it_can_go_on() -> void:
	await _start_errand(Kind.FUSE)
	_player.put_at(Vector3(0.0, 0.1, 0.0))
	_finish_errand()
	await _physics_ticks(2)
	_check(_descent.phase == Phase.CLEAR and _descent.what_to_do() == "The elevator starts in %d" % Descent.STARTS_UP, _descent.what_to_do())
	var number := _descent.number
	await _wait(3.0)
	_check(_descent.number == number, "even if everybody is on board")
	_descent.elevator.start_left = 0.1
	await _wait(0.2)
	_check(_descent.what_to_do() == "Go back to the elevator", _descent.what_to_do())
	await _wait(Descent.WAITS + 0.1)
	_check(_descent.number == number + 1, "then it goes on")


func test_at_the_end_all_of_them_come() -> void:
	await _start_errand(Kind.FUSE)
	var lair := _descent.lair
	lair._is_open = true
	await _wait(0.05)
	_finish_errand()
	await _wait(0.1)
	_check(lair.monsters.size() == _descent.plan.monsters.size(), "nobody is missing")
	_player.rules.mode = MatchRules.Mode.DESCENT
	await _wait(Lair.ROUSED + 0.2)
	_check(lair.monsters.values().all(func(one: Monster) -> bool: return one.down or one.is_awake()), "nobody sleeps")
	_check(_descent.built.lamps.values().all(func(lamp: DepthLamp) -> bool: return lamp.is_alarm), "and every lamp is red")


func test_the_gate_shuts_in_front_of_them() -> void:
	await _start_errand(Kind.FUSE)
	var lair := _descent.lair
	var inside := lair.bring(900, MonsterKind.CRAWLER, Vector3(1.0, 0.0, -1.0))
	var at_gate := lair.bring(901, MonsterKind.CRAWLER, Vector3(0.0, 0.0, -3.2))
	var far := lair.bring(902, MonsterKind.CRAWLER, Vector3(0.0, 0.0, -9.0))
	lair._is_open = true
	_descent.go_down_to(_descent.number + 1, 1)
	_player.health = 60.0
	for one: Monster in [inside, at_gate, far]:
		one.notice(_player)
		one.wake()
	for i in 90:
		await _physics_ticks(1)
		_check([inside, at_gate, far].all(func(one: Monster) -> bool: return one.position.z <= Lair.BARS), "all of them are outside")
	_check(_player.health == 60.0, "and nobody gets you through the bars")


func test_a_floor_takes_no_kills() -> void:
	for kind: Kind in Kind.values():
		var chores := await _start_errand(kind)
		var number := _descent.number
		for chore in chores:
			await _go_to(_player, chore)
			if kind == Kind.FUSE:
				_player.put_at(Switchboard.STANDS)
			elif kind == Kind.GENERATOR:
				await _wait(Generator.SECONDS)
			await _wait(0.1)
		_player.put_at(Vector3(0.0, 0.1, 0.0))
		_check(_descent.phase == Phase.CLEAR, "it is done")
		_descent.elevator.start_left = 0.1
		await _wait(Descent.WAITS + 0.3)
		_check(_descent.number == number + 1 and _descent.lair._is_open == false, "and nobody had to die")
