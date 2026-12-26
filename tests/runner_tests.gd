extends "res://tests/arena_case.gd"
## Whether the opponent's legs hold their speed, are hard to follow and still get where
## they want to.

const Trail := preload("res://tools/trail.gd")
const Level := MatchRules.Opponent
const ARENAS: Array[String] = ["figure_eight", "playground", "octagon", "yin_yang"]
const LEVELS: Array[Level] = [Level.EASY, Level.MEDIUM, Level.HARD, Level.EXTRA_HARD]
## Somebody who takes it easy gets ahead this many metres a second, detours included.
const WALKING := 5.0


## What came out of a run from goal to goal.
class Run:
	var speed := 0.0
	## Share of the time above 11 m/s.
	var fast := 0.0
	## Share of the shots at where it seems to be going that would miss.
	var missed := 0.0
	var arrived := 0
	## The most seconds that somebody who walks would have been there before it.
	var late := -INF
	## Metres between where it is at a decision, and where it thought it would be.
	var surprise := 0.0
	## Degrees a second.
	var fastest_turn := 0.0


## Thinking takes a while, so the tests share these runs. By the arena and the level.
var _runs := {}


func test_it_holds_its_speed() -> void:
	var speed := 0.0
	var fast := 0.0
	for title in ARENAS:
		var run := await _one_of(title, Level.EXTRA_HARD)
		speed += run.speed / ARENAS.size()
		fast += run.fast / ARENAS.size()
	_check(speed > 12.0, "%.1f m/s all in all" % speed)
	_check(fast > 0.6, "%.0f %% of the time above 11 m/s" % (100.0 * fast))


func test_it_is_hard_to_hit_on_its_way() -> void:
	for title in ARENAS:
		var tricky := await _one_of(title, Level.EXTRA_HARD)
		var plain := await _run(title, 25.0, Level.EXTRA_HARD, 1)
		_check(tricky.missed > 0.36, "%s: %.0f %% of the shots miss" % [title, 100.0 * tricky.missed])
		_check(tricky.missed > plain.missed + 0.05, "%s: and %.0f %% without tricks" % [title, 100.0 * plain.missed])


func test_a_better_one_is_faster() -> void:
	var speeds: Array[float] = []
	for level in LEVELS:
		var speed := 0.0
		for title in ARENAS:
			speed += (await _one_of(title, level)).speed / ARENAS.size()
		speeds.append(speed)
	_check(speeds[0] < 10.0, "an easy one takes it slowly (%.1f m/s)" % speeds[0])
	for i in 3:
		_check(speeds[i] < speeds[i + 1] + 0.3, "%.1f, %.1f, %.1f and %.1f m/s all in all" % speeds)


func test_it_gets_wherever_it_wants() -> void:
	for title in ARENAS:
		for level in LEVELS:
			var run := await _one_of(title, level)
			_check(run.arrived > 0 and run.late < 10.0, "%s, %s: %d ways in half a minute, at most %.1f s later than at a walk" % [
					title, Level.find_key(level), run.arrived, run.late])


func test_it_knows_where_its_tricks_end() -> void:
	for title in ARENAS:
		var run := await _one_of(title, Level.EXTRA_HARD)
		_check(run.surprise < 0.01, "%s: %.2f m off" % [title, run.surprise])


func test_it_dashes_where_it_thought_it_would() -> void:
	var runner := Runner.new(tree.root.get_world_3d().space, MoveTuning.new(), ArenaPaths.new())
	var state := MoveState.new()
	state.velocity = Vector3(0, 0, -10)
	var command := MoveCommand.new()
	for turn in range(-180, 180, 5):
		var trick := Runner.Trick.new()
		trick.dash_at = 0.0
		trick.dash_turn = turn
		var ways: Array[Vector3] = []
		# First it imagines the dash, and then it looks a little further to the side.
		for look: float in [0.0, 0.1]:
			command.yaw = look
			runner._dash(trick, 0.0, state, command, TICK)
			ways.append(command.wish())
		_check(ways[0].angle_to(ways[1]) < 0.11, "%d degrees to the left: %.0f degrees off" % [
				turn, rad_to_deg(ways[0].angle_to(ways[1]))])


