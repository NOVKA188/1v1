extends "res://tests/descent_case.gd"
## What there is to hear on the floors below besides those who live there: the echo, the air of each
## floor, what you are afraid of, and what is not there at all.

var _hush: Hush


func _start_quiet_floor(number: int, seed_number := 0) -> void:
	await _start_floor(number, seed_number)
	_hush = _descent.hush
	for one: Monster in _descent.lair.monsters.values():
		one.state = Monster.State.ASLEEP


## Somewhere on open ground in the first room, looking away from the elevator.
func _stand_in_first_room() -> void:
	_player.put_at(_descent.plan.entry().middle + Vector3(0.0, 0.0, 3.0))
	_player.yaw = 0.0
	_player.pitch = 0.0
	await _physics_ticks(3)


## Awake, and so many metres ahead of you.
func _put_ahead(gap: float) -> Monster:
	var one: Monster = _descent.lair.monsters.values()[0]
	one.state = Monster.State.HUNT
	one.position = _player.position + _player.look().slide(Vector3.UP).normalized() * gap
	return one


func _add_up() -> float:
	return _hush.dread._add_up(_player, _descent.lair.living, _descent.built, _descent.lair)


# --- The echo and the air -------------------------------------------------


func test_everything_comes_back_from_the_walls_but_only_down_there() -> void:
	await _start_quiet_floor(1)
	_check(AudioServer.is_bus_effect_enabled(0, Echo.EFFECT), "in the dark")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	_check(not AudioServer.is_bus_effect_enabled(0, Echo.EFFECT), "and nowhere else")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _wait(0.1)


func test_a_big_room_rings_longer_than_the_elevator() -> void:
	await _start_quiet_floor(3)
	var echoes := _descent.plan.theme.echoes
	await _wait(1.5)
	var in_cabin := Echo.of_main_bus().room_size
	_check(in_cabin < echoes.x * 0.5, "in the elevator the walls are close (%.2f)" % in_cabin)
	await _stand_in_first_room()
	await _wait(2.0)
	_check(Echo.of_main_bus().room_size > echoes.x * 0.85, "and out there they are not (%.2f)" % Echo.of_main_bus().room_size)
	_check(Echo.of_main_bus().dry == 1.0 and Echo.of_main_bus().wet < 0.4, "whatever it is stays clear")


