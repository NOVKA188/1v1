extends "res://tests/test_case.gd"
## Whoever makes no sound for too long is given away: what counts as one, who it happens to,
## and what both sides see of it.

## This fast, the wind around somebody can be heard.
const LOUD := 20.0

var _game: Variant
var _player: Variant
var _settings: Variant


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	_settings.rules.map = MatchRules.Map.PLAYGROUND
	_settings.options.third_person = false
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	await _wait(0.2)


func test_you_are_given_away_after_ten_seconds_without_a_sound() -> void:
	_game.restart()
	_keep_loud(_game.rival())
	_check(_settings.rules.reveal_after == 10.0, "10 s")
	await _wait(6.8)
	_check(not _warning().visible, "nothing to read at first")
	await _wait(0.5)
	_check(_warning().visible and _warning().text == "Make a sound or they see you in 3", "then a warning (%s)" % _warning().text)
	await _wait(2.5)
	_check(not _player.is_revealed and _warning().text.ends_with("in 1"), "not yet at 9.8 s (%s)" % _warning().text)
	await _wait(0.4)
	_check(_player.is_revealed and _warning().text == "They can see you", "they see you after 10 s (%s)" % _warning().text)
	_check(not _shines(_player), "you do not see your own shape through walls")
	_check(not _mark().visible, "nor an arrow to yourself")

	await _press("jump", 0.05)
	_check(not _player.is_revealed and not _warning().visible, "one jump hides you again")
	await _wait(5.0)
	_check(not _player.is_revealed, "and the time starts anew")


func test_it_does_not_matter_how_far_you_sneak() -> void:
	_settings.rules.reveal_after = 3.0
	_game.restart()
	_keep_loud(_game.rival())
	await _wait(0.2)
	var start: Vector3 = _player.position
	Input.action_press("slide")
	await _wait(0.1)
	Input.action_press("move_forward")
	await _wait(1.4)
	_check(_player.position.distance_to(start) > 5.0, "%.1f m from there" % _player.position.distance_to(start))
	# A ramp comes next, and sneaking onto one starts a slide.
	_player.yaw += PI
	await _wait(1.6)
	_check(_player.is_revealed, "3 s without a sound are over")
	Input.action_release("slide")
	await _wait(0.6)
	_check(not _player.is_revealed, "standing up to run makes steps")
	Input.action_release("move_forward")
	_put_rules_back()


func test_everything_the_others_can_hear_hides_you() -> void:
	_settings.rules.reveal_after = 60.0
	_game.restart()
	_keep_loud(_game.rival())
	await _wait(0.2)
	for way: Array in [
			["a step", func() -> void: await _press("move_forward", 0.4)],
			["a jump", func() -> void: await _press("jump", 0.05)],
			["a slide", _slide],
			["a dash", func() -> void: await _press("dash", 0.05)],
			["a shot", func() -> void: await _press("fire", 0.05)],
			["loading", func() -> void: await _press("reload", 0.3)],
			["another gun", func() -> void: await _press("gun_2", 0.05)],
			["the blade", func() -> void: await _press("knife", 0.05)],
			["showing it off", func() -> void: await _press("knife", 0.05)],
			["a cut", func() -> void: await _press("fire", 0.05)],
			["a health pack", func() -> void: _player.heal(5.0)],
			["a gate", func() -> void: _player.happened.emit(PlayerMover.Event.GATE, 0.0)],
			["wind around you", func() -> void: _player.state.velocity = Vector3(0, 0, 20)]]:
		_player.state.velocity = Vector3.ZERO
		_player.quiet_for = 30.0
		await way[1].call()
		await _wait(0.05)
		_check(_player.quiet_for < 1.0, "%s (%.2f s)" % [way[0], _player.quiet_for])
		await _wait(1.2)
	_put_rules_back()


func test_what_only_you_can_hear_gives_nothing_away() -> void:
	_settings.rules.reveal_after = 60.0
	_game.restart()
	_keep_loud(_game.rival())
	await _press("gun_1", 0.05)
	await _wait(0.8)
	var gun: Gun = _player.gun()
	for way: Array in [
			["standing still", func() -> void: await _wait(0.5)],
			["looking around", func() -> void: _player.yaw += 2.0],
			["zooming in", func() -> void: await _press("zoom", 0.3)],
			["ducking", func() -> void: await _press("slide", 0.3)],
			["an empty gun", func() -> void: _player.clicked.emit()],
			["your sword on its way into the sheath", func() -> void: _player.sheathed.emit()]]:
		_player.quiet_for = 30.0
		await way[1].call()
		await _wait(0.1)
		_check(_player.quiet_for >= 30.0, "%s (%.2f s)" % [way[0], _player.quiet_for])
	_check(_player.gun() == gun, "with the same gun all the time")
	_put_rules_back()


