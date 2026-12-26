extends "res://tests/fight_case.gd"
## Gates that lead to another gate: moving through them, how that looks and whether the
## opponent can use them.

const SPEEDS := {walk = 9.0, hop = 14.0, slide = 16.0, dash = 9.0, fly = 21.0}


## The first gate stands ahead of the start and is walked through towards +x. Its partner
## is off to the side, turned by so many degrees.
func _gates(turned := 90.0, there := Vector3(-12, 0, 20), here := Vector3(10, 0, 0)) -> Array[ArenaGate]:
	var gates: Array[ArenaGate] = []
	for place: Array in [[here, 90.0], [there, 90.0 + turned]]:
		var gate := ArenaGate.new()
		gate.position = _origin() + place[0]
		gate.rotation_degrees.y = place[1]
		gates.append(gate)
	gates[0].partner = gates[1]
	gates[1].partner = gates[0]
	for gate in gates:
		stage.add_child(gate)
	return gates


func _is_through(sim: Sim) -> bool:
	return sim.count(Event.GATE) > 0


## Which way somebody goes who walks out of the far side of a gate.
func _out_of(gate: ArenaGate) -> Vector3:
	return gate.global_basis.z


func test_a_gate_leads_to_its_partner_and_you_keep_your_speed() -> void:
	for turned: float in [0.0, 90.0, 180.0, -37.0]:
		for way: String in SPEEDS:
			var sim := await _on_floor()
			var gates := _gates(turned)
			await _settle()
			sim.at(_origin() + Vector3(4, 0.01, 0.4))
			sim.run(0.1)
			sim.s.velocity = Vector3(SPEEDS[way], 0, 0)
			sim.forward()
			match way:
				"hop":
					sim.cmd.jump = true
				"slide":
					sim.hold_slide()
				"dash":
					sim.run(0.35)
					sim.press_dash()
				"fly":
					sim.s.velocity.y = 6.0
			var label := "%s, turned by %.0f" % [way, turned]
			var before := Vector3.ZERO
			while not _is_through(sim) and sim.time < 2.0:
				before = sim.s.velocity
				sim.tick()
			_check(sim.count(Event.GATE) == 1, "%s: it works" % label)
			_near(sim.speed(), Vector2(before.x, before.z).length(), 0.3, "%s: speed" % label)
			_near(sim.amount(Event.GATE), sim.s.lasting(sim.speed()), 0.3, "%s: the speed it tells" % label)
			var out := Vector3(sim.s.velocity.x, 0, sim.s.velocity.z).normalized()
			_check(out.dot(_out_of(gates[1])) > 0.99, "%s: straight out of the other one" % label)
			var beside := gates[1].to_local(sim.s.position)
			_between(beside.z, 0.0, 0.3, "%s: metres in front of it" % label)
			_near(beside.x, -0.4, 0.05, "%s: as far to the side as before" % label)
			sim.cmd.yaw += sim.s.turned
			sim.run(0.5)
			_check(sim.count(Event.GATE) == 1, "%s: once" % label)
			_check(gates[1].to_local(sim.s.position).z > 2.0, "%s: and it goes on from there" % label)


func test_a_gate_works_from_both_sides() -> void:
	var sim := await _on_floor()
	var gates := _gates()
	await _settle()
	sim.at(_origin() + Vector3(14, 0.01, 0), 90.0)
	sim.forward()
	_check(sim.run_until(func() -> bool: return _is_through(sim), 2.0), "from behind")
	_check(sim.s.velocity.normalized().dot(-_out_of(gates[1])) > 0.99, "and out of the back of the other one")


func test_turning_around_leads_back() -> void:
	var sim := await _on_floor()
	_gates()
	await _settle()
	sim.at(_origin() + Vector3(6, 0.01, 0))
	sim.forward()
	sim.run_until(func() -> bool: return _is_through(sim), 2.0)
	sim.cmd.yaw += sim.s.turned
	sim.run(0.05)
	sim.forward(-1.0)
	_check(sim.run_until(func() -> bool: return sim.count(Event.GATE) == 2, 1.0), "back through the gate")
	_near(sim.s.turned, 0.0, 0.001, "turned back as well")
	_near(sim.s.position.z, _origin().z, 0.1, "to where it began")
	_check(sim.s.position.x < _origin().x + 10.0, "on the side it came from")


