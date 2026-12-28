extends "res://tests/descent_case.gd"
## What there is to do on the floors below: carrying fuses, starting generators and throwing
## breakers, and what each of these things sets off.

const Kind := ErrandPlan.Kind
const State := Chore.State
const SEED := 4711

var _errand: Errand


## Right to the first floor that has this. Returns all things of that kind there.
func _start_errand(kind: Kind) -> Array[Chore]:
	var floors := range(1, 4).filter(func(number: int) -> bool: return FloorPlan.of(SEED, number).errand.count_of(kind) > 0)
	await _start_floor(floors[0], SEED)
	_errand = _descent.errand
	return _errand.chores.filter(func(chore: Chore) -> bool: return chore.job.kind == kind)


## Right where somebody does it, and a moment later.
func _go_to(who: Fighter, chore: Chore) -> void:
	who.put_at(chore.job.stand())
	await _wait(0.1)


## Its place on the box next to the elevator.
func _socket_of(chore: Chore) -> MeshInstance3D:
	return _errand.board._signs[_errand.chores.find(chore)]


## What the top of the screen says about these.
func _line_of(things: String) -> String:
	for line in _descent.what_to_do().split("\n"):
		if line.begins_with(things):
			return line
	return ""


## Everything else on this floor is done already.
func _leave_only(kind: Kind) -> void:
	for chore in _errand.chores:
		if chore.job.kind != kind:
			_errand.turn(chore, State.DONE, null, chore.position)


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


func test_a_fuse_only_beeps_for_those_who_do_not_see_it() -> void:
	var fuse: Fuse = (await _start_errand(Kind.FUSE))[0]
	var way := (_descent.plan.room_at(fuse.position).middle - fuse.position) * Vector3(1.0, 0.0, 1.0)
	_player.put_at(fuse.position + (way.normalized() if way.length() > 0.5 else Vector3.FORWARD) * 2.0)
	await _wait(0.1)
	fuse._beep.stop()
	await _wait(Fuse.BEEPS + 0.1)
	_check(fuse.state == State.WAITS and not fuse._beep.playing, "you have found it")
	_player.put_at(_descent.plan.entry().middle)
	await _wait(Fuse.BEEPS + 0.1)
	_check(fuse._beep.playing, "it calls you when it is out of sight")
	_between(fuse._beep.max_distance, RoomPlan.PITCH, RoomPlan.PITCH * 2.0, "metres until nobody hears it")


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
	_check(fuse.holder == _player, "somebody else can take it by now")
	_errand.let_go(_player)
	friend.put_at(_descent.plan.entry().middle)
	_player.put_at(_descent.plan.entry().middle)
	await _wait(Fuse.LIES)
	await _go_to(friend, fuse)
	_check(fuse.holder == friend, "and so can they once they were somewhere else")
	_game._remove(friend)


func test_two_people_who_fight_next_to_it_do_not_hand_it_back_and_forth() -> void:
	var friends: Array[Fighter] = [_join(1), _join(2)]
	var fuse: Fuse = (await _start_errand(Kind.FUSE))[0]
	var let_go := [0]
	for friend in friends:
		friend.let_go.connect(func() -> void: let_go[0] += 1)
		friend.put_at(fuse.job.stand())
	await _wait(0.1)
	_check(fuse.state == State.HELD, "one of them has it")
	for friend in friends:
		friend.hold_fire()
	await _wait(3.0)
	_check(let_go[0] == 1 and fuse.state == State.WAITS, "it is put down once (%d times)" % let_go[0])
	_check(friends.all(func(friend: Fighter) -> bool: return _descent.errand._fired_at[friend.get_instance_id()] > _descent.errand._clock - 1.0), "and both of them fire")
	for friend in friends:
		friend.hold_fire(false)
		_game._remove(friend)


func test_whoever_stays_with_it_after_a_fight_takes_it_again() -> void:
	var fuse: Fuse = (await _start_errand(Kind.FUSE))[0]
	await _go_to(_player, fuse)
	_errand.let_go(_player)
	await _wait(Fuse.STAYS - 0.2)
	_check(_player.burden == null, "not right away")
	await _wait(0.3)
	_check(fuse.holder == _player, "but nobody has to walk away first")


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
	_check(not _socket_of(chores[0]).visible, "its socket is empty")
	await _go_to(_player, chores[0])
	_player.put_at(Switchboard.STANDS)
	await _wait(0.1)
	_check(chores[0].is_done() and _player.burden == null, "there it goes in by itself")
	_check(_socket_of(chores[0]).visible and not _socket_of(chores[1]).visible, "and everybody sees how many are missing")
	_check(_line_of("Fuses") == "Fuses 1 / %d" % chores.size(), "(%s)" % _descent.what_to_do())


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
	_check(chores[0].is_done() and _line_of("Generators") == "Generators 1 / %d" % chores.size(), "then it runs (%s)" % _descent.what_to_do())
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
	sleeper.position = _descent.plan.some_ground_in(chores[0].job.room)
	await _go_to(_player, chores[0])
	await _wait(3.2)
	_check(noises.size() == 3 and noises[0] == chores[0].job.at, "again and again (%d times)" % noises.size())
	_check(sleeper._wakes_in < INF, "nobody sleeps through that")