func test_only_a_fight_counts() -> void:
	_settings.rules.reveal_after = 1.0
	_game.restart()
	_keep_loud(_game.rival())
	_player.held_left = 1.5
	await _wait(1.6)
	_check(not _player.is_revealed, "nobody can move before the start")
	await _wait(1.1)
	_check(_player.is_revealed, "from then on it counts")

	_beat(_player, _game.rival())
	await _wait(0.1)
	_check(not _player.is_revealed, "the dead are not seen")
	await _wait(_settings.rules.respawn_after + 0.4)
	_check(not _player.down and not _player.is_revealed, "a new life starts at zero")
	await _wait(1.0)
	_check(_player.is_revealed, "then it counts again")
	_game.restart()
	_keep_loud(_game.rival())
	await _wait(0.5)
	_check(not _player.is_revealed, "so does a new match, even in the same place")

	await _wait(1.0)
	_settings.rules.kills_to_win = 1
	_beat(_game.rival(), _player)
	await _wait(0.1)
	_check(_game.is_over() and not _player.is_revealed, "after the last kill it does not matter any more")
	_settings.rules.kills_to_win = 10

	_game.restart()
	_keep_loud(_game.rival())
	_settings.rules.reveal_after = 0.0
	await _wait(1.5)
	_check(not _player.is_revealed and not _warning().visible, "0 s turns it off")

	_settings.rules.reveal_after = 1.0
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.NONE)
	await _wait(1.5)
	_check(not _player.is_revealed and not _warning().visible, "alone, there is nobody to see you")
	_put_rules_back()


## It has to stand there, and you have to stand next to it to try things out.
func test_nobody_minds_who_stands_around_with_dummies() -> void:
	_settings.rules.reveal_after = 1.0
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.DUMMY)
	var dummy: Fighter = _game.rival()
	await _wait(1.5)
	_check(not dummy.is_revealed and not _shines(dummy) and not _mark().visible, "a dummy is not given away")
	_check(not _player.is_revealed and not _warning().visible, "and it has no use for knowing where you are")
	_put_rules_back()


func test_you_see_the_other_one_through_walls_until_you_can_hear_them() -> void:
	_settings.rules.reveal_after = 1.0
	_game.restart()
	var other: Fighter = _game.rival()
	_freeze(other)
	other.state.position = _player.position + Vector3(0, 0, 12)
	other.position = other.state.position
	_check(not _shines(other) and not _mark().visible, "nothing shows at first")
	await _wait(1.4)
	_check(other.is_revealed and _shines(other), "after that their shape shows")
	_check(_mark().visible and _mark().text == "12 m", "with the way to them (%s)" % _mark().text)

	var screen: Vector2 = _hud().size
	for turn: Array in [[180.0, "ahead"], [90.0, "to the left"], [-90.0, "to the right"], [0.0, "behind you"]]:
		_player.yaw = deg_to_rad(turn[0])
		await _wait(0.2)
		var at: Vector2 = _mark().get_rect().get_center()
		_check(Rect2(Vector2.ZERO, screen).encloses(_mark().get_rect()), "%s: all of it on the screen" % turn[1])
		match turn[1]:
			"ahead":
				_near(at.x, screen.x * 0.5, 60.0, "ahead: pixels from the left")
			"to the left":
				_check(at.x < screen.x * 0.2, "to the left: at that edge (%.0f)" % at.x)
			"to the right":
				_check(at.x > screen.x * 0.8, "to the right: at that edge (%.0f)" % at.x)
			"behind you":
				_check(absf(at.x - screen.x * 0.5) > screen.x * 0.3, "behind you: on one side (%.0f)" % at.x)

	other.state.velocity = Vector3(LOUD, 0, 0)
	await _wait(0.1)
	_check(not other.is_revealed and _mark().visible, "once you can hear them, the mark only fades")
	await _wait(1.1)
	_check(not _shines(other) and not _mark().visible, "and is gone a second later")

	other.state.velocity = Vector3.ZERO
	await _wait(1.4)
	_check(_shines(other), "they are quiet again")
	_beat(other, _player)
	await _wait(0.1)
	_check(not _shines(other) and not _mark().visible, "nothing is left of the dead")

	_game.restart()
	_freeze(other)
	await _wait(1.4)
	_check(_mark().visible, "they hide once more")
	_game.restart()
	await _wait(0.1)
	_check(not _shines(other) and not _mark().visible, "but a new match does not show where they start")
	_put_rules_back()


# --- Helpers --------------------------------------------------------------


## Lets them stand where they are, whatever they had in mind.
func _freeze(fighter: Fighter) -> void:
	fighter.set_physics_process(false)
	fighter.state.velocity = Vector3.ZERO


## The same, but they can be heard all the time.
func _keep_loud(fighter: Fighter) -> void:
	_freeze(fighter)
	fighter.state.velocity = Vector3(LOUD, 0, 0)


func _put_rules_back() -> void:
	_settings.reset(_settings.rules)
	_settings.rules.map = MatchRules.Map.PLAYGROUND
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.TARGET)


func _slide() -> void:
	_player.state.velocity = Vector3(0, 0, -8.5)
	await _press("slide", 0.1)


func _press(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)


func _beat(who: Fighter, by: Fighter) -> void:
	var hit := Hit.new()
	hit.amount = 10000.0
	hit.shooter = by
	hit.gun = _settings.guns[0]
	who.take(hit)


func _hud() -> Control:
	return _game.get_node("Hud/Screen/Reveal")


func _warning() -> Label:
	return _hud().get_node("Warning")


## The distance to the one you fight. It goes along with an arrow.
func _mark() -> Label:
	return _hud()._ways[_game.rival().seat].distance


## Whether anybody would see them through a wall.
func _shines(fighter: Fighter) -> bool:
	var parts := fighter.get_node("Body").find_children("*", "GeometryInstance3D")
	return parts.any(func(part: GeometryInstance3D) -> bool: return part.material_overlay != null)
