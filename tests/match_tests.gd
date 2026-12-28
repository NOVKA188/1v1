extends "res://tests/test_case.gd"
## Plays whole matches in the real game: who gets the point, who wins, and what
## the menu changes.

const Level := MatchRules.Opponent

var _game: Variant
var _player: Variant
var _settings: Variant


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	_settings.rules.opponent = Level.TARGET
	_settings.rules.kills_to_win = 2
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	await _wait(0.2)


func test_both_start_on_their_own_side() -> void:
	_game.restart()
	_check(_game.rival() != null, "there is somebody to fight")
	_near(_player.position.x, -_game.rival().position.x, 0.01, "same distance from the middle")
	_near(_player.position.z, -_game.rival().position.z, 0.01, "same distance to the side")


func test_the_first_to_the_limit_wins_and_a_new_match_starts() -> void:
	_game.restart()
	var winners: Array[Fighter] = []
	var keep := func(winner: Fighter) -> void: winners.append(winner)
	_game.ended.connect(keep)

	_beat(_game.rival(), _player)
	_check(_points(_player) == 1 and _points(_game.rival()) == 0, "your kill counts")
	_check(_text("Yours") == "1" and _text("Theirs") == "0", "and shows")
	_check(winners.is_empty(), "one is not enough")
	await _wait(Fighter.RESPAWN_TIME + 0.1)
	_check(not _game.rival().down, "they come back")

	_beat(_game.rival(), _player)
	_check(winners == [_player], "the second one wins")
	_check(_shows("You win"), "and says so")
	_beat(_player, _game.rival())
	_check(_points(_game.rival()) == 0, "after that, nothing counts")
	await _wait(_game.LAST_LOOK + 0.1)
	_check(_points(_player) == 0 and not _game.is_over(), "then the next match starts")
	_check(not _player.down and not _game.rival().down, "with everybody back")
	_check(not _shows("You win"), "and the news gone")
	_game.ended.disconnect(keep)


func test_dying_gives_them_the_point_even_if_it_was_your_own_rocket() -> void:
	_game.restart()
	_beat(_player, _game.rival())
	_check(_points(_game.rival()) == 1, "their kill counts")
	_check(_shows("Target got you"), "and you hear who it was")
	await _wait(_settings.rules.respawn_after + 0.1)
	_check(not _player.down and not _shows("Target got you"), "then you are back")
	_beat(_player, _player)
	_check(_points(_game.rival()) == 2 and _points(_player) == 0, "so does blowing yourself up")


func test_kills_deaths_and_assists_are_counted_for_both() -> void:
	_settings.rules.kills_to_win = 20
	for turned: bool in [false, true]:
		_game.restart()
		var one: Fighter = _game.rival() if turned else _player
		var other: Fighter = _player if turned else _game.rival()
		var ones: Tally = _game.tally_of(one)
		var others: Tally = _game.tally_of(other)
		_beat(other, one)
		_check(ones.counts() == [1, 1, 0, 0] and others.counts() == [0, 0, 1, 0], "a kill, and a death for the other one")

		await _wait(_settings.rules.respawn_after + 0.1)
		_beat(other, other)
		_check(ones.counts() == [2, 1, 0, 0] and others.counts() == [0, 0, 2, 0],
				"blowing yourself up is only a death, but the point is still theirs")

		await _wait(Fighter.RESPAWN_TIME + 0.1)
		_beat(other, one, 10.0)
		_beat(other, other)
		_check(ones.counts() == [3, 1, 0, 1] and others.counts() == [0, 0, 3, 0], "an assist if they had hurt you before")

		await _wait(Fighter.RESPAWN_TIME + 0.1)
		_beat(other, other)
		_check(ones.counts() == [4, 1, 0, 1] and others.counts() == [0, 0, 4, 0], "but only in that life")
	_game.restart()
	for who: Fighter in _game.everybody():
		_check(_game.tally_of(who).counts() == [0, 0, 0, 0], "a new match starts at zero")
	_settings.rules.kills_to_win = 2


