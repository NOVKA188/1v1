extends "res://tests/fight_case.gd"
## Rails that carry whoever gets onto them: catching one, riding, and all the ways to leave it.

## Metres above the floor. A jump gets there.
const HIGH := 1.6


## Over a new patch of floor, along +x unless the corners say something else.
func _rail(corners: Array, is_loop := false) -> ArenaRail:
	_next_plot += 1
	_block(Vector3(0, -1, 0), Vector3(200, 1, 60))
	return _rail_here(corners, is_loop)


func _rail_here(corners: Array, is_loop := false) -> ArenaRail:
	var rail := ArenaRail.new()
	rail.corners = PackedVector3Array(corners)
	rail.is_loop = is_loop
	rail.position = _origin()
	stage.add_child(rail)
	return rail


func _straight(rise := 0.0, from := HIGH) -> ArenaRail:
	return _rail([Vector3(2, from, 0), Vector3(16, from + rise * 0.5, 0), Vector3(30, from + rise, 0)])


## Somebody who stands in front of its first corner.
func _somebody() -> Sim:
	await _settle()
	var sim := Sim.new(tree.root.get_world_3d().space, MoveTuning.new())
	sim.at(_origin() + Vector3(0, 0.01, 0))
	return sim


## In the air right on the rail, that many metres along, at that speed.
func _riding(rail: ArenaRail, metres := 2.0, velocity := Vector3(9, 0, 0)) -> Sim:
	var sim := await _somebody()
	sim.at(rail.place(metres))
	sim.s.velocity = velocity
	sim.tick()
	_check(_rides(sim), "gets onto it")
	return sim


func _rides(sim: Sim) -> bool:
	return sim.s.mode == Mode.RAIL


func _off(rail: ArenaRail, at: Vector3) -> float:
	return rail.place(rail.nearest(at)).distance_to(at)


# --- Getting on -----------------------------------------------------------


func test_a_rail_catches_whoever_jumps_onto_it() -> void:
	for high: float in [0.9, 1.6, 2.2]:
		var rail := _straight(0.0, high)
		var sim := await _somebody()
		sim.forward()
		sim.run(0.3)
		_check(not _rides(sim), "nobody rides on foot")
		sim.press_jump()
		_check(sim.run_until(func() -> bool: return _rides(sim), 1.0), "caught %.1f m above the floor" % high)
		_check(sim.count(Event.RAIL) == 1, "once")
		sim.run(0.3)
		_check(_off(rail, sim.s.position) < 0.01, "the feet are on it after a moment (%.2f m)" % _off(rail, sim.s.position))
		rail.free()


func test_nobody_reaches_a_high_rail_from_the_floor() -> void:
	_straight(0.0, 2.6)
	var sim := await _somebody()
	sim.forward()
	sim.run(0.2)
	sim.press_jump()
	sim.run(1.0)
	_check(sim.count(Event.RAIL) == 0, "it stays out of reach")


## Nobody may see somebody jump from one place to another.
func test_it_draws_you_in_gently() -> void:
	var rail := _straight()
	var sim := await _somebody()
	for off: Vector3 in [Vector3(0, -0.8, 0.7), Vector3(0, 0.3, -0.7)]:
		sim.at(rail.place(4.0) + off)
		sim.s.velocity = Vector3(12, 0, 0)
		var farthest := 0.0
		for i in 60:
			var before := sim.s.position
			sim.tick()
			farthest = maxf(farthest, before.distance_to(sim.s.position))
		_check(_rides(sim) and farthest < 0.25, "never further than %.2f m in a tick" % farthest)


func test_you_ride_the_way_you_came() -> void:
	var rail := _straight()
	var sim := await _somebody()
	for case: Array in [
		# velocity, where they look in degrees, which way they ride
		[Vector3(9, 0, 2), 90.0, 1.0],
		[Vector3(-9, 0, 2), -90.0, -1.0],
		[Vector3(0, 0, 9), -90.0, 1.0],
		[Vector3(0, 0, 9), 90.0, -1.0],
		[Vector3.ZERO, 90.0, -1.0],
	]:
		sim.at(rail.place(14.0), case[1])
		sim.s.velocity = case[0]
		sim.run(0.3)
		_check(_rides(sim) and sim.s.velocity.x * case[2] > 10.0, "%v and looking to %d leads to %v" % [case[0], case[1], sim.s.velocity])


func test_whoever_holds_the_key_to_slide_passes_through() -> void:
	var rail := _straight()
	var sim := await _somebody()
	sim.at(rail.place(6.0) + Vector3.UP)
	sim.hold_slide()
	sim.s.velocity = Vector3(9, 0, 0)
	sim.run(1.0)
	_check(sim.count(Event.RAIL) == 0 and sim.grounded(), "down on the floor")


# --- The ride -------------------------------------------------------------


