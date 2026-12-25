extends "res://tests/arena_case.gd"
## Checks the town for a free for all: starts away from each other and from danger, no dead
## ends, gates and drums that lead where they should, and places that kill who falls in.

const Kind := DeadlyPlace.Kind
const Way := ArenaPaths.Way
const TICK := 1.0 / Sim.HZ
## The town wall from above, all the way around to where it is missing.
const WALL: PackedVector2Array = [
	Vector2(-45, 22.5), Vector2(-45, -16.5), Vector2(-37.5, -24), Vector2(-37.5, -45), Vector2(33, -45),
	Vector2(45, -33), Vector2(45, 31.5), Vector2(34.5, 42), Vector2(-18, 42),
]
## There the ground ends high above the clouds.
const CLIFF: PackedVector2Array = [
	Vector2(-43, 22.5), Vector2(-33, 22.5), Vector2(-30.6, 21), Vector2(-27, 21), Vector2(-18, 30),
	Vector2(-20.5, 33), Vector2(-22.5, 37.5), Vector2(-19.5, 41.5),
]
## The first and the second floor of the pagoda.
const FIRST := 6.0
const SECOND := 11.4


func prepare() -> void:
	await _open("temple_town")


# --- Layout ---------------------------------------------------------------


func test_spawns_are_solid_and_hidden_from_each_other() -> void:
	_check_the_starts()
	for spawn: Node3D in _spawns():
		var nearest := INF
		var is_seen := false
		for other: Node3D in _spawns():
			var apart := spawn.global_position.distance_to(other.global_position)
			if other != spawn and apart < nearest:
				nearest = apart
				is_seen = not _blocked(spawn.global_position + EYES, other.global_position + EYES)
		_check(nearest > (20.0 if is_seen else 10.0), "%s: the next one is %.1f m away" % [spawn.name, nearest])


func test_there_are_enough_safe_starts_for_five() -> void:
	_check(_spawns().size() >= 14, "%d of them" % _spawns().size())
	for spawn: Node3D in _spawns():
		_check(_metres_to_death(spawn.global_position, 9.0) >= 9.0, "%s is far from every deadly place" % spawn.name)
		for thing: Node3D in _all("ArenaGate") + _all("ArenaPad"):
			_check(spawn.global_position.distance_to(thing.global_position) > 4.0, "%s is not on %s" % [spawn.name, thing.name])
		var ways_out := 0
		for turn in 8:
			var sim := _player(spawn.global_position, spawn.global_position + _towards(turn / 8.0))
			sim.forward()
			sim.run(0.7)
			ways_out += int(sim.s.position.distance_to(spawn.global_position) > 4.0)
		_check(ways_out >= 3, "%s: %d of 8 ways are free" % [spawn.name, ways_out])


func test_a_duel_begins_fair() -> void:
	for pack: String in ["BigHealth", "Treasure"]:
		var there := _paths.nearest((_arena.get_node(pack) as Node3D).global_position)
		var ways := _starts().map(func(start: Marker3D) -> float:
			return _paths.length(_paths.nearest(start.global_position), there))
		_near(ways[0], ways[1], 15.0, "metres to %s from both starts" % pack)


func test_every_place_has_a_second_way_in_and_out() -> void:
	_check_every_place_has_a_second_way()


func test_only_a_few_see_across_the_whole_town() -> void:
	_check_the_views(15.0, 28.0, 70.0, 100.0)


func test_nobody_gets_over_the_town_wall() -> void:
	for i in WALL.size() - 1:
		var along := WALL[i].direction_to(WALL[i + 1])
		var out := Vector3(along.y, 0, -along.x)
		for metres in range(2, int(WALL[i].distance_to(WALL[i + 1])), 4):
			var foot := WALL[i] + along * metres
			var wall := Vector3(foot.x, 0, foot.y)
			var sim := _player(wall - out * 6.0 + Vector3.UP * 14.0, wall + out * 100.0)
			sim.s.velocity = out * 14.0
			sim.forward()
			sim.run(1.5)
			_check(_is_inside(sim.s.position), "somebody is out at %v" % sim.s.position)