## Imagined steps are bigger than real ones, and whoever just stands there must not
## flicker from one gate to the other.
func test_nobody_bounces_between_gates_or_gets_stuck() -> void:
	for hz: float in [30.0, 60.0, 120.0, 240.0]:
		for speed: float in [1.5, 3.0, 9.0, 22.0, 31.0]:
			var sim := await _on_floor()
			var gates := _gates(33.0)
			await _settle()
			sim.hz = hz
			sim.at(_origin() + Vector3(10.0 - speed * 0.1, 0.01, 0))
			sim.run_until(func() -> bool:
				sim.s.velocity = Vector3(speed, 0, 0)
				return _is_through(sim), 0.5)
			sim.s.velocity = Vector3.ZERO
			sim.run(0.5)
			_check(sim.count(Event.GATE) == 1, "%.0f Hz, %.1f m/s: %d times" % [hz, speed, sim.count(Event.GATE)])
			var stopped := sim.s.position
			sim.cmd.yaw += sim.s.turned
			sim.forward()
			sim.run(0.5)
			_check(sim.s.position.distance_to(stopped) > 2.0 and sim.count(Event.GATE) == 1,
					"%.0f Hz, %.1f m/s: walks on" % [hz, speed])
			_check(gates[1].to_local(sim.s.position).z > 2.0, "%.0f Hz, %.1f m/s: out of the gate" % [hz, speed])


func test_only_the_opening_leads_anywhere() -> void:
	for past: Vector3 in [Vector3(4, 0.01, 3.2), Vector3(4, 0.01, -3.2), Vector3(4, 6.5, 0)]:
		var sim := await _on_floor()
		_gates()
		await _settle()
		sim.at(_origin() + past)
		sim.s.velocity = Vector3(9, 0, 0)
		sim.forward()
		sim.run(1.2 if past.y < 1.0 else 0.6)
		_check(sim.count(Event.GATE) == 0, "from %v" % past)
	var sim := await _on_floor()
	_gates()
	await _settle()
	sim.at(_origin() + Vector3(4, 0.01, 2.05))
	sim.forward()
	sim.run(1.5)
	_check(sim.count(Event.GATE) == 0 and sim.s.position.x < _origin().x + 10.0, "a post is solid")


func test_a_gate_leaves_the_wall_behind() -> void:
	var sim := await _along_a_wall(0.0, 50.6)
	_gates(180.0, Vector3(-20, 0, 12), Vector3(10, 0, -0.9))
	await _settle()
	sim.at(_origin() + Vector3(-6, 0.01, -0.4))
	_check(_start_wall_run(sim, 11.0), "runs on the wall")
	var ran := [false]
	sim.run_until(func() -> bool:
		if not _is_through(sim):
			ran[0] = sim.s.mode == Mode.WALL_RUN
		return _is_through(sim), 3.0)
	_check(ran[0], "up to the gate")
	_check(_is_through(sim) and sim.s.mode == Mode.AIR, "in the air on the other side")
	sim.press_jump()
	sim.run(0.05)
	_check(sim.count(Event.KICK) == 0, "with no wall to kick off")


func test_a_dash_goes_on_the_way_the_gate_turns_it() -> void:
	var sim := await _on_floor()
	var gates := _gates(90.0)
	await _settle()
	sim.at(_origin() + Vector3(8.5, 0.01, 0))
	sim.press_dash()
	_check(sim.run_until(func() -> bool: return _is_through(sim), 0.3), "through it")
	_check(sim.s.dash_left > 0.0, "still dashing")
	sim.run(0.2)
	var end := gates[1].to_local(sim.s.position)
	_between(end.z, 2.5, 5.5, "metres past the other one")
	_near(end.x, 0.0, 0.2, "straight on")