func test_accuracy_is_how_many_shots_hit() -> void:
	_settings.rules.kills_to_win = 20
	_settings.rules.health = 400.0
	_game.restart()
	var them: Fighter = _game.rival()
	var yours: Tally = _game.tally_of(_player)
	_check(yours.accuracy() == "-", "nothing to say before the first shot")
	for shot in 4:
		_player.guns.current = 1
		_player.state.position = them.position + Vector3.BACK * 2.0
		# Two of them go right into the body with all pellets, and two into the sky.
		_player._trigger.aim = (them.middle() - _player.eyes()).normalized() if shot < 2 else Vector3.UP
		_player._on_fired(_settings.guns[1], shot)
		await tree.physics_frame
	_check([yours.shots, yours.hits] == [4, 2], "a shotgun's pellets are one shot (%d, %d)" % [yours.shots, yours.hits])
	_check(yours.accuracy() == "50 %" and _game.tally_of(them).accuracy() == "-", "two of four hit")
	await _wait(0.1)
	_check(_text("YourAim") == "50 % hit" and _text("TheirAim") == "", "and the score at the top tells")

	_player.guns.current = _player.carried[-1]
	_player._trigger.aim = Vector3.UP
	_player._on_fired(_player.gun(), 5)
	_check(yours.shots == 4, "a slash is no shot")
	_beat(_player, _player, 5.0)
	_check(yours.hits == 2, "hurting yourself is no hit")
	var sent_back := Hit.new()
	sent_back.shooter = _player
	sent_back.gun = _settings.guns[2]
	sent_back.is_special = true
	sent_back.amount = 5.0
	them.take(sent_back)
	_check([yours.shots, yours.hits] == [4, 2], "nor is what they fired and you sent back")
	await tree.physics_frame
	for one in 3:
		var blast := Hit.new()
		blast.shooter = _player
		blast.gun = _settings.guns[2]
		blast.amount = 5.0
		_game._on_landed_hit(them, blast)
	_check(yours.hits == 3, "a blast that hurts three at once is one shot that hit")
	_game.restart()
	_check(_game.tally_of(_player).accuracy() == "-", "a new match starts over")
	_settings.rules.health = 100.0
	_settings.rules.kills_to_win = 2


func test_the_board_shows_both_while_you_hold_its_key() -> void:
	_settings.rules.kills_to_win = 20
	_game.restart()
	_beat(_game.rival(), _player)
	await _wait(Fighter.RESPAWN_TIME + 0.1)
	_beat(_player, _game.rival(), 10.0)
	_beat(_player, _player)
	await _wait(0.1)
	var board: Control = _game.get_node("Hud").get_node("%Board")
	_check(not board.visible, "it is out of the way")
	Input.action_press("scores")
	await _wait(0.1)
	_check(board.visible, "then it is there")
	_check(_line(board, 0) == ["You", "1", "1", "0", "-"], "you: %s" % [_line(board, 0)])
	_check(_line(board, 1) == ["Target", "0", "1", "1", "-"], "them: %s" % [_line(board, 1)])
	_check("First to 20" in _words(board) and _words(board).any(func(text: String) -> bool: return text.begins_with("A: ")),
			"with the limit and what A means")
	Input.action_release("scores")
	await _wait(0.1)
	_check(not board.visible, "and gone again")
	_settings.rules.kills_to_win = 2


func test_the_board_is_there_after_the_last_kill() -> void:
	_game.restart()
	var board: Control = _game.get_node("Hud").get_node("%Board")
	_beat(_game.rival(), _player)
	await _wait(Fighter.RESPAWN_TIME + 0.1)
	_check(not board.visible, "not before that")
	_beat(_game.rival(), _player)
	await _wait(0.1)
	_check(board.visible and _line(board, 0) == ["You", "2", "0", "0", "-"], "both can look at it")
	await _wait(_game.LAST_LOOK + 0.1)
	_check(not board.visible, "until the next match")


func test_t_starts_a_new_match() -> void:
	_game.restart()
	_beat(_game.rival(), _player)
	Input.action_press("respawn")
	await _physics_ticks(2)
	Input.action_release("respawn")
	_check(_points(_player) == 0 and _text("Yours") == "0", "the score is clean")
	_check(not _game.rival().down, "and they are back too")