func test_its_mouse_is_no_faster_than_a_hand() -> void:
	for level in LEVELS:
		var run := await _one_of("figure_eight", level)
		_check(run.fastest_turn <= BotSkill.of(level).turning + 0.1, "%s: %.0f degrees a second" % [
				Level.find_key(level), run.fastest_turn])


func test_it_copes_with_other_movement_values() -> void:
	for values: Dictionary in [{gravity = 14.0}, {run_speed = 6.0, hop_boost = 0.0}, {air_steer = 0.0, strafe_gain = 0.0}]:
		var tuning := MoveTuning.new()
		for value: String in values:
			_check(value in tuning, "there is a value called %s" % value)
			tuning.set(value, values[value])
		var run := await _run("figure_eight", 20.0, Level.EXTRA_HARD, 0, tuning)
		_check(run.arrived >= 1, "%s: %d ways" % [values, run.arrived])
		_check(run.surprise < 0.01, "%s: %.2f m off" % [values, run.surprise])


func test_while_it_aims_it_only_has_the_keys() -> void:
	await _open("figure_eight")
	var runner := _runner(Level.EXTRA_HARD, MoveTuning.new())
	var mover := PlayerMover.new(tree.root.get_world_3d().space, MoveTuning.new())
	var state := MoveState.new()
	var command := MoveCommand.new()
	seed(3)
	mover.place(state, runner._paths.spots[0])
	runner.aims_in = 0.0
	runner.taste = Runner.fighting()
	var way := 0.0
	for tick in 10 * 120:
		if tick % 240 == 0:
			runner.go_to(randi_range(0, runner._paths.spots.size() - 1))
		runner.them = runner._paths.spots[200]
		runner.look = sin(tick * 0.01)
		runner.follow(state, command, TICK)
		if command.yaw != runner.look or runner.look != sin(tick * 0.01):
			_check(false, "it leaves the mouse alone")
			break
		if command.move != command.move.round():
			_check(false, "it only has keys, and not %v" % command.move)
			break
		mover.step(state, command, TICK)
		way += state.flat_speed() * TICK
	_check(way > 60.0, "and still runs %.0f m in 10 s" % way)
	_arena.free()


func test_it_stays_off_high_edges() -> void:
	const SIZE := 17
	const HIGH := 20.0
	_next_plot += 1
	_block(Vector3(0, HIGH - 1.0, 0), Vector3(SIZE, 1, SIZE))
	await _settle()
	var paths := ArenaPaths.new()
	for x in SIZE:
		for z in SIZE:
			paths.spots.append(_origin() + Vector3(x - SIZE / 2, HIGH, z - SIZE / 2))
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if x + step.x < SIZE and z + step.y < SIZE:
					paths.links.append_array([x * SIZE + z, (x + step.x) * SIZE + z + step.y, ArenaPaths.Way.WALK])
	paths.prepare()
	for level in LEVELS:
		seed(level)
		var space := tree.root.get_world_3d().space
		var mover := PlayerMover.new(space, MoveTuning.new())
		var runner := Runner.new(space, MoveTuning.new(), paths)
		runner.ideas = BotSkill.of(level).ideas
		runner.mouse = BotSkill.of(level).turning
		var state := MoveState.new()
		var command := MoveCommand.new()
		mover.place(state, _origin() + Vector3.UP * HIGH)
		var lowest := INF
		for tick in 20 * 120:
			if runner.has_arrived(state):
				runner.go_to(randi_range(0, paths.spots.size() - 1))
			runner.follow(state, command, TICK)
			mover.step(state, command, TICK)
			lowest = minf(lowest, state.position.y)
		_check(lowest > HIGH - 0.5, "%s: %.1f m high" % [Level.find_key(level), lowest])


