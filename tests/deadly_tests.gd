extends "res://tests/test_case.gd"
## Places that nobody gets out of: who dies in them, who gets the point for it, and what
## you see and hear of it.

const Kind := DeadlyPlace.Kind
const Level := MatchRules.Opponent
const RIFLE := 0

var _game: Variant
var _player: Variant
var _settings: Variant


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	_settings.rules.opponent = Level.TARGET
	_settings.rules.map = MatchRules.Map.PLAYGROUND
	_settings.rules.kills_to_win = 50
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	await _wait(0.2)


func test_they_kill_at_once_no_matter_how_healthy_you_are() -> void:
	for kind: Kind in [Kind.VOID, Kind.LAVA, Kind.SHARKS]:
		_game.restart()
		_player.health = 100000.0
		var hits := _deaths_of(_player)
		await _drop_in(_player, kind)
		_check(_player.down and _player.health == 0.0, "%s: dead" % Kind.find_key(kind))
		_check(hits.size() == 1 and hits[0].place == kind and hits[0].shooter == _player and hits[0].gun == null,
				"%s: of the place alone" % Kind.find_key(kind))
		await _wait(Fighter.RESPAWN_TIME + 0.1)
		_check(not _player.down and hits.size() == 1, "%s: and back like after any other death" % Kind.find_key(kind))


func test_only_the_feet_count() -> void:
	_game.restart()
	var place := _place(_player.position + Vector3.DOWN * 0.1, Kind.LAVA)
	await _physics_ticks(5)
	_check(not _player.down, "right above it, you live")
	place.position.y += 0.2
	await _physics_ticks(2)
	_check(_player.down, "and with your feet in it, you do not")
	place.free()


func test_whoever_hit_you_shortly_before_has_pushed_you_in() -> void:
	for seconds: float in [0.1, 4.5, 5.2]:
		_game.restart()
		var them: Fighter = _game.rival()
		var hits := _deaths_of(_player)
		_hurt(_player, them, 1.0)
		# Hurting yourself in the meantime changes nothing.
		_hurt(_player, _player, 1.0)
		await _wait(seconds)
		await _drop_in(_player, Kind.VOID)
		var counts := seconds < 5.0
		_check(hits.size() == 1 and (hits[0].shooter == them) == counts and (hits[0].gun == _settings.guns[RIFLE]) == counts,
				"%.1f s later it %s their kill" % [seconds, "is" if counts else "is not"])
		_check(_game.tally_of(them).kills == int(counts), "and counts like that")
		_check(_game.tally_of(them).assists == int(not counts), "after that it is still an assist")
		_check(_game.tally_of(_player).counts() == [0, 0, 1, 0], "for you it is one death")


func test_a_push_from_the_last_life_is_forgotten() -> void:
	_game.restart()
	_hurt(_player, _game.rival(), 1000.0)
	await _wait(_settings.rules.respawn_after + 0.1)
	var hits := _deaths_of(_player)
	await _drop_in(_player, Kind.LAVA)
	_check(hits.size() == 1 and hits[0].shooter == _player, "you fell in on your own")


func test_in_a_duel_the_other_one_gets_the_point_either_way() -> void:
	_game.restart()
	var them: Fighter = _game.rival()
	await _drop_in(them, Kind.VOID)
	_check(_game.tally_of(_player).counts() == [1, 0, 0, 0], "a point without a kill (%s)" % [_game.tally_of(_player).counts()])
	await _wait(Fighter.RESPAWN_TIME + 0.1)
	_hurt(them, _player, 1.0)
	await _drop_in(them, Kind.VOID)
	_check(_game.tally_of(_player).counts() == [2, 1, 0, 0], "and one with it (%s)" % [_game.tally_of(_player).counts()])


