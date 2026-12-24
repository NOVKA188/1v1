extends SceneTree
## Trains the way the opponent moves, see Runner.
##
##     godot --headless --fixed-fps 120 -s tools/train_bot.gd -- running 30
##
## It starts out from the numbers in Runner, tries out many that are a little different,
## keeps what the best ones have in common, and goes on from there, 30 times over. In the
## end it prints the numbers to put into Runner. This is what makes one better than
## another:
##
## - how much of the time it stays above a certain speed. Once they can hold it, the bar
##   goes up,
## - how often somebody would miss who shoots at where it seems to be going,
## - how quickly it gets to where it wants to be.
##
## "fighting" instead of "running" trains how it moves while somebody shoots at it. There
## it fights one that moves as Runner says now. Instead of the last point it is about how
## much of the damage it does.

const ARENAS: Array[String] = ["figure_eight", "playground"]
const TICK := 1.0 / 120.0

## Tries for each round, and how many of the best ones count.
const TRIES := 16
const BEST := 5
## Each try goes on for this long on each map.
const SECONDS := 60
const LEVEL := MatchRules.Opponent.HARD
## The bar in m/s, and the share of the time above it that moves it up.
const FIRST_BAR := 10.0
const HELD := 0.75
const LAST_BAR := 16.0

## From and to where each number is tried out.
const RANGES := {
	running = {
		progress = [0.3, 4.0], speed = [0.0, 2.0], end_speed = [0.0, 2.0], room = [0.0, 1.5],
		dodge = [0.0, 30.0], arrive = [0.0, 30.0], ahead = [0.35, 0.9], coast = [0.05, 0.8],
		stray = [10.0, 90.0], swing = [100.0, 400.0], weaves = [0.0, 1.0], straight = [0.0, 0.6],
		hops = [0.5, 1.0], slides = [0.2, 1.0], dashes = [0.0, 0.4], kicks = [0.3, 1.0],
		darts = [0.0, 0.5],
	},
	fighting = {
		progress = [0.0, 3.0], speed = [0.0, 2.0], end_speed = [0.0, 2.0], room = [0.0, 1.5],
		dodge = [0.0, 60.0], arrive = [0.0, 20.0], sight = [0.0, 10.0], view = [0.0, 15.0],
		ahead = [0.35, 0.9], coast = [0.05, 0.8], stray = [10.0, 90.0], swing = [100.0, 400.0],
		weaves = [0.0, 1.0], hops = [0.0, 1.0], slides = [0.0, 1.0], kicks = [0.0, 1.0],
		follows = [0.0, 1.0], reverses = [0.0, 1.0],
	},
}


class Try:
	var numbers := {}
	var results := {}
	var worth := 0.0


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args[0] == "try":
		await _try_out(args[1])
	else:
		_train(args[0], int(args[1]))
	quit()


# --- Rounds ---------------------------------------------------------------


func _train(kind: String, rounds: int) -> void:
	var ranges: Dictionary = RANGES[kind]
	var taste := _taste_for(kind)
	var middle := {}
	var width := {}
	for number: String in ranges:
		middle[number] = clampf(inverse_lerp(ranges[number][0], ranges[number][1], taste.get(number)), 0.0, 1.0)
		width[number] = 0.18
	var bar := FIRST_BAR
	for round in rounds:
		var tries: Array[Try] = []
		for i in TRIES:
			var one := Try.new()
			for number: String in ranges:
				# The first one is what they have learned so far.
				var at: float = middle[number] + (randfn(0.0, width[number]) if i > 0 else 0.0)
				one.numbers[number] = lerpf(ranges[number][0], ranges[number][1], clampf(at, 0.0, 1.0))
			tries.append(one)
		_run_all(kind, tries, bar, randi())
		print("%2d  bar %.0f m/s  now: %s" % [round + 1, bar, _describe(tries[0])])
		tries.sort_custom(func(a: Try, b: Try) -> bool: return a.worth > b.worth)
		var above := 0.0
		for one in tries.slice(0, BEST):
			above += one.results.above / BEST
		print("            best: %s" % _describe(tries[0]))
		for number: String in ranges:
			var places: Array = tries.slice(0, BEST).map(func(one: Try) -> float:
				return inverse_lerp(ranges[number][0], ranges[number][1], one.numbers[number]))
			var mean: float = places.reduce(func(sum: float, at: float) -> float: return sum + at) / BEST
			var spread := 0.0
			for at: float in places:
				spread += (at - mean) * (at - mean) / BEST
			middle[number] = lerpf(middle[number], mean, 0.7)
			width[number] = maxf(lerpf(width[number], sqrt(spread), 0.4), 0.03)
		if above >= HELD and bar < LAST_BAR:
			bar += 1.0
	for number: String in ranges:
		print("\t%s = %s" % [number, snappedf(lerpf(ranges[number][0], ranges[number][1], middle[number]), 0.01)])


