extends "res://tests/fight_case.gd"
## What a kill does: sparks fly, the feed tells of it, and you feel it. What is left of
## them is up to body_tests.gd.

## Far above any map.
const HIGH_UP := Vector3(0.0, 60.0, 0.0)

# These are left untyped. Their scripts use the Settings autoload, which does not exist
# yet while this file is being compiled.
var _settings: Variant
var _game: Variant
var _player: Variant


func prepare() -> void:
	_settings = tree.root.get_node("Settings")


# --- Sparks and chips -----------------------------------------------------


func test_shots_and_kills_leave_nothing_behind() -> void:
	await _empty_floor()
	var shooter := _fighter(Vector3.ZERO)
	var target := _fighter(Vector3(0, 0, -5))
	await _wait(0.1)
	var with_both := _things()
	for gun: int in [RAIL, SHOTGUN, EAGLE, RIFLE]:
		shooter.fired.emit(_guns[gun])
		shooter.shot_landed.emit(_guns[gun], _lands(Vector3(0, 1, -5), Vector3.ZERO, target))
		shooter.shot_landed.emit(_guns[gun], _lands(Vector3(3, 1, -8), Vector3.BACK))
	target.die(_hit(shooter, RAIL, true))
	await _wait(0.05)
	_between(_things() - with_both, 20, 90, "things to see right after it")
	await _wait(12.0)
	_check(_things() <= with_both, "all gone later: %d, before %d" % [_things(), with_both])


func test_chips_and_sparks_come_in_where_they_belong() -> void:
	# Godot draws them in the middle of the arena if they only get there afterwards.
	await _empty_floor()
	var shooter := _fighter(Vector3.ZERO)
	var target := _fighter(Vector3(0, 0, -5))
	await _wait(0.1)
	var places := []
	var note := func(thing: Node) -> void:
		if thing is CPUParticles3D:
			places.append(thing.position)
	stage.child_entered_tree.connect(note)
	for gun: int in [RIFLE, SHOTGUN, RAIL, EAGLE]:
		places.clear()
		shooter.shot_landed.emit(_guns[gun], _lands(Vector3(0, 1, -5), Vector3.ZERO, target))
		shooter.fired.emit(_guns[gun])
		_check(places.size() >= 1, "%s: %d sprays" % [_guns[gun].title, places.size()])
		for place: Vector3 in places:
			_check(place.distance_to(_origin()) < 7.0 and place.y > 0.5, "%s: from %s" % [_guns[gun].title, place - _origin()])
	stage.child_entered_tree.disconnect(note)
	_check(_origin().length() > 50.0, "which is far from the middle of everything")


# --- The feed ---------------------------------------------------------------


func test_the_feed_tells_who_killed_whom() -> void:
	await _play()
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	_game.rival().die(_hit(_player, RAIL))
	await _wait(0.1)
	_check(_says(feed.lines[-1]) == ["You", "Target"], "you got them")
	_check(_pictures_in(feed.lines[-1]) == 1 and not _has_mark(feed.lines[-1]), "with a gun, just like that")
	var yours: StyleBoxFlat = feed.lines[-1].get_theme_stylebox("panel")
	_player.die(_hit(_game.rival(), ROCKETS))
	await _wait(0.1)
	_check(_says(feed.lines[-1]) == ["Target", "You"], "they got you")
	var theirs: StyleBoxFlat = feed.lines[-1].get_theme_stylebox("panel")
	_check(yours.border_width_top > 0 and theirs.border_width_top == 0, "yours has a frame")
	for gun: int in [EAGLE, KARAMBIT]:
		_game.rival().die(_hit(_player, gun, true))
		await _wait(0.1)
		_check(_has_mark(feed.lines[-1]), "a hit on the head or in the back has a mark")
	_player.die(_hit(_player, ROCKETS))
	await _wait(0.1)
	_check(_says(feed.lines[-1]) == ["You"], "and your own rocket only your name")