func test_every_health_pack_can_be_reached() -> void:
	var packs := tree.get_nodes_in_group(HealthPack.GROUP)
	_check(packs.size() == 9, "%d of them" % packs.size())
	for pack: HealthPack in packs:
		var spot := _paths.spots[_paths.nearest(pack.global_position)]
		_check(spot.distance_to(pack.global_position) < 1.1, "%s has a place next to it" % pack.name)


# --- Ways up and across ---------------------------------------------------


## It would take longer to draw than all the rest.
func test_the_sky_never_changes() -> void:
	var sky: Sky = _arena.find_children("*", "WorldEnvironment", true, false)[0].environment.sky
	var code: String = sky.sky_material.shader.code
	for word: String in ["TIME", "POSITION", "LIGHT0"]:
		_check(RegEx.create_from_string("(?m)^[^/]*\\b%s\\b" % word).search(code) == null, "it has nothing to do with %s" % word)


func test_drums_lead_up_to_the_roofs() -> void:
	for route: Array in [
		# from, over this drum, to, height there
		["DrumPagodaLow", Vector3(-4, 1.2, 0), Vector3(3, 6, 0), FIRST],
		["DrumPagodaHigh", Vector3(0, 6, 5.8), Vector3(0, 11.4, -0.5), SECOND],
	]:
		var drum: Node3D = _all("ArenaPad").filter(func(pad: Node) -> bool: return pad.name == route[0])[0]
		var sim := _player(route[1], drum.global_position)
		sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 0, 2.0), "steps on %s" % drum.name)
		sim.run_until(func() -> bool:
			_steer_to(sim, route[2])
			return sim.grounded(), 3.0)
		_near(sim.s.position.y, route[3], 0.5, "height reached from %s" % drum.name)


func test_the_big_drum_throws_everybody_onto_the_pagoda() -> void:
	var drum := _the_big_drum()
	for run: Array in [
		# from, and how fast
		[Vector3(20, 0, 27), 5.0], [Vector3(20, 0, 28), 9.0], [Vector3(20, 0, 26), 16.0], [Vector3(35.6, 0, 27), 9.0],
	]:
		var sim := _player(run[0], drum.global_position)
		sim.s.velocity = sim.cmd.dash_way() * run[1]
		sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.LAUNCH) > 0, 3.0), "from %v onto it" % run[0])
		# They go on holding the key they came with.
		sim.run_until(sim.grounded, 3.0)
		_near(sim.s.position.y, FIRST, 0.1, "height of the landing")
		var off := sim.s.position.distance_to(drum.landing())
		_check(off < 0.5, "from %v it ends %.1f m off" % [run[0], off])


func test_gates_come_in_pairs_with_room_behind_them() -> void:
	var gates := _all("ArenaGate")
	_check(gates.size() == 4, "%d of them" % gates.size())
	for gate: ArenaGate in gates:
		_check(gate.partner != gate and gate.partner.partner == gate, "%s has a partner" % gate.name)
		for other: ArenaGate in gates:
			_check((gate.color == other.color) == (other == gate or other == gate.partner), "%s and %s: colours" % [gate.name, other.name])
		for side: float in [-1.0, 1.0]:
			var label := "%s from side %d" % [gate.name, side]
			var sim := _player(gate.to_global(Vector3(0, 0, side * 3.0)), gate.global_position)
			sim.forward()
			_check(sim.run_until(func() -> bool: return sim.count(Event.GATE) > 0, 1.0), "%s: leads through" % label)
			var out := sim.s.position
			_check(out.distance_to(gate.partner.global_position) < 0.5, "%s: to the other one" % label)
			sim.cmd.yaw += sim.s.turned
			sim.run(0.5)
			_check(sim.grounded() and sim.s.position.distance_to(out) > 2.5, "%s: and %.1f m on" % [
					label, sim.s.position.distance_to(out)])
			_check(_metres_to_death(sim.s.position, 9.0) >= 9.0, "%s: away from every deadly place" % label)


# --- Deadly places --------------------------------------------------------


