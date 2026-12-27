extends "res://tests/test_case.gd"
## Sumo: who gets the point of a round and when the next one begins, how far a hit throws
## somebody who is hurt, and the rim of the ring that breaks off.

const Level := MatchRules.Opponent
const VOID := DeadlyPlace.Kind.VOID
const SHAKES := BreakingRim.SHAKES
## What is left of the push of a bat over the ground.
const ALONG := sqrt(1.0 - BaseballBat.RISE * BaseballBat.RISE)
## Longer than the last piece of a ring takes to go after the first.
const ALL_GONE := BreakingRim.SPREAD + 0.05

var _game: Variant
var _player: Variant
var _settings: Variant


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	_settings.rules.opponent = Level.DUMMY
	_settings.rules.kills_to_win = 3
	_settings.rules.mode = MatchRules.Mode.SUMO
	_settings.rules.map = MatchRules.Map.SKY_PILLAR
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	await _wait(0.2)


# --- Rounds ---------------------------------------------------------------


func test_everybody_only_has_a_bat() -> void:
	_game.restart()
	for who: Fighter in _game.everybody():
		_check(who.carried.size() == 1 and who.gun() is BaseballBat and who.equipped.is_empty(), "%s has nothing else" % _game.name_of(who))


func test_whoever_falls_first_gives_the_other_one_the_point() -> void:
	var them: Fighter = _game.rival()
	for case: Array in [[_player, [0, 1]], [them, [1, 0]]]:
		_game.restart()
		await _wait(0.1)
		_throw_off(case[0])
		await _physics_ticks(2)
		_check(case[0].down, "the void has got them")
		_check([_points(_player), _points(them)] == case[1], "%d to %d" % [_points(_player), _points(them)])
		var other: Fighter = them if case[0] == _player else _player
		_throw_off(other)
		await _physics_ticks(2)
		_check(other.down and [_points(_player), _points(them)] == case[1], "after that, nobody loses anything any more")


func test_nobody_is_back_before_the_next_round() -> void:
	_game.restart()
	var them: Fighter = _game.rival()
	var lives: Array[int] = [_player.life, them.life]
	await _wait(0.1)
	_player.health = 40.0
	_throw_off(them)
	await _wait(MatchRules.BETWEEN_ROUNDS - 0.2)
	_check(them.down and them.life == lives[1], "whoever fell stays out")
	_check(not _player.down and _player.life == lives[0], "and the other one stays where they are")
	await _wait(0.3)
	_check([_player.life, them.life] == [lives[0] + 1, lives[1] + 1], "then both start again")
	_check(_player.health == 100.0 and not them.down, "with all their health")
	_near(_player.position.distance_to(_player.spawn.global_position), 0.0, 0.1, "at their own line")
	_check(_player.held_left > 0.5 and them.held_left > 0.5, "and wait for a moment")
	_check(_points(_player) == 1, "and the score goes on")


func test_a_key_does_not_bring_you_back_either() -> void:
	_game.restart()
	await _wait(0.1)
	_throw_off(_player)
	await _wait(_player.LOOK + 0.1)
	Input.action_press("jump")
	await _wait(0.8)
	Input.action_release("jump")
	_check(_player.down, "you wait for the next round")
	await _wait(MatchRules.BETWEEN_ROUNDS)
	_check(not _player.down, "which comes")


func test_with_more_of_you_the_last_one_standing_gets_the_point() -> void:
	_settings.change(_settings.rules, &"opponents", 3)
	_game.restart()
	await _wait(0.1)
	var all: Array[Fighter] = _game.everybody()
	_check(all.size() == 4, "four of you")
	for i in 3:
		_throw_off(all[i])
		await _wait(0.4)
		_check(_game.sumo.is_break() == (i == 2), "after %d are out the round %s" % [i + 1, "is over" if i == 2 else "goes on"])
		_check(all.slice(0, i + 1).all(func(who: Fighter) -> bool: return who.down), "and they stay out")
	_check(all.map(_points) == [0, 0, 0, 1], "%s" % [all.map(_points)])
	await _wait(MatchRules.BETWEEN_ROUNDS)
	_check(all.all(func(who: Fighter) -> bool: return not who.down), "then all of you are back")
	_settings.change(_settings.rules, &"opponents", 1)


