extends SceneTree
## Lets two equal opponents fight each other, to find guns that are too strong or too
## weak. Every gun meets every other one, and then somebody who carries all of them.
## Run it after changing a gun:
##   godot --headless --fixed-fps 120 --path . -s tools/balance.gd -- hard 10
## The level is easy, medium or hard. The number is how many minutes each pair fights:
## the longer, the surer. It uses the numbers in scripts/guns, not the ones you saved
## in the game.

const ARENA := "res://scenes/arena/figure_eight"
const SPAWNS := ["SpawnA", "SpawnB"]
const TICKS := 120

var _level := MatchRules.Opponent.HARD
var _minutes := 10.0
var _paths: ArenaPaths
var _arena: Node3D
## Kills from the red and from the teal half of the map.
var _halves := [0, 0]


func _initialize() -> void:
	# The settings are only there from the first frame on.
	await process_frame
	for word in OS.get_cmdline_user_args():
		if word.is_valid_float():
			_minutes = word.to_float()
		else:
			_level = MatchRules.Opponent[word.to_upper()]
	var guns: Array[Gun] = []
	for gun: Gun in root.get_node("Settings").guns:
		guns.append(gun.get_script().new())
	_arena = load(ARENA + ".tscn").instantiate()
	root.add_child(_arena)
	_paths = load(ARENA + "_paths.res")
	_paths.prepare()

	# How many kills each gun got against each other one. The last place in every row
	# is for its fight against all of them.
	var kills := []
	for i in guns.size():
		kills.append([])
		kills[i].resize(guns.size() + 1)
		kills[i].fill(Vector2i.ZERO)
	for i in guns.size():
		for j in range(i + 1, guns.size()):
			var score := await _compare([guns[i]], [guns[j]])
			kills[i][j] = score
			kills[j][i] = Vector2i(score.y, score.x)
		kills[i][-1] = await _compare([guns[i]], guns)
	_show(guns, kills)
	_paths = null
	quit()


## Both fight half the time from each side of the map, so it does not matter.
func _compare(ours: Array[Gun], theirs: Array[Gun]) -> Vector2i:
	printraw(".")
	var there := await _fight(ours, theirs)
	var back := await _fight(theirs, ours)
	return Vector2i(there.x + back.y, there.y + back.x)


func _fight(red: Array[Gun], teal: Array[Gun]) -> Vector2i:
	var kills := [0, 0]
	var bots: Array[Node] = []
	for side in 2:
		var bot: Variant = load("res://scenes/bot.tscn").instantiate()
		bot.tuning = MoveTuning.new()
		bot.rules = MatchRules.new()
		bot.arsenal = [red, teal][side]
		bot.guns.last = 0
		bot.skill = BotSkill.of(_level)
		bot.paths = _paths
		bot.spawn = _arena.get_node(SPAWNS[side])
		bot.died.connect(func(_hit: Hit) -> void: kills[1 - side] += 1)
		root.add_child(bot)
		bots.append(bot)
	for tick in int(_minutes * 30.0 * TICKS):
		await physics_frame
	for bot in bots:
		bot.free()
	call_group(Projectile.GROUP, &"free")
	_halves[0] += kills[0]
	_halves[1] += kills[1]
	return Vector2i(kills[0], kills[1])


func _show(guns: Array[Gun], kills: Array) -> void:
	print("\nPercent of the kills, %s opponents, %s minutes for each pair\n" % [
			MatchRules.Opponent.find_key(_level).to_lower(), String.num(_minutes)])
	var words := guns.map(func(gun: Gun) -> String: return gun.title.get_slice(" ", 0))
	var line := "%-10s" % ""
	for word: String in words + ["Average", "All guns"]:
		line += "%9s" % word
	print(line)
	var fewest := INF
	for i in guns.size():
		line = "%-10s" % words[i]
		var sum := 0.0
		var seen := 0
		for j in guns.size():
			line += "%9s" % ("-" if i == j else _percent(kills[i][j]))
			sum += _share(kills[i][j]) if i != j else 0.0
			seen += kills[i][j].x + kills[i][j].y
		fewest = minf(fewest, seen)
		print(line, "%9.0f" % (100.0 * sum / (guns.size() - 1)), "%9s" % _percent(kills[i][-1]))
	print("\nChance alone moves an average by up to %.0f, and a single pair by more." % (98.0 / sqrt(maxf(fewest, 1.0))))
	print("The red half got %s percent of all %d kills." % [
			_percent(Vector2i(_halves[0], _halves[1])), _halves[0] + _halves[1]])


func _percent(score: Vector2i) -> String:
	return "%.0f" % (100.0 * _share(score))


func _share(score: Vector2i) -> float:
	return float(score.x) / maxi(score.x + score.y, 1)
