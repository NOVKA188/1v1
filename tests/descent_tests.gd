extends "res://tests/descent_case.gd"
## A run on the floors below: the elevator, what there is to find, and how somebody gets up again.


# --- The elevator ---------------------------------------------------------


func test_the_elevator_takes_you_to_the_first_floor() -> void:
	_game.restart()
	_check(_descent.phase == Phase.RIDE and _descent.number == 1, "it is on its way")
	_check(Elevator.holds(_player.position), "with you in it")
	_check(_game.others().is_empty(), "and nobody else is there to fight")
	await _wait(1.0)
	_check(_descent.elevator.gate_open == 0.0, "its gate is shut")
	await _arrive()
	await _wait(Elevator.GATE_TIME + 0.1)
	_check(_descent.elevator.gate_open == 1.0, "then it opens")
	_check(_descent.built.is_finished() and _descent.built.plan.number == 1, "and the floor is there")
	_check(Trace.is_clear(_player, _player.eyes(), _descent.plan.entry().middle + Vector3.UP), "you can see into the first room")


func test_nobody_sees_one_floor_go_and_the_next_one_come() -> void:
	await _start_floor(1)
	var before := _descent.built
	_descent.go_down_to(2, 1)
	while is_instance_valid(before) and not before.is_queued_for_deletion():
		_check(_descent.built == before, "the old floor stays for now")
		await _physics_ticks(1)
	_check(_descent.elevator.is_covered(), "it goes when nobody can see it")
	await _arrive()
	_check(_descent.built.plan.number == 2 and _descent.number == 2, "and the next one is there")


func test_even_the_biggest_floor_is_there_in_time() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var plan := FloorPlan.of(4711, number, Seat.MOST, Lair.CROWD[Lair.Opponent.EXTRA_HARD])
		var parts := plan.rooms.size() + plan.area.size.y + 1 + plan.errand.jobs.size() + plan.monsters.size()
		var ride := Descent.FIRST_RIDE if number == 1 else Descent.RIDE
		var covered := (Elevator.COVERED.y - Elevator.COVERED.x) * ride * Engine.physics_ticks_per_second
		_check(parts * Descent.BUILDS <= covered, "floor %d takes %d of %d ticks" % [number, parts * Descent.BUILDS, covered])


## Otherwise the picture would stop for a moment whenever something new comes out of the fog.
func test_the_graphics_card_gets_to_see_the_whole_floor_on_the_way() -> void:
	for number: int in [1, FloorPlan.FLOORS, FloorPlan.FLOORS + 1]:
		await _start_floor(number)
		var cameras := _descent.built.find_children("*", "Camera3D", true, false)
		_check(cameras.size() == 1, "floor %d: one look from above" % number)
		var camera: Camera3D = cameras.front()
		_check(camera.get_viewport() != _player.get_viewport(), "in a picture that nobody sees")
		_check(camera.get_viewport().msaa_3d == _player.get_viewport().msaa_3d, "drawn like the big one")
		var missed := 0
		var looks := _descent.built.find_children("*", "GeometryInstance3D", true, false)
		for look: GeometryInstance3D in looks:
			if not camera.is_position_in_frustum((look.global_transform * look.get_aabb()).get_center()):
				missed += 1
		_check(looks.size() > 20 and missed == 0, "floor %d: %d of %d things are not in it" % [number, missed, looks.size()])
		await _wait(Effects.WARM_UP + 0.1)
		_check(_descent.built.find_children("*", "Camera3D", true, false).is_empty(), "and it is gone again")


func test_everybody_has_to_be_on_board() -> void:
	await _start_floor(1)
	_player.put_at(_descent.plan.entry().middle)
	await _begin_run()
	await _wait(Descent.WAITS + 0.5)
	_check(_descent.number == 1 and _descent.phase == Phase.CLEAR, "it waits for you")
	_check(_descent.what_to_do() == "Run to the elevator", _descent.what_to_do())
	_player.put_at(Vector3(1.0, 0.1, 1.0))
	await _wait(Descent.WAITS - 0.3)
	_check(_descent.number == 1, "and a moment longer")
	await _wait(0.5)
	_check(_descent.number == 2 and _descent.phase == Phase.RIDE, "and then it goes on")