# --- Breakers -------------------------------------------------------------


func test_breakers_fall_back_if_nobody_is_fast_enough() -> void:
	var chores := await _start_errand(Kind.BREAKER)
	await _go_to(_player, chores[0])
	_check(chores[0].is_done() and _errand.time_left > Errand.EXTRA, "%.1f s for the others" % _errand.time_left)
	_check(_line_of("Breakers") == "Breakers 1 / %d, %d s" % [chores.size(), ceili(_errand.time_left)], "you see how long (%s)" % _descent.what_to_do())
	_player.put_at(_descent.plan.entry().middle)
	await _wait(_errand.time_left + 0.1)
	_check(_errand.count_done() == 0 and _errand.time_left == 0.0, "then it was for nothing")
	await _go_to(_player, chores[0])
	_check(not chores[0].is_done(), "nobody can move them for a moment")
	await _wait(Errand.RESTS)
	_check(chores[0].is_done(), "but then it goes on")


func test_all_of_them_in_time_hold_for_good() -> void:
	var chores := await _start_errand(Kind.BREAKER)
	_leave_only(Kind.BREAKER)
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
	var said := {Kind.FUSE: "Find %d fuses and bring them here", Kind.GENERATOR: "Find and start %d generators", Kind.BREAKER: "Throw %d breakers in one go"}
	for kind: Kind in said:
		var chores := await _start_errand(kind)
		_check(said[kind] % chores.size() in _descent.orders().split("\n"), _descent.orders())
	await _start_floor(FloorPlan.FLOORS, SEED)
	_check(_descent.orders().count("\n") == 3 and _descent.what_to_do().count("\n") == 2, "one line for each kind, and one about the main switch (%s)" % _descent.orders())
	await _start_floor(FloorPlan.FLOORS + 1)
	_check(_descent.orders() == "Kill the Giant" and _descent.what_to_do() == "The Giant", "at the bottom")


func test_one_cable_shows_the_way_from_the_start_and_the_others_have_to_be_found() -> void:
	await _start_floor(FloorPlan.FLOORS, SEED)
	var errand := _descent.errand
	var from_here := 0
	for i in errand.chores.size():
		if errand._cables[i] == null:
			_check(errand.chores[i] is Fuse or errand.chores[i] is MainSwitch, "only a fuse and the main switch have none")
			continue
		var box := errand._cables[i].get_aabb()
		var starts_here := box.grow(0.2).has_point(Vector3(Switchboard.AT.x, Errand.CABLE_HIGH, Switchboard.AT.z))
		from_here += int(starts_here)
		_check(box.grow(0.2).has_point(Vector3(errand.chores[i].job.at.x, Errand.CABLE_HIGH, errand.chores[i].job.at.z)), "it gets there")
		_check(starts_here == (errand.chores[i].job == _descent.plan.errand.nearest()), "only the closest thing is easy to find")
	_check(from_here == 1, "%d come from the elevator" % from_here)


func test_the_end_of_a_cable_is_as_long_as_it_should_be() -> void:
	var way := PackedVector2Array([Vector2.ZERO, Vector2(10.0, 0.0), Vector2(10.0, 5.0)])
	_check(Errand._end_of(way, 8.0) == PackedVector2Array([Vector2(7.0, 0.0), Vector2(10.0, 0.0), Vector2(10.0, 5.0)]), "from somewhere in between")
	_check(Errand._end_of(way, 4.0) == PackedVector2Array([Vector2(10.0, 1.0), Vector2(10.0, 5.0)]), "around no corner")
	_check(Errand._end_of(way, 40.0) == way, "or all of it if there is no more")


