extends "res://tests/descent_case.gd"
## The doors on the floors below: who has to lift them, who does not, and what they hide.

const SEED := 4711

var _door: HeavyDoor
## From the door into one of its rooms.
var _out := Vector3.ZERO


## To a floor on which nobody lives any more, a few metres in front of one of its doors.
func _start_at_a_door(metres := 3.5) -> void:
	await _start_empty(2)
	_door = _descent.built.doorman.doors.filter(_has_space)[0]
	_out = _door.global_basis.z
	_player.put_at(_place(metres))
	_player.yaw = atan2(_out.x, _out.z)
	await _wait(0.05)


func _start_empty(number: int) -> void:
	await _start_floor(number, SEED)
	for one: Monster in _descent.lair.monsters.values():
		_descent.lair.monsters.erase(one.number)
		one.free()
	for door in _descent.built.doorman.doors:
		door._idle = INF
	await _wait(HeavyDoor.FALLS)


## Nothing else is close to it on both sides.
func _has_space(door: HeavyDoor) -> bool:
	var out := door.global_basis.z
	return [-5.0, -4.0, -3.0, -2.0, -1.0, 1.0, 2.0, 3.0, 4.0, 5.0].all(func(metres: float) -> bool:
		return _descent.plan.is_ground(FloorPlan.cell_at(door.position + out * metres)))\
				and not door.rooms.has(_descent.plan.entry())\
				and _descent.built.doorman.doors.all(func(other: HeavyDoor) -> bool: return other == door or _flat(other.position - door.position).length() > 6.0)


## So many metres in front of it, or behind it.
func _place(metres: float) -> Vector3:
	return _flat(_door.position) + _out * metres


func _flat(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.0, at.z)


## On which side of it somebody is, in metres.
func _side(at: Vector3) -> float:
	return (at - _door.position).dot(_out)


func _bring(kind: int, metres: float) -> Monster:
	var one := _descent.lair.bring(900 + kind, kind, _place(metres))
	_descent.lair._is_open = true
	return one


func test_every_narrow_way_between_two_rooms_has_one() -> void:
	for number: int in [1, 3, 5]:
		await _start_empty(number)
		var plan := _descent.plan
		var wanted := 0
		for room in plan.rooms:
			for side: int in room.doors:
				if side < 2 and plan.neighbour(room, side) and room.doors[side].y == RoomPlan.DOOR:
					wanted += 1
		var doors := _descent.built.doorman.doors
		_check(doors.size() == wanted and wanted > plan.rooms.size() * 0.4, "%d doors for %d rooms on floor %d" % [doors.size(), plan.rooms.size(), number])
		_check(doors.all(func(door: HeavyDoor) -> bool: return door.open == 0.0), "all of them are shut")
	await _start_floor(FloorPlan.FLOORS + 1)
	_check(_descent.built.doorman.doors.is_empty(), "there are none at the bottom")


func test_without_power_somebody_has_to_lift_it() -> void:
	await _start_at_a_door()
	_check(_door.open == 0.0 and not _door.has_power, "it is shut")
	_check(not Trace.is_clear(_player, _place(2.0) + Vector3.UP, _place(-2.0) + Vector3.UP), "and hides what is behind it")
	_player.put_at(_place(1.0))
	await _wait(HeavyDoor.LIFTS * 0.5)
	_between(_door.open, 0.35, 0.6, "is how far it is up after half of the time")
	await _wait(HeavyDoor.LIFTS * 0.6)
	_check(_door.open == 1.0, "then it is all the way up (%.2f)" % _door.open)
	_check(Trace.is_clear(_player, _place(2.0) + Vector3.UP, _place(-2.0) + Vector3.UP), "and everybody can see through")


