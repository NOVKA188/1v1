extends "res://tests/test_case.gd"
## What the tests of the arenas share: simulated players who run, jump and steer
## through the real scene.

const Kind := DeadlyPlace.Kind
const Way := ArenaPaths.Way
const EYES := Vector3.UP * 1.62
const TICK := 1.0 / Sim.HZ

var _arena: Node3D
## Where the opponent can go in it.
var _paths: ArenaPaths


## Loaded by path: the scripts of an arena use the Settings autoload, which does
## not exist yet while the tests are being compiled.
func _open(title: String) -> void:
	_arena = load("res://scenes/arena/%s.tscn" % title).instantiate()
	stage.add_child(_arena)
	await _settle()
	_paths = load("res://scenes/arena/%s_paths.res" % title)
	_paths.prepare()


# --- Checks ---------------------------------------------------------------


## Whoever gets above the outer walls slides off again, also in the corners. They are
## cut off where |x| + |z| reaches the last number.
func _check_nobody_can_sit_on_the_walls(half_length: float, half_width: float, corner := INF) -> void:
	for degrees in range(0, 360, 5):
		var out := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees))
		var reach := minf(half_length / maxf(absf(out.x), 0.001), half_width / maxf(absf(out.z), 0.001))
		_check_it_throws_you_back(out, minf(reach, corner / (absf(out.x) + absf(out.z))))


## The outer wall that far from the middle in this direction.
func _check_it_throws_you_back(out: Vector3, reach: float) -> void:
	var sim := _player(out * (reach - 6.0) + Vector3.UP * 12.0, out * 100.0)
	sim.s.velocity = out * 14.0
	sim.forward()
	sim.run(2.5)
	_check(sim.s.position.y < 9.9, "somebody sits up at %v" % sim.s.position)


## Everything in the arena has a twin when it is turned by half a circle.
func _check_both_sides_are_equal(kind: String, values: Array[StringName], least: int) -> void:
	var things := _arena.find_children("*", kind, true, false)
	_check(things.size() >= least, "found %d of kind %s" % [things.size(), kind])
	for thing: Node3D in things:
		var at := thing.global_position
		var opposite := Vector3(-at.x, at.y, -at.z)
		var matched := things.any(func(other: Node3D) -> bool:
			return (other.global_position.distance_to(opposite) < 0.01
					and values.all(func(value: StringName) -> bool: return other.get(value) == thing.get(value))))
		_check(matched, "%s has a twin on the other side" % thing.name)


func _check_the_starts() -> void:
	var eyes: Array[Vector3] = []
	for spawn: Marker3D in tree.get_nodes_in_group(&"spawns"):
		var sim := _player(spawn.global_position, Vector3.ZERO)
		sim.run(0.5)
		_check(sim.grounded(), "%s has ground under it" % spawn.name)
		_near(sim.s.position.distance_to(spawn.global_position), 0.0, 0.02, "drift at %s" % spawn.name)
	for spawn in _starts():
		eyes.append(spawn.global_position + EYES)
	_check(_blocked(eyes[0], eyes[1]), "something stands between the two starts")


## Somebody who comes back is not right in front of the next one's gun.
func _check_the_starts_are_apart() -> void:
	for spawn: Node3D in _spawns():
		var nearest := INF
		var is_seen := false
		for other: Node3D in _spawns():
			var apart := spawn.global_position.distance_to(other.global_position)
			if other != spawn and apart < nearest:
				nearest = apart
				is_seen = not _blocked(spawn.global_position + EYES, other.global_position + EYES)
		_check(nearest > (20.0 if is_seen else 10.0), "%s: the next one is %.1f m away" % [spawn.name, nearest])