## A shot goes on straight behind the gate, as if there was nothing.
func test_shots_do_not_take_a_gate() -> void:
	await _empty_floor()
	_gates()
	await _settle()
	var shooter := _fighter(Vector3(4, 0, 0))
	var behind := _fighter(Vector3(16, 0, 0))
	var there := _fighter(Vector3(-12, 0, 24))
	await _physics_ticks(4)
	shooter.look_at_point(behind.middle())
	shooter.hold_fire()
	await _wait(0.3)
	_check(behind.health < 100.0, "hits who stands behind it")
	_check(there.health == 100.0, "and nobody at the other one")


# --- What it looks like ---------------------------------------------------


func test_you_look_out_of_a_gate_the_way_you_looked_in() -> void:
	await _empty_floor()
	var gates := _gates(90.0)
	await _settle()
	var fighter := _fighter(Vector3(8, 0, 0))
	var turns: Array[float] = []
	fighter.passed_gate.connect(func(turn: float) -> void: turns.append(turn))
	await _physics_ticks(4)
	fighter.yaw = deg_to_rad(-70.0)
	fighter.pitch = 0.2
	for i in 60:
		if turns:
			break
		fighter.state.velocity = Vector3(9, 0, 0)
		await tree.physics_frame
	_check(turns.size() == 1, "once")
	_near(fighter.yaw, deg_to_rad(20.0), 0.01, "where it looks")
	_near(fighter.pitch, 0.2, 0.01, "and how far up")
	_check(gates[1].to_local(fighter.position).z > 0.0, "it stands at the other one")
	_check(gates[0].is_reacting() and gates[1].is_reacting(), "both flash")


func test_nobody_is_drawn_on_the_way_from_gate_to_gate() -> void:
	var playback := Playback.new()
	var near := Vector3(10, 0, 0)
	var far := Vector3(-40, 0, 60)
	var time := 0.0
	var seen := 0
	for i in 120:
		if i % 2 == 0:
			var made := Snapshot.new()
			made.time = time
			made.mode = Mode.GROUND
			made.is_beyond = i >= 60
			made.position = far + Vector3((i - 60) * 0.1, 0, 0) if i >= 60 else near + Vector3((i - 60) * 0.1, 0, 0)
			made.velocity = Vector3(12, 0, 0)
			playback.add(Snapshot.from_bytes(made.to_bytes()))
		time += TICK
		var now := playback.step(TICK)
		if now:
			var away := minf(now.position.distance_to(near), now.position.distance_to(far))
			_check(away < 7.0, "seen at %v" % now.position)
			seen += 1
	_check(seen > 100, "seen %d times" % seen)


func test_a_snapshot_tells_which_side_of_a_gate_they_are_on() -> void:
	for beyond: bool in [false, true]:
		var made := Snapshot.new()
		made.is_beyond = beyond
		made.revealed = true
		made.down = true
		made.away = true
		made.low = true
		made.mode = Mode.SLIDE
		var bytes := made.to_bytes()
		_check(bytes.size() == Snapshot.SIZE, "as small as before")
		var read := Snapshot.from_bytes(bytes)
		_check(read.is_beyond == beyond and read.revealed and read.down and read.away and read.low
				and read.mode == Mode.SLIDE, "beyond a gate: %s" % beyond)


func test_a_friend_comes_out_of_a_gate_without_flying_there() -> void:
	await _empty_floor()
	_gates()
	await _settle()
	var friend: Node3D = FIGHTER.instantiate()
	friend.set_script(load("res://scripts/online/friend.gd"))
	_enter(friend, Vector3.ZERO)
	var passed: Array[float] = []
	friend.passed_gate.connect(func(turn: float) -> void: passed.append(turn))
	var here := _origin() + Vector3(9, 0, 0)
	var there := _origin() + Vector3(-12, 0, 20)
	for i in 60:
		var made := Snapshot.new()
		made.time = i * TICK
		made.life = 1
		made.mode = Mode.GROUND
		made.is_beyond = i >= 30
		made.position = there if i >= 30 else here
		made.yaw = PI if i >= 30 else PI * 0.5
		friend.playback.add(made)
		await tree.physics_frame
		var seen: Vector3 = friend.position
		_check(friend.life < 0 or minf(seen.distance_to(here), seen.distance_to(there)) < 0.5, "at %v" % seen)
	_check(passed.size() == 1, "went through %d gates" % passed.size())
	if passed:
		_near(passed[0], PI * 0.5, 0.01, "turned by that much")