func test_it_pulls_you_along_and_around_its_bends() -> void:
	var rail := _rail([Vector3(2, 1.6, 0), Vector3(14, 1.6, 0), Vector3(22, 3, 8), Vector3(14, 4, 16), Vector3(2, 2, 16)])
	var sim := await _riding(rail)
	sim.run(0.5)
	var before := sim.s.position
	var turned := 0.0
	while _rides(sim) and sim.time < 5.0:
		sim.tick()
		var step := before.distance_to(sim.s.position)
		_check(not _rides(sim) or absf(step - sim.s.velocity.length() * TICK) < 0.02, "it goes as fast as it says")
		_check(not _rides(sim) or _off(rail, sim.s.position) < 0.02, "always on it")
		before = sim.s.position
		turned = maxf(turned, sim.s.velocity.normalized().z)
	_check(turned > 0.9, "it went around the bend")
	_check(sim.time < rail.length / 16.0, "%.0f m in %.1f s" % [rail.length, sim.time])


func test_nobody_is_slower_than_the_rail() -> void:
	var tuning := MoveTuning.new()
	var sim := await _riding(_straight())
	sim.run(0.4)
	_near(sim.speed(), tuning.rail_speed, 0.1, "speed on the flat")
	sim = await _riding(_straight(), 2.0, Vector3(21, 0, 0))
	sim.run(0.5)
	_check(sim.speed() > 20.0, "whoever is faster stays faster (%.1f)" % sim.speed())


func test_downhill_is_faster_and_uphill_never_stops() -> void:
	var down := await _riding(_straight(-10.0, 13.0))
	down.run(1.0)
	_check(down.s.velocity.length() > 19.0, "%.1f m/s downhill" % down.s.velocity.length())
	_check(down.s.velocity.length() < 22.5, "but not without limit")
	var up := await _riding(_straight(10.0))
	up.run(1.0)
	_check(up.s.velocity.length() > 16.0, "%.1f m/s uphill" % up.s.velocity.length())


func test_a_loop_goes_on_and_on() -> void:
	var rail := _rail([Vector3(4, 2, -8), Vector3(16, 2, -8), Vector3(16, 2, 8), Vector3(4, 2, 8)], true)
	for velocity: Vector3 in [Vector3(9, 0, 0), Vector3(-9, 0, 0)]:
		var sim := await _riding(rail, 1.0, velocity)
		sim.run(rail.length / 17.0 * 2.5)
		_check(_rides(sim), "still on it after more than two rounds")
		_check(_off(rail, sim.s.position) < 0.02, "and right on it")


## Whoever holds a key since before the ride can look around freely.
func test_only_a_new_key_against_the_ride_turns_you_around() -> void:
	var rail := _rail([Vector3(2, 2, 0), Vector3(40, 2, 0), Vector3(80, 2, 0)])
	var sim := await _riding(rail, 20.0)
	sim.forward()
	sim.run(0.2)
	sim.look_at_angle(90.0)
	sim.run(0.5)
	_check(sim.s.velocity.x > 16.0, "looking back with the old key held changes nothing")
	sim.forward(0.0)
	sim.run(0.1)
	_check(sim.s.velocity.x > 16.0, "nor does letting go of it")
	sim.forward()
	sim.run(0.9)
	_check(_rides(sim) and sim.s.velocity.x < -16.0, "pressing it anew leads back (%.1f)" % sim.s.velocity.x)
	sim.look_at_angle(-90.0)
	sim.run(0.3)
	_check(sim.s.velocity.x < -16.0, "and from then on they look around freely again")


func test_a_ride_gives_the_moves_in_the_air_back() -> void:
	var rail := _straight()
	var sim := await _somebody()
	sim.at(rail.place(4.0))
	sim.s.dashes_left = 0
	sim.s.kicks_left = 0
	sim.s.velocity = Vector3(9, 0, 0)
	sim.run(0.1)
	_check(sim.s.dashes_left == 1 and sim.s.kicks_left == 3, "like a landing does")


# --- Getting off ----------------------------------------------------------


func test_a_jump_leaves_it_with_all_the_speed() -> void:
	var sim := await _riding(_straight())
	sim.run(0.5)
	var before := sim.speed()
	sim.press_jump()
	sim.run(0.2)
	_check(sim.s.mode == Mode.AIR and sim.s.velocity.y > 2.0, "in the air")
	_near(sim.speed(), before, 0.2, "speed")
	_check(sim.run_until(func() -> bool: return _rides(sim), 1.0), "and it catches them again when they come down")


func test_a_key_to_the_side_takes_the_jump_there() -> void:
	for side: float in [-1.0, 1.0]:
		var sim := await _riding(_straight())
		sim.run(0.5)
		sim.cmd.move = Vector2(side, 0.0)
		sim.press_jump()
		sim.run_until(func() -> bool: return sim.grounded(), 2.0)
		var aside := (sim.s.position.z - _origin().z) * side
		_check(aside > 2.0 and sim.count(Event.RAIL) == 1, "%.1f m to the side" % aside)