## So many metres away from every deadly place, on nothing that moves them, and with several
## ways to go.
func _check_the_starts_are_safe(least: float) -> void:
	_check(_spawns().size() >= 14, "%d of them" % _spawns().size())
	for spawn: Node3D in _spawns():
		var gap := _metres_to_death(spawn.global_position, least)
		_check(gap >= least, "%s is %.1f m away from the nearest deadly place" % [spawn.name, gap])
		for thing: Node3D in _all("ArenaGate") + _all("ArenaPad"):
			_check(spawn.global_position.distance_to(thing.global_position) > 4.0, "%s is not on %s" % [spawn.name, thing.name])
		var ways_out := 0
		for turn in 8:
			var sim := _player(spawn.global_position, spawn.global_position + _towards(turn / 8.0))
			sim.forward()
			sim.run(0.7)
			ways_out += int(sim.s.position.distance_to(spawn.global_position) > 4.0)
		_check(ways_out >= 3, "%s: %d of 8 ways are free" % [spawn.name, ways_out])


## Not even somebody who comes flying from high above. The line is what the wall looks like
## from above, and the inside lies to the right of it.
func _check_nobody_gets_over(wall: PackedVector2Array, is_closed := false) -> void:
	for i in wall.size() - int(not is_closed):
		var end := wall[(i + 1) % wall.size()]
		var along := wall[i].direction_to(end)
		var out := Vector3(along.y, 0, -along.x)
		for metres in range(2, int(wall[i].distance_to(end)), 4):
			var foot := wall[i] + along * metres
			var there := Vector3(foot.x, 0, foot.y)
			var sim := _player(there - out * 6.0 + Vector3.UP * 14.0, there + out * 100.0)
			sim.s.velocity = out * 14.0
			sim.forward()
			sim.run(1.5)
			_check(_is_inside(sim.s.position), "somebody is out at %v" % sim.s.position)


func _is_away_from(wall: PackedVector2Array, at: Vector3, is_closed := false) -> bool:
	const SLACK := 0.05
	var foot := Vector2(at.x, at.z)
	for i in wall.size() - int(not is_closed):
		var nearest := Geometry2D.get_closest_point_to_segment(foot, wall[i], wall[(i + 1) % wall.size()])
		if nearest.distance_to(foot) < PlayerMover.RADIUS - SLACK:
			return false
	return true


func _check_the_sky_never_changes() -> void:
	var sky: Sky = _all("WorldEnvironment")[0].environment.sky
	var code: String = sky.sky_material.shader.code
	for word: String in ["TIME", "POSITION", "LIGHT0"]:
		_check(RegEx.create_from_string("(?m)^[^/]*\\b%s\\b" % word).search(code) == null, "it has nothing to do with %s" % word)


## Puts a plug into the map, by default big enough to fill a door, and looks what it cuts off.
func _check_every_place_has_a_second_way(radius := 2.1) -> void:
	var next := {}
	var before := {}
	for i in range(0, _paths.links.size(), 3):
		var from := _paths.links[i]
		var to := _paths.links[i + 1]
		next.get_or_add(from, []).append(to)
		before.get_or_add(to, []).append(from)
		if _paths.links[i + 2] == ArenaPaths.Way.WALK:
			next.get_or_add(to, []).append(from)
			before.get_or_add(from, []).append(to)
	for i in range(0, _paths.spots.size(), 12):
		var at := _paths.spots[i]
		var plugged := {}
		for other in _paths.spots.size():
			var gap := _paths.spots[other] - at
			if absf(gap.y) < 1.5 and Vector2(gap.x, gap.z).length() < radius:
				plugged[other] = true
		var start := _paths.nearest(-at if at.length() > 10.0 else _starts()[0].global_position)
		for links: Dictionary in [next, before]:
			var cut_off := _paths.spots.size() - _reach(start, links, plugged)
			_check(cut_off < 12, "somebody at %v shuts off %d places" % [at, cut_off])


func _reach(start: int, links: Dictionary, plugged: Dictionary) -> int:
	var found := plugged.duplicate()
	found[start] = true
	var open := [start]
	while open:
		for to: int in links.get(open.pop_back(), []):
			if not found.has(to):
				found[to] = true
				open.append(to)
	return found.size()