func test_each_thing_brings_the_light_of_some_rooms_back() -> void:
	var chores := await _start_errand(Kind.GENERATOR)
	var lamps := _descent.built.lamps
	var rooms := lamps.keys()
	_check(rooms.all(func(room: RoomPlan) -> bool: return lamps[room].power == (1.0 if room.part == RoomPlan.ALONE else 0.0)), "only a few lamps work")
	var part := _errand.chores.find(chores[0])
	_errand.turn(chores[0], State.DONE, null, chores[0].position)
	await _wait(0.1)
	_check(rooms.all(func(room: RoomPlan) -> bool: return lamps[room].power == 0.0), "for a moment all of them go out")
	await _wait(Descent.DARK)
	_check(rooms.any(func(room: RoomPlan) -> bool: return room.part == part), "some hang on this one")
	_check(rooms.all(func(room: RoomPlan) -> bool: return lamps[room].power == (1.0 if room.part in [part, RoomPlan.ALONE] else 0.0)), "and only those are back")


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
	lair.director.dawdled = Director.DAWDLED - 0.1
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


func test_with_power_the_elevator_goes_on_as_soon_as_all_of_you_are_on_board() -> void:
	await _start_errand(Kind.FUSE)
	_player.put_at(Vector3(0.0, 0.1, 0.0))
	var number := _descent.number
	await _wait(Descent.WAITS + 0.5)
	_check(_descent.number == number and _descent.phase == Phase.HUNT, "not before it has power")
	await _begin_run()
	_check(_descent.phase == Phase.CLEAR, "now it has")
	await _wait(Descent.WAITS + 0.1)
	_check(_descent.number == number + 1, "and nobody has to defend anything")


func test_those_who_come_last_sleep_along_the_way_out() -> void:
	await _start_errand(Kind.FUSE)
	var lair := _descent.lair
	_leave_only_the_switch()
	var before := lair.monsters.keys()
	await _begin_run()
	var last := lair.monsters.keys().filter(func(number: int) -> bool: return number not in before)
	var wanted := range(_descent.plan.monsters.size()).filter(func(i: int) -> bool: return _descent.plan.monsters[i].wave > _descent.plan.errand.jobs.size())
	_check(last == wanted and last.size() >= 2, "%d of them are there now, too" % last.size())
	for number: int in last:
		var one := lair.monsters[number]
		_check(not one.is_awake() and _descent.plan.room_at(one.position) in _descent.plan.escape.route, "it sleeps where you have to go")
	_check(_descent.built.lamps.values().all(func(lamp: DepthLamp) -> bool: return lamp.is_alarm), "and every lamp is red")


func test_in_an_alarm_the_siren_calls_and_everything_turns_red() -> void:
	await _start_errand(Kind.FUSE)
	var murk := _descent.murk
	_player.put_at(_descent.plan.entry().middle)
	await _wait(2.0)
	_check(not _descent.elevator._siren.playing and murk._red < 0.01, "not before")
	_finish_errand()
	await _wait(Elevator.SIREN_TURN * 0.5)
	_check(_descent.elevator._siren.playing, "you hear where to run")
	_check(_descent.built.swell > 0.95, "as loud as it gets")
	_check(murk._red > Murk.REDDENS * 0.9 and murk._air.ambient_light_color.is_equal_approx(Murk.FAINT.lerp(DepthLamp.ALARM, murk._red / Murk.REDDENS)), "and see it")
	await _wait(Elevator.SIREN_TURN * 0.5)
	_check(_descent.built.swell < 0.05, "it swells up and down")
	_player.put_at(Vector3(0.0, 0.1, 0.0))
	await _wait(Descent.WAITS + 0.2)
	_check(not _descent.elevator._siren.playing, "on the way down it is quiet")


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
	for number in range(1, 4):
		await _start_floor(number, SEED)
		_errand = _descent.errand
		# Nothing else may come between two breakers, and the main switch comes last.
		var chores := _errand.chores.duplicate()
		chores.sort_custom(func(a: Chore, b: Chore) -> bool: return a.job.kind < b.job.kind)
		for chore: Chore in chores:
			await _go_to(_player, chore)
			if chore is Fuse:
				_player.put_at(Switchboard.STANDS)
			elif chore is Generator:
				await _wait(Generator.SECONDS)
			elif chore is MainSwitch:
				_check(_descent.what_to_do() == Errand.LAST_ORDER, _descent.what_to_do())
				await _wait(MainSwitch.SECONDS)
			await _wait(0.1)
		_player.put_at(Vector3(0.0, 0.1, 0.0))
		_check(_descent.phase == Phase.CLEAR, "it is done")
		await _wait(Descent.WAITS + 0.3)
		_check(_descent.number == number + 1 and _descent.lair._is_open == false, "and nobody had to die")
