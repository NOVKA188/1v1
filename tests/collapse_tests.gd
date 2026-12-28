extends "res://tests/descent_case.gd"
## The way back from a floor below: the main switch, the floor that falls away behind you, and what
## shows you where to go.

const SEED := 4711
## Whoever runs into something now and then and looks around gets this far per second, in metres.
const JOGS := 6.3

var _collapse: Collapse
var _route: Array[RoomPlan] = []


## To a floor on which everything but the main switch is done.
func _start_at_the_switch(number := 1) -> MainSwitch:
	await _start_floor(number, SEED)
	_leave_only_the_switch()
	await _physics_ticks(2)
	return _descent.errand.main_switch()


## To the beginning of a run, with you at that place of the way out.
func _start_run(number := 1, place := 5) -> void:
	await _start_floor(number, SEED)
	_collapse = _descent.collapse
	_route = _descent.plan.escape.route
	_stand_at(_player, place)
	await _begin_run()


func _stand_at(who: Variant, place: int) -> void:
	var ground := _descent.plan.ground_of(_descent.plan.escape.route[place])
	who.put_at(_descent.plan.place_of(ground[ground.size() / 2]) + Vector3.UP * 0.05)


# --- The main switch ------------------------------------------------------


func test_the_main_switch_comes_last() -> void:
	await _start_floor(1, SEED)
	var lever := _descent.errand.main_switch()
	_player.put_at(lever.job.stand())
	await _wait(0.5)
	_check(lever.progress == 0.0 and not lever._ring.visible and not _descent.is_down_to_switch(), "it does not move while there is something else to do")
	lever = await _start_at_the_switch()
	_check(_descent.is_down_to_switch() and _descent.what_to_do() == Errand.LAST_ORDER, _descent.what_to_do())
	_player.put_at(lever.job.stand())
	await _wait(0.2)
	_check(lever._ring.visible and lever.progress > 0.0 and lever._moves.playing, "now it does")
	await _wait(MainSwitch.SECONDS - 0.4)
	_check(not lever.is_done(), "but it is heavy (%.2f)" % lever.progress)
	await _wait(0.3)
	_check(lever.is_done() and _descent.is_run(), "and then you have to run")
	await _wait(0.1)
	_check(not lever._ring.visible and not lever._moves.playing, "there is nothing left to do with it")


func test_all_of_you_together_throw_it_faster() -> void:
	var friend := _join()
	var lever := await _start_at_the_switch()
	_player.put_at(lever.job.stand())
	friend.put_at(_descent.plan.entry().middle)
	await _wait(1.0)
	var alone := lever.progress
	friend.put_at(lever.job.stand() + Vector3(0.0, 0.0, 0.9))
	await _wait(1.0)
	_near((lever.progress - alone) / alone, 2.0, 0.15, "times as fast with both of you")
	for who: Variant in [_player, friend]:
		who.put_at(_descent.plan.entry().middle)
	var before := lever.progress
	await _wait(1.0)
	_check(lever.progress < before, "and without anybody it goes back")
	_game._remove(friend)


# --- The floor that falls -------------------------------------------------


func test_one_room_after_the_other_falls_beginning_at_the_switch() -> void:
	await _start_run()
	_check(_collapse.length() == _route.size() and _collapse.cracked == 0, "%d rooms are there" % _collapse.length())
	var hangs := _descent.plan.escape.rooms_at(0)
	await _wait_for(func() -> bool: return _collapse.cracked == 1, 5.0)
	_check(not _descent.plan.is_gone(_route[0]), "first it cracks")
	_check(hangs.all(func(room: RoomPlan) -> bool: return not _descent.built.lamps.has(room) or _descent.built.lamps[room].is_broken), "and its light goes out")
	await _wait_for(func() -> bool: return _collapse.fallen == 1, 3.0)
	_check(hangs.all(_descent.plan.is_gone), "then it falls, with all %d that hang on it" % hangs.size())
	_check(not _descent.plan.is_gone(_route[1]), "but not yet the next one")
	_player.put_at(Vector3(0.0, 0.1, 0.0))
	await _wait_for(func() -> bool: return _descent.number == 2, 2.0)
	_check(_descent.number == 2 and _collapse.fallen < _collapse.length(), "nobody waits for the rest")


## Whatever is forgotten there would hang in the air.
func test_nothing_of_a_room_stays_behind() -> void:
	for number: int in [1, 3, 5]:
		await _start_run(number, 9)
		var before := _pieces_in(_route.slice(0, 2))
		await _wait_for(func() -> bool: return _collapse.fallen >= 2, 8.0)
		# Whoever sleeps there only falls if they are let.
		_descent.lair.open()
		await _wait(Collapse.OUT_OF_SIGHT + 0.1)
		var left := _pieces_in(_route.slice(0, 2))
		_check(before.size() > 10 and left.is_empty(), "%d of %d pieces on floor %d: %s" % [left.size(), before.size(), number, ", ".join(left.slice(0, 5))])