func test_the_menu_changes_who_you_play() -> void:
	_game.restart()
	_beat(_game.rival(), _player)
	for level: Level in [Level.EXTRA_HARD, Level.EASY]:
		_settings.change(_settings.rules, &"opponent", level)
		await _wait(0.1)
		_check(_game.rival().skill.reaction == BotSkill.of(level).reaction, "the new one plays that well")
		_check(_points(_player) == 0, "it is a new match")
	_settings.change(_settings.rules, &"opponent", Level.NONE)
	await _wait(0.1)
	_check(tree.get_nodes_in_group(Fighter.GROUP).size() == 1, "then you are alone")
	_check(not _game.get_node("Hud").get_node("%Score").visible, "without a score")
	_beat(_player, _player)
	_check(_game.tally_of(_player).deaths == 0, "and nobody keeps score")
	_settings.change(_settings.rules, &"opponent", Level.TARGET)
	await _wait(0.1)


func test_the_menu_changes_the_map() -> void:
	_game.restart()
	_beat(_game.rival(), _player)
	for map: MatchRules.Map in [MatchRules.Map.PLAYGROUND, MatchRules.Map.OCTAGON, MatchRules.Map.TEMPLE_TOWN,
			MatchRules.Map.YIN_YANG, MatchRules.Map.COASTER_PARK, MatchRules.Map.LAUNCH_SITE, MatchRules.Map.FIGURE_EIGHT]:
		_settings.change(_settings.rules, &"map", map)
		await _wait(0.2)
		var title: String = MatchRules.Map.find_key(map)
		_check(_game.arena.scene_file_path == _game.MAPS[map] + ".tscn", "%s is there" % title)
		_check(_points(_player) == 0, "it is a new match")
		var start: Vector3 = _game.arena.get_node("SpawnA").global_position
		_near(_player.position.distance_to(start), 0.0, 0.1, "you stand at its start, metres off")
		_check(_player.state.on_ground(), "with ground under your feet")
		_check(_game.rival().paths.made_for == ArenaPaths.fingerprint(_game.arena), "they know their way there")
	_check(_game.spawns().size() == 8, "nothing of the other map is left")


## Everybody has these numbers in their settings already.
func test_opponents_keep_their_numbers() -> void:
	_check([Level.NONE, Level.TARGET, Level.EASY, Level.MEDIUM, Level.HARD, Level.EXTRA_HARD] == [0, 1, 2, 3, 4, 5], "the old ones")
	var numbers := Level.values()
	numbers.sort()
	_check(numbers == range(Level.size()), "and nobody has the number of somebody else (%s)" % [numbers])


func test_a_dummy_stands_still_and_never_shoots() -> void:
	_settings.rules.kills_to_win = 20
	_settings.rules.opponents = 3
	_settings.change(_settings.rules, &"opponent", Level.DUMMY)
	var dummies: Array = _game.others()
	var shots := [0]
	var starts := {}
	for who: Fighter in dummies:
		who.fired.connect(func(_gun: Gun) -> void: shots[0] += 1)
	await _wait(0.5)
	for who: Fighter in dummies:
		starts[who] = [who.position, who.yaw]
	_check(dummies.size() == 3 and _game.name_of(dummies[0]) != "Dummy", "as many as you want")
	var one: Fighter = dummies[0]
	_player._mover.place(_player.state, one.position + Vector3.RIGHT)
	_player.position = one.position + Vector3.RIGHT
	_beat(one, _player, 30.0)
	await _wait(3.0)
	for who: Fighter in dummies:
		_near(who.position.distance_to(starts[who][0]), 0.0, 0.01, "metres that one of them moved")
		_check(who.yaw == starts[who][1], "it does not turn around either")
	_check(shots[0] == 0 and one.health == 70.0 and _player.health == 100.0, "though you stand next to it and hurt it")
	_beat(one, _player)
	await _wait(Fighter.RESPAWN_TIME + 0.2)
	_check(not one.down and one.health == 100.0, "it comes back")
	_near(one.position.distance_to(starts[one][0]), 0.0, 0.01, "metres from where it was")
	_check(one.yaw == starts[one][1], "the same way around")
	_settings.change(_settings.rules, &"opponents", 1)
	_check(_game.name_of(_game.rival()) == "Dummy", "a single one has its name")
	_settings.change(_settings.rules, &"opponent", Level.TARGET)
	_settings.rules.kills_to_win = 2


