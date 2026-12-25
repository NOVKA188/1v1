extends "res://tests/test_case.gd"
## Whoever stays in one spot for too long is given away: how that is measured, who it
## happens to in the real game, and what both sides see of it.

const TICK := 1.0 / 120.0
const RUN := 9.0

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


# --- The watch ------------------------------------------------------------


func test_standing_still_counts_every_second() -> void:
	var watch := CampWatch.new()
	_go(watch, [Vector3(4, 0, 7)], 0.0, 10.0)
	_near(watch.stayed, 10.0, 0.02, "seconds in one spot")
	watch.start_over()
	_near(watch.stayed, 0.0, 0.0, "seconds after starting over")


func test_walking_around_in_a_small_circle_is_still_the_same_spot() -> void:
	for wide: float in [1.0, 2.0, 2.9]:
		var watch := CampWatch.new()
		_go(watch, _circle(wide), 4.0, 12.0)
		_near(watch.stayed, 12.0, 0.3, "seconds in a circle %.1f m wide" % wide)
	var watch := CampWatch.new()
	_go(watch, _circle(4.0), 4.0, 12.0)
	_check(watch.stayed < 2.0, "a circle of 4 m is too wide (%.1f s)" % watch.stayed)


func test_leaving_the_circle_starts_again() -> void:
	var watch := CampWatch.new()
	_go(watch, [Vector3.ZERO], 0.0, 9.0)
	_go(watch, [Vector3.ZERO, Vector3(3.5, 0, 0)], 4.0)
	_check(watch.stayed < 1.0, "just gone (%.1f s)" % watch.stayed)
	_go(watch, [Vector3(3.5, 0, 0)], 0.0, 5.0)
	_near(watch.stayed, 5.5, 0.4, "seconds in the new spot")
	_go(watch, [Vector3(3.5, 0, 0), Vector3.ZERO], 4.0)
	_check(watch.stayed < 1.0, "coming back does not bring the old time back (%.1f s)" % watch.stayed)


func test_only_what_is_too_far_from_here_is_forgotten() -> void:
	var watch := CampWatch.new()
	_go(watch, [Vector3.ZERO], 0.0, 6.0)
	_go(watch, [Vector3.ZERO, Vector3(2, 0, 0)], 4.0)
	_go(watch, [Vector3(2, 0, 0)], 0.0, 5.0)
	_near(watch.stayed, 11.5, 0.2, "seconds around two places 2 m apart")
	_go(watch, [Vector3(2, 0, 0), Vector3(4, 0, 0)], 4.0)
	_near(watch.stayed, 6.0, 0.4, "seconds left once the first of them is 4 m away")


func test_one_moment_at_run_speed_starts_again() -> void:
	var watch := CampWatch.new()
	_go(watch, [Vector3.ZERO], 0.0, 9.0)
	watch.step(Vector3.ZERO, RUN - 1.0, RUN, 3.0, TICK)
	_check(watch.stayed > 9.0, "nearly as fast is not enough")
	watch.step(Vector3.ZERO, RUN, RUN, 3.0, TICK)
	_near(watch.stayed, 0.0, 0.02, "seconds after that")


func test_jumping_on_the_spot_does_not_help() -> void:
	var watch := CampWatch.new()
	_go(watch, [Vector3.ZERO, Vector3(0, 8, 0)], 6.0, 10.0)
	_near(watch.stayed, 10.0, 0.02, "seconds in one spot, going up and down 8 m")


func test_a_wider_circle_catches_more() -> void:
	for wide: float in [1.0, 3.0, 6.0]:
		var watch := CampWatch.new()
		_go(watch, [Vector3.ZERO], 0.0, 5.0, wide)
		_go(watch, [Vector3.ZERO, Vector3(wide - 0.2, 0, 0)], 4.0, 0.0, wide)
		_check(watch.stayed > 5.0, "%.0f m: still inside" % wide)
		_go(watch, [Vector3(wide - 0.2, 0, 0), Vector3(wide + 0.5, 0, 0)], 4.0, 0.0, wide)
		_go(watch, [Vector3(wide + 0.5, 0, 0)], 0.0, 0.3, wide)
		_check(watch.stayed < 2.0, "%.0f m: outside" % wide)


func test_somebody_who_never_leaves_costs_no_more_and_more() -> void:
	var watch := CampWatch.new()
	_go(watch, _circle(2.0), 4.0, 200.0)
	_near(watch.stayed, 200.0, 0.3, "seconds")
	_check(watch._places.size() <= CampWatch.MOST, "%d places remembered" % watch._places.size())


# --- In the game ----------------------------------------------------------