func test_somebody_new_begins_the_round_anew() -> void:
	_game.restart()
	await _wait(0.5)
	var life: int = _player.life
	_player.health = 50.0
	_settings.change(_settings.rules, &"opponents", 2)
	_check(_game.everybody().size() == 3 and _player.life > life and _player.health == 100.0, "everybody starts together")
	_settings.change(_settings.rules, &"opponents", 1)


func test_the_last_round_ends_the_match() -> void:
	_game.restart()
	for i in 3:
		await _wait(0.1)
		_throw_off(_game.rival())
		await _physics_ticks(2)
		_check(_game.is_over() == (i == 2), "after round %d" % (i + 1))
		if i < 2:
			await _wait(MatchRules.BETWEEN_ROUNDS)
	await _wait(MatchRules.BETWEEN_ROUNDS + 0.5)
	_check(_game.is_over() and _game.rival().down, "no other round begins")
	await _wait(_game.LAST_LOOK)
	_check(not _game.is_over() and _points(_player) == 0 and not _game.rival().down, "but the next match")


func test_the_screen_says_when_the_next_round_begins() -> void:
	_settings.change(_settings.options, &"killcam", false)
	_settings.change(_settings.rules, &"opponents", 2)
	var all: Array[Fighter] = _game.everybody()
	_game.restart()
	await _wait(0.1)
	_check(_banner().visible and _says("BannerNote") == "Get ready", "the first round begins like every other one")
	await _wait(Sumo.HELD)
	_check(not _banner().visible, "nothing is in the way while you fight")
	_throw_off(_player)
	await _wait(0.3)
	_check(_says("BannerTitle") == "You fell into the void" and _says("BannerNote") == "Back in the next round", "you are out")
	_throw_off(all[1])
	await _wait(0.5)
	_check(_says("BannerNote").begins_with("Next round in 2."), "then the others are done: %s" % _says("BannerNote"))
	await _wait(MatchRules.BETWEEN_ROUNDS + Sumo.HELD)
	_check(not _banner().visible, "it goes on")
	_throw_off(all[1])
	_throw_off(all[2])
	await _wait(0.5)
	_check(_banner().visible and _says("BannerTitle") == "" and _says("BannerNote").begins_with("Next round in 2."), "whoever stands there waits as well")
	await _wait(MatchRules.BETWEEN_ROUNDS - 0.4)
	_check(_says("BannerNote") == "Get ready", "and then for the start")
	await _wait(1.0)
	_check(not _banner().visible, "and no longer")
	_settings.change(_settings.rules, &"opponents", 1)
	_settings.change(_settings.options, &"killcam", true)


func test_whoever_is_out_looks_on_from_beside_the_ring() -> void:
	_settings.change(_settings.options, &"killcam", false)
	_game.restart()
	await _wait(0.1)
	_throw_off(_player)
	await _wait(_player.LOOK - 0.1)
	_check(_camera().global_position.y > -8.0, "first you see where you fell, but not from inside of the clouds")
	await _wait(0.4)
	var eyes := _camera().global_position
	_check(eyes.x > 11.0 and eyes.x < 18.0 and eyes.y > 3.0, "then you sit where you fell: %v" % eyes)
	var way := -_camera().global_basis.z
	_check(way.angle_to(Vector3.UP - eyes) < deg_to_rad(12.0), "and look at the ring")
	_check(Trace.line(_player, eyes, Vector3.UP, null, 0.0, false).point.distance_to(Vector3.UP) < 0.5, "with nothing in between")
	_player.look_around(Vector2(400, 0))
	await _wait(0.1)
	_check((-_camera().global_basis.z).angle_to(way) > 0.05, "you can look around")
	await _wait(MatchRules.BETWEEN_ROUNDS - _player.LOOK)
	_near(_camera().global_position.distance_to(_player.eyes()), 0.0, 0.3, "and then you are back in your own head")
	_settings.change(_settings.options, &"killcam", true)