func test_after_a_run_the_elevator_hangs_there_for_a_moment() -> void:
	await _start_floor(1)
	_player.put_at(Vector3(1.0, 0.1, 1.0))
	await _begin_run()
	await _wait_for(func() -> bool: return _descent.phase == Phase.RIDE, 3.0)
	await _wait(Descent.HOLDS_STILL - 0.3)
	var elevator := _descent.elevator
	_check(elevator.holds_still() and elevator.gate_open == 0.0 and elevator.progress() == 0.0, "its gate is shut, but it does not move")
	_check(elevator.light() < 0.3 and not elevator.shaft.visible, "it is dark in there, and you can see out")
	_check(_descent.collapse.is_over(), "nothing is left of the floor")
	await _wait(0.5)
	_check(not elevator.holds_still() and elevator.shaft.visible, "then it goes down")
	_descent.go_down_to(1, 1)
	_check(not elevator.holds_still(), "but only after a run")


func test_it_does_not_wait_for_ever_for_somebody_who_is_away() -> void:
	var friend := await _with_a_friend()
	_player.put_at(Vector3(1.0, 0.1, 1.0))
	friend.put_at(_descent.plan.escape.route[-3].middle)
	await _begin_run()
	await _wait(Descent.WAITS + 1.0)
	_check(_descent.number == 1, "it waits for them")
	var waited := await _wait_for(func() -> bool: return _descent.number == 2, 40.0)
	_check(waited < 40.0 and Elevator.holds(friend.position), "but nothing is left of the floor after %.0f s, and then all of you are on the way" % waited)
	_game._remove(friend)


func test_a_ride_gives_you_some_of_your_health_back() -> void:
	await _start_floor(1)
	_player.health = 12.0
	_descent.go_down_to(2, 1)
	_check(_player.health == 50.0, "half of it")
	_player.health = 80.0
	_descent.go_down_to(3, 1)
	_check(_player.health == 80.0, "but no more than that")


func test_only_here_nobody_sees_how_fast_they_are() -> void:
	var meter: Control = _game.get_node("Hud/Screen/Meter")
	_check(not meter.is_visible_in_tree(), "no speed in the dark")
	for mode: MatchRules.Mode in MatchRules.Mode.values():
		_settings.change(_settings.rules, &"mode", mode)
		_check(meter.visible == (mode != MatchRules.Mode.DESCENT), "every other mode shows it")
	await _wait(0.1)


# --- The fog --------------------------------------------------------------


func test_nobody_draws_what_the_fog_hides() -> void:
	var camera: Camera3D = _player.own_camera()
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	var far := camera.far
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _start_floor(2)
	await _wait(0.1)
	var air := _descent.get_world_3d().environment
	_check(air.fog_enabled and air.fog_depth_end == Murk.TO, "there is fog")
	_check(camera.far > Murk.TO and camera.far < Murk.TO + 2.0, "you see no further than that")
	_check(air.background_color == air.fog_light_color, "and there is nothing but fog behind it")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	_check(camera.far == far, "everywhere else you see as far as before")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _wait(0.1)


func test_you_say_how_bright_the_floors_are() -> void:
	await _start_floor(1)
	var air := _descent.get_world_3d().environment
	_check(air.tonemap_exposure == 1.0, "as they were made")
	_settings.change(_settings.options, &"dark_floors", 70.0)
	_near(air.tonemap_exposure, 0.7, 0.001, "how bright they are at once")
	_descent.go_down_to(2, 1)
	await _wait(0.1)
	_near(_descent.get_world_3d().environment.tonemap_exposure, 0.7, 0.001, "how bright the next one is")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	_check(air.tonemap_exposure == 1.0 and _descent.get_world_3d().environment.tonemap_exposure == 1.0, "everywhere else it changes nothing")
	_settings.change(_settings.options, &"dark_floors", 100.0)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _wait(0.1)


func test_the_fog_lifts_once_the_giant_is_dead() -> void:
	await _start_floor(FloorPlan.FLOORS + 1)
	_player.put_at(_descent.plan.entry().middle)
	await _wait(0.2)
	var air := _descent.get_world_3d().environment
	_descent.lair.monsters[0].die(null)
	await _wait(1.0)
	_check(_descent.phase == Phase.CLEAR and air.fog_depth_end > Murk.TO_BELOW + 1.0, "bit by bit")


