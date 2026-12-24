extends "res://tests/fight_case.gd"
## What the opponent notices, how it aims, and whether it finds its way.

const BOT := preload("res://scenes/bot.tscn")
const Level := MatchRules.Opponent
const PLAYING: Array[Level] = [Level.EASY, Level.MEDIUM, Level.HARD]
const ARENAS: Array[String] = ["figure_eight", "playground"]

var _bot: Bot
var _target: Dummy


# --- Finding a way --------------------------------------------------------


func test_the_ways_belong_to_the_arena_as_it_is_now() -> void:
	for title in ARENAS:
		var arena := await _open(title)
		_check(_paths_of(title).made_for == ArenaPaths.fingerprint(arena),
				"%s has changed, so run tools/write_paths.gd again" % title)
		arena.free()


func test_it_gets_wherever_it_wants() -> void:
	for title in ARENAS:
		var arena := await _open(title)
		var paths := _paths_of(title)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 25:
			var from := paths.spots[rng.randi_range(0, paths.spots.size() - 1)]
			var to := rng.randi_range(0, paths.spots.size() - 1)
			var time := _travel(paths, from, to)
			_check(time < 14.0, "%s: from %v to %v takes %.1f s" % [title, from, paths.spots[to], time])
		arena.free()


func _travel(paths: ArenaPaths, from: Vector3, to: int) -> float:
	var world := tree.root.get_world_3d()
	var mover := PlayerMover.new(world.space, MoveTuning.new())
	var pilot := Pilot.new(world.direct_space_state, paths)
	var state := MoveState.new()
	var command := MoveCommand.new()
	mover.place(state, from + Vector3.UP * 0.01)
	pilot.go_to(from, to)
	var time := 0.0
	while not pilot.has_arrived() and time < 20.0:
		if pilot.is_stuck() and state.on_ground():
			pilot.go_to(state.position, to)
		pilot.follow(state, command, TICK)
		mover.step(state, command, TICK)
		time += TICK
	return time


# --- Seeing and hearing ---------------------------------------------------


func test_it_sees_what_is_in_front_but_not_through_walls() -> void:
	await _meet(12.0, Level.HARD)
	_bot.set_physics_process(false)
	_bot._find_enemy()
	for degrees: float in [0.0, 50.0, -50.0]:
		_bot.yaw = deg_to_rad(degrees - 90.0)
		_check(_bot._can_see_enemy(), "%d degrees off the middle of its view" % degrees)
	for degrees: float in [80.0, 180.0]:
		_bot.yaw = deg_to_rad(degrees - 90.0)
		_check(not _bot._can_see_enemy(), "not %d degrees off" % degrees)
	_bot.yaw = deg_to_rad(-90.0)
	_block(Vector3(6, 0, 0), Vector3(0.5, 4, 6))
	await _settle()
	_check(not _bot._can_see_enemy(), "not through a wall")


func test_it_notices_you_a_moment_late() -> void:
	for level in PLAYING:
		await _meet(12.0, level)
		_bot.yaw = deg_to_rad(-90.0)
		var time := 0.0
		while not _bot._sees and time < 2.0:
			_bot.yaw = deg_to_rad(-90.0)
			await tree.physics_frame
			time += TICK
		_near(time, _bot.skill.reaction, Bot.LOOK_TIME + 0.03, "%s: seconds" % Level.keys()[level])


func test_it_hears_shots_but_only_roughly_where() -> void:
	await _meet(20.0, Level.MEDIUM)
	_block(Vector3(10, 0, 0), Vector3(0.5, 6, 60))
	await _settle()
	_check(_bot._unseen_for == INF, "knows nothing yet")
	_target.hold_fire()
	await _physics_ticks(3)
	_check(_bot._unseen_for < Bot.MEMORY, "a shot gives you away")
	_between(_bot._known.distance_to(_target.position), 0.01, 3.0, "metres off")


# --- Fighting -------------------------------------------------------------


func test_everyone_can_beat_somebody_who_stands_still() -> void:
	for level in PLAYING:
		seed(level)
		await _meet(12.0, level)
		var time := 0.0
		while not _target.down and time < 30.0:
			await tree.physics_frame
			time += TICK
		_check(_target.down, "%s took %.1f s" % [Level.keys()[level], time])