func test_with_more_of_you_only_a_push_gives_a_point() -> void:
	_settings.change(_settings.rules, &"opponents", 2)
	await _wait(0.1)
	_game.restart()
	var them: Array[Fighter] = _game.others()
	await _drop_in(them[0], Kind.LAVA)
	_check(_all_points() == [0, 0, 0], "nobody gets one if they fall in on their own")
	await _wait(Fighter.RESPAWN_TIME + 0.1)
	_hurt(them[0], them[1], 1.0)
	_hurt(them[0], _player, 1.0)
	await _drop_in(them[0], Kind.LAVA)
	_check(_all_points() == [1, 0, 0], "but whoever hit them last (%s)" % [_all_points()])
	_check(_game.tally_of(them[1]).assists == 1, "and the one before has helped")
	_settings.change(_settings.rules, &"opponents", 1)
	await _wait(0.1)


func test_the_feed_shows_what_they_fell_into() -> void:
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	for kind: Kind in [Kind.VOID, Kind.LAVA, Kind.SHARKS]:
		_game.restart()
		var them: Fighter = _game.rival()
		await _drop_in(them, kind)
		_check(_says(feed.lines[-1]) == ["Target"], "only one name")
		_check(_guns_in(feed.lines[-1]) == 0 and _marks_in(feed.lines[-1]) == 1, "and what it was")
		await _wait(Fighter.RESPAWN_TIME + 0.1)
		_hurt(them, _player, 1.0)
		await _drop_in(them, kind)
		_check(_says(feed.lines[-1]) == ["You", "Target"], "with your name if you pushed them")
		_check(_guns_in(feed.lines[-1]) == 1 and _marks_in(feed.lines[-1]) == 1, "and your gun")


func test_the_screen_tells_you_what_happened() -> void:
	var words := {Kind.VOID: "into the void", Kind.LAVA: "into the lava", Kind.SHARKS: "in with the sharks"}
	for kind: Kind in words:
		_game.restart()
		await _drop_in(_player, kind)
		_check(_news() == "You fell %s" % words[kind], _news())
		await _wait(Fighter.RESPAWN_TIME + 0.1)
		_hurt(_player, _game.rival(), 1.0)
		await _drop_in(_player, kind)
		_check(_news() == "Target pushed you %s" % words[kind], _news())


func test_pushing_somebody_in_feels_like_any_kill() -> void:
	_game.restart()
	await _wait(1.0)
	var marks: Control = _game.get_node("Hud").get_node("%Sight").get_node("HitMarks")
	_hurt(_game.rival(), _player, 1.0)
	_check(marks._kill_left == 0.0, "a hit is no kill")
	await _drop_in(_game.rival(), Kind.VOID)
	await _wait(0.03)
	_check(marks._kill_left > 0.0 and marks.get_node("Kill").playing, "but the fall is, with its mark and sound")


# --- Helpers --------------------------------------------------------------


## Lets the ground under them become deadly for a moment.
func _drop_in(who: Fighter, kind: Kind) -> void:
	var place := _place(who.position + Vector3.UP * 0.5, kind)
	await _physics_ticks(2)
	place.free()


func _place(at: Vector3, kind: Kind) -> DeadlyPlace:
	var place := DeadlyPlace.new()
	place.kind = kind
	place.size = Vector3(4, 3, 4)
	_game.arena.add_child(place)
	place.global_position = at
	return place


func _hurt(who: Fighter, by: Fighter, amount: float) -> void:
	var hit := Hit.new()
	hit.amount = amount
	hit.shooter = by
	hit.gun = _settings.guns[RIFLE]
	hit.from = by.eyes()
	who.take(hit)


## Fills up with every death of theirs.
func _deaths_of(who: Fighter) -> Array[Hit]:
	var hits: Array[Hit] = []
	who.died.connect(func(hit: Hit) -> void: hits.append(hit))
	return hits


func _all_points() -> Array:
	return _game.everybody().map(func(who: Fighter) -> int: return _game.tally_of(who).points)


func _news() -> String:
	return _game.get_node("Hud").get_node("%BannerTitle").text


func _says(line: Node) -> Array:
	return line.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


func _guns_in(line: Node) -> int:
	return line.find_children("*", "TextureRect", true, false).size()


func _marks_in(line: Node) -> int:
	return line.get_child(0).get_children().filter(func(part: Node) -> bool: return part.get_class() == "Control").size()