func test_the_key_to_slide_lets_you_fall_and_go_on_sliding() -> void:
	var sim := await _riding(_straight(0.0, 2.0))
	sim.run(0.5)
	sim.hold_slide()
	sim.tick()
	_check(sim.s.mode == Mode.AIR and sim.s.velocity.y < 0.0, "falling")
	sim.run_until(func() -> bool: return sim.grounded(), 1.0)
	sim.run(0.05)
	_check(sim.s.mode == Mode.SLIDE and sim.speed() > 15.0, "sliding on at %.1f m/s" % sim.speed())


func test_at_its_end_you_fly_on() -> void:
	var sim := await _riding(_rail([Vector3(2, 1.6, 0), Vector3(16, 1.6, 0), Vector3(24, 4, 0)]))
	_check(sim.run_until(func() -> bool: return not _rides(sim), 3.0), "over")
	_check(sim.s.velocity.y > 2.0 and sim.s.velocity.length() > 16.0, "thrown up and on, %v" % sim.s.velocity)


func test_a_jump_right_at_the_end_is_an_edge_boost() -> void:
	for late: float in [-0.03, 0.03]:
		var sim := await _riding(_straight())
		var rail := sim.mover._rails[sim.s.rail]
		if late < 0.0:
			sim.run_until(func() -> bool: return (rail.length - sim.s.rail_at) / sim.speed() < -late, 3.0)
		else:
			sim.run_until(func() -> bool: return not _rides(sim), 3.0)
			sim.run(late)
		var before := sim.speed()
		sim.press_jump()
		sim.run(0.05)
		_check(sim.edge_gain() > 1.0 and sim.speed() > before + 1.0, "%.2f s off the end it adds %.1f m/s" % [late, sim.edge_gain()])


func test_something_in_the_way_throws_you_off() -> void:
	var rail := _straight()
	_block(Vector3(16, 3, 0), Vector3(1, 6, 6))
	var sim := await _riding(rail)
	sim.run(1.5)
	_check(not _rides(sim) and sim.s.position.x < _origin().x + 15.2, "stopped in front of it")


func test_only_a_hard_push_tears_you_off() -> void:
	var sim := await _riding(_straight())
	sim.run(0.2)
	sim.mover.shove(sim.s, Vector3(0, 0, 2))
	sim.run(0.1)
	_check(_rides(sim), "a small one does not")
	sim.mover.shove(sim.s, Vector3(0, 4, 8))
	sim.run(0.1)
	_check(not _rides(sim) and sim.s.velocity.z > 5.0, "a blast does")


func test_a_dash_leaves_it() -> void:
	var rail := _straight()
	var sim := await _riding(rail)
	sim.run(0.5)
	sim.cmd.move = Vector2(1, 0)
	sim.press_dash()
	sim.run(0.3)
	_check(not _rides(sim) and sim.s.position.z > 4.0, "off to the side")


# --- For others -----------------------------------------------------------


func test_a_snapshot_tells_who_rides() -> void:
	var sim := await _riding(_straight())
	sim.run(0.3)
	var made := Snapshot.new()
	made.mode = sim.s.mode
	made.velocity = sim.s.velocity
	made.normal = Vector3.ZERO
	var read := Snapshot.from_bytes(made.to_bytes())
	_check(read != null and read.mode == Mode.RAIL, "it survives the way")


## A fighter who has just got onto a long rail, as others see them.
func _rider() -> Dummy:
	await _empty_floor()
	_rail_here([Vector3(-90, 2, 0), Vector3(0, 2, 0), Vector3(90, 2, 0)])
	_shooter = _fighter(Vector3(-85, 2, 0))
	await _wait(0.1)
	_check(_shooter.state.mode == Mode.RAIL, "a fighter rides, too")
	return _shooter


func test_you_stand_on_the_pipe_with_both_feet() -> void:
	var rider := await _rider()
	for turned in range(0, 360, 45):
		if rider.position.x > 60.0:
			rider.state.velocity.x = -17.0
		rider.yaw = deg_to_rad(turned)
		await _wait(0.4)
		for foot: Vector3 in rider.get_node("Body")._pose.feet:
			var there := foot.rotated(Vector3.UP, rider.yaw)
			_check(absf(there.z) < 0.03 and absf(there.x) > 0.3 and there.y < 0.15, "looking to %d a foot is at %v" % [turned, there])


func test_a_ride_can_be_heard_and_seen() -> void:
	var rider := await _rider()
	var loop: AudioStreamPlayer3D = rider.get_node("Sounds/RailLoop")
	rider.quiet_for = 5.0
	await _wait(0.3)
	_check(loop.volume_linear > 0.1 and rider.quiet_for < 0.1, "it scrapes along")
	var sparks := stage.find_children("*", "CPUParticles3D", true, false).size() + tree.root.find_children("*", "CPUParticles3D", true, false).size()
	_check(sparks > 2, "%d bunches of sparks" % sparks)
	rider.jump()
	await _wait(0.2)
	_check(rider.state.mode == Mode.AIR and loop.volume_linear < 0.01, "and falls silent once they jump off")