func test_the_feed_tells_of_a_kill_without_the_scope() -> void:
	await _play()
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	for special: bool in [false, true]:
		var hit := _hit(_player, RAIL, special)
		hit.is_unscoped = true
		_game.rival().die(hit)
		await _wait(0.1)
		_check(_says(feed.lines[-1]) == ["You", "No scope", "Target"], "in words (%s)" % [_says(feed.lines[-1])])
		_check(_marks_in(feed.lines[-1]) == (2 if special else 1), "with a crossed out scope, and a head if it hit that too")


func test_the_feed_shows_that_a_shot_was_sent_back() -> void:
	await _play()
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	for sent_back: bool in [false, true]:
		_game.rival().die(_hit(_player, ROCKETS, sent_back))
		await _wait(0.1)
		_check(_pictures_in(feed.lines[-1]) == 1 and _marks_in(feed.lines[-1]) == int(sent_back), "sent back %s: an arrow next to the rocket launcher only then" % sent_back)


func test_lines_come_and_go() -> void:
	await _play()
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	for i in 3:
		_game.rival().die(_hit(_player, i))
		await _wait(0.3)
	_check(feed.lines.size() == 3, "one for each")
	_check(feed.lines[0].position.y < feed.lines[1].position.y, "new ones at the bottom")
	_near(feed.lines[2].position.x + feed.lines[2].size.x, feed.size.x, 1.0, "at the right edge")
	for i in 6:
		_game.rival().die(_hit(_player, i))
	await _wait(0.5)
	_check(feed.lines.size() == 5, "never more than five")
	await _wait(4.0)
	_check(feed.lines.size() == 5, "for five seconds")
	await _wait(1.0)
	_check(feed.lines.is_empty() and feed.find_children("*", "KillLine", true, false).is_empty(), "then they are gone")


func test_every_gun_has_a_picture() -> void:
	await _play()
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	_check(feed._pictures.size() == _settings.guns.size(), "one for each")
	for gun: Gun in _settings.guns:
		var shown: Vector2 = feed._pictures[gun].shown
		var which: StringName = gun.get_script().get_global_name()
		_between(shown.x, 28.0, 74.0, "%s: how wide" % which)
		_between(shown.y, 8.0, 30.0, "%s: how high" % which)


func test_the_feed_covers_nothing() -> void:
	await _play()
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	for i in 5:
		_player.die(_hit(_game.rival(), RAIL, true))
	var window: Vector2i = tree.root.size
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(800, 600), Vector2i(2560, 1080)]:
		tree.root.size = size
		await _wait(0.4)
		var screen: Control = _game.get_node("Hud/Screen")
		var guns: Control = screen.get_node("Guns")
		for path: String in ["ScoreBoard/Score", "ScoreBoard/Connection", "Fps", "Guns", "Sight/Vitals/Left", "Sight/Vitals/Right", "Meter"]:
			var place: Rect2 = screen.get_node(path).get_global_rect()
			var covered: Array = feed.lines.filter(func(line: Control) -> bool: return line.get_global_rect().intersects(place))
			_check(covered.is_empty(), "%s stays free at %s" % [path, size])
			_check(path == "Guns" or not guns.get_global_rect().intersects(place), "also from the list of guns")
	tree.root.size = window


# --- What you feel ------------------------------------------------------------


func test_a_kill_is_felt() -> void:
	await _play()
	var marks: Control = _game.get_node("Hud/Screen/Sight/HitMarks")
	_game.rival().die(_hit(_player, RIFLE))
	await _wait(0.03)
	_check(marks.get_node("Kill").playing and not marks.get_node("KillSpecial").playing, "you hear it")
	_check(marks._kill_left > 0.0 and marks._their_color == _game.rival().color(), "and see it, in their colour")
	_game.rival().die(_hit(_player, EAGLE, true))
	await _wait(0.03)
	_check(marks.get_node("KillSpecial").playing, "a head shot sounds sharper")
	_check(marks._kill_is_special, "and is gold")
	await _wait(1.0)
	_check(marks._kill_left == 0.0, "for a moment")


