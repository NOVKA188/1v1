extends "res://tests/descent_case.gd"
## Lamps that swing or burst, the light that you carry, and what can happen in the elevator on the
## way down.

const Lamp := RoomPlan.Lamp
const Ride := Elevator.Ride
const SEEDS := 12


# --- Lamps ----------------------------------------------------------------


func test_some_lamps_swing_and_a_few_burst() -> void:
	var swinging := 0
	for seed_number in SEEDS:
		for number in range(1, FloorPlan.FLOORS + 1):
			var plan := FloorPlan.of(seed_number, number)
			var count := func(kind: Lamp) -> int: return plan.rooms.filter(func(room: RoomPlan) -> bool: return room.lamp == kind).size()
			_check(count.call(Lamp.BURSTS) <= DepthLamp.MOST_BURST, "%d burst" % count.call(Lamp.BURSTS))
			_check(count.call(Lamp.BURSTS) > 0 or number == 1, "floor %d of run %d has one that does" % [number, seed_number])
			swinging += count.call(Lamp.SWINGS)
			_check(plan.entry().lamp == Lamp.STEADY, "the first room is as safe as it gets")
			for part in plan.errand.jobs.size():
				var lit := plan.rooms.filter(func(room: RoomPlan) -> bool: return room.part == part and room.lamp != Lamp.NONE)
				_check(lit.is_empty() or lit.any(func(room: RoomPlan) -> bool: return room.lamp != Lamp.BURSTS), "whatever you do brings back some light that stays")
	_check(swinging > SEEDS * FloorPlan.FLOORS, "%d swing" % swinging)
	var bottom := FloorPlan.of(1, FloorPlan.FLOORS + 1)
	_check(bottom.rooms.all(func(room: RoomPlan) -> bool: return room.lamp not in [Lamp.SWINGS, Lamp.BURSTS]), "none in the hall")


## The first floor that has such a lamp, with power for it.
func _find_lamp(kind: Lamp) -> RoomPlan:
	for seed_number in range(1, 40):
		var plan := FloorPlan.of(seed_number, 2)
		for room in plan.rooms:
			if room.lamp == kind:
				await _start_floor(2, seed_number)
				_finish_errand()
				var same := _descent.plan.rooms[plan.rooms.find(room)]
				_player.put_at(_descent.plan.entry().middle)
				await _wait(0.5)
				return same
	return null


func test_a_lamp_bursts_as_soon_as_somebody_is_below_it() -> void:
	var room := await _find_lamp(Lamp.BURSTS)
	var lamp := _descent.built.lamps[room]
	lamp.is_alarm = false
	_descent.phase = Phase.HUNT
	_descent.built.is_alarm = false
	_descent.set_physics_process(false)
	lamp.power = 1.0
	await _wait(1.0)
	_check(lamp.glow > 0.5 and not lamp.is_broken, "until then it shines (%.2f)" % lamp.glow)
	_player.put_at(Vector3(lamp.position.x + 1.0, 0.0, lamp.position.z))
	await _wait(DepthLamp.TREMBLES + 0.3)
	_check(lamp.is_broken and lamp.glow == 0.0, "then it does not (%.2f)" % lamp.glow)
	var bangs := _playing(DepthLamp.BANG)
	_check(bangs.size() == 1 and bangs[0].global_position.distance_to(lamp.global_position) < 0.1, "with a bang, right where it hangs")
	_check(lamp.glass != null, "and its glass comes down")
	_player.put_at(_descent.plan.entry().middle)
	await _wait(1.0)
	_check(lamp.glow == 0.0 and _descent.built.light_at(room.middle) == 0.0, "and never again")
	_descent.set_physics_process(true)


func test_without_power_nothing_bursts() -> void:
	var room := await _find_lamp(Lamp.BURSTS)
	var lamp := _descent.built.lamps[room]
	_descent.set_physics_process(false)
	lamp.is_alarm = false
	lamp.power = 0.0
	await _wait(0.5)
	_player.put_at(Vector3(lamp.position.x, 0.0, lamp.position.z))
	await _wait(DepthLamp.TREMBLES + 0.3)
	_check(not lamp.is_broken, "there is nothing in it")
	_descent.set_physics_process(true)