## The easy one always goes the safe way, and that leads over the edge.
func test_it_does_not_shy_away_from_a_jump() -> void:
	const HIGH := 20.0
	for lower: float in [0.0, 2.0]:
		_next_plot += 1
		_block(Vector3(-10, HIGH - 1.0, 0), Vector3(20, 1, 4))
		_block(Vector3(9, HIGH - 1.0 - lower, 0), Vector3(10, 1, 4))
		await _settle()
		var paths := ArenaPaths.new()
		for x: float in [-15.0, -12.0, -9.0, -6.0, -3.0, -0.5, 5.0, 6.5, 8.0, 9.5]:
			paths.spots.append(_origin() + Vector3(x, HIGH - (lower if x > 0.0 else 0.0), 0))
			var last := paths.spots.size() - 1
			if last > 0:
				paths.links.append_array([last - 1, last, ArenaPaths.Way.JUMP if x == 5.0 else ArenaPaths.Way.WALK])
		paths.prepare()
		var space := tree.root.get_world_3d().space
		var turned_back := 0
		var arrived := 0
		# It decides every 0.2 s. So the edge is a little closer each time.
		var tries := 12
		for i in tries:
			var mover := PlayerMover.new(space, MoveTuning.new())
			var runner := Runner.new(space, MoveTuning.new(), paths)
			runner.ideas = 1
			var state := MoveState.new()
			var command := MoveCommand.new()
			mover.place(state, paths.spots[0] + Vector3(i * 0.2, 0.01, 0))
			runner.start_over(-PI * 0.5)
			runner.go_to(9)
			var seconds := 0.0
			var backwards := false
			while not runner.has_arrived(state) and seconds < 6.0:
				runner.follow(state, command, TICK)
				mover.step(state, command, TICK)
				backwards = backwards or (state.velocity.x < -1.0 and state.position.x < _origin().x)
				seconds += TICK
			turned_back += int(backwards)
			arrived += int(runner.has_arrived(state))
		_check(arrived == tries, "%d of %d get over there, %.0f m further down" % [arrived, tries, lower])
		_check(turned_back == 0, "%d of them turn back first" % turned_back)


## A jump may end somewhere that no way leads through, such as on the top of a wall.
func test_it_climbs_back_onto_its_way() -> void:
	const EDGE := 0.7
	_next_plot += 1
	_block(Vector3(0, -1, 0), Vector3(20, 1, 6))
	_block(Vector3(6, 0, 0), Vector3(8, EDGE, 6))
	await _settle()
	var paths := ArenaPaths.new()
	for i in 7:
		paths.spots.append(_origin() + Vector3(3 + i, EDGE, 0))
		if i > 0:
			paths.links.append_array([i - 1, i, ArenaPaths.Way.WALK])
	paths.prepare()
	for level in LEVELS:
		seed(level)
		var space := tree.root.get_world_3d().space
		var mover := PlayerMover.new(space, MoveTuning.new())
		var runner := Runner.new(space, MoveTuning.new(), paths)
		runner.ideas = BotSkill.of(level).ideas
		runner.mouse = BotSkill.of(level).turning
		var state := MoveState.new()
		var command := MoveCommand.new()
		mover.place(state, _origin())
		runner.go_to(6)
		var seconds := 0.0
		while not runner.has_arrived(state) and seconds < 5.0:
			runner.follow(state, command, TICK)
			mover.step(state, command, TICK)
			seconds += TICK
		_check(seconds < 4.0, "%s: at %v after %.1f s" % [Level.find_key(level), state.position - _origin(), seconds])


## Its goal may be the closest spot and still some steps away.
func test_it_goes_the_last_steps_to_its_goal() -> void:
	_next_plot += 1
	_block(Vector3(0, -1, 0), Vector3(30, 1, 30))
	await _settle()
	var paths := ArenaPaths.new()
	for i in 5:
		paths.spots.append(_origin() + Vector3(i * 1.5 - 6.0, 0, 0))
		if i > 0:
			paths.links.append_array([i - 1, i, ArenaPaths.Way.WALK])
	paths.prepare()
	for level in LEVELS:
		for place: Vector3 in [Vector3(4.5, 0, 0), Vector3(0, 0, 1.3), Vector3(1.5, 0, -6.0)]:
			seed(level)
			var space := tree.root.get_world_3d().space
			var mover := PlayerMover.new(space, MoveTuning.new())
			var runner := Runner.new(space, MoveTuning.new(), paths)
			runner.ideas = BotSkill.of(level).ideas
			runner.mouse = BotSkill.of(level).turning
			var state := MoveState.new()
			var command := MoveCommand.new()
			mover.place(state, _origin() + place)
			runner.go_to(4)
			var seconds := 0.0
			while not runner.has_arrived(state) and seconds < 5.0:
				runner.follow(state, command, TICK)
				mover.step(state, command, TICK)
				seconds += TICK
			_check(seconds < 4.0, "%s: from %v in %.1f s" % [Level.find_key(level), place, seconds])