func test_the_screen_turns_red_while_you_are_almost_dead() -> void:
	await _play()
	var red: Control = _game.get_node("Hud/Screen/Sight/Critical")
	_player.health = 20.0
	await _wait(0.5)
	_check(not red.visible, "not with 20 health")
	_player.health = 19.0
	await _wait(0.5)
	var at_first: float = red.strength
	_check(red.visible and at_first > 0.5, "but with less")
	_player.health = 2.0
	await _wait(0.5)
	_check(red.strength > at_first + 0.2, "and more so when next to nothing is left")
	_player.heal(50.0)
	await _wait(0.5)
	_check(not red.visible, "it goes away when you heal")
	_player.health = 2.0
	await _wait(0.5)
	_player.die(_hit(_game.rival(), RIFLE))
	await _wait(0.5)
	_check(not red.visible, "or when you die")


func test_the_view_kicks_only_as_much_as_you_like() -> void:
	await _play()
	var camera: Camera3D = _player.get_node("View/Camera")
	var motion: float = _settings.options.camera_motion
	var moved := []
	for amount: float in [0.0, 100.0]:
		_settings.options.camera_motion = amount
		await _wait(1.0)
		var before := camera.fov
		_game.rival().die(_hit(_player, RIFLE))
		var most := 0.0
		for i in 12:
			await tree.process_frame
			most = maxf(most, absf(camera.fov - before) + rad_to_deg(absf(camera.global_rotation.z)))
		moved.append(most)
	_settings.options.camera_motion = motion
	_near(moved[0], 0.0, 0.01, "degrees without camera motion")
	_check(moved[1] > 1.0, "degrees with it: %.2f" % moved[1])


func test_your_view_goes_along_with_what_is_left_of_you() -> void:
	await _play()
	_settings.change(_settings.options, &"killcam", false)
	var view: Node3D = _player.get_node("View")
	var camera: Camera3D = view.get_node("Camera")
	for which: int in [RIFLE, SHOTGUN, ROCKETS, RAIL, PLASMA, KATANA, REVOLVER]:
		var title := _guns[which].title
		_player.state.position = Vector3(0, 4, 0)
		_player.position = _player.state.position
		_player.state.velocity = Vector3(10, 2, 0)
		_player.state.mode = MoveState.Mode.AIR
		await _wait(0.05)
		_player.die(_hit(_game.rival(), which))
		var fastest := 0.0
		var from := view.global_position
		for i in 360:
			await tree.physics_frame
			fastest = maxf(fastest, view.global_position.distance_to(from))
			from = view.global_position
		_check(fastest < 0.3, "%s: it never jumps (%.2f m)" % [title, fastest])
		var lies: Vector3 = _player.lies_at()
		var metres := camera.global_position.distance_to(lies)
		_between(metres, 0.5, 3.5, "%s: this close to it" % title)
		# With a wall right behind it, there is no room to step back.
		_check(metres < 1.2 or camera.is_position_in_frustum(lies), "%s: it is in your view" % title)
		_check(Trace.is_clear(_player, camera.global_position, from), "%s: with no wall between" % title)
		_player.appear_at(_player.spawn)
		_near(camera.global_position.distance_to(_player.eyes()), 0.0, 0.05, "metres from your eyes as soon as you are back")
	_settings.change(_settings.options, &"killcam", true)


## High up where nothing else is, with what is left of you held in one place.
func _lie_at(at: Vector3) -> void:
	_player.yaw = 0.0
	_player.die(_hit(_game.rival(), RIFLE))
	for piece: Remains in _player.dead_body.pieces:
		piece.freeze = true
	_player.dead_body._biggest.global_position = HIGH_UP + at


func _wall_up_there(at: Vector3, size: Vector3) -> void:
	_block(HIGH_UP + at - _origin(), size)