# --- Finding the way ------------------------------------------------------


## Two rows of spots far apart, with a gate at the end of each.
func _paths_with_a_gate(gates: Array[ArenaGate]) -> ArenaPaths:
	var paths := ArenaPaths.new()
	for row in 2:
		for i in 12:
			paths.spots.append(gates[row].to_global(Vector3(0, 0, (i - 11.0) * 1.5 - 0.8 if row == 0 else i * 1.5 + 0.8)))
	paths.prepare()
	for row in 2:
		for i in 11:
			paths.add_link(row * 12 + i, row * 12 + i + 1, ArenaPaths.Way.WALK)
	paths.add_link(11, 12, ArenaPaths.Way.GATE, gates[1].way_through() * paths.spots[12])
	paths.prepare()
	return paths


func test_a_way_through_a_gate_counts_as_short() -> void:
	await _on_floor()
	var gates := _gates(90.0, Vector3(-30, 0, 20))
	await _settle()
	var paths := _paths_with_a_gate(gates)
	_near(paths.length(0, 23), 11 * 1.5 * 2 + ArenaPaths.GATE_LENGTH, 0.1, "metres to the far end")
	_check(paths.find(0, 23).size() == 24, "all spots on the way")
	_check(paths.length(12, 11) == INF, "a link leads one way")
	paths = _with_detour(gates)
	_check(11 in paths.find(6, 20), "it takes the gate when that is shorter")
	_check(not 11 in paths.find(1, 23), "and goes on foot when not")


## The far ends are joined on foot as well, by a row of spots.
func _with_detour(gates: Array[ArenaGate]) -> ArenaPaths:
	var paths := _paths_with_a_gate(gates)
	var from := paths.spots[0]
	var to := paths.spots[23]
	var count := ceili(from.distance_to(to) / 1.5)
	var last := 0
	for i in range(1, count):
		paths.spots.append(from.lerp(to, float(i) / count))
	paths.prepare()
	for i in range(1, count):
		paths.add_link(last, 23 + i, ArenaPaths.Way.WALK)
		last = 23 + i
	paths.add_link(last, 23, ArenaPaths.Way.WALK)
	return paths


func test_the_opponent_walks_through_a_gate() -> void:
	var sim := await _on_floor()
	var gates := _gates(90.0, Vector3(-30, 0, 8))
	await _settle()
	var paths := _paths_with_a_gate(gates)
	var pilot := Pilot.new(tree.root.get_world_3d().space, paths)
	sim.at(paths.spots[0] + Vector3.UP * 0.01)
	_check(pilot.go_to(sim.s.position, 23), "there is a way")
	_check(sim.run_until(func() -> bool:
		pilot.follow(sim.s, sim.cmd, TICK)
		return pilot.has_arrived(), 6.0), "it gets there")
	_near(sim.s.position.distance_to(paths.spots[23]), 0.0, 1.0, "metres from the goal")
	_check(sim.count(Event.GATE) == 1, "through the gate")
	_check(sim.time < 4.6, "without stopping (%.1f s)" % sim.time)


## The way through begins some way in front of the gate, and other spots may be closer to it.
func test_the_opponent_does_not_turn_back_in_front_of_a_gate() -> void:
	for metres: float in [2.0, 1.5, 1.0, 0.5]:
		var sim := await _go_with_care(0, Vector3(0.5, 0.01, -metres))
		_check(sim.time < 1.6, "from %.1f m in front of it in %.1f s" % [metres, sim.time])
		_check(sim.count(Event.GATE) == 1, "through the gate, once")


## Whoever has just come out is still so close to the gate that the closest spot is on the
## other side.
func test_the_opponent_does_not_go_back_in_when_it_has_come_out() -> void:
	for metres: float in [0.02, 0.05, 0.3]:
		var sim := await _go_with_care(1, Vector3(-0.3, 0.01, metres))
		_check(sim.time < 1.2, "from %.2f m behind it in %.1f s" % [metres, sim.time])
		_check(sim.count(Event.GATE) == 0, "without the gate")