func test_whoever_falls_off_the_cliff_ends_in_the_clouds() -> void:
	var deaths := 0
	for i in CLIFF.size() - 1:
		var along := CLIFF[i].direction_to(CLIFF[i + 1])
		var out := Vector3(-along.y, 0, along.x)
		for step in 5:
			var edge := CLIFF[i].lerp(CLIFF[i + 1], (step + 0.5) / 5.0)
			for speed: float in [2.0, 9.0, 20.0]:
				var sim := _player(Vector3(edge.x, 0.5, edge.y) - out * 0.6, Vector3(edge.x, 0, edge.y) + out * 50.0)
				sim.s.velocity = out * speed
				sim.forward()
				sim.run(0.3)
				sim.forward(0.0)
				sim.run_until(func() -> bool: return _kills(sim) or sim.s.position.y < -20.0, 3.0)
				deaths += int(_kills(sim) == Kind.VOID)
				# Some come down on one of the rocks, on the bridge or in the water.
				_check(_kills(sim) == Kind.VOID or sim.grounded(), "from %v at %.0f m/s to %v" % [edge, speed, sim.s.position])
	_check(deaths > 40, "%d of them die" % deaths)


func test_whoever_steps_off_the_island_burns() -> void:
	var middle := _the_big_drum().global_position
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var start := middle + Vector3(corner.x, 0, corner.y) * 2.0
		var sim := _player(start, start + Vector3(0, 0, corner.y))
		sim.forward()
		_check(sim.run_until(func() -> bool: return _kills(sim) == Kind.LAVA, 1.0), "next to the corner %v" % corner)


func test_a_dash_saves_whoever_runs_over_an_edge() -> void:
	for place: Array in [[Vector3(-39, 0, 21), Vector3(-39, 0, 60)], [Vector3(24.5, 0, 22), Vector3(60, 0, 22)]]:
		var sim := _player(place[0], place[1])
		sim.forward()
		_check(sim.run_until(func() -> bool: return not sim.grounded(), 1.0), "over it")
		sim.run(0.1)
		_face(sim, place[0])
		sim.press_dash()
		sim.run(0.5)
		_check(sim.grounded() and sim.s.position.y > -0.1, "and back up from %v" % place[0])


func test_no_way_of_the_opponent_goes_through_a_deadly_place() -> void:
	var risky := 0
	for i in range(0, _paths.links.size(), 3):
		var from := _paths.spots[_paths.links[i]]
		var to := _paths.spots[_paths.links[i + 1]]
		if _paths.links[i + 2] in [Way.GATE, Way.LAUNCH] or not _leads_over_death(from, to):
			continue
		risky += 1
		_check(_paths.links[i + 2] != Way.WALK, "there is no floor from %v to %v" % [from, to])
		var time := _travel(from, _paths.links[i + 1], 6.0)
		_check(time < 6.0, "from %v over it to %v in %.1f s" % [from, to, time])
	_check(risky > 10, "%d ways lead over one" % risky)


# --- The opponent ---------------------------------------------------------


func test_the_opponent_knows_the_town_as_it_is_now() -> void:
	_check(_paths.made_for == ArenaPaths.fingerprint(_arena), "it has changed, so run tools/write_paths.gd again")


func test_the_opponent_gets_everywhere_alive() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 25:
		var from := _paths.spots[rng.randi_range(0, _paths.spots.size() - 1)]
		var to := rng.randi_range(0, _paths.spots.size() - 1)
		var time := _travel(from, to, 20.0)
		_check(time < 20.0, "from %v to %v takes %.1f s" % [from, _paths.spots[to], time])