func test_your_view_keeps_away_from_you_in_a_corner() -> void:
	await _play()
	_settings.change(_settings.options, &"killcam", false)
	_wall_up_there(Vector3(0.0, -1.0, 0.0), Vector3(10.0, 1.0, 10.0))
	_wall_up_there(Vector3(0.0, 0.0, 0.75), Vector3(10.0, 4.0, 1.0))
	_wall_up_there(Vector3(0.75, 0.0, 0.0), Vector3(1.0, 4.0, 10.0))
	_lie_at(Vector3(0.0, 0.1, 0.0))
	await _wait(2.0)
	var camera: Camera3D = _player.get_node("View").camera()
	_between(camera.global_position.distance_to(_player.lies_at()), 0.5, 1.2, "metres from it, though there is no room to step back")
	_settings.change(_settings.options, &"killcam", true)


func test_your_view_slips_past_an_edge() -> void:
	await _play()
	_settings.change(_settings.options, &"killcam", false)
	_wall_up_there(Vector3(0.0, -0.4, 0.0), Vector3(4.0, 0.4, 4.0))
	_lie_at(Vector3(1.7, 0.1, 0.0))
	await _wait(1.0)
	# It slides off and hangs below.
	_player.dead_body._biggest.global_position = HIGH_UP + Vector3(1.8, -0.8, 0.0)
	var view: Node3D = _player.get_node("View")
	var fastest := 0.0
	var from := view.global_position
	for i in 120:
		await tree.physics_frame
		fastest = maxf(fastest, view.global_position.distance_to(from))
		from = view.global_position
	_check(fastest < 0.3, "it never jumps (%.2f m)" % fastest)
	_check(Trace.is_clear(_player, _player.lies_at(), from), "and nothing is between in the end")
	_settings.change(_settings.options, &"killcam", true)


func test_your_view_does_not_follow_you_into_lava() -> void:
	await _play()
	_settings.change(_settings.options, &"killcam", false)
	var lava := DeadlyPlace.new()
	lava.kind = DeadlyPlace.Kind.LAVA
	lava.size = Vector3(200, 20, 200)
	_player.get_parent().add_child(lava)
	lava.global_position = _player.position + Vector3.DOWN * 0.1
	var hit := _hit(_game.rival(), RIFLE)
	hit.place = DeadlyPlace.Kind.LAVA
	_player.die(hit)
	await _wait(2.0)
	var camera: Camera3D = _player.get_node("View/Camera")
	_check(camera.global_position.y > lava.global_position.y + 0.3, "it stays %.1f m above" % (camera.global_position.y - lava.global_position.y))
	lava.queue_free()
	_settings.change(_settings.options, &"killcam", true)


# --- Helpers ------------------------------------------------------------------


func _play() -> void:
	if _game:
		_game.free()
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	_settings.rules.map = MatchRules.Map.PLAYGROUND
	_settings.rules.kills_to_win = 30
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	await _wait(0.2)


func _hit(by: Fighter, gun: int, special := false) -> Hit:
	var hit := Hit.new()
	hit.shooter = by
	hit.gun = _settings.guns[gun] if by.arsenal == _settings.guns else _guns[gun]
	hit.is_special = special
	hit.from = by.eyes()
	hit.amount = 50.0
	return hit


func _lands(at: Vector3, normal: Vector3, target: Fighter = null) -> Trace:
	var where := Trace.new()
	where.point = _origin() + at
	where.normal = normal
	where.target = target
	return where


## How many things there are to see and to light up.
func _things() -> int:
	return stage.find_children("*", "VisualInstance3D", true, false).size()


func _says(line: Node) -> Array:
	return line.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


func _pictures_in(line: Node) -> int:
	return line.find_children("*", "TextureRect", true, false).size()


func _has_mark(line: Node) -> bool:
	return _marks_in(line) > 0


func _marks_in(line: Node) -> int:
	return line.get_child(0).get_children().filter(func(part: Node) -> bool: return part.get_class() == "Control").size()
