extends "res://tests/test_case.gd"
## What you see and hear of the rocket in a match of dodgeball, played in the real game.

const Level := MatchRules.Opponent
## Two places on the launch site with nothing between them.
const HERE := Vector3(-6.0, 0.0, -19.8)
const THERE := Vector3(18.0, 1.6, -19.8)

var _game: Variant
var _player: Variant
var _settings: Variant


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	_settings.rules.opponent = Level.DUMMY
	_settings.rules.kills_to_win = 20
	_settings.options.third_person = false
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DODGEBALL)
	await _wait(0.2)


# --- The sign -------------------------------------------------------------


func test_a_ring_marks_the_rocket_only_while_it_is_after_you() -> void:
	await _face_it()
	_check(not _sign().is_shown(), "nothing to see without a rocket")
	var rocket := _send(_player, 18.0)
	await _wait(Projectile.JOIN_TIME + 0.05)
	var camera: Camera3D = _player.get_viewport().get_camera_3d()
	_check(_sign().is_shown() and _sign().pointer.is_in_view, "it is after you")
	_near(_sign().pointer.spot.distance_to(camera.unproject_position(rocket.global_position)), 0.0, 8.0, "pixels beside it")
	_send(_game.rival(), 18.0)
	await _wait(0.1)
	_check(not _sign().is_shown(), "after somebody else it has none")


func test_an_arrow_shows_where_it_comes_from() -> void:
	var screen: Vector2 = _sign().size
	var height: float = ProjectSettings.get_setting("display/window/size/viewport_height")
	for turn: Array in [[90.0, "behind you"], [0.0, "from the right"], [180.0, "from the left"]]:
		await _face_it()
		_player.yaw = deg_to_rad(turn[0])
		_send(_player, 18.0)
		await _wait(0.1)
		var at: Vector2 = _sign().pointer.spot
		_check(_sign().is_shown() and not _sign().pointer.is_in_view, "%s: it is out of view" % turn[1])
		_check(_sign().ring() * 2.0 > height * 0.08, "you see it from the corner of your eye")
		var room := Rect2(Vector2.ZERO, screen).grow(0.1 - _sign().ring() - _sign().WIDER)
		_check(room.has_point(at), "and all of it is on the screen, with its second ring")
		match turn[1]:
			"from the right":
				_check(at.x > screen.x * 0.8, "at that edge (%.0f)" % at.x)
			"from the left":
				_check(at.x < screen.x * 0.2, "at that edge (%.0f)" % at.x)
			"behind you":
				_check(absf(at.x - screen.x * 0.5) > screen.x * 0.3, "on one side (%.0f)" % at.x)


## A second ring closes in on it. That is all there is to tell when.
func test_whoever_swings_when_the_rings_meet_hits_it() -> void:
	for speed: float in [18.0, 40.0, 70.0, 100.0]:
		await _face_it()
		var rocket := _send(_player, speed)
		var widest := 0.0
		var last := INF
		for i in 600:
			await _physics_ticks(1)
			if not is_instance_valid(rocket) or _sign().until_time <= 0.0:
				break
			if _sign().until_time < _sign().SHOWS:
				_check(_sign().until_time < last + 0.02, "%.0f m/s: it only gets smaller" % speed)
				last = _sign().until_time
				widest = maxf(widest, last)
		_check(widest > 0.12, "%.0f m/s: you see it for %.2f s" % [speed, widest])
		Input.action_press("fire")
		await _wait(0.15)
		Input.action_release("fire")
		_check(is_instance_valid(rocket) and rocket.shooter == _player, "%.0f m/s: met it" % speed)


func test_you_hear_it_turn_to_you() -> void:
	await _face_it()
	var sound: AudioStreamPlayer = _sign().get_node("OnYou")
	sound.stop()
	_send(_game.rival(), 18.0)
	await _wait(0.1)
	_check(not sound.playing, "not while it is after somebody else")
	_send(_player, 18.0)
	await _physics_ticks(3)
	_check(sound.playing, "but when it turns to you")
	sound.stop()
	await _wait(0.2)
	_check(not sound.playing, "once")
	_send(_game.rival(), 18.0)
	await _physics_ticks(3)
	_send(_player, 18.0)
	await _physics_ticks(3)
	_check(sound.playing, "and again the next time")