func test_a_lamp_that_hangs_from_a_cable_swings() -> void:
	var room := await _find_lamp(Lamp.SWINGS)
	var lamp := _descent.built.lamps[room]
	var before := lamp.shines_at()
	var furthest := 0.0
	for i in 40:
		await _wait(0.05)
		furthest = maxf(furthest, lamp.shines_at().distance_to(before))
	_between(furthest, 0.5, 5.0, "metres that its light wanders")


func test_a_lamp_that_flickers_can_be_heard() -> void:
	var room := await _find_lamp(Lamp.FLICKERS)
	var lamp := _descent.built.lamps[room]
	_descent.set_physics_process(false)
	lamp.is_alarm = false
	lamp.power = 1.0
	lamp.flickers = false
	lamp._wanted = 1.0
	await _wait(0.4)
	_check(lamp._buzz.playing and lamp._buzz.volume_db > DepthLamp.BUZZES - 6.0, "as loud as it is bright")
	lamp.power = 0.0
	await _wait(0.6)
	_check(not lamp._buzz.playing, "and not without power")
	_descent.set_physics_process(true)


func _playing(what: AudioStream) -> Array[Node]:
	return _game.find_children("*", "AudioStreamPlayer3D", true, false).filter(func(sound: AudioStreamPlayer3D) -> bool:
		return sound.stream == what)


# --- What a lamp leaves behind --------------------------------------------


## On a floor where nobody has done anything yet, somewhere in the room of such a lamp from where nothing
## is in the way.
func _face_a_lamp(kind: Lamp) -> DepthLamp:
	await _start_floor(2, 3)
	var room := _descent.plan.rooms.filter(func(one: RoomPlan) -> bool: return one.lamp == kind and one != _descent.plan.entry())[0] as RoomPlan
	var lamp := _descent.built.lamps[room]
	for cell in _descent.plan.ground_of(room):
		_player.put_at(_descent.plan.place_of(cell))
		if Trace.is_clear(_player, _player.eyes(), lamp.position):
			return lamp
	return null


func _shoot_at(which: int, at: Vector3) -> void:
	_guns[which].shoot(_player, _player.eyes(), _player.eyes().direction_to(at), 0)


func test_a_lamp_that_bursts_comes_down_in_pieces() -> void:
	var lamp := await _face_a_lamp(Lamp.STEADY)
	_check(lamp.glass == null and lamp.leans() == 0.0, "until then it hangs there as always")
	lamp.shatter()
	_check(lamp.is_broken and lamp.glass.is_falling(), "its glass falls")
	var highest := 0.0
	for place in lamp.glass.places():
		highest = maxf(highest, place.y)
	_between(highest, lamp.height - 1.0, lamp.height + 0.1, "metres up, where it hangs")
	_between(await _wait_for(func() -> bool: return not lamp.glass.is_falling(), 2.0), 0.4, 1.5, "seconds until all of it lies there")
	var lands := _playing(Shards.LANDS)
	_check(lands.size() == 1 and lands[0].global_position.y < 0.5, "which can be heard from the ground")
	for place in lamp.glass.places():
		_check(place.y < 1.6 and Vector2(place.x - lamp.position.x, place.z - lamp.position.z).length() < 3.0, "below it (%s)" % place)
	_check(absf(lamp.leans()) > 0.3, "and what is left of it hangs down at one end (%.2f)" % lamp.leans())


func test_a_shot_breaks_a_lamp_and_one_beside_it_does_not() -> void:
	for kind: Lamp in [Lamp.STEADY, Lamp.SWINGS]:
		var lamp := await _face_a_lamp(kind)
		_player.zoomed = 1.0
		var aside: Vector3 = (lamp.hangs_at() - _player.eyes()).cross(Vector3.UP).normalized() * 1.6
		for way: float in [-1.0, 1.0]:
			_shoot_at(EAGLE, lamp.hangs_at() + aside * way)
		_check(not lamp.is_broken, "%s: only the ceiling" % Lamp.find_key(kind))
		_shoot_at(EAGLE, lamp.hangs_at())
		_check(lamp.is_broken, "%s: now the lamp" % Lamp.find_key(kind))
		_player.zoomed = 0.0


func test_nobody_breaks_a_lamp_through_a_wall() -> void:
	var lamp := await _face_a_lamp(Lamp.STEADY)
	for room in _descent.plan.rooms_around(_descent.plan.room_at(lamp.position), 1):
		_player.put_at(room.middle)
		if not Trace.is_clear(_player, _player.eyes(), lamp.position):
			_shoot_at(RAIL, lamp.hangs_at())
			DepthLamp.take_blast(_player, room.middle + Vector3.UP * 2.0, 20.0)
	_check(not lamp.is_broken, "it hangs on the other side")


