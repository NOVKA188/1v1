extends "res://tests/descent_case.gd"
## What looks at whoever comes into some rooms, out of a hole, from behind a lid and down from the sky,
## and the one room on each floor that can be heard from afar.

const LUCKS := 6


## The first room of that kind, in the first game that has one on that floor, with somebody in it who
## has nothing to be afraid of. Hush does not get in the way of the test.
func _go_into(title: String, number: int) -> RoomPlan:
	for seed_number in range(1, 40):
		for room in FloorPlan.of(seed_number, number).rooms:
			if room.purpose and room.purpose.title == title:
				await _start_floor(number, seed_number)
				_descent.hush.set_physics_process(false)
				var same: RoomPlan = _descent.plan.rooms.filter(func(one: RoomPlan) -> bool: return one.middle == room.middle)[0]
				_watcher(same).who = _player
				return same
	_check(false, "there is a %s on floor %d" % [title, number])
	return null


func _watcher(room: RoomPlan) -> Watcher:
	return _descent.built.watchers[room]


## From there, with that place in the middle of their view.
func _look_from(at: Vector3, goal: Vector3) -> void:
	_player.put_at(at)
	var way: Vector3 = goal - _player.eyes()
	_player.yaw = atan2(-way.x, -way.z)
	_player.pitch = atan2(way.y, Vector2(way.x, way.z).length())


func test_whatever_looks_in_there_has_a_place_for_it() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var theme := DepthTheme.of(number)
		_check(theme.purposes.filter(func(purpose: Purpose) -> bool: return purpose.voice != null).size() == 1, "one room on floor %d can be heard" % number)
		for purpose in theme.purposes:
			_check((purpose.voice != null) == purpose.tells, "and it is the one that tells")
			for luck in LUCKS if purpose.watcher else 0:
				var furnisher := Furnisher.new(theme, luck).with_looks(Vector3.ZERO, 0)
				var openings := purpose.put_together(furnisher).map(func(thing: Thing) -> int: return thing.openings.size())
				_check(furnisher.holes.size() + openings.reduce(func(all: int, more: int) -> int: return all + more, 0) == 1, "one way in for it in %s" % purpose.title)


# --- Out of a hole --------------------------------------------------------


func _look_into_hole(title := "Kneeling", number := 5) -> HoleEye:
	var room := await _go_into(title, number)
	var hole := room.holes[0]
	var eye: HoleEye = _watcher(room)
	_look_from(Vector3(room.middle.x, 0.0, hole.end.y + 0.7), Vector3(room.middle.x, -1.7, room.middle.z))
	return eye


func test_an_eye_opens_for_whoever_looks_into_a_hole() -> void:
	for place: Array in [["Disposal", 2], ["Pool", 3], ["Basin", 3], ["Kneeling", 5]]:
		var eye := await _look_into_hole(place[0], place[1])
		_check(eye.open == 0.0, "it is shut in %s" % place[0])
		await _wait(HoleEye.AFTER + HoleEye.OPENS_IN + 0.3)
		_check(eye.open == 1.0 and eye._sheet.visible and eye._light.visible, "and open a moment later")
		_near(eye._sheet.material_override.get_shader_parameter(&"open"), GreatEye.OPENS[place[1] - 1], 0.01, "as far as anywhere on floor %d" % place[1])
		_check(_player.health == _player.most_health(), "it only looks")


func test_it_looks_at_them() -> void:
	var eye := await _look_into_hole()
	await _wait(3.0)
	_near(eye._up.angle_to(Vector2.UP), 0.0, 0.05, "its upper lid is on the other side")
	_check(eye.looks.y < -0.6 and absf(eye.looks.x) < 0.1, "it looks to their side (%s)" % eye.looks)


func test_it_is_shut_again_as_soon_as_they_look_away() -> void:
	var eye := await _look_into_hole()
	await _wait(HoleEye.AFTER + HoleEye.OPENS_IN + 0.2)
	_player.yaw += PI
	_player.pitch = 0.0
	await _wait(HoleEye.SHUTS_IN + 0.1)
	_check(eye.open == 0.0, "there is not even time to look twice")
	_player.yaw += PI
	_player.pitch = -0.8
	await _wait(HoleEye.GLIMMERS_IN + 0.1)
	_check(eye.open == 0.0 and not eye._sheet.visible and not eye._light.visible, "and for a while nothing is down there")


func test_it_does_not_stay_forever() -> void:
	var eye := await _look_into_hole()
	await _wait(HoleEye.AFTER + HoleEye.STAYS.y + HoleEye.SHUTS_IN + 0.2)
	_check(eye.open == 0.0, "it is gone")


