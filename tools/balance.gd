extends SceneTree
## Lets two equal opponents fight each other, to find guns that are too strong or too
## weak. Every gun meets every other one, with nothing else to use. Then both carry
## three guns and a blade, as in a real match: does a gun help whoever has it against
## somebody who does not? And in the end each side has a blade of its own.
## Run it after changing a gun:
##   godot --headless --fixed-fps 120 --path . -s tools/balance.gd -- extra_hard 10
## The level is easy, medium, hard or extra_hard. The number is how many minutes each
## pair fights: the longer, the surer. It uses the numbers in scripts/guns, not the ones
## you saved in the game. They fight on every map for the same time.
## With the word abilities at the end, everybody has a single gun, a blade and two
## abilities, as in a match with those. Then there is only the first of these tables.
## With the word cards, both have their guns as in a real match, but other cards in every
## life. Then it tells for each card how much it helps against somebody without it.

const ARENAS: Array[String] = [
	"res://scenes/arena/figure_eight", "res://scenes/arena/playground", "res://scenes/arena/octagon",
	"res://scenes/arena/yin_yang",
]
const SPAWNS := ["SpawnA", "SpawnB"]
const TICKS := 120
## Fights with three guns go on for as long as this many pairs.
const REAL_MATCHES := 12
## And those of somebody with a blade against somebody without for this many.
const BLADE_MATCHES := 4
## With cards, there are only fights for as long as this many pairs, and so many cards for each.
const CARD_MATCHES := 40
const HAND := 3

var _level := MatchRules.Opponent.EXTRA_HARD
var _mode := MatchRules.Mode.GUNS
var _minutes := 10.0
var _paths: ArenaPaths
var _arena: Node3D
## Empty in a match without cards.
var _deck: Array[Card] = []
## Kills from the red and from the teal half of the map.
var _halves := [0, 0]


## Somebody died: which side it was, with what they were killed, and the names of all
## that each side had with it.
class Death:
	var side := 0
	var gun: Gun
	var sets: Array = [[], []]


func _initialize() -> void:
	# The settings are only there from the first frame on.
	await process_frame
	for word in OS.get_cmdline_user_args():
		if word.is_valid_float():
			_minutes = word.to_float()
		elif word in ["abilities", "cards"]:
			_mode = MatchRules.Mode[word.to_upper()]
		else:
			_level = MatchRules.Opponent[word.to_upper()]
	var settings: Variant = root.get_node("Settings")
	var everything: Array[Gun] = []
	for gun: Gun in settings.guns:
		everything.append(gun.get_script().new())
	if _mode == MatchRules.Mode.CARDS:
		_deck = settings.cards_with(settings.with_values({}))
		await _compare_cards(everything)
		quit()
		return
	var guns := everything.filter(func(gun: Gun) -> bool: return not gun is Blade)
	var blades := everything.filter(func(gun: Gun) -> bool: return gun is Blade)
	var others := blades if _mode == MatchRules.Mode.ABILITIES else []

	# How many kills each gun got against each other one.
	var kills := []
	for i in guns.size():
		kills.append([])
		kills[i].resize(guns.size())
		kills[i].fill(Vector2i.ZERO)
	for i in guns.size():
		for j in range(i + 1, guns.size()):
			var score := await _compare([guns[i]] + others, [guns[j]] + others)
			kills[i][j] = score
			kills[j][i] = Vector2i(score.y, score.x)
	if _mode == MatchRules.Mode.ABILITIES:
		_show(guns, kills)
	else:
		await _compare_sets(everything, guns, blades, kills)
	print("The red half got %s percent of all %d kills." % [
			_percent(Vector2i(_halves[0], _halves[1])), _halves[0] + _halves[1]])
	_paths = null
	quit()


## Three guns and a blade for everybody, or no blade for one of them, or another one.
func _compare_sets(everything: Array, guns: Array, blades: Array, kills: Array) -> void:
	var deaths: Array[Death] = []
	for part in REAL_MATCHES:
		printraw(".")
		_open(ARENAS[part % ARENAS.size()])
		deaths += await _fight(everything, everything, _minutes)
	var armed := Vector2i.ZERO
	for part in BLADE_MATCHES:
		armed += await _compare(everything, guns)
	# The kills that each blade got against the others, and theirs.
	var duels: Array[Vector2i] = []
	duels.resize(blades.size())
	for i in blades.size():
		for j in range(i + 1, blades.size()):
			var score := await _compare(guns + [blades[i]], guns + [blades[j]])
			duels[i] += score
			duels[j] += Vector2i(score.y, score.x)
	_show(guns, kills, deaths)
	_show_blades(blades, duels, deaths, armed)


func _compare_cards(everything: Array) -> void:
	var deaths: Array[Death] = []
	for part in CARD_MATCHES:
		printraw(".")
		_open(ARENAS[part % ARENAS.size()])
		deaths += await _fight(everything, everything, _minutes)
	print("\nPercent of the kills for whoever has a card against somebody without it, %s opponents\n" % _level_name())
	var titles := _deck.map(func(card: Card) -> String: return card.title)
	titles.sort_custom(func(one: String, other: String) -> bool:
		return _share(_with_and_without(one, deaths)) > _share(_with_and_without(other, deaths)))
	var fewest := INF
	for title: String in titles:
		var score := _with_and_without(title, deaths)
		fewest = minf(fewest, score.x + score.y)
		print("%-16s%4s" % [title, _percent(score)])
	print("\nChance alone moves these numbers by up to %.0f." % (98.0 / sqrt(maxf(fewest, 1.0))))