func test_health_packs_can_be_switched_off() -> void:
	_game.restart()
	var packs := Nearby.all(HealthPack.GROUP, _game)
	_check(packs.size() == 5, "the duel map has them")
	for wanted: bool in [false, true]:
		_settings.change(_settings.rules, &"health_packs", wanted)
		_check(packs.all(func(pack: HealthPack) -> bool: return pack.visible == wanted), "there: %s" % wanted)
		_player._mover.place(_player.state, packs[1].global_position)
		_player.position = packs[1].global_position
		_player.health = 40.0
		await _wait(0.1)
		_check((_player.health > 40.0) == wanted, "and they heal you: %s" % wanted)
	packs[0].wait_left = 9.0
	_game.restart()
	_check(packs[0].wait_left == 0.0, "a new match brings all of them back")
	_settings.change(_settings.rules, &"health_packs", false)
	for map: int in MatchRules.Map.values():
		_settings.change(_settings.rules, &"map", map)
		packs = Nearby.all(HealthPack.GROUP, _game)
		# Nobody gets well again on a sumo ring.
		_check((packs.size() > 2) == (map != MatchRules.Map.SKY_PILLAR) and packs.all(func(pack: HealthPack) -> bool: return not pack.visible),
				"%s keeps none of its %d" % [MatchRules.Map.find_key(map), packs.size()])
	_settings.change(_settings.rules, &"map", MatchRules.Map.FIGURE_EIGHT)
	_settings.change(_settings.rules, &"health_packs", true)


func test_dodgeball_leaves_everybody_only_a_bat_and_brings_one_rocket() -> void:
	_settings.rules.opponents = 2
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DODGEBALL)
	var bat: int = _settings.guns.find_custom(func(gun: Gun) -> bool: return gun is BaseballBat)
	var dash: int = _settings.abilities.find_custom(func(ability: Ability) -> bool: return ability is Slipstream)
	_check(_game.everybody().size() == 3, "three of you")
	for who: Fighter in _game.everybody():
		_check(who.carried == [bat] and who.gun() is BaseballBat and who.equipped == [dash], "%s has nothing else but a dash" % _game.name_of(who))
	await _wait(Dodgeball.BREAK + 0.2)
	_check(_rockets().size() == 1 and _game.dodgeball.rocket == _rockets()[0], "there is a rocket")
	_check(_game.dodgeball.rocket.paths == _game.others()[0].paths, "which knows its way around")
	await _wait(8.0)
	_check(_rockets().size() <= 1, "and never a second one")

	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(Dodgeball.BREAK + 0.2)
	_check(_rockets().is_empty() and _player.carried.size() == 4 and _player.equipped.is_empty(), "with guns there is none")
	_settings.change(_settings.rules, &"opponents", 1)


func test_whoever_misses_the_rocket_gives_the_other_one_a_point() -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DODGEBALL)
	var them: Fighter = _game.rival()
	for case: Array in [[them, _player, [1, 0]], [_player, them, [0, 1]], [them, them, [1, 0]]]:
		_game.restart()
		_serve(case[0], case[1])
		_check([_points(_player), _points(them)] == case[2], "after a rocket from %s to %s it stands %d to %d" % [
				_game.name_of(case[1]), _game.name_of(case[0]), _points(_player), _points(them)])
		var kills: int = _game.tally_of(case[1]).kills
		_check(kills == (1 if case[0] != case[1] else 0), "which is a kill only for whoever batted it")
		_check(_game.tally_of(_player).accuracy() == "-", "and has nothing to do with how well anybody aims")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)