func test_a_blast_breaks_the_lamps_close_to_it() -> void:
	var lamp := await _face_a_lamp(Lamp.STEADY)
	_guns[PLASMA].shoot(_player, lamp.position + Vector3(2.5, -1.0, 0.0), Vector3.UP, 1)
	await _wait(0.3)
	_check(not lamp.is_broken, "not a small one that is too far away")
	_guns[ROCKETS].shoot(_player, lamp.position + Vector3(2.0, -1.0, 0.0), Vector3.UP, 2)
	await _wait(0.3)
	_check(lamp.is_broken, "but a rocket")
	lamp = await _face_a_lamp(Lamp.STEADY)
	_descent.lair.throw_head(lamp.position + Vector3.DOWN * 1.2, Vector3.UP * 6.0)
	await _wait(0.6)
	_check(lamp.is_broken, "and a head that somebody has thrown")


func test_a_blade_reaches_a_lamp_that_is_low_enough() -> void:
	var lamp := await _face_a_lamp(Lamp.STEADY)
	_guns[KATANA].shoot(_player, lamp.position + Vector3.DOWN * 3.5, Vector3.UP, 0)
	_check(not lamp.is_broken, "not from down there")
	_guns[KATANA].shoot(_player, lamp.position + Vector3.DOWN * 1.2, Vector3.UP, 0)
	_check(lamp.is_broken, "but from right below it")


func test_a_lamp_without_power_breaks_like_any_glass() -> void:
	var lamp := await _face_a_lamp(Lamp.STEADY)
	_descent.set_physics_process(false)
	lamp.is_alarm = false
	lamp.power = 0.0
	await _wait(0.5)
	lamp.shatter(Vector3.UP)
	_check(_playing(DepthLamp.BANG).is_empty() and _playing(DepthLamp.BREAKS).size() == 1, "nothing is in it that could go off")
	_check(lamp.glass.is_falling(), "but it is glass")
	_descent.set_physics_process(true)


func test_the_lamps_of_a_room_that_falls_only_go_out() -> void:
	var lamp := await _face_a_lamp(Lamp.STEADY)
	lamp.go_out()
	_check(lamp.is_broken and lamp.glass == null and lamp.leans() == 0.0, "there is no time for more")
	DepthLamp.take_blast(_player, lamp.position + Vector3.DOWN, 4.0)
	_check(lamp.glass == null, "and nothing is left to break")


# --- The light that you carry ---------------------------------------------


func _torch() -> Torch:
	return _descent._torches[_player.get_instance_id()]


func _look_from(at: Vector3, yaw: float) -> void:
	_player.put_at(at)
	_player.yaw = yaw
	_player.pitch = 0.0
	await _wait(1.0)


## Right inside the first room with that kind of lamp, looking into it.
func _look_into(lamp: Lamp) -> void:
	var room: RoomPlan = _descent.plan.rooms.filter(func(one: RoomPlan) -> bool:
		return one.lamp == lamp and not one.is_hallway() and one != _descent.plan.entry())[0]
	var side: int = room.doors.keys()[0]
	var out := RoomPlan.way(side)
	await _look_from(room.middle + out * 5.6 + Vector3(absf(out.z), 0.0, absf(out.x)) * room.doors[side].x, atan2(out.x, out.z))


func test_a_shot_lights_up_what_is_around() -> void:
	await _start_floor(1)
	var torch := _torch()
	var brightest: Array[float] = []
	for which: int in [PLASMA, EAGLE]:
		_player.fired.emit(_guns[which])
		await _physics_ticks(1)
		_check(torch._shot.visible, "%s can be seen" % _guns[which].title)
		brightest.append(torch._shot.light_energy)
		await _wait(Torch.FLASHES + 0.1)
		_check(not torch._shot.visible, "only for a moment")
	_check(brightest[1] > brightest[0] * 2.0, "a heavy gun more than a light one (%s)" % [brightest])
	_player.fired.emit(_guns[KATANA])
	await _physics_ticks(1)
	_check(not torch._shot.visible, "a blade does not")


