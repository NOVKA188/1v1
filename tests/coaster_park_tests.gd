extends "res://tests/arena_case.gd"
## Checks the amusement park for a free for all: starts away from each other and from the
## sharks, no dead ends, rails that nothing blocks and that end above solid ground, and a
## cannon, mirrors and trampolines that lead where they should.

## The fence from above, all the way around.
const FENCE: PackedVector2Array = [
	Vector2(-27, -42), Vector2(27, -42), Vector2(42, -27), Vector2(42, 37),
	Vector2(37, 42), Vector2(-38, 42), Vector2(-42, 38), Vector2(-42, -27),
]
## The pool from above, without its corners, and the ship's deck in the middle of it.
const POOL := Rect2(21, -13.5, 18, 27)
const DECK := 1.4


func prepare() -> void:
	await _open("coaster_park")


# --- Layout ---------------------------------------------------------------


func test_spawns_are_solid_and_hidden_from_each_other() -> void:
	_check_the_starts()
	_check_the_starts_are_apart()


func test_there_are_enough_safe_starts_for_five() -> void:
	_check_the_starts_are_safe(6.0)


func test_a_duel_begins_fair() -> void:
	var there := _paths.nearest((_arena.get_node("BigHealth") as Node3D).global_position)
	var ways := _starts().map(func(start: Marker3D) -> float:
		return _paths.length(_paths.nearest(start.global_position), there))
	_near(ways[0], ways[1], 15.0, "metres to the big health from both starts")


func test_every_place_has_a_second_way_in_and_out() -> void:
	_check_every_place_has_a_second_way()


func test_only_a_few_see_across_the_whole_park() -> void:
	_check_the_views(15.0, 28.0, 65.0, 95.0)


func test_nobody_gets_over_the_fence() -> void:
	_check_nobody_gets_over(FENCE, true)


func test_every_health_pack_can_be_reached() -> void:
	var packs := tree.get_nodes_in_group(HealthPack.GROUP)
	_check(packs.size() == 9, "%d of them" % packs.size())
	for pack: HealthPack in packs:
		if pack.name != "BigHealth":
			var spot := _paths.spots[_paths.nearest(pack.global_position)]
			_check(spot.distance_to(pack.global_position) < 1.1, "%s has a place next to it" % pack.name)


## It would take longer to draw than all the rest.
func test_the_sky_never_changes() -> void:
	_check_the_sky_never_changes()


# --- Rails ----------------------------------------------------------------


func test_nothing_is_in_the_way_of_a_ride() -> void:
	for rail in _rails():
		for way: float in [1.0, -1.0]:
			var label := "%s, %s" % [rail.name, "forwards" if way > 0.0 else "backwards"]
			var sim := _rider(rail, 0.0 if way > 0.0 else rail.length, way)
			var gone := 0.0
			var slowest := INF
			while sim.s.mode == Mode.RAIL and gone < rail.length and sim.time < 30.0:
				sim.tick()
				gone += sim.s.velocity.length() / Sim.HZ
				slowest = minf(slowest, sim.s.velocity.length())
			_check(gone > rail.length - 1.0, "%s: it goes on for %.0f of %.0f m" % [label, gone, rail.length])
			_check(slowest > MoveTuning.new().rail_speed - 0.5, "%s: never slower than %.1f m/s" % [label, slowest])


func test_whoever_rides_off_an_end_lands_on_solid_ground() -> void:
	for rail in _rails():
		if rail.is_loop:
			continue
		for way: float in [1.0, -1.0]:
			for speed: float in [17.0, 22.0]:
				var sim := _rider(rail, rail.length - 1.0 if way > 0.0 else 1.0, way)
				sim.s.velocity = sim.s.velocity.normalized() * speed
				sim.run_until(func() -> bool: return sim.grounded() or _kills(sim), 3.0)
				_check(sim.grounded() and not _kills(sim), "%s at %.0f m/s ends at %v" % [rail.name, speed, sim.s.position])