func test_whoever_only_walks_by_sees_no_more_than_a_glimmer() -> void:
	var eye := await _look_into_hole()
	_player.pitch = 0.6
	await _wait(2.0)
	_check(eye.open == 0.0, "they look somewhere else")
	_check(eye._light.visible and eye._light.light_energy <= HoleEye.GLIMMERS, "but there is something down there (%.2f)" % eye._light.light_energy)
	_check(eye._sheet.visible and eye._sheet.material_override.get_shader_parameter(&"open") == 0.0, "and it is as thin as a line")


# --- Behind a lid ---------------------------------------------------------


func _turn_to_lid(does: bool) -> LidEye:
	var room := await _go_into("Lid", 5)
	var lid: LidEye = _watcher(room)
	var into := lid.basis.z
	_look_from(room.middle + into * 3.0, room.middle + into * (-6.0 if does else 9.0) + Vector3.UP * 1.6)
	return lid


func test_the_lid_is_shut_whenever_somebody_looks() -> void:
	var lid := await _turn_to_lid(true)
	await _wait(LidEye.AFTER + LidEye.OPENS_IN)
	_check(lid.open == 0.0 and not lid._light.visible, "all they see is a wall")
	_player.yaw += PI
	await _wait(LidEye.AFTER + LidEye.OPENS_IN + 0.2)
	_check(lid.open == 1.0 and lid._light.visible, "it opens behind their back")
	_check(lid._shine == null or lid._shine.visible, "and its light falls on the wall in front of them")
	_player.yaw += PI
	await _wait(LidEye.SHUTS_IN + 0.05)
	_check(lid.open == 0.0 and not lid._light.visible, "and is shut before they have turned around")


func test_the_light_of_the_lid_falls_on_the_wall_across_from_it() -> void:
	var lid := await _turn_to_lid(false)
	if lid._shine:
		var at := lid._shine.global_position
		_near((at - lid.global_position).dot(lid.global_basis.z), RoomPlan.INSIDE, 0.1, "right in front of that wall")
		_check(at.y - LidEye.ON_WALL.y * 0.5 > RoomPlan.DOOR_HEIGHT and at.y + LidEye.ON_WALL.y * 0.5 < 6.4, "above all doors and below the ceiling")


# --- Down from the sky ----------------------------------------------------


func test_the_sky_blinks_for_whoever_looks_up() -> void:
	var room := await _go_into("Night", 5)
	var sky: SkyLids = _watcher(room)
	_look_from(room.middle + Vector3(2.0, 0.0, 3.0), room.middle + Vector3(1.0, 9.0, 2.0))
	var most := 0.0
	var spent := 0.0
	while spent < SkyLids.SOON + 0.3:
		await _wait(0.05)
		spent += 0.05
		most = maxf(most, sky.shut)
	_check(most == 1.0, "all of it is shut for a moment")
	await _wait(SkyLids.OPENS_IN + 0.3)
	_check(sky.shut == 0.0 and not sky._lids[0].visible, "and then it is open again")


func test_the_lids_of_the_sky_meet_in_the_middle_and_stay_in_the_room() -> void:
	var room := await _go_into("Night", 5)
	var sky: SkyLids = _watcher(room)
	for share: float in [0.3, 1.0]:
		sky.set_process(false)
		sky._wait = -SkyLids.SHUTS_IN * share
		sky._process(0.0)
		for i in 2:
			var half := RoomPlan.INSIDE * 0.25 * sky._lids[i].scale.z
			_near(absf(sky._lids[i].position.z) + half, RoomPlan.INSIDE * 0.5, 0.01, "it begins at the wall")
			_near(absf(sky._lids[i].position.z) - half, RoomPlan.INSIDE * 0.5 * (1.0 - share), 0.01, "and goes on to there")


# --- What that does -------------------------------------------------------


func test_everything_else_goes_dark_and_silent() -> void:
	var eye := await _look_into_hole("Disposal", 2)
	var room := _descent.plan.room_at(_player.position)
	_finish_errand()
	_descent.phase = Phase.HUNT
	_descent.errand.set_physics_process(false)
	await _wait(HoleEye.AFTER + HoleEye.OPENS_IN + 0.3)
	_near(_descent.built.presence(), 1.0, 0.01, "all of it is there")
	_check(not _descent.built.lamps.has(room) or _descent.built.lamps[room].power == 0.0, "the lamp of that room is out")
	var torch: Torch = _descent._torches[_player.get_instance_id()]
	_near(torch.spared, 1.0 - Descent.LOOKED_AT, 0.01, "their own light is weak")
	_near(_descent.hush._air_left(), 0.0, 0.01, "and there is nothing to hear")
	eye.who = null
	await _wait(HoleEye.SHUTS_IN + 0.1)
	_near(torch.spared, 1.0, 0.01, "until it is shut")