func test_a_good_opponent_does_not_fall_in_by_itself() -> void:
	for area: Rect2 in [Rect2(20, 14, 25, 28), Rect2(-45, 10, 40, 32)]:
		seed(3)
		var space := tree.root.get_world_3d().space
		var skill := BotSkill.of(MatchRules.Opponent.EXTRA_HARD)
		var runner := Runner.new(space, MoveTuning.new(), _paths)
		runner.ideas = skill.ideas
		runner.mouse = skill.turning
		var goals := range(_paths.spots.size()).filter(func(spot: int) -> bool:
			return area.has_point(Vector2(_paths.spots[spot].x, _paths.spots[spot].z)))
		var mover := PlayerMover.new(space, MoveTuning.new())
		var state := MoveState.new()
		var command := MoveCommand.new()
		mover.place(state, _paths.spots[goals.pick_random()])
		var time := 0.0
		while time < 25.0 and DeadlyPlace.kind_at(state.position, _arena) == Kind.NONE:
			if runner.has_arrived(state):
				runner.go_to(goals.pick_random())
			runner.follow(state, command, TICK)
			mover.step(state, command, TICK)
			time += TICK
		_check(time >= 25.0, "it is dead at %v after %.1f s" % [state.position, time])


# --- Chaos ----------------------------------------------------------------


func test_random_play_never_breaks_out_or_gets_stuck() -> void:
	for seed_value in 14:
		_play_randomly(seed_value, 25.0, _spawns()[seed_value].global_position)


func _is_inside(at: Vector3) -> bool:
	const SLACK := 0.05
	if not at.is_finite() or at.y > 30.0 or at.y < -25.0:
		return false
	var foot := Vector2(at.x, at.z)
	for i in WALL.size() - 1:
		if Geometry2D.get_closest_point_to_segment(foot, WALL[i], WALL[i + 1]).distance_to(foot) < PlayerMover.RADIUS - SLACK:
			return false
	var is_over_the_clouds := foot.x < WALL[-1].x and foot.x > -90.0 and foot.y > WALL[0].y and foot.y < 90.0
	return is_over_the_clouds or Geometry2D.is_point_in_polygon(foot, WALL)


# --- Helpers --------------------------------------------------------------


func _spawns() -> Array[Node]:
	return tree.get_nodes_in_group(&"spawns")


func _all(kind: String) -> Array[Node]:
	return _arena.find_children("*", kind, true, false)


func _the_big_drum() -> ArenaPad:
	return _all("ArenaPad").filter(func(pad: ArenaPad) -> bool: return pad.kind == ArenaPad.Kind.LAUNCH)[0]


## One metre that way. The turn is a share of the whole circle.
func _towards(turn: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, TAU * turn)


func _kills(sim: Sim) -> Kind:
	return DeadlyPlace.kind_at(sim.s.position, _arena)


## How far somebody has to go straight on from there until nothing but death is below them.
## At most so far.
func _metres_to_death(at: Vector3, farthest: float) -> float:
	var knee := at + Vector3.UP * 0.5
	for step in range(1, ceili(farthest * 2.0)):
		for turn in 32:
			var there := knee + _towards(turn / 32.0) * step * 0.5
			if _is_deadly_below(there) and not _blocked(knee, there):
				return step * 0.5
	return farthest


func _is_deadly_below(at: Vector3) -> bool:
	return (DeadlyPlace.in_space(tree.root.get_world_3d().space).any(
			func(place: DeadlyPlace) -> bool: return place.lies_below(at)) and not _blocked(at, at + Vector3.DOWN * 20.0))


func _leads_over_death(from: Vector3, to: Vector3) -> bool:
	for i in range(1, ceili(from.distance_to(to) * 2.0)):
		if _is_deadly_below(from.move_toward(to, i * 0.5) + Vector3.UP * 0.5):
			return true
	return false


## How long the opponent's legs take from there to that spot. The limit if they never arrive,
## or not alive.
func _travel(from: Vector3, to: int, limit: float) -> float:
	var world := tree.root.get_world_3d()
	var mover := PlayerMover.new(world.space, MoveTuning.new())
	var pilot := Pilot.new(world.direct_space_state, _paths)
	var state := MoveState.new()
	var command := MoveCommand.new()
	mover.place(state, from + Vector3.UP * 0.01)
	pilot.go_to(from, to)
	var time := 0.0
	while not pilot.has_arrived() and time < limit:
		if DeadlyPlace.kind_at(state.position, _arena) != Kind.NONE:
			return limit
		if pilot.is_stuck() and state.on_ground():
			pilot.go_to(state.position, to)
		pilot.follow(state, command, TICK)
		mover.step(state, command, TICK)
		time += TICK
	return time