func test_nobody_gets_through_before_it_is_up() -> void:
	await _start_at_a_door(3.0)
	Input.action_press("move_forward")
	await _wait(0.45)
	_check(_side(_player.position) > 0.3, "it is in the way (%.1f m)" % _side(_player.position))
	await _wait(1.2)
	Input.action_release("move_forward")
	_check(_side(_player.position) < -1.0, "but not for long (%.1f m)" % _side(_player.position))


func test_it_falls_shut_when_nobody_is_there_any_more() -> void:
	await _start_at_a_door(1.0)
	await _wait(HeavyDoor.LIFTS + 0.1)
	_player.put_at(_place(4.0))
	await _wait(HeavyDoor.WAITS * 0.8)
	_check(_door.open == 1.0, "for a moment it stays up")
	await _wait(HeavyDoor.WAITS * 0.3 + HeavyDoor.FALLS)
	_check(_door.open == 0.0, "then it falls (%.2f)" % _door.open)


func test_it_falls_on_nobody() -> void:
	var friend := _join()
	await _start_at_a_door(4.0)
	friend.put_at(_place(0.0) + _out * 0.9)
	await _wait(HeavyDoor.LIFTS + 0.1)
	friend.put_at(_place(0.0))
	await _wait(0.1)
	_kill(friend)
	await _wait(HeavyDoor.WAITS + HeavyDoor.FALLS + 0.3)
	_check(_door.open == 1.0, "not even on somebody who lies there")
	_game._remove(friend)


func test_two_people_lift_it_faster() -> void:
	var friend := _join()
	await _start_at_a_door(1.0)
	var began := _door.open
	await _wait(0.3)
	var alone := _door.open - began
	friend.put_at(_place(-1.2))
	began = _door.open
	await _wait(0.3)
	_near((_door.open - began) / alone, 1.0 + HeavyDoor.MORE_HANDS, 0.12, "times as fast with a friend on the other side")
	_game._remove(friend)


func _give_power() -> void:
	for i in _descent.errand.chores.size():
		if _door.rooms.any(func(room: RoomPlan) -> bool: return room.part == i):
			_descent.errand.turn(_descent.errand.chores[i], Chore.State.DONE, null, _descent.errand.chores[i].position)
	await _wait(0.1)
	_check(_door.has_power, "it has power now")


func test_with_power_it_opens_before_you_are_there() -> void:
	await _start_at_a_door(6.0)
	await _give_power()
	Input.action_press("move_forward")
	await _wait_for(func() -> bool: return _side(_player.position) < 1.5, 2.0)
	_check(_door.open == 1.0, "it is open by the time you get there (%.2f)" % _door.open)
	await _wait(0.5)
	Input.action_release("move_forward")
	_check(_side(_player.position) < -1.0, "and you do not have to slow down (%.1f m)" % _side(_player.position))


func test_with_power_it_only_opens_for_those_who_come() -> void:
	await _start_at_a_door(6.0)
	await _give_power()
	_player.put_at(_place(3.4))
	await _wait(0.5)
	_check(_door.open == 0.0, "not while you only stand around")
	_player.yaw += PI
	Input.action_press("move_forward")
	await _wait(0.12)
	Input.action_release("move_forward")
	_check(_door.open == 0.0, "and not when you go away from it")


# --- What can be heard of them --------------------------------------------


func _sounds(before: Array[Node]) -> Dictionary:
	var heard := {}
	for file: String in ["door_lifts.wav", "door_drops.wav", "door_slides.wav"]:
		heard[file] = _sounds_in(_descent.built, file, before)
	return heard


func _all_sounds() -> Array[Node]:
	return _descent.built.find_children("*", "AudioStreamPlayer3D", true, false)