func test_the_giant_only_stood_on_it() -> void:
	await _start_floor(FloorPlan.FLOORS + 1)
	_player.put_at(_descent.plan.entry().middle)
	await _wait(0.2)
	var air := _descent.get_world_3d().environment
	_descent.lair.monsters[0].die(null)
	await _wait(Awakening.GOES_DARK - 0.3)
	var end := _descent.awakening
	_check(end != null and end.light_left() == 1.0, "for a moment all is well")
	await _wait(0.8)
	_check(_descent.built.lamps.values().all(func(lamp: DepthLamp) -> bool: return lamp.power == 0.0), "then all lamps go out")
	_check(_torch_power() < 0.5, "even your own gets weak (%.2f)" % _torch_power())
	_check(not _descent.is_won and _descent.phase == Phase.CLEAR, "it is not over yet")
	var felt: Array[float] = []
	_player.shaken.connect(func(strength: float) -> void: felt.append(strength))
	await _wait(Awakening.BLACK - end.time - 0.2)
	_check(end._voice.playing and air.tonemap_exposure == 1.0, "it has a voice")
	_check(felt.size() > 10 and felt[-1] > felt[0] * 2.0, "and all of you are shaken more and more (%s)" % [felt.slice(0, 3) + felt.slice(-2)])
	await _wait(0.4)
	_check(air.tonemap_exposure == 0.0 and not end._voice.playing, "then there is nothing left to see or to hear")
	await _wait(Awakening.ENDS - end.time + 0.1)
	_check(_descent.phase == Phase.OVER and _descent.is_won, "and that was it")
	_check(_player.health == _player.most_health(), "nobody was hurt")
	await _start_floor(1)
	_check(_descent.awakening == null and air.tonemap_exposure == 1.0, "the next run begins with light")


func _torch_power() -> float:
	return _descent._torches[_player.get_instance_id()].shines


func test_no_errand_makes_the_fog_any_thinner() -> void:
	await _start_floor(1)
	var air := _descent.get_world_3d().environment
	_player.put_at(_descent.plan.entry().middle)
	_finish_errand()
	await _wait(1.0)
	_check(_descent.phase == Phase.CLEAR and air.fog_depth_end == Murk.TO, "the way back is as dark as the way there")


func test_the_fog_takes_on_the_light_of_the_room() -> void:
	await _start_floor(1)
	var air := _descent.get_world_3d().environment
	var room: RoomPlan = _descent.plan.rooms.filter(func(one: RoomPlan) -> bool: return one.lamp == RoomPlan.Lamp.STEADY and one.part >= 0)[0]
	_player.put_at(_descent.plan.place_of(_descent.plan.ground_of(room)[0]))
	await _wait(1.0)
	var before := air.fog_light_color.get_luminance()
	var chore := _descent.errand.chores[room.part]
	_descent.errand.turn(chore, Chore.State.DONE, null, chore.position)
	await _wait(Descent.DARK + 1.0)
	var after := air.fog_light_color.get_luminance()
	_check(after > before * 3.0, "%.3f below a lamp with power and %.3f without" % [after, before])


func test_you_can_see_the_eyes_of_whoever_sees_you() -> void:
	_check(Monster.SEES < Murk.HIDES and Murk.HIDES < Murk.TO, "they shine through more fog than they see through")
	await _start_floor(1)
	var fog: Vector3 = MonsterBody.skin_of(MonsterKind.CRAWLER).get_shader_parameter(&"fog")
	_near(fog.y, Murk.TO, 0.001, "their skin knows how thick it is up here")
	await _start_floor(FloorPlan.FLOORS + 1)
	fog = MonsterBody.skin_of(MonsterKind.CRAWLER).get_shader_parameter(&"fog")
	_near(fog.y, Murk.TO_BELOW, 0.001, "and at the bottom")


# --- What is scarce -------------------------------------------------------


func test_you_start_with_a_few_magazines() -> void:
	_game.restart()
	for which: int in _player.carried:
		var gun: Gun = _player.arsenal[which]
		if not gun is Blade:
			_check(_player.guns.loaded[which] == gun.shots, "the %s is full" % gun.title)
			_check(_player.guns.spare[which] == gun.in_a_box * Descent.BOXES, "and there is some more for it")


func test_other_modes_count_no_shots() -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	_check(_player.guns.spare[0] == GunState.ENDLESS, "there is no end to them")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _wait(0.1)
	_check(_player.guns.spare[0] > 0, "but here there is")


func test_a_box_of_shots_is_for_whoever_takes_it() -> void:
	await _start_floor(1)
	var box := _box(Supply.AMMO)
	var before: int = _player.guns.spare[0]
	_player.put_at(box.global_position)
	await _physics_ticks(3)
	_check(not box.is_there(), "it is gone")
	_check(_player.guns.spare[0] == before + _player.arsenal[0].in_a_box, "and you have more shots")
	_player.guns.spare[0] = 0
	await _wait(0.3)
	_check(_player.guns.spare[0] == 0, "and nobody brings another one")