## The names of everything that you see there.
func _pieces_in(rooms: Array[RoomPlan]) -> PackedStringArray:
	var found := PackedStringArray()
	for thing: VisualInstance3D in _descent.built.find_children("*", "VisualInstance3D", true, false):
		var middle := thing.global_transform * thing.get_aabb().get_center()
		var is_ours := thing is WayOut or thing is GreatEye or thing is ReflectionProbe
		if thing.is_visible_in_tree() and not is_ours and middle.y > -Collapse.DEEP and _descent.plan.room_at(middle) in rooms:
			found.append("%s of %s at %v" % [thing.get_class(), thing.get_parent().get_script().get_global_name() if thing.get_parent().get_script() else thing.get_parent().name, middle])
	return found


func test_it_comes_quicker_the_further_ahead_you_are() -> void:
	for gap: float in [-12.0, -5.0, 0.0, 4.0, 10.0, 30.0]:
		_check(Collapse.pace_behind(gap + 4.0) > Collapse.pace_behind(gap), "%.1f m/s at %.0f m" % [Collapse.pace_behind(gap), gap])
	_check(Collapse.pace_behind(-50.0) == Collapse.PACES[0].y and Collapse.pace_behind(500.0) == Collapse.PACES[-1].y, "but there is an end to it")


func test_it_does_not_go_on_while_nobody_can_stand() -> void:
	await _start_run()
	for i in 1200:
		_collapse.step([] as Array[Fighter], TICK)
	_check(_collapse.cracked == 0, "ten seconds later")


## Along the way out to the elevator at that pace, and with a break in one of its rooms. Returns
## whether they got there, and metres to the rift at the most, once it was there.
func _jog(pace: float, waits_at := -1, waits := 0.0) -> Array:
	var plan := _descent.plan
	var at := plan.errand.main_switch().stand()
	var furthest := 0.0
	for corner in _collapse.way_out.doors_from(at):
		for point in _descent.ways.between(at, corner, false):
			var goal := Vector3(point.x, 0.0, point.y)
			while at.distance_to(goal) > 0.01:
				at = at.move_toward(goal, pace * TICK)
				_player.position = at
				var stays := waits if waits_at >= 0 and plan.room_near(at) == _route[waits_at] else 0.0
				for i in maxi(roundi(stays / TICK), 1):
					_collapse.step([_player] as Array[Fighter], TICK)
				if stays:
					waits_at = -1
				if plan.is_gone(plan.room_near(at)):
					return [false, furthest]
				if _collapse.fallen > 2:
					furthest = maxf(furthest, _collapse._rift - _collapse.way_out.metres_from(at))
		at = Vector3(corner.x, 0.0, corner.z)
	return [true, furthest]


func test_whoever_keeps_running_gets_there() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		await _start_run(number)
		_collapse.set_physics_process(false)
		_collapse.hurries = Collapse.HURRIES[MatchRules.Opponent.EXTRA_HARD]
		var run := _jog(JOGS)
		_check(run[0], "on floor %d" % number)
		_check(run[1] < Murk.HIDES, "with the rift right behind them, %.1f m at the most" % run[1])


func test_whoever_stops_for_long_does_not() -> void:
	await _start_run(2)
	_collapse.set_physics_process(false)
	_check(not _jog(JOGS, 6, 8.0)[0], "nobody can stay anywhere")


func test_whoever_falls_lies_in_the_next_room_that_is_left() -> void:
	await _start_run(1, 0)
	await _wait_for(func() -> bool: return _player.down, 8.0)
	_check(_player.down and _collapse.fallen >= 1, "there is no ground any more")
	await _wait(0.1)
	var cracked := _collapse.cracked
	var place: Vector3 = _descent.rescue.place_of(_player)
	_check(_descent.plan.room_at(place) == _route[cracked] and _descent.plan.is_ground(FloorPlan.cell_at(place)), "at %v" % place)
	await _wait_for(func() -> bool: return not _player.down, Rescue.ALONE + 0.5)
	_check(not _player.down and _collapse.cracked == cracked, "nothing goes on until you are up again")
	_check(_player.position.distance_to(place) < 1.0, "right there")


func test_a_friend_who_is_down_does_not_fall_with_the_room() -> void:
	var friend := _join()
	await _start_run(1, 4)
	_stand_at(friend, 0)
	await _wait(0.1)
	_kill(friend)
	await _wait_for(func() -> bool: return _collapse.cracked == 1, 5.0)
	await _wait(0.1)
	_check(_descent.plan.room_at(_descent.rescue.place_of(friend)) == _route[1], "you find them in the next one")
	_game._remove(friend)