func _open(title: String) -> void:
	if _arena:
		_arena.free()
	_arena = load(title + ".tscn").instantiate()
	root.add_child(_arena)
	_paths = load(title + "_paths.res")
	_paths.prepare()


## Both fight equally long from each side of each map, so that does not matter.
func _compare(ours: Array, theirs: Array) -> Vector2i:
	printraw(".")
	var score := Vector2i.ZERO
	var each := _minutes * 0.5 / ARENAS.size()
	for title in ARENAS:
		_open(title)
		var there := _score(await _fight(ours, theirs, each))
		var back := _score(await _fight(theirs, ours, each))
		score += Vector2i(there.x + back.y, there.y + back.x)
	return score


func _fight(red: Array, teal: Array, minutes: float) -> Array[Death]:
	var deaths: Array[Death] = []
	var bots: Array[Node] = []
	for side in 2:
		var bot: Variant = load("res://scenes/bot.tscn").instantiate()
		bot.tuning = MoveTuning.new()
		bot.rules = MatchRules.new()
		bot.rules.mode = _mode
		bot.arsenal.assign([red, teal][side])
		bot.abilities.assign(root.get_node("Settings").abilities.map(
				func(ability: Ability) -> Ability: return ability.get_script().new()))
		bot.guns.last = 0
		bot.skill = BotSkill.of(_level)
		bot.paths = _paths
		bot.spawn = _arena.get_node(SPAWNS[side])
		bot.deck = _deck
		bot.died.connect(func(hit: Hit) -> void:
			deaths.append(_note(side, hit, bots))
			_hand_out(bot))
		root.add_child(bot)
		_hand_out(bot)
		bots.append(bot)
	for tick in int(minutes * 60.0 * TICKS):
		await physics_frame
	for bot in bots:
		bot.free()
	call_group(Projectile.GROUP, &"free")
	var score := _score(deaths)
	_halves[0] += score.x
	_halves[1] += score.y
	return deaths


func _note(side: int, hit: Hit, bots: Array[Node]) -> Death:
	var death := Death.new()
	death.side = side
	death.gun = hit.gun
	death.sets = bots.map(func(bot: Variant) -> Array:
		return bot.carried.map(func(i: int) -> String: return bot.arsenal[i].title)\
				+ Array(bot.cards).map(func(i: int) -> String: return _deck[i].title))
	return death


## Any cards that go together, for their next life.
func _hand_out(bot: Variant) -> void:
	var hand := PackedInt32Array()
	while _deck and hand.size() < HAND:
		hand.append(Deck.deal(_deck, hand)[0])
	bot.cards = hand


## The kills of both sides.
func _score(deaths: Array[Death]) -> Vector2i:
	var score := Vector2i.ZERO
	for death in deaths:
		score[1 - death.side] += 1
	return score


## The kills of whoever had it and of whoever had not, while only one of them had it.
func _with_and_without(title: String, deaths: Array[Death]) -> Vector2i:
	var score := Vector2i.ZERO
	for death in deaths:
		if (title in death.sets[0]) != (title in death.sets[1]):
			score[int(title in death.sets[death.side])] += 1
	return score


func _show(guns: Array, kills: Array, deaths: Array[Death] = []) -> void:
	print("\nPercent of the kills, %s opponents, %s minutes for each pair\n" % [_level_name(), String.num(_minutes)])
	var words := guns.map(func(gun: Gun) -> String: return gun.title.get_slice(" ", 0))
	var line := "%-10s" % ""
	for word: String in words + ["Average"] + (["In a set"] if deaths else []):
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
		line += "%9.0f" % (100.0 * sum / (guns.size() - 1))
		fewest = minf(fewest, seen)
		if deaths:
			var in_a_set := _with_and_without(guns[i].title, deaths)
			line += "%9s" % _percent(in_a_set)
			fewest = minf(fewest, in_a_set.x + in_a_set.y)
		print(line)
	if deaths:
		print("\nIn a set: both carry three guns and a melee weapon, and only one of them has this gun.")
	print("\nChance alone moves the last numbers by up to %.0f, and a single pair by more." % (98.0 / sqrt(maxf(fewest, 1.0))))


func _show_blades(blades: Array, duels: Array[Vector2i], deaths: Array[Death], armed: Vector2i) -> void:
	var cuts := deaths.filter(func(death: Death) -> bool: return death.gun is Blade).size()
	print("Melee weapons made %s percent of the %d kills with sets. With one you get %s percent" % [
			_percent(Vector2i(cuts, deaths.size() - cuts)), deaths.size(), _percent(armed)])
	print("of the kills against somebody who has none (%d kills)." % (armed.x + armed.y))
	print("With the same guns, but another melee weapon than the other side:")
	for i in blades.size():
		print("  %-16s %s percent of %d kills" % [blades[i].title, _percent(duels[i]), duels[i].x + duels[i].y])


func _level_name() -> String:
	return String(MatchRules.Opponent.find_key(_level)).to_lower()


func _percent(score: Vector2i) -> String:
	return "%.0f" % (100.0 * _share(score))


func _share(score: Vector2i) -> float:
	return float(score.x) / maxi(score.x + score.y, 1)