## How much of all pairs of places can see each other, in percent. Hardly any of them may
## be further apart than far, and none further than farthest.
func _check_the_views(least: float, most: float, far: float, farthest: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var seen := 0
	var from_afar := 0
	var longest := 0.0
	const TRIES := 20000
	for i in TRIES:
		var a := _paths.spots[rng.randi_range(0, _paths.spots.size() - 1)] + EYES
		var b := _paths.spots[rng.randi_range(0, _paths.spots.size() - 1)] + EYES
		if not _blocked(a, b):
			seen += 1
			from_afar += int(a.distance_to(b) > far)
			longest = maxf(longest, a.distance_to(b))
	_between(seen * 100.0 / TRIES, least, most, "percent of all pairs of places in sight")
	_check(from_afar < seen * 0.02, "%d of %d lines are longer than %.0f m" % [from_afar, seen, far])
	_check(longest < farthest, "the longest is %.0f m" % longest)


func _check_the_big_health_is_fair(farthest: float) -> void:
	var middle := _paths.nearest((_arena.get_node("BigHealth") as Node3D).global_position)
	var ways: Array[float] = []
	for spawn in _starts():
		ways.append(_paths.length(_paths.nearest(spawn.global_position), middle))
	_near(ways[0], ways[1], 1.5, "metres from the two starts")
	_check(ways[0] < farthest, "not far (%.0f m)" % ways[0])


## Of the ways that lead over a deadly place there are more than so many.
func _check_no_way_leads_into_death(least: int) -> void:
	var risky := 0
	for i in range(0, _paths.links.size(), 3):
		var from := _paths.spots[_paths.links[i]]
		var to := _paths.spots[_paths.links[i + 1]]
		if _paths.links[i + 2] in [Way.GATE, Way.LAUNCH, Way.RAIL] or not _leads_over_death(from, to):
			continue
		risky += 1
		_check(_paths.links[i + 2] != Way.WALK, "there is no floor from %v to %v" % [from, to])
		var time := _travel(from, _paths.links[i + 1], 6.0)
		_check(time < 6.0, "from %v over it to %v in %.1f s" % [from, to, time])
	_check(risky > least, "%d ways lead over one" % risky)


## Every way takes less than so many seconds.
func _check_the_opponent_gets_everywhere_alive(limit: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 25:
		var from := _paths.spots[rng.randi_range(0, _paths.spots.size() - 1)]
		var to := rng.randi_range(0, _paths.spots.size() - 1)
		var time := _travel(from, to, limit)
		_check(time < limit, "from %v to %v takes %.1f s" % [from, _paths.spots[to], time])


## The best one runs around in that part of the arena, seen from above.
func _check_a_good_opponent_does_not_fall_in(area: Rect2, seconds: float) -> void:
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
	while time < seconds and DeadlyPlace.kind_at(state.position, _arena) == Kind.NONE:
		if runner.has_arrived(state):
			runner.go_to(goals.pick_random())
		runner.follow(state, command, TICK)
		mover.step(state, command, TICK)
		time += TICK
	_check(time >= seconds, "it is dead at %v after %.1f s" % [state.position, time])


## From that place, or from anywhere above the arena.
func _play_randomly(seed_value: int, seconds: float, start := Vector3.INF) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	while not _is_inside(start):
		start = Vector3(rng.randf_range(-22, 22), 9.0, rng.randf_range(-15, 15))
	var sim := _player(start, Vector3.ZERO)
	var label := "seed %d" % seed_value

	for command in _random_commands(seconds, seed_value):
		sim.cmd = command
		if rng.randf() < 0.004:
			sim.mover.blink(sim.s, sim.cmd.dash_way(), 9.0)
			_check(not _is_in_something(sim), "%s: jumped into something at %v" % [label, sim.s.position])
		sim.mover.step(sim.s, sim.cmd, 1.0 / Sim.HZ)
		var at := sim.s.position
		if not _is_inside(at) or sim.s.velocity.length() > 60.0:
			_check(false, "%s: out of bounds at %v, velocity %v" % [label, at, sim.s.velocity])
			return
		if DeadlyPlace.kind_at(at, _arena) != DeadlyPlace.Kind.NONE:
			_check(true, "%s: dead" % label)
			return
	_check(true, label)

	# Wherever that ended, the player must be able to walk or jump away.
	var end := sim.s.position
	var farthest := 0.0
	for direction in 8:
		sim.at(end, direction * 45.0)
		sim.forward()
		sim.cmd.jump = true
		for i in 120:
			sim.tick()
			farthest = maxf(farthest, sim.s.position.distance_to(end))
	_check(farthest > 2.0, "%s: stuck at %v" % [label, end])


## Does the body reach into something solid by more than a finger's width?
func _is_in_something(sim: Sim) -> bool:
	var body := CylinderShape3D.new()
	var height := PlayerMover.LOW_HEIGHT if sim.s.low else PlayerMover.STAND_HEIGHT
	body.radius = PlayerMover.RADIUS - 0.02
	body.height = height - 0.04
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = sim.s.position + Vector3.UP * height * 0.5
	query.collision_mask = PlayerMover.WORLD_LAYER
	return not tree.root.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Within the walls of this arena?
func _is_inside(_at: Vector3) -> bool:
	return false


# --- Helpers --------------------------------------------------------------


func _spawns() -> Array[Node]:
	return tree.get_nodes_in_group(&"spawns")


func _all(kind: String) -> Array[Node]:
	return _arena.find_children("*", kind, true, false)


func _starts() -> Array[Marker3D]:
	return [_arena.get_node("SpawnA"), _arena.get_node("SpawnB")]


func _player(at: Vector3, towards: Vector3) -> Sim:
	var sim := Sim.new(tree.root.get_world_3d().space, MoveTuning.new())
	sim.at(at + Vector3.UP * 0.01)
	_face(sim, towards)
	sim.run(0.05)
	sim.events.clear()
	sim.time = 0.0
	return sim


func _face(sim: Sim, target: Vector3) -> void:
	var to := target - sim.s.position
	sim.cmd.yaw = atan2(-to.x, -to.z)


## In the air: pushes towards the target and stops pushing once over it.
func _steer_to(sim: Sim, target: Vector3) -> void:
	_face(sim, target)
	var to := target - sim.s.position
	sim.forward(1.0 if Vector2(to.x, to.z).length() > 0.8 else -1.0)


## Runs at the target and makes one plain jump from the last bit of ground, with
## no edge boost to help.
func _jump_to(sim: Sim, target: Vector3) -> void:
	sim.forward()
	var in_air := false
	for i in 480:
		_face(sim, target)
		var feet := sim.s.position + sim.cmd.wish() * 0.3 + Vector3.UP * 0.4
		var drop := not _blocked(feet, feet + Vector3.DOWN * 0.9)
		var wall := _blocked(feet, feet + sim.cmd.wish() * 1.2)
		sim.cmd.jump = not in_air and (drop or wall)
		sim.tick()
		in_air = in_air or not sim.grounded()
		if in_air and sim.grounded():
			break
	sim.cmd.jump = false
	sim.forward(0.0)
	sim.run(0.5)


## Runs from one stop to the next. Returns false if one of them takes too long.
func _walk(sim: Sim, stops: Array) -> bool:
	sim.forward()
	for stop: Vector3 in stops:
		var there := sim.run_until(func() -> bool:
			_face(sim, stop)
			return Vector2(sim.s.position.x - stop.x, sim.s.position.z - stop.z).length() < 0.8, 5.0)
		if not there:
			return false
	return true


## Runs that way at that speed and jumps a good step before the rim, or with the last bit of
## ground under the feet. A dash comes on top once the jump goes down again.
func _leap(sim: Sim, way: Vector3, speed: float, dashes: bool, is_perfect := false) -> void:
	sim.s.velocity = way * speed
	sim.forward()
	var early := TICK * 1.5 if is_perfect else 0.13
	sim.run_until(func() -> bool:
		var feet := sim.s.position - way * PlayerMover.RADIUS + sim.s.velocity * early + Vector3.UP * 0.5
		return not _blocked(feet, feet + Vector3.DOWN), 2.0)
	sim.press_jump()
	sim.run(0.3)
	if dashes:
		sim.press_dash()
	sim.run_until(func() -> bool: return sim.grounded() or _kills(sim), 3.0)


func _blocked(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, PlayerMover.WORLD_LAYER)
	return not tree.root.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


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
	var pilot := Pilot.new(world.space, _paths)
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