func test_alone_you_are_back_as_always() -> void:
	_settings.change(_settings.rules, &"opponent", Level.NONE)
	_game.restart()
	await _wait(0.1)
	_throw_off(_player)
	await _wait(Fighter.RESPAWN_TIME + 0.1)
	_check(not _player.down, "there is nobody to wait for")
	_rim()._go_to(0.0)
	_check(not _rim()._runs, "and nothing breaks")
	_settings.change(_settings.rules, &"opponent", Level.DUMMY)


# --- Hits -----------------------------------------------------------------


func test_the_more_you_are_hurt_the_further_you_fly() -> void:
	var bat: BaseballBat = _player.gun()
	for case: Array in [[100.0, 1.0], [50.0, 1.5], [1.0, 1.99]]:
		_game.rival().health = case[0]
		_stand_still()
		var thrown := bat.throw(_player, _game.rival(), Vector3.RIGHT)
		_near(thrown.x, bat.push * ALONG * case[1], 0.05, "with %.0f health left" % case[0])
		_near(thrown.y, bat.push * BaseballBat.RISE, 0.05, "but never any higher")


func test_a_run_up_counts_for_less_than_elsewhere() -> void:
	var bat: BaseballBat = _player.gun()
	var them: Fighter = _game.rival()
	them.health = 100.0
	for case: Array in [[10.0, 0.0, 10.0 * Sumo.RUN_UP], [30.0, 0.4, 12.0 * Sumo.RUN_UP], [0.0, 0.0, 0.0]]:
		_player.state.velocity = Vector3.RIGHT * case[0]
		_player.state.dash_left = float(case[1] > 0.0)
		_player.state.dash_after = case[1]
		them.state.velocity = Vector3.LEFT * 5.0
		var thrown := bat.throw(_player, them, Vector3.RIGHT).x + them.state.velocity.x
		_near(thrown, bat.push * ALONG + case[2], 0.1, "coming at %.0f m/s" % case[0])


func test_in_other_modes_everybody_flies_as_far() -> void:
	var bat: BaseballBat = _player.gun()
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DODGEBALL)
	_game.rival().health = 11.0
	_stand_still()
	_near(bat.throw(_player, _game.rival(), Vector3.RIGHT).length(), bat.push, 0.05, "no matter how hurt they are")
	_player.state.velocity = Vector3.RIGHT * 10.0
	_check(bat.throw(_player, _game.rival(), Vector3.RIGHT).length() > bat.push + 9.0, "and all of a run-up counts")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.SUMO)


# --- The rim --------------------------------------------------------------


func test_the_rim_breaks_off_ring_by_ring() -> void:
	_game.restart()
	var rim := _rim()
	var before := 8.0
	_near(_edge(), 8.0, 0.2, "all of it is there at first")
	for ring: Array in BreakingRim.RINGS:
		rim._go_to(ring[2] - 0.05)
		_near(_edge(), before, 0.2, "it still holds after %.0f s" % ring[2])
		_near(rim.reaches(), before * cos(PI / BreakingRim.SIDES), 0.01, "and says so")
		_check(rim.reaches(1.0) < before - 1.0, "but not for long")
		rim._go_to(ring[2] + ALL_GONE)
		_near(_edge(), ring[0], 0.2, "then only %.1f m of it are left" % ring[0])
		_near(rim.reaches(), ring[0] * cos(PI / BreakingRim.SIDES), 0.01, "and it says so")
		before = ring[0]
	rim._go_to(1000.0)
	_near(_edge(), before, 0.2, "which always stay")