func _taste_for(kind: String) -> Runner.Taste:
	return Runner.running() if kind == "running" else Runner.fighting()


func _describe(one: Try) -> String:
	return "%.3f  (%s)" % [one.worth, ", ".join(one.results.keys().map(
			func(what: String) -> String: return "%s %.2f" % [what, one.results[what]]))]


## Shares the tries out between as many processes as there are processors.
func _run_all(kind: String, tries: Array[Try], bar: float, luck: int) -> void:
	var helpers := mini(OS.get_processor_count(), tries.size())
	var running := {}
	for helper in helpers:
		var file := "%s/train_%d_%d.json" % [OS.get_user_data_dir(), OS.get_process_id(), helper]
		var part := range(helper, tries.size(), helpers)
		var job := {kind = kind, bar = bar, luck = luck, tries = part.map(
				func(i: int) -> Dictionary: return tries[i].numbers)}
		FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify(job))
		var arguments := ["--headless", "--fixed-fps", "120", "--path", ProjectSettings.globalize_path("res://"),
				"-s", "tools/train_bot.gd", "--", "try", file]
		running[OS.create_process(OS.get_executable_path(), arguments)] = [file, part]
	for process: int in running:
		while OS.is_process_running(process):
			OS.delay_msec(50)
		var file: String = running[process][0]
		var results: Array = JSON.parse_string(FileAccess.get_file_as_string(file + ".done"))
		for k in results.size():
			var one := tries[running[process][1][k]]
			one.results = results[k]
			one.worth = one.results.values().reduce(func(sum: float, value: float) -> float: return sum + value)
		DirAccess.remove_absolute(file)
		DirAccess.remove_absolute(file + ".done")


# --- One helper -----------------------------------------------------------


func _try_out(file: String) -> void:
	var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var results: Array = job.tries.map(func(_numbers: Dictionary) -> Dictionary: return {})
	for title in ARENAS:
		var arena: Node3D = load("res://scenes/arena/%s.tscn" % title).instantiate()
		root.add_child(arena)
		var paths: ArenaPaths = load("res://scenes/arena/%s_paths.res" % title)
		paths.prepare()
		await physics_frame
		await physics_frame
		for i in results.size():
			seed(int(job.luck))
			var taste := _taste_for(job.kind)
			for number: String in job.tries[i]:
				taste.set(number, job.tries[i][number])
			var found: Dictionary
			if job.kind == "running":
				found = _run_alone(paths, taste, job.bar)
			else:
				found = await _fight(arena, paths, taste, job.bar)
			for what: String in found:
				results[i][what] = results[i].get(what, 0.0) + found[what] / ARENAS.size()
		arena.free()
	FileAccess.open(file + ".done", FileAccess.WRITE).store_string(JSON.stringify(results))


## Lets one run from goal to goal for a while.
func _run_alone(paths: ArenaPaths, taste: Runner.Taste, bar: float) -> Dictionary:
	var space := root.world_3d.space
	var mover := PlayerMover.new(space, MoveTuning.new())
	var runner := Runner.new(space, MoveTuning.new(), paths)
	runner.taste = taste
	runner.ideas = BotSkill.of(LEVEL).ideas
	runner.mouse = BotSkill.of(LEVEL).turning
	var s := MoveState.new()
	var cmd := MoveCommand.new()
	mover.place(s, paths.spots[randi_range(0, paths.spots.size() - 1)])
	var trail := Trail.new()
	var above := 0
	var way := 0.0
	var far := 0.0
	var ticks := roundi(SECONDS / TICK)
	for tick in ticks:
		if runner.has_arrived(s):
			way += far
			far = 0.0
			while far < 15.0 or far > 200.0:
				runner.go_to(randi_range(0, paths.spots.size() - 1))
				far = paths.length(paths.nearest(s.position), runner.goal)
		runner.follow(s, cmd, TICK)
		mover.step(s, cmd, TICK)
		trail.add(s)
		above += int(s.lasting(s.flat_speed()) >= bar)
	# The last way counts as far as it got.
	way += maxf(far - paths.length(paths.nearest(s.position), runner.goal), 0.0)
	return {above = float(above) / ticks, missed = trail.missed(), quick = way / SECONDS / 12.0}