## It starts in front of or behind one of two gates, and does without any tricks. Its goal lies
## behind the second one.
func _go_with_care(which: int, place: Vector3) -> Sim:
	var sim := await _on_floor()
	var gates := _gates(90.0, Vector3(-30, 0, 8))
	await _settle()
	var paths := _paths_around(gates)
	var runner := Runner.new(tree.root.get_world_3d().space, sim.mover.tuning, paths)
	runner.ideas = 1
	runner.start_over(0.0)
	sim.at(gates[which].to_global(place))
	runner.go_to(paths.nearest(gates[1].to_global(Vector3(0, 0, 5.4))))
	while not runner.has_arrived(sim.s) and sim.time < 5.0:
		runner.follow(sim.s, sim.cmd, TICK)
		sim.tick()
	return sim


## Rows of spots on both sides of both gates and around them, as on the maps. No gate stands
## exactly in the middle between two of them.
func _paths_around(gates: Array[ArenaGate]) -> ArenaPaths:
	const EACH_SIDE := 12
	const COUNT := EACH_SIDE * 2
	var paths := ArenaPaths.new()
	for gate in gates:
		for x: float in [0.0, 4.0]:
			for i in COUNT:
				paths.spots.append(gate.to_global(Vector3(x, 0, (i - EACH_SIDE) * 1.5 + 0.8 + 0.1 * float(i >= EACH_SIDE))))
	paths.prepare()
	for which in gates.size():
		var first := which * COUNT * 2
		for i in COUNT - 1:
			# Between these two stands the gate.
			if i != EACH_SIDE - 1:
				paths.add_link(first + i, first + i + 1, ArenaPaths.Way.WALK)
			paths.add_link(first + COUNT + i, first + COUNT + i + 1, ArenaPaths.Way.WALK)
		for i: int in [EACH_SIDE - 3, EACH_SIDE + 2]:
			paths.add_link(first + i, first + COUNT + i, ArenaPaths.Way.WALK)
		var other := (1 - which) * COUNT * 2
		var way := gates[1 - which].way_through()
		for ends: Array in [[EACH_SIDE - 2, EACH_SIDE + 1], [EACH_SIDE + 1, EACH_SIDE - 2]]:
			paths.add_link(first + ends[0], other + ends[1], ArenaPaths.Way.GATE, way * paths.spots[other + ends[1]])
	paths.prepare()
	return paths


func test_a_good_opponent_plans_its_tricks_through_a_gate() -> void:
	var sim := await _on_floor()
	var gates := _gates(90.0, Vector3(-30, 0, 8))
	await _settle()
	var paths := _paths_around(gates)
	var start := gates[0].to_global(Vector3(0, 0.01, -17.0))
	var goal := paths.nearest(gates[1].to_global(Vector3(0, 0, 17.0)))
	# Which tricks it thinks of is up to chance.
	var tries := 5
	var once := 0
	var quickest := INF
	var slowest := 0.0
	var fastest := 0.0
	for luck in tries:
		seed(luck)
		var runner := Runner.new(tree.root.get_world_3d().space, sim.mover.tuning, paths)
		runner.start_over(-PI * 0.5)
		sim.at(start)
		runner.go_to(goal)
		while not runner.has_arrived(sim.s) and sim.time < 10.0:
			var turned := sim.s.turned
			runner.follow(sim.s, sim.cmd, TICK)
			sim.tick()
			runner.look = wrapf(runner.look + angle_difference(turned, sim.s.turned), -PI, PI)
			fastest = maxf(fastest, sim.speed())
		quickest = minf(quickest, sim.time)
		slowest = maxf(slowest, sim.time)
		once += int(sim.count(Event.GATE) == 1)
	_check(quickest < 3.5, "it gets there in %.1f s" % quickest)
	_check(slowest < 8.0, "or %.1f s, if it thinks of nothing better" % slowest)
	_check(once >= 3, "through the gate once in %d of %d tries" % [once, tries])
	_check(fastest > 11.0, "%.1f m/s at best" % fastest)


