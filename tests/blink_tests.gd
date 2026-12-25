extends "res://tests/fight_case.gd"
## The jump ahead of the ability Blink: how far it goes, what stops it and what you keep.

const FAR := 9.0


func _blink(sim: Sim, degrees := 0.0) -> Vector3:
	var from := sim.s.position
	sim.mover.blink(sim.s, Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees)), FAR)
	return sim.s.position - from


func test_it_takes_you_far_at_once_and_you_go_on_that_way() -> void:
	var sim := await _on_floor()
	for speed: float in [0.0, 9.0, 16.0]:
		for degrees: float in [0.0, 90.0, 180.0]:
			sim.at(_origin() + Vector3(0, 0.01, 0))
			sim.run(0.1)
			sim.s.velocity = Vector3(speed, 0, 0)
			var way := _blink(sim, degrees)
			_near(way.length(), FAR, 0.05, "metres at %.0f m/s, turned by %.0f" % [speed, degrees])
			_near(sim.speed(), maxf(speed, sim.mover.tuning.run_speed), 0.05, "speed after it")
			_check(sim.s.velocity.normalized().dot(way.normalized()) > 0.999, "goes on that way")
			_check(sim.s.on_ground() and absf(way.y) < 0.02, "stays on the ground")


func test_in_the_air_it_takes_the_fall_away_but_not_the_rise() -> void:
	var sim := await _high_up()
	for up: float in [-20.0, 0.0, 6.0]:
		sim.at(_origin() + Vector3.UP * 60.0)
		sim.s.velocity = Vector3(12, up, 0)
		var way := _blink(sim)
		_near(way.x, FAR, 0.05, "metres while going up at %.0f m/s" % up)
		_near(way.y, 0.0, 0.01, "metres up or down")
		_near(sim.s.velocity.y, maxf(up, 0.0), 0.01, "speed upwards after it")
		_near(sim.speed(), 12.0, 0.05, "speed over the ground")


func test_out_of_a_slide_you_slide_on() -> void:
	var sim := await _on_floor()
	sim.s.velocity = Vector3(15, 0, 0)
	sim.hold_slide()
	sim.run(0.05)
	var speed := sim.speed()
	_near(_blink(sim).length(), FAR, 0.05, "metres")
	sim.tick()
	_check(sim.s.mode == Mode.SLIDE and sim.s.low, "still sliding")
	_near(sim.speed(), speed, 0.5, "speed")


func test_walls_stop_it_however_thin_they_are() -> void:
	for thick: float in [0.02, 0.5]:
		for degrees: float in [0.0, 20.0, 45.0, -60.0]:
			var sim := await _on_floor()
			_block(Vector3(5, 0, 0), Vector3(thick, 6, 60), ArenaBlock.Shape.BOX, degrees)
			await _settle()
			sim.at(_origin() + Vector3(0, 0.01, 0))
			sim.run(0.1)
			sim.s.velocity = Vector3(9, 0, 0)
			_blink(sim)
			var there := (sim.s.position - _origin() - Vector3(5, 0, 0)).rotated(Vector3.UP, -deg_to_rad(degrees))
			_between(-there.x, thick * 0.5 + PlayerMover.RADIUS - 0.01, 2.0 if degrees == 0.0 else 5.0, "metres to a wall of %.2f m, turned by %.0f" % [thick, degrees])


func test_it_slips_along_a_wall_that_is_nearly_beside_you() -> void:
	var sim := await _along_a_wall()
	sim.run(0.1)
	sim.s.velocity = Vector3(12, 0, 0)
	var way := _blink(sim, 15.0)
	_between(way.x, FAR * 0.85, FAR, "metres along it")
	_check(sim.speed() > 11.0, "with %.1f of 12 m/s" % sim.speed())


func test_it_goes_over_gaps_and_steps_and_up_ramps() -> void:
	var sim := await _on_floor()
	_block(Vector3(-1, 4, 0), Vector3(6, 1, 6))
	_block(Vector3(9.5, 4, 0), Vector3(5, 1, 6))
	await _settle()
	sim.at(_origin() + Vector3(1, 5.01, 0))
	sim.run(0.1)
	_near(_blink(sim).x, FAR, 0.05, "metres over a gap")
	sim.run(0.1)
	_check(sim.s.on_ground() and sim.s.position.y > 4.9, "and stands on the other side")

	sim = await _on_floor()
	_block(Vector3(5, 0, 0), Vector3(6, 0.4, 6))
	await _settle()
	sim.at(_origin() + Vector3(0, 0.01, 0))
	sim.run(0.1)
	_between(_blink(sim).x, FAR - 0.5, FAR + 0.05, "metres over a step")


func test_from_a_wall_it_never_goes_into_it() -> void:
	var sim := await _along_a_wall()
	sim.at(_origin() + Vector3(-30, 3, -0.9))
	sim.cmd.latch = true
	_check(sim.run_until(func() -> bool: return sim.s.mode == Mode.LATCH, 0.5), "hangs on the wall")
	# The wall is to the left of the way ahead.
	var way := _blink(sim, 45.0)
	_check(sim.s.mode == Mode.AIR, "lets go")
	_between(way.x, FAR * 0.95, FAR + 0.05, "metres along it")
	_near(way.z, 0.0, 0.05, "metres into it")


func test_a_gate_on_the_way_leads_to_its_partner() -> void:
	var sim := await _on_floor()
	var gates: Array[ArenaGate] = []
	for place: Array in [[Vector3(4, 0, 0), 90.0], [Vector3(-12, 0, 20), 180.0]]:
		var gate := ArenaGate.new()
		gate.position = _origin() + place[0]
		gate.rotation_degrees.y = place[1]
		gates.append(gate)
	gates[0].partner = gates[1]
	gates[1].partner = gates[0]
	for gate in gates:
		stage.add_child(gate)
	await _settle()
	sim.at(_origin() + Vector3(0, 0.01, 0))
	sim.run(0.1)
	var before := sim.s.gates
	_blink(sim)
	var out := gates[1].global_basis.z
	var past := (sim.s.position - gates[1].global_position).dot(out)
	_near(past, FAR - 4.0, 0.4, "metres behind the other gate")
	_check(sim.s.velocity.normalized().dot(out) > 0.99, "and goes on out of it")
	_near(sim.speed(), sim.mover.tuning.run_speed, 0.1, "speed")
	_check((sim.s.gates - before) % 2 == 1, "the pictures still tell that it is another place")


func test_others_see_a_jump_and_nobody_sliding_there() -> void:
	var sim := await _on_floor()
	var before := sim.s.gates
	_blink(sim)
	_check((sim.s.gates - before) % 2 == 1, "the pictures tell that it is another place")
	_check(sim.count(Event.BLINK) == 1, "and everybody hears of it")
	_near(sim.amount(Event.BLINK), FAR, 0.05, "with how far it was")