func test_the_map_forgets_what_is_not_there_any_more() -> void:
	await _start_run(1, 0)
	await _wait(0.1)
	_check(_descent.seen.has(_route[0]), "you have been there")
	_stand_at(_player, 5)
	await _wait_for(func() -> bool: return _collapse.fallen == 1, 6.0)
	await _wait(0.1)
	_check(not _descent.seen.has(_route[0]) and _descent.seen.has(_route[5]), "but it is gone")


# --- Doors ----------------------------------------------------------------


func test_doors_on_the_way_out_open_and_all_shorter_ways_jam() -> void:
	await _start_run(2, 9)
	await _wait(HeavyDoor.SLIDES + 0.3)
	var escape := _descent.plan.escape
	var doors := _descent.built.doorman.doors
	var jammed := doors.filter(func(door: HeavyDoor) -> bool: return door.is_jammed)
	_check(jammed.size() > 0 and jammed.size() < doors.size(), "%d of %d doors jam" % [jammed.size(), doors.size()])
	for door in doors:
		_check(door.is_jammed == escape.jams(door.rooms[0], door.rooms[1]) and door.open == (0.0 if door.is_jammed else 1.0), "this one is %s" % ("shut" if door.is_jammed else "open"))
	await _wait(HeavyDoor.WAITS + 0.5)
	_check(_descent.built.doorman.doors.all(func(door: HeavyDoor) -> bool: return door.is_jammed or door.open == 1.0), "and it stays like that")
	var door: HeavyDoor = jammed.filter(func(one: HeavyDoor) -> bool: return one.rooms.all(func(room: RoomPlan) -> bool: return escape.place_of(room) > 6))[0]
	_player.put_at(Vector3(door.position.x, 0.05, door.position.z) + door.global_basis.z * 1.0)
	await _wait(HeavyDoor.LIFTS + 0.2)
	_check(door.open == 0.0, "nobody gets that one open")
	_check(_descent.ways.between(door.position + door.global_basis.z, door.position - door.global_basis.z, false).size() > 2, "and nobody thinks that they could")


# --- What shows the way ---------------------------------------------------


func test_arrows_lead_from_every_room_to_the_elevator() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		await _start_floor(number, SEED)
		var way_out := _descent.collapse.way_out
		_check(not way_out.visible, "nobody sees them before")
		var plan := _descent.plan
		for room in plan.rooms:
			var doors := way_out.doors_from(room.middle)
			_check(doors[0] == way_out.next_from(room.middle) and doors[-1].is_equal_approx(plan.entry().door_at(RoomPlan.BACK)), "the last door is that of the elevator")
			if room != plan.entry():
				var next := plan.neighbour(room, plan.escape.exit_of(room))
				_check(way_out.metres_from(next.middle) < way_out.metres_from(room.middle) + RoomPlan.INSIDE, "it gets closer")
		var gap := way_out.metres_from(plan.room_of_switch().middle)
		_check(gap > plan.escape.route.size() * 8.0, "%.0f m on floor %d" % [gap, number])
	await _begin_run()
	_check(_descent.collapse.way_out.visible, "but now everybody does")


# --- What is below --------------------------------------------------------


func test_something_looks_up_once_there_is_no_floor() -> void:
	await _start_run(4, 9)
	var eye := _collapse.eye
	_check(eye != null and eye.place.y < -GreatEye.DEEP, "it is far down")
	await _wait_for(func() -> bool: return _collapse.fallen >= 3, 12.0)
	_check(eye.goal.distance_to(Vector3(_route[2].middle.x, -GreatEye.DEEP, _route[2].middle.z)) < 1.0, "and follows the hole")
	var camera: Camera3D = _player.own_camera()
	await _wait(0.1)
	_near(eye.global_position.distance_to(camera.global_position), GreatEye.DRAWN_AT, 0.5, "metres away, so that no fog hides it")


func test_it_opens_further_on_each_floor() -> void:
	for number in range(2, FloorPlan.FLOORS + 1):
		_check(GreatEye.OPENS[number - 1] > GreatEye.OPENS[number - 2], "on floor %d" % number)


func test_everything_falls_behind_the_elevator_and_it_looks_in() -> void:
	await _start_run(5, 9)
	_player.put_at(Vector3(0.0, 0.1, 0.0))
	await _wait_for(func() -> bool: return _descent.number == 6, 3.0)
	_check(_collapse.fallen < _collapse.length(), "a lot of it is still there")
	_check(_collapse.eye.goal == GreatEye.LOOKS_IN, "but somebody comes up")
	await _wait(Collapse.TOGETHER + 0.1)
	_check(is_instance_valid(_collapse) and not _descent.elevator.is_covered(), "nothing hides that")
	if is_instance_valid(_collapse):
		_check(_collapse.fallen == _collapse.length(), "you see all of it fall")
		await _wait_for(func() -> bool: return not is_instance_valid(_collapse), 4.0)
	_check(not is_instance_valid(_collapse), "then the next floor is there")