func test_the_top_of_the_screen_tells_how_fast_it_is() -> void:
	await _face_it()
	_check(not "m/s" in _text("Goal"), "without a rocket only how many points it takes (%s)" % _text("Goal"))
	for speed: float in [18.0, 43.4]:
		_send(_game.rival(), speed)
		await _physics_ticks(3)
		_check(_text("Goal") == "First to 20\n%d m/s" % roundi(speed), "whoever it is after (%s)" % _text("Goal"))


# --- When it gets you -----------------------------------------------------


func test_the_first_one_gets_you_without_anybody_to_blame() -> void:
	await _face_it()
	var rocket := _send(_player, 18.0)
	rocket.shooter = _player
	rocket._strike()
	_check(_player.down and _text("BannerTitle") == "The rocket got you", "\"%s\"" % _text("BannerTitle"))
	_game.restart()
	rocket = _send(_player, 18.0)
	rocket._strike()
	_check(_text("BannerTitle") == "Dummy got you", "but after a hit it is theirs (%s)" % _text("BannerTitle"))


## Nobody has anything to do until everybody is back.
func test_you_are_back_sooner_than_in_other_matches() -> void:
	await _face_it()
	await _wait(1.0)
	_send(_player, 18.0)._strike()
	_check(_player.down_left < _settings.rules.respawn_after - 1.0, "%.1f s" % _player.down_left)
	var killcam: Variant = _game.get_node("Killcam")
	await _wait(killcam.LOOK + 0.3)
	_check(killcam.is_on(), "with time to see how they got you")
	_check(not _sign().visible, "without your own signs in it")
	await _wait(2.0)
	_check(not _player.down and not killcam.is_on(), "and then you are there")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	_beat_by_hand()
	_near(_player.down_left, _settings.rules.respawn_after, 0.05, "with guns it takes as long as ever, seconds")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DODGEBALL)


## Nobody carries a launcher, so there is none in the pictures and words either.
func test_the_feed_and_the_replay_speak_of_a_rocket() -> void:
	await _face_it()
	await _wait(0.5)
	_send(_player, 18.0)._strike()
	await _wait(0.1)
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	var line: Node = feed.lines[-1]
	_check(line.find_children("*", "TextureRect", true, false).is_empty(), "no picture of a gun")
	_check(line.get_child(0).get_children().filter(func(part: Node) -> bool: return part.get_class() == "Control").size() == 2,
			"but a rocket, and the arrow of whoever sent it")
	var recording: Recording = _game.recorder.recording
	var death := recording.last_before(INF, func(event: Array) -> bool: return event[1] == Recording.What.DEATH)
	var words := recording.tell(death, _settings.guns, _settings.abilities)
	_check(words == "Dummy got you with the rocket", "\"%s\"" % words)


# --- Helpers --------------------------------------------------------------


## A new match without a rocket. You stand still and look where the next one will come from.
func _face_it() -> void:
	_game.restart()
	await _physics_ticks(2)
	_player.state.velocity = Vector3.ZERO
	_player._mover.place(_player.state, HERE)
	_player.yaw = deg_to_rad(-90.0)
	_player.pitch = 0.0
	_game.dodgeball._wait = 60.0
	await _physics_ticks(3)


## From the other end of the hall, batted by whoever it is not after.
func _send(after: Fighter, speed: float) -> DodgeRocket:
	var game: Dodgeball = _game.dodgeball
	if not is_instance_valid(game.rocket):
		game._serve(after)
	var course := DodgeRocket.Course.new()
	course.is_turned = true
	course.by = _game.rival() if after == _player else _player
	course.after = after
	course.at = THERE
	course.velocity = THERE.direction_to(_player.eyes()) * speed
	game.rocket.follow(course)
	return game.rocket


func _beat_by_hand() -> void:
	var hit := Hit.new()
	hit.amount = 10000.0
	hit.shooter = _game.rival()
	hit.gun = _settings.guns[0]
	_player.take(hit)


func _sign() -> Variant:
	return _game.get_node("Hud/Screen/Rocket")


func _text(label: String) -> String:
	return _game.get_node("Hud").get_node("%" + label).text