## Lets one of them fight somebody who has not learned anything new.
func _fight(arena: Node3D, paths: ArenaPaths, taste: Runner.Taste, bar: float) -> Dictionary:
	var damage: Array[float] = [0.0, 0.0]
	var bots: Array[Node] = []
	for side in 2:
		var bot: Variant = load("res://scenes/bot.tscn").instantiate()
		bot.tuning = MoveTuning.new()
		bot.rules = MatchRules.new()
		for gun: Gun in root.get_node("Settings").guns:
			bot.arsenal.append(gun.get_script().new())
		bot.skill = BotSkill.of(LEVEL)
		bot.paths = paths
		bot.spawn = arena.get_node(["SpawnA", "SpawnB"][side])
		bot.was_hit.connect(func(hit: Hit) -> void:
			if hit.shooter != bot:
				damage[side] += hit.amount)
		if side == 0:
			bot.fighting = taste
		root.add_child(bot)
		bots.append(bot)
	var one: Variant = bots[0]
	var other: Variant = bots[1]
	var trail := Trail.new()
	var life := 0
	var above := 0
	var fights := 0
	for tick in roundi(SECONDS / TICK):
		await physics_frame
		if one.life != life:
			life = one.life
			trail.start_over()
		if one.down:
			continue
		var is_fight: bool = not other.down and Trace.is_clear(one, one.eyes(), other.eyes())
		trail.add(one.state, is_fight)
		fights += int(is_fight)
		above += int(is_fight and one.state.lasting(one.state.flat_speed()) >= bar)
	for bot in bots:
		bot.free()
	call_group(Projectile.GROUP, &"free")
	return {above = float(above) / maxi(fights, 1), missed = trail.missed(),
			won = damage[1] / maxf(damage[0] + damage[1], 1.0)}


## Where somebody has been, and how often shots would have missed them there. Whoever
## shoots is late by a moment and aims at where they seemed to be going, straight on or
## in a curve, whichever is better.
class Trail:
	## Ticks somebody is late with a bullet and with a rocket, and metres that are a miss.
	const LATE: Array[int] = [24, 72]
	const MISS: Array[float] = [0.4, 1.5]
	const TURN_TICKS := 6

	var _at := PackedVector3Array()
	var _speed := PackedVector3Array()
	var _shots := 0
	var _missed := 0.0

	func start_over() -> void:
		_at.clear()
		_speed.clear()

	func add(s: MoveState, is_shot_at := true) -> void:
		_at.append(s.position)
		_speed.append(s.velocity)
		# Looking every fourth tick is enough.
		var newest := _at.size() - 1
		if not is_shot_at or newest < LATE[-1] + TURN_TICKS or newest % 4 > 0:
			return
		for kind in LATE.size():
			var then := newest - LATE[kind]
			var time := LATE[kind] * TICK
			var speed := _speed[then]
			var before := _speed[then - TURN_TICKS]
			var turning := Vector2(speed.x, speed.z).angle_to(Vector2(before.x, before.z)) / (TURN_TICKS * TICK)
			var way := _at[newest] - _at[then]
			var straight := way - speed * time
			var curved := way - speed.rotated(Vector3.UP, turning * time * 0.5) * time
			# From four sides.
			for side in 4:
				var across := Vector3.RIGHT.rotated(Vector3.UP, side * PI / 4.0)
				var off := minf(absf(straight.dot(across)), absf(curved.dot(across)))
				_missed += float(off > MISS[kind])
				_shots += 1

	## From 0 to 1.
	func missed() -> float:
		return _missed / maxi(_shots, 1)