func test_a_target_runs_but_never_fires() -> void:
	seed(3)
	await _meet(12.0, Level.TARGET)
	var walked := 0.0
	for i in 720:
		await tree.physics_frame
		walked += _bot.state.flat_speed() * TICK
	_check(_bot.guns.fired == 0 and _target.health == _target.rules.health, "you are safe from it")
	_check(walked > 20.0, "it keeps moving (%.0f m)" % walked)


func test_its_aim_is_no_faster_than_a_hand() -> void:
	for level in PLAYING:
		seed(level)
		await _meet(6.0, level)
		var most := 0.0
		var before := _bot.yaw
		for i in 480:
			await tree.physics_frame
			if not _bot.down:
				most = maxf(most, absf(angle_difference(before, _bot.yaw)))
			before = _bot.yaw
		_check(rad_to_deg(most) / TICK <= _bot.skill.turning + 0.1,
				"%s turns %.0f degrees per second" % [Level.keys()[level], rad_to_deg(most) / TICK])


func test_it_does_not_always_use_the_same_gun() -> void:
	await _meet(12.0, Level.HARD)
	_target.rules.health = 100000.0
	_target.health = 100000.0
	var used := {}
	_bot.fired.connect(func(gun: Gun) -> void: used[gun.title] = true)
	await _wait(40.0)
	_check(used.size() >= 3, "guns used: %s" % [used.keys()])


func test_it_fetches_health_when_it_is_hurt() -> void:
	await _meet(12.0, Level.HARD)
	_block(Vector3(6, 0, 0), Vector3(0.5, 6, 60))
	var pack := HealthPack.new()
	pack.position = _origin() + Vector3(-12, 0, 4)
	stage.add_child(pack)
	await _settle()
	_check(_bot._pack_worth_a_detour(0) == null, "not while it is fine")
	_bot.health = 30.0
	_bot._plan_left = 0.0
	var time := 0.0
	while pack.wait_left == 0.0 and time < 5.0:
		await tree.physics_frame
		time += TICK
	_check(_bot.health > 30.0, "it is there in %.1f s" % time)

	_bot.health = 30.0
	var here := _bot.paths.nearest(_bot.position)
	pack.wait_left = 15.0
	_check(_bot._pack_worth_a_detour(here) == null, "it does not wait for one that is gone")
	pack.wait_left = 1.0
	_check(_bot._pack_worth_a_detour(here) == pack, "unless it will be back in a moment")
	_bot.skill = BotSkill.of(Level.EASY)
	_check(_bot._pack_worth_a_detour(here) == null, "an easy one does not know that")


# --- Helpers --------------------------------------------------------------


func _open(title: String) -> Node3D:
	# Loaded here, not at the top: its scripts use the Settings autoload, which
	# does not exist yet while this file is being compiled.
	var arena: Node3D = load("res://scenes/arena/%s.tscn" % title).instantiate()
	stage.add_child(arena)
	await _settle()
	return arena


func _paths_of(title: String) -> ArenaPaths:
	var paths: ArenaPaths = load("res://scenes/arena/%s_paths.res" % title)
	paths.prepare()
	return paths


## The opponent on an open floor, and somebody that many metres along +x.
func _meet(distance: float, level: Level) -> void:
	await _empty_floor()
	_target = _fighter(Vector3(distance, 0, 0))
	_bot = BOT.instantiate()
	_bot.paths = _open_floor()
	_bot.skill = BotSkill.of(level)
	_enter(_bot, Vector3.ZERO)


## Every metre of the floor, with a way to each neighbour.
func _open_floor() -> ArenaPaths:
	var paths := ArenaPaths.new()
	const LENGTH := 41
	const WIDTH := 21
	for x in LENGTH:
		for z in WIDTH:
			paths.spots.append(_origin() + Vector3(x - LENGTH / 2, 0, z - WIDTH / 2))
	for x in LENGTH:
		for z in WIDTH:
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
				var to := Vector2i(x, z) + step
				if to.x < LENGTH and to.y >= 0 and to.y < WIDTH:
					paths.links.append_array([x * WIDTH + z, to.x * WIDTH + to.y, ArenaPaths.Way.WALK])
	paths.prepare()
	return paths