func test_eyes_get_used_to_a_wall_right_in_front_of_them() -> void:
	await _start_floor(1)
	var torch := _torch()
	var next_to_the_elevator := _descent.plan.entry().middle + Vector3(4.5, 0.0, RoomPlan.INSIDE * 0.5 - 1.0)
	await _look_from(next_to_the_elevator, PI)
	var close := torch.light_energy
	await _look_from(next_to_the_elevator, 0.0)
	_check(close < torch.light_energy * 0.7, "%.1f instead of %.1f" % [close, torch.light_energy])


func test_what_you_hold_gets_as_dark_as_the_room() -> void:
	await _start_floor(2, 3)
	var murk := _descent.murk
	await _look_into(Lamp.NONE)
	var dark := murk.shade.get_luminance()
	_check(dark < 0.5, "it hardly shows without a lamp (%.2f)" % dark)
	_descent.set_physics_process(false)
	for lamp: DepthLamp in _descent.built.lamps.values():
		lamp.power = 1.0
	await _look_into(Lamp.STEADY)
	_check(murk.shade.get_luminance() > dark + 0.15, "and below one it does (%.2f instead of %.2f)" % [murk.shade.get_luminance(), dark])
	_descent.set_physics_process(true)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	_check(murk.shade == Color.WHITE, "everywhere else nothing changes")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _wait(0.1)


# --- Rides ----------------------------------------------------------------


## Goes on with a ride until so much of it is over.
func _ride_until(share: float) -> void:
	while _descent.elevator.progress() < share:
		await _physics_ticks(1)


func _begin_ride(what: Ride, seconds := 3.0) -> Elevator:
	await _start_floor(1)
	_descent.go_down_to(2, 1)
	_descent.elevator.ride(seconds, what)
	return _descent.elevator


func test_the_first_ride_is_calm_and_no_run_has_the_same_scare_twice() -> void:
	var firsts := {}
	for seed_number in SEEDS:
		_check(Elevator.ride_to(1, seed_number) == Ride.CALM, "nothing happens at first")
		var rides := range(2, FloorPlan.FLOORS + 2).map(func(number: int) -> Ride: return Elevator.ride_to(number, seed_number))
		for ride: Ride in Ride.values():
			_check(rides.count(ride) == 1, "each of them once")
		_between(rides.find(Ride.PAST_IT) + 2, Elevator.GOES_PAST_IT.x, Elevator.GOES_PAST_IT.y, "is the floor to which the wall ends")
		_check(rides == range(2, FloorPlan.FLOORS + 2).map(func(number: int) -> Ride: return Elevator.ride_to(number, seed_number)), "and every game has the same")
		firsts[rides[0]] = true
	_check(firsts.size() > 2, "nobody knows which one is next")


func test_whatever_happens_the_shaft_hides_the_floor() -> void:
	for ride: Ride in Ride.values():
		var elevator := await _begin_ride(ride)
		var missed := 0
		while elevator.is_riding():
			var low := elevator.shaft.position.y
			missed += int(elevator.is_covered() and (low > 0.0 or low + Shaft.WAY < RoomPlan.DOOR_HEIGHT))
			missed += int(elevator.shaft.is_open() and not elevator.beyond.visible)
			await _physics_ticks(1)
		_check(missed == 0, "%s: %d ticks in which somebody could see it" % [Ride.find_key(ride), missed])
		await _arrive()


func test_the_cabin_gets_stuck_in_the_dark() -> void:
	var elevator := await _begin_ride(Ride.STUCK)
	await _ride_until(Elevator.HANGS.x + 0.02)
	var at := elevator.shaft.position.y
	await _ride_until(Elevator.HANGS.x + 0.1)
	_check(elevator.shaft.position.y == at, "it does not move")
	_check(elevator.light() < 0.1 and elevator.is_dark(), "it is dark (%.2f)" % elevator.light())
	_check(not elevator._hum.playing, "and quiet")
	await _ride_until(Elevator.SEEN.x + 0.02)
	_check(_playing(Elevator.AT_THE_GATE).size() == 1, "until something is at the gate")
	await _ride_until(Elevator.HANGS.y + 0.1)
	_check(elevator.shaft.position.y > at and not elevator.is_dark() and elevator._hum.playing, "then it goes on")
	await _arrive()
	_check(elevator.light() > 0.7, "with light (%.2f)" % elevator.light())