## Wherever somebody waits for the ride, one jump is enough.
func test_a_jump_gets_you_onto_every_rail() -> void:
	for place: Array in [
		# rail, from there, towards
		["RailLoop", Vector3(-6, 1, -33.5), Vector3(2, 1, -30)], ["RailLoop", Vector3(6, 1, -33.5), Vector3(-2, 1, -30)],
		["RailLoop", Vector3(-31, 4.7, 30), Vector3(-26, 4.7, 27)], ["RailLoop", Vector3(-39, 3.6, -7), Vector3(-36.6, 3.6, 0)],
		["RailSpiral", Vector3(28, 7.2, -28), Vector3(29, 7.7, -32.2)], ["RailSpiral", Vector3(12.5, 0, -13), Vector3(17, 0, -19.6)],
		["RailSling", Vector3(9.5, 0, -13.5), Vector3(15.5, 0, -15.2)], ["RailSling", Vector3(9.5, 0, 13.5), Vector3(15.5, 0, 15.2)],
		["RailWave", Vector3(-10, 0, -17.6), Vector3(-15, 0, -15.6)], ["RailWave", Vector3(-11.6, 0, 16.4), Vector3(-16.5, 0, 13.4)],
	]:
		var sim := _player(place[1], place[2])
		sim.s.velocity = sim.cmd.dash_way() * 9.0
		sim.forward()
		var rail := _rail(place[0])
		sim.run_until(func() -> bool: return _flat(sim.s.position, place[1]) > _flat(place[1], place[2]) - 4.2, 1.0)
		sim.cmd.jump = true
		sim.run_until(func() -> bool: return sim.s.mode == Mode.RAIL, 1.2)
		_check(sim.s.mode == Mode.RAIL and _rails()[sim.s.rail] == rail, "from %v onto %s" % [place[1], place[0]])


func test_the_ride_over_the_sharks_takes_the_big_health() -> void:
	var pack: HealthPack = _arena.get_node("BigHealth")
	var sling := _rail("RailSling")
	for way: float in [1.0, -1.0]:
		var sim := _rider(sling, 0.0 if way > 0.0 else sling.length, way)
		var closest := INF
		while sim.s.mode == Mode.RAIL and sim.time < 6.0:
			sim.tick()
			closest = minf(closest, sim.s.position.distance_to(pack.global_position))
		_check(closest < 0.4, "it passes at %.2f m" % closest)
	_check(_is_deadly_below(pack.global_position), "and whoever lets go there is lost")


# --- Ways up and across ---------------------------------------------------


func test_the_cannon_throws_everybody_onto_the_ship() -> void:
	var cannon: ArenaPad = _all("ArenaPad").filter(func(pad: Node) -> bool: return pad.name == "Cannon")[0]
	for run: Array in [
		# from, and how fast
		[Vector3(-22.5, 0, 0), 5.0], [Vector3(-17, 0, 4.5), 9.0], [Vector3(-17, 0, -5), 16.0], [Vector3(-12, 0, 0), 9.0],
	]:
		var sim := _player(run[0], cannon.global_position)
		sim.s.velocity = sim.cmd.dash_way() * run[1]
		sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.LAUNCH) > 0, 3.0), "from %v onto it" % run[0])
		# They go on holding the key they came with.
		sim.run_until(sim.grounded, 3.0)
		_near(sim.s.position.y, DECK, 0.1, "height of the landing")
		var off := sim.s.position.distance_to(cannon.landing())
		_check(off < 0.6, "from %v it ends %.1f m off" % [run[0], off])


func test_the_mirrors_lead_to_each_other() -> void:
	for gate: ArenaGate in _all("ArenaGate"):
		_check(gate.partner != gate and gate.partner.partner == gate, "%s has a partner" % gate.name)
		# Behind each of them stands a wall.
		var side := 1.0 if not _blocked(gate.to_global(Vector3(0, 1, 0.1)), gate.to_global(Vector3(0, 1, 2.0))) else -1.0
		var sim := _player(gate.to_global(Vector3(0, 0, side * 3.0)), gate.global_position)
		sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.GATE) > 0, 1.0), "%s leads through" % gate.name)
		var out := sim.s.position
		_check(out.distance_to(gate.partner.global_position) < 0.5, "%s: to the other one" % gate.name)
		sim.cmd.yaw += sim.s.turned
		sim.run(0.5)
		_check(sim.grounded() and sim.s.position.distance_to(out) > 2.5, "%s: and %.1f m on" % [gate.name, sim.s.position.distance_to(out)])


# --- Sharks ---------------------------------------------------------------