func test_nothing_looks_while_something_else_happens() -> void:
	var eye := await _look_into_hole()
	_descent.hush.set_physics_process(true)
	_descent.lair.time = 5.0
	await _physics_ticks(3)
	_check(eye.who == _player, "there is time for it")
	var one: Monster = _descent.lair.monsters.values()[0]
	one.position = _player.position + Vector3(0.0, 0.0, 4.0)
	one.state = Monster.State.HUNT
	_descent.hush._let_it_look(true)
	_check(eye.who == null, "but not while somebody hunts them")
	one.state = Monster.State.SEARCH
	one.position = _player.position + Vector3(0.0, 0.0, Hush.ALONE + 1.0)
	_descent.hush._let_it_look(true)
	_check(eye.who == _player, "whoever only walks around further away does not matter")
	one.position = _descent.plan.entry().middle
	_descent.hush._let_it_look(false)
	_check(eye.who == null, "and not in an alarm")
	_player.put_at(_descent.plan.entry().middle)
	_descent.hush._let_it_look(true)
	_check(eye.who == null, "or from another room")


func test_a_room_that_falls_takes_it_along() -> void:
	var eye := await _look_into_hole()
	var room := _descent.plan.room_at(_player.position)
	_descent.built.cut_loose(room)
	await _physics_ticks(2)
	_check(not is_instance_valid(eye) and not _descent.built.watchers.has(room), "nobody looks out of what is not there")
	_check(_descent.built.presence() == 0.0, "so it is as bright and as loud as before")


# --- From afar ------------------------------------------------------------


## Somebody is that far away from the one room that can be heard.
func _listen_from(metres: float, number := 3) -> Murmur:
	await _start_floor(number, 4)
	_descent.hush.set_physics_process(false)
	var room: RoomPlan = _descent.plan.rooms.filter(func(one: RoomPlan) -> bool: return one.purpose != null and one.purpose.voice != null)[0]
	_player.position = room.middle + Vector3(metres, 0.0, 0.0)
	var murmur := Murmur.new()
	stage.add_child(murmur)
	murmur.step(_player, _descent.lair, _descent.built, 0.01)
	murmur._wait = 0.0
	return murmur


func _go_on(murmur: Murmur, seconds: float) -> void:
	for i in roundi(seconds / 0.05):
		murmur.step(_player, _descent.lair, _descent.built, 0.05)


func test_a_room_can_be_heard_until_somebody_comes_close() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var murmur := await _listen_from(16.0, number)
		_go_on(murmur, 0.2)
		_check(murmur.room != null and murmur._voice.playing and murmur._voice.stream == murmur.room.purpose.voice, "somebody is there on floor %d" % number)
		_go_on(murmur, Murmur.FADES)
		_near(murmur.share, 1.0, 0.01, "all of them")
		_player.position = murmur.room.middle + Vector3(Murmur.STOPS - 0.5, 0.0, 0.0)
		_go_on(murmur, Murmur.AT_ONCE + 0.1)
		_check(murmur.room == null and not murmur._voice.playing, "and now nobody is")
		_go_on(murmur, Murmur.RESTS.x - 1.0)
		_check(murmur.room == null, "for a while")
		murmur.queue_free()


func test_nobody_hears_it_too_far_away_or_while_somebody_hunts_them() -> void:
	var murmur := await _listen_from(Murmur.HEARD + 2.0)
	_go_on(murmur, 0.5)
	_check(murmur.room == null, "that is too far")
	_player.position.x -= 14.0
	var one: Monster = _descent.lair.monsters.values()[0]
	one.position = _player.position + Vector3(0.0, 0.0, 5.0)
	one.state = Monster.State.HUNT
	_go_on(murmur, 0.5)
	_check(murmur.room == null, "nobody has time for that")


func test_nobody_is_heard_on_a_floor_that_is_empty() -> void:
	var murmur := _descent.hush.murmur
	await _listen_from(16.0)
	_descent.lair.time = 5.0
	_descent.hush._listen(0.01)
	murmur._wait = 0.0
	_descent.hush._listen(0.01)
	_check(murmur._voice.playing, "somebody is there")
	for number in _descent.plan.monsters.size():
		_descent.lair.gone[number] = true
	_check(_descent.lair.left() == 0, "nobody is left")
	_descent.hush._listen(0.01)
	_check(not murmur._voice.playing, "and there is only the air")


func test_it_ends_by_itself() -> void:
	var murmur := await _listen_from(16.0)
	_go_on(murmur, Murmur.LASTS.y + Murmur.FADES + 0.5)
	_check(murmur.room == null, "after a while")