func test_even_your_own_light_goes_out_then() -> void:
	var elevator := await _begin_ride(Ride.STUCK)
	var torch := _torch()
	await _ride_until(Elevator.HANGS.x - 0.02)
	_check(torch.power == 1.0, "before that it is fine")
	await _ride_until(Elevator.HANGS.x + 0.14)
	_check(torch.power < 0.05, "then it is not (%.2f)" % torch.power)
	await _arrive()
	_check(torch.power > 0.9, "and up there nobody has to go without")


func test_something_runs_over_the_roof() -> void:
	var elevator := await _begin_ride(Ride.STEPS)
	await _ride_until(Elevator.RUNS_AT + 0.02)
	var steps := _playing(Elevator.ROOF)
	_check(steps.size() == 1, "you hear it")
	var from: Vector3 = steps[0].position
	await _wait(0.4)
	_check(is_instance_valid(steps[0]) and steps[0].position.distance_to(from) > 0.3 and from.y >= Elevator.HEIGHT, "above you, and it does not stay")
	await _arrive()


func test_somebody_stands_in_the_shaft_and_is_gone() -> void:
	var elevator := await _begin_ride(Ride.SOMEBODY)
	await _ride_until(Elevator.HANGS.x + 0.05)
	_check(elevator.light() < 0.1 and not elevator.shaft.stranger.visible, "it is dark (%.2f)" % elevator.light())
	await _ride_until(Elevator.SEEN.x + 0.03)
	_check(elevator.light() < 0.1 and elevator.shaft.stranger.visible, "and then there is light, but not in here")
	_between(elevator.shaft.stranger.global_position.z, -4.2, -3.1, "right behind the gate")
	_near(elevator.shaft.stranger.global_position.y, 0.0, 0.1, "as high as you")
	await _ride_until(Elevator.SEEN.y + 0.02)
	_check(not elevator.shaft.stranger.visible and elevator.is_dark(), "and gone")
	await _ride_until(Elevator.HANGS.y)
	_check(elevator.light() > 0.4 and not elevator.shaft.stranger.visible, "as soon as there is light again (%.2f)" % elevator.light())
	await _arrive()
	elevator.ride(0.5, Ride.STUCK)
	await _ride_until(Elevator.SEEN.x + 0.03)
	_check(not elevator.shaft.stranger.visible, "nobody comes on any other ride")
	await _arrive()


func test_the_wall_of_the_shaft_ends_and_something_is_there() -> void:
	var elevator := await _begin_ride(Ride.PAST_IT)
	var beyond := elevator.beyond
	_check(not beyond.visible, "at first there is a wall")
	await _ride_until(0.3)
	_check(beyond.visible and beyond._sound.playing and beyond.open == 0.0, "then there is none, and it is shut")
	_check(beyond.eye_at().y < Beyond.EYE.y - 1.0, "its eye is still further down")
	await _ride_until(Elevator.WAKES_IT - 0.01)
	_check(elevator.is_dark() and not elevator._hum.playing and beyond.open == 0.0, "it stops there, in the dark")
	_near(beyond.eye_at().y, Beyond.EYE.y, 0.05, "right in front of it")
	await _wait(Beyond.LIDS + 0.2)
	_check(beyond.open == 1.0 and beyond._light.light_energy > 1.0, "and then it looks in")
	var before := beyond.looks.x
	_player.put_at(_player.position + Vector3.RIGHT * 1.5)
	await _wait(0.8)
	_check(beyond.looks.x > before + 0.1, "at you (%.2f instead of %.2f)" % [beyond.looks.x, before])
	await _ride_until(0.95)
	_check(not beyond.visible and not beyond._sound.playing, "until there is a wall again")
	await _arrive()
	_check(_player.health == _player.most_health(), "and nobody was hurt")
	elevator.ride(0.5, Ride.CALM)
	await _ride_until(0.5)
	_check(not beyond.visible and not elevator.shaft.is_open(), "it only happens on that ride")
	await _arrive()


func test_whoever_is_on_board_feels_it() -> void:
	var elevator := await _begin_ride(Ride.STUCK)
	var felt: Array[float] = []
	_player.shaken.connect(func(strength: float) -> void: felt.append(strength))
	await _ride_until(Elevator.HANGS.x + 0.05)
	_check(felt.size() == 1, "when it stops")
	await _ride_until(Elevator.HANGS.y + 0.05)
	_check(felt.size() == 2 and felt[1] < felt[0], "and when it goes on (%s)" % [felt])
	await _arrive()