## A rim that is too steep to walk up, but not high enough to count as a wall, only sends it
## off to the side.
func test_it_does_not_run_along_a_rim_forever() -> void:
	await _open("coaster_park")
	var space := tree.root.get_world_3d().space
	var mover := PlayerMover.new(space, MoveTuning.new())
	for look: float in [0.0, 90.0, 180.0]:
		var runner := _runner(Level.EASY, MoveTuning.new())
		var state := MoveState.new()
		var command := MoveCommand.new()
		# Beside one of the round platforms, on the way to its top.
		mover.place(state, Vector3(-23.1, 0.01, -21.0))
		runner.start_over(deg_to_rad(look))
		runner.go_to(runner._paths.nearest(Vector3(-24.0, 0.45, -19.5)))
		var seconds := 0.0
		while not runner.has_arrived(state) and seconds < 12.0:
			runner.follow(state, command, TICK)
			mover.step(state, command, TICK)
			seconds += TICK
		_check(seconds < 10.0, "it is up there after %.1f s" % seconds)
	_arena.free()


# --- Helpers --------------------------------------------------------------


func _runner(level: Level, tuning: MoveTuning) -> Runner:
	var runner := Runner.new(tree.root.get_world_3d().space, tuning, _paths)
	runner.ideas = BotSkill.of(level).ideas
	runner.mouse = BotSkill.of(level).turning
	return runner


func _one_of(title: String, level: Level) -> Run:
	if not _runs.has([title, level]):
		_runs[[title, level]] = await _run(title, 30.0, level)
	return _runs[[title, level]]


## From one goal to the next. With one idea it always goes the safe way.
func _run(title: String, seconds: float, level: Level, ideas := 0, tuning := MoveTuning.new()) -> Run:
	await _open(title)
	seed(7)
	var runner := _runner(level, tuning)
	if ideas > 0:
		runner.ideas = ideas
	var spots := runner._paths.spots
	var mover := PlayerMover.new(tree.root.get_world_3d().space, tuning)
	var state := MoveState.new()
	var command := MoveCommand.new()
	mover.place(state, spots[randi_range(0, spots.size() - 1)])
	var run := Run.new()
	var trail := Trail.new()
	var far := 0.0
	var since := 0.0
	var yaw := runner.look
	var ticks := roundi(seconds * 120)
	for tick in ticks:
		if runner.has_arrived(state):
			run.arrived += int(runner.goal >= 0)
			since = 0.0
			far = 0.0
			while far < 15.0 or far > 200.0:
				runner.go_to(randi_range(0, spots.size() - 1))
				far = runner._paths.length(runner._paths.nearest(state.position), runner.goal)
		since += TICK
		run.late = maxf(run.late, since - far / WALKING)
		if runner._is_ready and runner._time >= runner._decides_at - TICK * 0.5:
			run.surprise = maxf(run.surprise, runner._start.position.distance_to(state.position))
		runner.follow(state, command, TICK)
		run.fastest_turn = maxf(run.fastest_turn, rad_to_deg(absf(angle_difference(yaw, command.yaw))) / TICK)
		yaw = command.yaw
		mover.step(state, command, TICK)
		trail.add(state)
		var speed := state.lasting(state.flat_speed())
		run.speed += speed / ticks
		run.fast += float(speed > 11.0) / ticks
	run.missed = trail.missed()
	_arena.free()
	return run