func test_whoever_runs_into_the_pool_is_eaten() -> void:
	var deaths := 0
	for step in 24:
		for side: Array in [
			# from there, over this edge
			[Vector3(POOL.position.x, 0, lerpf(-9.5, 9.5, step / 23.0)), Vector3.RIGHT],
			[Vector3(POOL.end.x, 0, lerpf(-9.5, 9.5, step / 23.0)), Vector3.LEFT],
			[Vector3(lerpf(25.0, 35.0, step / 23.0), 0, POOL.position.y), Vector3.BACK],
			[Vector3(lerpf(25.0, 35.0, step / 23.0), 0, POOL.end.y), Vector3.FORWARD],
		]:
			var sim := _player(side[0] - side[1] * 0.8, side[0] + side[1] * 50.0)
			sim.s.velocity = side[1] * 5.0
			sim.forward()
			sim.run(0.3)
			sim.forward(0.0)
			sim.run_until(func() -> bool: return _kills(sim) or sim.time > 1.0 and sim.grounded(), 3.0)
			deaths += int(_kills(sim) == Kind.SHARKS)
			# Some are held by a railing, or come down on the gangplank or a buoy.
			_check(_kills(sim) == Kind.SHARKS or sim.grounded(), "from %v to %v" % [side[0], sim.s.position])
	_check(deaths > 50, "%d of them die" % deaths)


func test_a_dash_saves_whoever_runs_over_the_edge() -> void:
	for place: Array in [[Vector3(30, 0, -14.6), Vector3.BACK], [Vector3(30, 0, 14.6), Vector3.FORWARD]]:
		var sim := _player(place[0], place[0] + place[1] * 20.0)
		sim.forward()
		_check(sim.run_until(func() -> bool: return not sim.grounded(), 1.0), "over it")
		sim.run(0.1)
		_face(sim, place[0])
		sim.press_dash()
		sim.run(0.5)
		_check(sim.grounded() and sim.s.position.y > -0.1, "and back up from %v" % place[0])


func test_no_way_of_the_opponent_goes_through_the_water() -> void:
	_check_no_way_leads_into_death(4)


# --- The opponent ---------------------------------------------------------


func test_the_opponent_knows_the_park_as_it_is_now() -> void:
	_check(_paths.made_for == ArenaPaths.fingerprint(_arena), "it has changed, so run tools/write_paths.gd again")


func test_the_opponent_gets_everywhere_alive() -> void:
	_check_the_opponent_gets_everywhere_alive(20.0)


func test_the_opponent_rides_every_rail_in_both_directions() -> void:
	var rides := {}
	for i in range(0, _paths.links.size(), 3):
		if _paths.links[i + 2] == Way.RAIL:
			var aim := _paths.aim(_paths.links[i], _paths.links[i + 1])
			rides.get_or_add([int(aim.x), aim.z > aim.y], []).append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for number in _rails().size():
		for forwards: bool in [true, false]:
			var found: Array = rides.get([number, forwards], [])
			var label := "%s, %s" % [_rails()[number].name, "forwards" if forwards else "backwards"]
			_check(not found.is_empty(), "%s: %d rides" % [label, found.size()])
			for i in mini(found.size(), 4):
				var ride: int = found[rng.randi_range(0, found.size() - 1)]
				var from := _paths.spots[_paths.links[ride]]
				var to := _paths.links[ride + 1]
				var time := _travel(from, to, 25.0)
				_check(time < 25.0, "%s: from %v to %v in %.1f s" % [label, from, _paths.spots[to], time])


func test_a_good_opponent_does_not_fall_in_by_itself() -> void:
	_check_a_good_opponent_does_not_fall_in(Rect2(15, -20, 27, 40), 40.0)


# --- Chaos ----------------------------------------------------------------


func test_random_play_never_breaks_out_or_gets_stuck() -> void:
	for seed_value in 14:
		_play_randomly(seed_value, 25.0, _spawns()[seed_value].global_position)


func _is_inside(at: Vector3) -> bool:
	return (at.is_finite() and at.y < 33.0 and at.y > -4.0 and _is_away_from(FENCE, at, true)
			and Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), FENCE))


# --- Helpers --------------------------------------------------------------


func _rails() -> Array[ArenaRail]:
	return ArenaRail.in_space(tree.root.get_world_3d().space)


func _rail(title: String) -> ArenaRail:
	return _arena.get_node(title)


## Somebody who already rides, with no key held.
func _rider(rail: ArenaRail, at: float, way: float) -> Sim:
	var sim := Sim.new(tree.root.get_world_3d().space, MoveTuning.new())
	sim.at(rail.place(at))
	sim.s.mode = Mode.RAIL
	sim.s.rail = _rails().find(rail)
	sim.s.rail_at = at
	sim.s.velocity = rail.way(at) * way * MoveTuning.new().rail_speed
	return sim


static func _flat(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x, from.z).distance_to(Vector2(to.x, to.z))