func test_you_are_given_away_after_ten_seconds_in_one_spot() -> void:
	_game.restart()
	_keep_busy(_game.rival())
	_check(_settings.rules.reveal_after == 10.0 and _settings.rules.reveal_circle == 3.0, "10 s in 3 m")
	await _wait(6.8)
	_check(not _warning().visible, "nothing to read at first")
	await _wait(0.5)
	_check(_warning().visible and _warning().text == "Move or they see you in 3", "then a warning (%s)" % _warning().text)
	await _wait(2.5)
	_check(not _player.is_revealed and _warning().text.ends_with("in 1"), "not yet at 9.8 s (%s)" % _warning().text)
	await _wait(0.4)
	_check(_player.is_revealed and _warning().text == "They can see you", "they see you after 10 s (%s)" % _warning().text)
	_check(not _shines(_player), "you do not see your own shape through walls")
	_check(not _mark().visible, "nor an arrow to yourself")

	_player.yaw = 0.0
	Input.action_press("move_forward")
	await _wait(0.2)
	_check(not _player.is_revealed and not _warning().visible, "running hides you again")
	Input.action_release("move_forward")
	await _wait(5.0)
	_check(not _player.is_revealed, "and the time starts anew")


func test_jumping_and_crouching_in_one_spot_give_you_away_too() -> void:
	_settings.rules.reveal_after = 3.0
	_game.restart()
	_keep_busy(_game.rival())
	Input.action_press("slide")
	for i in 7:
		await _press("jump", 0.05)
		await _wait(0.45)
	Input.action_release("slide")
	_check(_player.is_revealed, "3 s are over")
	_settings.reset(_settings.rules)
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	_settings.rules.map = MatchRules.Map.PLAYGROUND


func test_only_a_fight_counts() -> void:
	_settings.rules.reveal_after = 1.0
	_game.restart()
	_keep_busy(_game.rival())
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
	_keep_busy(_game.rival())
	await _wait(0.5)
	_check(not _player.is_revealed, "so does a new match, even in the same place")

	await _wait(1.0)
	_settings.rules.kills_to_win = 1
	_beat(_game.rival(), _player)
	await _wait(0.1)
	_check(_game.is_over() and not _player.is_revealed, "after the last kill it does not matter any more")
	_settings.rules.kills_to_win = 10

	_game.restart()
	_keep_busy(_game.rival())
	_settings.rules.reveal_after = 0.0
	await _wait(1.5)
	_check(not _player.is_revealed and not _warning().visible, "0 s turns it off")

	_settings.rules.reveal_after = 1.0
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.NONE)
	await _wait(1.5)
	_check(not _player.is_revealed and not _warning().visible, "alone, there is nobody to see you")
	_settings.reset(_settings.rules)
	_settings.rules.map = MatchRules.Map.PLAYGROUND
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.TARGET)


## It has to stand there, and you have to stand next to it to try things out.
func test_nobody_minds_who_stands_around_with_dummies() -> void:
	_settings.rules.reveal_after = 1.0
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.DUMMY)
	var dummy: Fighter = _game.rival()
	await _wait(1.5)
	_check(not dummy.is_revealed and not _shines(dummy) and not _mark().visible, "a dummy is not given away")
	_check(not _player.is_revealed and not _warning().visible, "and it has no use for knowing where you are")
	_settings.reset(_settings.rules)
	_settings.rules.map = MatchRules.Map.PLAYGROUND
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.TARGET)


func test_you_see_the_other_one_through_walls_until_they_move() -> void:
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

	other.state.velocity = Vector3(RUN, 0, 0)
	await _wait(0.1)
	_check(not other.is_revealed and _mark().visible, "once they run, the mark only fades")
	await _wait(1.1)
	_check(not _shines(other) and not _mark().visible, "and is gone a second later")

	other.state.velocity = Vector3.ZERO
	await _wait(1.4)
	_check(_shines(other), "they stopped again")
	_beat(other, _player)
	await _wait(0.1)
	_check(not _shines(other) and not _mark().visible, "nothing is left of the dead")

	_game.restart()
	_freeze(other)
	await _wait(1.4)
	_check(_mark().visible, "they camp once more")
	_game.restart()
	await _wait(0.1)
	_check(not _shines(other) and not _mark().visible, "but a new match does not show where they start")
	_settings.reset(_settings.rules)
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	_settings.rules.map = MatchRules.Map.PLAYGROUND


# --- Helpers --------------------------------------------------------------


## Goes from place to place and back again, for that long or once to the end.
func _go(watch: CampWatch, places: Array, speed: float, seconds := 0.0, across := 3.0) -> void:
	var at: Vector3 = places[0]
	var next := 0
	var left := seconds if seconds > 0.0 else INF
	while left > 0.0:
		left -= TICK
		at = at.move_toward(places[next], speed * TICK)
		if at == places[next] and speed > 0.0:
			next += 1
			if next == places.size() and seconds == 0.0:
				return
			next %= places.size()
		watch.step(at, 0.0 if places.size() == 1 else minf(speed, RUN - 1.0), RUN, across, TICK)


func _circle(wide: float) -> Array:
	return range(36).map(func(i: int) -> Vector3:
		return Vector3(wide * 0.5, 0, 0).rotated(Vector3.UP, i * TAU / 36.0))


## Lets them stand where they are, whatever they had in mind.
func _freeze(fighter: Fighter) -> void:
	fighter.set_physics_process(false)
	fighter.state.velocity = Vector3.ZERO


## The same, but it counts as running.
func _keep_busy(fighter: Fighter) -> void:
	_freeze(fighter)
	fighter.state.velocity = Vector3(RUN, 0, 0)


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