func test_a_door_that_you_only_touch_makes_no_sound() -> void:
	await _start_at_a_door()
	var before := _all_sounds()
	_player.put_at(_place(1.5))
	await _wait(HeavyDoor.LIFTS * HeavyDoor.CREAKS * 0.7)
	_player.put_at(_place(4.0))
	await _wait(HeavyDoor.WAITS + 0.3)
	_check(_door.open == 0.0 and _sounds(before).values().max() == 0, "nobody hears that you came past (%s)" % _sounds(before))
	_player.put_at(_place(1.0))
	await _wait(HeavyDoor.LIFTS + 0.1)
	_check(_sounds(before)["door_lifts.wav"] == 1, "but they do hear you lift it")
	_player.put_at(_place(4.0))
	await _wait(HeavyDoor.WAITS + HeavyDoor.FALLS + 0.1)
	_check(_sounds(before)["door_drops.wav"] == 1, "and how it falls shut")


func test_with_power_it_shuts_without_a_sound() -> void:
	await _start_at_a_door(1.0)
	await _give_power()
	await _wait(HeavyDoor.SLIDES + 0.1)
	_check(_door.open == 1.0, "it is open")
	var before := _all_sounds()
	_player.put_at(_place(5.5))
	await _wait(HeavyDoor.WAITS + HeavyDoor.FALLS + 0.2)
	_check(_door.open == 0.0 and _sounds(before).values().max() == 0, "and shut again (%s)" % _sounds(before))


func test_nobody_hears_the_doors_at_the_other_end_of_the_floor() -> void:
	await _start_at_a_door()
	var before := _all_sounds()
	_player.put_at(_place(1.0))
	await _wait(HeavyDoor.LIFTS + 0.1)
	for sound: AudioStreamPlayer3D in _all_sounds():
		if sound not in before:
			_between(sound.max_distance, RoomPlan.PITCH, RoomPlan.PITCH * 2.0, "metres until nobody hears it")


func test_in_an_alarm_all_of_them_are_open() -> void:
	await _start_at_a_door()
	_finish_errand()
	await _wait(HeavyDoor.SLIDES + 0.2)
	_check(_descent.built.doorman.doors.all(func(door: HeavyDoor) -> bool: return door.open == 1.0), "nothing is in your way")
	await _wait(HeavyDoor.WAITS + 1.0)
	_check(_door.open == 1.0, "and it stays like that")


func test_whatever_comes_after_you_has_to_lift_it_too() -> void:
	await _start_at_a_door(4.0)
	var crawler := _bring(MonsterKind.CRAWLER, -4.0)
	crawler.notice(_player, 10.0)
	crawler.wake()
	await _wait_for(func() -> bool: return _door.open > 0.0, 2.0)
	_check(_door.open > 0.0, "it comes to the door")
	var began := _door.open
	await _wait(HeavyDoor.LIFTS * 0.4)
	_check(_side(crawler.position) < -0.4 and _door.open > began, "and has to wait there (%.1f m)" % _side(crawler.position))
	await _wait_for(func() -> bool: return _side(crawler.position) > 0.5 or crawler.down, 2.0)
	_check(_side(crawler.position) > 0.5, "until it is open")


func test_whoever_sleeps_next_to_it_does_not_open_it() -> void:
	await _start_at_a_door(5.5)
	var crawler := _bring(MonsterKind.CRAWLER, -1.2)
	await _wait(0.5)
	_check(_door.open == 0.0 and not crawler.is_awake(), "it stays shut")
	_player.put_at(_place(1.5))
	await _wait(0.12)
	_check(not crawler.is_awake() and crawler._wakes_in == INF, "and nobody sees you through it")
	await _wait(HeavyDoor.LIFTS)
	_check(crawler.is_awake(), "but then somebody does")


func test_a_brute_runs_right_through() -> void:
	await _start_at_a_door(5.5)
	var brute := _bring(MonsterKind.BRUTE, -4.5)
	brute.yaw = atan2(-_out.x, -_out.z)
	brute.turn_to(Monster.State.ATTACK)
	await _wait_for(func() -> bool: return _side(brute.position) > 1.0, 1.0)
	_check(_side(brute.position) > 1.0 and _door.open == 1.0, "and the door is open (%.1f m)" % _side(brute.position))