func test_the_last_rocket_ends_a_match_of_dodgeball() -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DODGEBALL)
	_game.restart()
	_serve(_game.rival(), _player)
	await _wait(Fighter.RESPAWN_TIME + Dodgeball.BREAK + 0.2)
	_check(_rockets().size() == 1, "after a hit the next one comes")
	_serve(_game.rival(), _player)
	_check(_game.is_over() and _shows("You win"), "until somebody has won")
	await _wait(_game.LAST_LOOK - 0.5)
	_check(_rockets().is_empty(), "then no more of them come")
	await _wait(Dodgeball.BREAK + 1.0)
	_check(not _game.is_over() and _rockets().size() == 1, "before the next match")
	_settings.change(_settings.rules, &"map", MatchRules.Map.PLAYGROUND)
	_check(_rockets().is_empty(), "another map begins without one")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	_settings.change(_settings.rules, &"map", MatchRules.Map.FIGURE_EIGHT)


## Left alone, the engine lets every sound that is close enough grow just as loud.
func test_nothing_beside_you_gets_painfully_loud() -> void:
	var last := AudioServer.get_bus_effect_count(0) - 1
	_check(AudioServer.get_bus_effect(0, last) is AudioEffectHardLimiter and AudioServer.is_bus_effect_enabled(0, last),
			"a limiter keeps the mix from distorting, and it comes last, so whatever echoes is in it")
	_game.restart()
	for gun: Gun in _settings.guns:
		_game.rival().fired.emit(gun)
	var at: Vector3 = _player.position
	Effects.sound(_player, at, preload("res://audio/click.wav"), -20.0)
	var found := tree.root.find_children("*", "AudioStreamPlayer3D", true, false)
	var others := found.filter(func(sound: AudioStreamPlayer3D) -> bool:
			return sound.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED)
	_check(others.size() > 20, "%d sounds from others" % others.size())
	for sound: AudioStreamPlayer3D in others:
		_check(sound.max_db <= 1.0, "%s stays below %.0f dB" % [sound.name, sound.max_db])


func test_a_whole_match_against_a_hard_opponent_ends() -> void:
	seed(2)
	_settings.change(_settings.rules, &"opponent", Level.EXTRA_HARD)
	var winners: Array[Fighter] = []
	var keep := func(winner: Fighter) -> void: winners.append(winner)
	_game.ended.connect(keep)
	var time := 0.0
	while winners.is_empty() and time < 90.0:
		await _wait(0.5)
		time += 0.5
	_check(winners == [_game.rival()], "standing around loses (%.0f s)" % time)
	_game.ended.disconnect(keep)
	_settings.change(_settings.rules, &"opponent", Level.TARGET)


func _beat(who: Fighter, by: Fighter, damage := 10000.0) -> void:
	var hit := Hit.new()
	hit.amount = damage
	hit.shooter = by
	hit.gun = _settings.guns[0]
	who.take(hit)


## Somebody has batted the rocket, and it gets the other one at once. Nobody has hit the first
## one yet.
func _serve(to: Fighter, from: Fighter) -> void:
	var game: Dodgeball = _game.dodgeball
	if not is_instance_valid(game.rocket):
		game._serve(to)
	game.rocket.shooter = from
	game.rocket.target = to
	game.rocket.is_turned = from != to
	game.rocket._strike()


func _rockets() -> Array[Node]:
	return Nearby.all(Projectile.GROUP, _game).filter(func(shot: Projectile) -> bool: return not shot.is_queued_for_deletion())


func _points(who: Fighter) -> int:
	return _game.tally_of(who).points


func _text(label: String) -> String:
	return _game.get_node("Hud").get_node("%" + label).text


## The name and the four words of one line.
func _line(board: Control, which: int) -> Array:
	return [board._lines[which].title.text] + board._lines[which].words.map(func(label: Label) -> String: return label.text)


## Everything it says.
func _words(board: Control) -> Array:
	return board.find_children("*", "Label", true, false)\
			.filter(func(label: Label) -> bool: return label.is_visible_in_tree())\
			.map(func(label: Label) -> String: return label.text)


func _shows(title: String) -> bool:
	return _game.get_node("Hud").get_node("%Banner").visible and _text("BannerTitle") == title