func test_every_round_begins_on_a_whole_ring() -> void:
	_game.restart()
	_rim()._go_to(1000.0)
	_check(_edge() < 6.0, "it is broken")
	_throw_off(_game.rival())
	await _wait(MatchRules.BETWEEN_ROUNDS + 0.1)
	_check(_edge() > 7.0, "and then it is whole again")


func test_whoever_stands_on_it_falls() -> void:
	_game.restart()
	await _wait(0.1)
	var ring: Array = BreakingRim.RINGS[0]
	_player.held_left = 0.0
	_player._mover.place(_player.state, Vector3(0.0, 0.05, (ring[0] + ring[1]) * 0.5))
	_rim()._go_to(ring[2] - 0.3)
	await _wait(0.25)
	_check(_player.state.on_ground(), "while it shakes, it holds")
	await _wait(ALL_GONE + 1.2)
	_check(_player.down, "and then it takes you along")


func test_once_somebody_has_won_nothing_new_breaks_off() -> void:
	_game.restart()
	var rim := _rim()
	rim._go_to(BreakingRim.RINGS[0][2] - SHAKES + 0.1)
	_throw_off(_game.rival())
	await _physics_ticks(2)
	rim._go_to(BreakingRim.RINGS[0][2] + ALL_GONE)
	_near(_edge(), BreakingRim.RINGS[0][0], 0.2, "what shook already goes")
	rim._go_to(1000.0)
	_near(_edge(), BreakingRim.RINGS[0][0], 0.2, "and the rest stays")


func test_in_other_modes_the_ring_stays_whole() -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	_settings.change(_settings.rules, &"map", MatchRules.Map.SKY_PILLAR)
	_check(not _rim()._runs and _edge() > 7.0, "nothing breaks")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.SUMO)
	_check(_rim()._runs, "until it is sumo again")


func test_sumo_works_on_other_maps_too() -> void:
	_settings.change(_settings.rules, &"map", MatchRules.Map.OCTAGON)
	_check(_game.sumo.rim() == null, "there is no rim")
	_strike(_game.rival(), _player, Vector3.ZERO, 1000.0)
	_check(_points(_player) == 1 and _game.sumo.is_break(), "but a round")
	_settings.change(_settings.rules, &"map", MatchRules.Map.SKY_PILLAR)


# --- Helpers --------------------------------------------------------------


## Puts them where the void has them at once.
func _throw_off(who: Fighter) -> void:
	who.held_left = 0.0
	who._mover.place(who.state, Vector3(30.0, -8.5, 0.0))


func _stand_still() -> void:
	for who: Fighter in _game.everybody():
		who.state.velocity = Vector3.ZERO
		who.state.dash_left = 0.0


func _strike(who: Fighter, by: Fighter, push: Vector3, damage: float) -> void:
	var hit := Hit.new()
	hit.amount = damage
	hit.push = push
	hit.shooter = by
	hit.gun = by.gun()
	who.take(hit)


func _points(who: Fighter) -> int:
	return _game.tally_of(who).points


func _banner() -> Control:
	return _game.get_node("Hud").get_node("%Banner")


func _says(title: String) -> String:
	return _game.get_node("Hud").get_node("%" + title).text


func _camera() -> Camera3D:
	return _player.get_node("View").camera()


func _rim() -> BreakingRim:
	return _game.sumo.rim()


## So far from the middle there is a floor, on the side where it is closest. The lines run
## beside the corners, where a line can slip through between two pieces.
func _edge() -> float:
	var nearest := INF
	for turn in 32:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (turn + 0.3) / 32.0)
		var far := 0.0
		while far < 12.0 and _has_floor(way * (far + 0.05)):
			far += 0.05
		nearest = minf(nearest, far)
	return nearest


func _has_floor(at: Vector3) -> bool:
	return Trace.line(_player, at + Vector3.UP, at + Vector3.DOWN * 3.0, null, 0.0, false).point.y > -0.1