# --- Launch pads ----------------------------------------------------------


func _launch_pad(at: Vector3, throw: Vector3, flight: float) -> ArenaPad:
	var pad := ArenaPad.new()
	pad.kind = ArenaPad.Kind.LAUNCH
	pad.size = Vector2(3, 3)
	pad.throw = throw
	pad.flight = flight
	pad.position = _origin() + at
	stage.add_child(pad)
	return pad


func test_a_launch_pad_throws_everybody_to_the_same_place() -> void:
	for arrival: Array in [
		["walking", Vector3(-3, 0.01, 0), Vector3(9, 0, 0)],
		["fast and from the side", Vector3(0.4, 0.01, -5), Vector3(0, 0, 21)],
		["the other way", Vector3(6, 0.01, 0.5), Vector3(-14, 0, 0)],
		["from above", Vector3(0.5, 9, -0.7), Vector3.ZERO],
		["on and on", Vector3(6, 0.01, 0.5), Vector3(-9, 0, 0)],
	]:
		var sim := await _on_floor()
		_block(Vector3(24, 0, 8), Vector3(6, 5, 6))
		_launch_pad(Vector3.ZERO, Vector3(24, 5, 8), 1.4)
		await _settle()
		sim.at(_origin() + arrival[1])
		sim.s.velocity = arrival[2]
		sim.s.kicks_left = 0
		if arrival[2] != Vector3.ZERO:
			sim.cmd.yaw = atan2(-arrival[2].x, -arrival[2].z)
			sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.LAUNCH) > 0, 2.0), "%s: it works" % arrival[0])
		if arrival[0] != "on and on":
			sim.forward(0.0)
		_check(sim.s.kicks_left == sim.mover.tuning.wall_kicks, "%s: with all wall kicks" % arrival[0])
		var start := sim.time
		_check(sim.run_until(sim.grounded, 3.0), "%s: it lands" % arrival[0])
		_near(sim.time - start, 1.4, 0.05, "%s: seconds in the air" % arrival[0])
		var off := sim.s.position - (_origin() + Vector3(24, 5, 8))
		_check(off.length() < 0.4, "%s: %.2f m beside the goal" % [arrival[0], off.length()])
		_check(sim.count(Event.LAUNCH) == 1, "%s: once" % arrival[0])


func test_after_a_launch_only_new_keys_steer() -> void:
	var ends: Array[Vector3] = []
	for keys: Vector2 in [Vector2(0, 1), Vector2(0, 0), Vector2(0, -1)]:
		var sim := await _on_floor()
		_launch_pad(Vector3(4, 0, 0), Vector3(24, 0, 0), 1.3)
		await _settle()
		sim.at(_origin() + Vector3(0, 0.01, 0))
		sim.forward()
		sim.run_until(func() -> bool: return sim.count(Event.LAUNCH) > 0, 2.0)
		sim.run(0.2)
		sim.cmd.move = keys
		sim.run_until(sim.grounded, 3.0)
		ends.append(sim.s.position - _origin())
	_near(ends[0].distance_to(ends[1]), 0.0, 0.01, "metres between holding on and letting go")
	_check(ends[2].x < ends[0].x - 8.0, "and with the other key it lands %.1f m earlier" % (ends[0].x - ends[2].x))


func test_a_dash_or_a_dive_onto_a_launch_pad_changes_nothing() -> void:
	for dives: bool in [false, true]:
		var sim := await _on_floor()
		_launch_pad(Vector3(4, 0, 0), Vector3(0, 0, 24), 1.3)
		await _settle()
		sim.at(_origin() + Vector3(4 if dives else 1, 7 if dives else 0.01, 0))
		sim.run(0.05)
		if dives:
			sim.press_dive()
		else:
			sim.press_dash()
		_check(sim.run_until(func() -> bool: return sim.count(Event.LAUNCH) > 0, 2.0), "it works")
		sim.run_until(sim.grounded, 3.0)
		_near(sim.s.position.z - _origin().z, 24.0, 0.5, "metres to the side")