func test_each_floor_has_an_air_and_a_sound_of_its_own() -> void:
	var airs := {}
	var sounds := {}
	for number in range(1, FloorPlan.FLOORS + 1):
		var theme := DepthTheme.of(number)
		airs[theme.air] = true
		sounds[theme.far] = true
		_check(theme.air.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s goes on and on" % theme.title)
	_check(airs.size() == FloorPlan.FLOORS and sounds.size() == FloorPlan.FLOORS, "each of them")
	await _start_quiet_floor(2)
	await _wait(0.1)
	_check(_hush._air.playing and _hush._air.stream == DepthTheme.of(2).air, "you hear the one that you are on")


func test_when_the_power_goes_there_is_nothing_to_hear_for_a_moment() -> void:
	await _start_quiet_floor(1)
	await _wait(0.2)
	var before := _hush._hum.volume_db
	_near(before, Hush.HUM_DB, 0.5, "dB all the time")
	_descent.go_dark()
	await _wait(0.1)
	_check(_hush._hum.volume_db < before - 40.0 and _hush._air.volume_db < before - 40.0, "then nothing")
	await _wait(Hush.HOLDS + Hush.RETURNS)
	_near(_hush._hum.volume_db, before, 0.5, "dB again")


func test_whoever_is_behind_a_wall_sounds_dull() -> void:
	await _start_quiet_floor(1)
	await _stand_in_first_room()
	var one := _put_ahead(4.0)
	one.is_behind_a_wall = true
	var sound := one.say(preload("res://audio/crawler_screech.wav"))
	_check(sound.attenuation_filter_cutoff_hz == Echo.DULL, "right from the start")
	await _wait(0.1)
	_check(not one.is_behind_a_wall and sound.attenuation_filter_cutoff_hz == Echo.CLEAR, "until nothing is in between")
	one.position = _descent.plan.rooms.back().middle
	await _wait(0.1)
	_check(one.is_behind_a_wall and sound.attenuation_filter_cutoff_hz == Echo.DULL, "and again somewhere else")


# --- What you are afraid of -----------------------------------------------


func test_the_closer_it_comes_the_more_there_is_to_be_afraid_of() -> void:
	await _start_quiet_floor(1)
	await _stand_in_first_room()
	var one := _put_ahead(5.0)
	var close := _add_up()
	one.position.z -= 9.0
	var far := _add_up()
	one.position.z -= 40.0
	var gone := _add_up()
	_check(close > far + 0.2 and far > gone + 0.2, "%.2f, %.2f, %.2f" % [close, far, gone])


func test_it_grows_quickly_and_goes_away_slowly() -> void:
	await _start_quiet_floor(1)
	await _stand_in_first_room()
	var one := _put_ahead(5.0)
	await _wait(1.0)
	var grown := _hush.dread.level
	_check(grown > 0.25 and _hush.dread._notes.playing, "low notes without a source (%.2f)" % grown)
	one.state = Monster.State.ASLEEP
	one.position = _descent.plan.rooms.back().middle
	await _wait(1.0)
	_check(_hush.dread.level < grown and _hush.dread.level > grown - 0.25, "they do not just stop (%.2f)" % _hush.dread.level)


func test_wounds_and_full_hands_make_it_worse() -> void:
	await _start_quiet_floor(1)
	await _stand_in_first_room()
	var before := _add_up()
	_player.health = 20.0
	var hurt := _add_up()
	_check(hurt > before + 0.15, "%.2f with 20 health, %.2f without a wound" % [hurt, before])
	_player.burden = Burden.new()
	_check(_add_up() > hurt + 0.05, "and more with a fuse")
	_player.burden = null
	_player.heal(100.0)


func test_a_friend_next_to_you_makes_it_better() -> void:
	var friend := await _with_a_friend()
	_hush = _descent.hush
	await _stand_in_first_room()
	friend.put_at(_descent.plan.rooms.back().middle)
	var alone := _add_up()
	friend.put_at(_player.position + Vector3.RIGHT * 2.0)
	_check(_add_up() < alone, "%.2f instead of %.2f" % [_add_up(), alone])


func test_you_hear_your_heart_when_you_are_weak() -> void:
	await _start_quiet_floor(1)
	await _stand_in_first_room()
	await _wait(0.2)
	_check(not _hush.dread._heart.playing, "not without a wound")
	_player.health = 12.0
	await _wait(0.2)
	_check(_hush.dread._heart.playing, "but with 12 health")
	_kill(_player)
	_hush.dread._heart.stop()
	await _wait(0.8)
	_check(not _hush.dread._heart.playing, "and not any more once you are down")


func test_strings_when_something_steps_into_view_after_a_quiet_while() -> void:
	await _start_quiet_floor(1)
	await _stand_in_first_room()
	var dread := _hush.dread
	dread.calm_for = Dread.CALM + 1.0
	var one := _put_ahead(5.0)
	one.state = Monster.State.ASLEEP
	await _wait(0.2)
	_check(not dread._sting.playing, "not for somebody who is asleep")
	one.state = Monster.State.HUNT
	one.position = _player.position - _player.look() * 5.0
	await _wait(0.2)
	_check(not dread._sting.playing, "nor for somebody behind you whom you do not see")
	_player.yaw += PI
	await _wait(0.2)
	_check(dread._sting.playing, "but as soon as you turn around")
	dread._sting.stop()
	await _wait(0.3)
	_check(not dread._sting.playing and dread.calm_for < 1.0, "and only once")


# --- What is not there ----------------------------------------------------


func test_there_are_things_to_hear_that_are_not_there() -> void:
	await _start_quiet_floor(1, 4711)
	var unseen := _hush.unseen
	var heard := {}
	for room in _descent.plan.rooms:
		_player.put_at(_descent.plan.some_ground_in(room))
		await _physics_ticks(2)
		unseen._has_breathed = false
		for i in 6:
			unseen.play_a_trick(_player, _descent.lair.living, _descent.built)
			if is_instance_valid(unseen.sound):
				heard[unseen.sound.stream] = heard.get(unseen.sound.stream, 0) + 1
				_check(unseen.sound.stream == Unseen.BREATH or unseen.sound.position.distance_to(_player.position) > 1.0, "nobody stands right in it")
				unseen.sound.free()
	for what: AudioStream in [Unseen.STEPS, Unseen.DRAG, Unseen.SCRATCHES, Unseen.KNOCK, Unseen.DOOR, Unseen.BREATH]:
		_check(heard.has(what), "%s (%d times)" % [what.resource_path.get_file(), heard.get(what, 0)])


func test_steps_come_from_a_room_that_you_cannot_see_into() -> void:
	await _start_quiet_floor(1)
	await _stand_in_first_room()
	for i in 10:
		if _hush.unseen._walk(_player, _descent.lair.living, _descent.built):
			var at := _hush.unseen.sound.position
			_check(_descent.plan.room_at(at) != _descent.plan.entry(), "from another one")
			_check(not Trace.is_clear(_player, _player.eyes(), at), "with something in between")


func test_it_only_happens_while_nothing_else_does() -> void:
	await _start_quiet_floor(1)
	await _stand_in_first_room()
	var unseen := _hush.unseen
	unseen._wait = 5.0
	var one := _put_ahead(6.0)
	await _wait(0.2)
	_check(unseen._wait == 5.0, "somebody who is hunted has something real to listen to")
	one.state = Monster.State.ASLEEP
	await _wait(0.2)
	_check(unseen._wait < 5.0, "and otherwise it is only a matter of time")
	_player.put_at(Vector3(0.0, 0.0, 1.0))
	await _wait(0.1)
	var left := unseen._wait
	await _wait(0.2)
	_check(unseen._wait == left, "but not in the elevator")


func test_once_nobody_is_left_there_is_nothing_to_be_afraid_of() -> void:
	await _start_quiet_floor(1)
	await _stand_in_first_room()
	_put_ahead(5.0)
	await _wait(0.5)
	_descent.lair.give_up()
	for number in _descent.plan.monsters.size():
		_descent.lair.gone[number] = true
	_hush.unseen._wait = 0.1
	var before := _hush.dread.level
	await _wait(0.5)
	_check(_hush.dread.level < before, "it fades")
	_check(_hush.unseen._wait == 0.1, "and nothing is there that is not there")