func test_whoever_has_enough_leaves_it_there() -> void:
	await _start_floor(1)
	var box := _box(Supply.AMMO)
	_player.ration(SupplyBox.MOST)
	_player.put_at(box.global_position)
	await _physics_ticks(3)
	_check(box.is_there(), "for somebody else")


func test_health_comes_once_too() -> void:
	await _start_floor(1)
	var box := _box(Supply.HEALTH)
	_player.put_at(box.global_position)
	await _physics_ticks(3)
	_check(box.is_there(), "nobody needs it with full health")
	_player.health = 30.0
	await _physics_ticks(3)
	_check(_player.health == 80.0 and not box.is_there(), "it helps half way")


# --- Getting up again -----------------------------------------------------


func test_alone_you_get_up_once_on_each_floor() -> void:
	await _start_floor(1)
	var at := _descent.plan.entry().middle
	_player.put_at(at)
	await _wait(0.2)
	_player.guns.spare[0] = 5
	_kill(_player)
	_check(_player.down, "you are down")
	await _wait(Rescue.ALONE - 0.3)
	_check(_player.down and _descent.phase == Phase.HUNT, "for a while")
	await _wait(0.6)
	_check(not _player.down and _player.health == 50.0, "then you get up with half of your health")
	_near(_player.position.distance_to(at), 0.0, 0.3, "where you were")
	_check(_player.guns.spare[0] == 5, "and with the shots that you had")


func test_the_second_time_it_is_over() -> void:
	await _start_floor(1)
	_player.put_at(_descent.plan.entry().middle)
	await _wait(0.1)
	_kill(_player)
	await _wait(Rescue.ALONE + 0.3)
	_kill(_player)
	await _wait(Descent.GIVES_UP + 0.2)
	_check(_descent.phase == Phase.OVER and _game.is_over() and not _descent.is_won, "nobody could help you")
	await _wait(_game.LAST_LOOK + 0.2)
	_check(_descent.phase == Phase.RIDE and _descent.number == 1 and not _player.down, "and a new run begins")
	_check(_player.guns.spare[0] > 5, "with new shots")


func test_after_a_bad_floor_there_is_more_to_find() -> void:
	await _start_floor(1)
	var alone := FloorPlan.of(_descent.seed_number, 2)
	_player.put_at(_descent.plan.entry().middle)
	await _wait(0.1)
	_kill(_player)
	await _wait(Rescue.ALONE + 0.3)
	_descent.go_down_to(2, 1)
	_check(_descent.help == 1 and _descent.plan.supplies.size() == alone.supplies.size() + 2, "some shots and some health")
	_descent.go_down_to(3, 1)
	_check(_descent.help == 0, "but not for ever")


func test_a_friend_helps_you_up() -> void:
	var friend := await _with_a_friend()
	var place := _descent.plan.entry().middle
	_player.put_at(place)
	friend.put_at(place + Vector3(5.0, 0.0, 0.0))
	await _wait(0.2)
	_kill(_player)
	await _wait(Rescue.ALONE + 0.5)
	_check(_player.down and _descent.phase == Phase.HUNT, "nobody gets up alone while a friend is there")
	friend.put_at(place + Vector3(1.0, 0.0, 0.0))
	await _wait(Rescue.SECONDS * 0.5)
	_near(_descent.rescue.progress_of(_player), 0.5, 0.05, "half way up")
	friend.put_at(place + Vector3(5.0, 0.0, 0.0))
	await _wait(1.0)
	_between(_descent.rescue.progress_of(_player), 0.25, 0.4, "it goes back slowly if they leave")
	friend.put_at(place + Vector3(1.0, 0.0, 0.0))
	await _wait(Rescue.SECONDS)
	_check(not _player.down and _player.health == 50.0, "then you are up")
	_check(_game.tally_of(friend).assists == 1, "and that counts for them")
	_game._remove(friend)


func test_all_of_you_down_is_the_end() -> void:
	var friend := await _with_a_friend()
	_kill(_player)
	_kill(friend)
	await _wait(Descent.GIVES_UP + 0.2)
	_check(_descent.phase == Phase.OVER, "nobody is left to help")
	_game._remove(friend)


func test_the_elevator_takes_those_along_who_are_down() -> void:
	var friend := await _with_a_friend()
	friend.put_at(_descent.plan.entry().middle)
	await _wait(0.1)
	_kill(friend)
	_player.put_at(Vector3(0.0, 0.1, 0.0))
	await _begin_run()
	await _wait(Descent.WAITS + 0.3)
	_check(_descent.number == 2, "it does not wait for them")
	_check(not friend.down and friend.health == 50.0 and Elevator.holds(friend.position), "they are up and on board")
	_game._remove(friend)
