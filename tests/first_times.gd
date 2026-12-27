extends "res://tests/picture_check.gd"
## Lets everything happen once in real matches. The game stops for a moment whenever the
## graphics card has to learn to draw something, so by then it has to know all of it:
##   godot --rendering-driver d3d12 --fixed-fps 20 -s tests/first_times.gd -- first.jpg

const Mode := MatchRules.Mode
## Until everything is over that comes before a fight.
const BEFORE := 1.5
const SOON := 0.3
## The opponent stands there, seen from you, so that you do not hit them.
const PLACE := Vector3(-1.5, 0.0, -4.0)
## More than anybody has.
const DEADLY := 1000.0

var _settings: Variant
var _game: Variant
var _me: Fighter
var _them: Fighter


func _initialize() -> void:
	await process_frame
	_settings = root.get_node("Settings")
	_settings.path = "user://first_times.cfg"
	# A small window is drawn quickly, even without a graphics card.
	_settings.change(_settings.options, &"fullscreen", false)
	root.size = SIZE
	# With a dummy there is no killcam.
	_settings.rules.opponent = MatchRules.Opponent.EASY
	await _start(Mode.GUNS)
	await _fire_everything()
	await _see_signs()
	await _die()
	await _choose_low_quality()
	await _fire_everything()
	await _look("A kill", func() -> void: _them.take(_hit(DEADLY, _me)))
	await _start(Mode.ABILITIES)
	for which in _me.abilities.size():
		await _use(which)
	await _start(Mode.DODGEBALL)
	await _look("A swing at a rocket", func() -> void: _press(&"fire"), 1.0)
	await _look("A hard one", func() -> void: _press(&"zoom"), 1.0)
	await _look("A rocket that flies into a trail", _meet_a_rocket)
	await _start(Mode.CARDS)
	await _see_cards()
	await _start(Mode.SUMO, MatchRules.Map.SKY_PILLAR)
	await _see_rounds()
	_close()


## The way it is after an update: the menu shows the news before anybody plays.
func _start(mode: MatchRules.Mode, map := MatchRules.Map.FIGURE_EIGHT) -> void:
	if _game:
		_game.free()
	_settings.news_read = "an older one"
	_settings.rules.mode = mode
	_settings.rules.map = map
	_game = load("res://scenes/main.tscn").instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(SOON)
	_check(_game.get_node("Menu").visible, "The menu is open")
	_game.get_node("Menu")._set_open(false)
	_me = _game.get_node("Player")
	_them = _game.others()[0]
	# So that whatever happens to them lasts.
	_game.get_node("Reveals").set_physics_process(false)
	await _wait(BEFORE)
	_face_each_other()
	await _wait(SOON)
	_made = _made_so_far()


## They only do what they are told here.
func _face_each_other() -> void:
	var spot := Marker3D.new()
	_game.add_child(spot)
	spot.global_position = _me.position + PLACE.rotated(Vector3.UP, _me.yaw)
	spot.global_rotation.y = _me.yaw + PI * 0.75
	_them.appear_at(spot)
	_them.set_physics_process(false)
	# No rocket goes after whoever has to wait.
	_them.held_left = INF


## In the middle of a match, while the menu stops it and you look up into the sky. From then
## on, the card has to draw everything in another way.
func _choose_low_quality() -> void:
	_me.pitch = 1.3
	await _wait(SOON)
	_game.get_node("Menu")._set_open(true)
	_settings.options.use(GameOptions.Quality.LOW)
	_settings.changed.emit()
	await _wait(BEFORE)
	_game.get_node("Menu")._set_open(false)
	_me.appear_at(_me.spawn)
	_face_each_other()
	await _wait(SOON)
	_made = _made_so_far()


func _fire_everything() -> void:
	for which in _me.arsenal.size():
		await _fire(which)


## You and the opponent both, because your own hands are drawn another way.
func _fire(which: int) -> void:
	var gun := _me.arsenal[which]
	_take(which)
	await _wait(SOON)
	await _look(gun.title, func() -> void:
		_press(&"fire")
		_them.fired.emit(gun)
		if gun is Launcher:
			gun.shoot(_them, _them.eyes(), Vector3.UP, 1))
	if gun is Blade:
		await _look(gun.title + ", a hard strike", func() -> void: _press(&"zoom"), 0.6)


## Both have it in their hands then. Everybody gets the first blade there is along with a gun,
## and whoever holds that one already goes on holding it. So they take the last one before.
func _take(which: int) -> void:
	for who: Fighter in [_me, _them]:
		who.carry([who.arsenal.rfind_custom(func(gun: Gun) -> bool: return gun is Blade)])
		who.carry([which])
		if who.guns.current != which:
			_check(false, "%s is in hand" % who.arsenal[which].title)


func _see_signs() -> void:
	await _look("Through a scope", func() -> void:
		_take(_me.arsenal.find_custom(func(gun: Gun) -> bool: return gun.has_scope))
		Input.action_press(&"zoom"), 0.6)
	Input.action_release(&"zoom")
	await _look("A dash and a jump", func() -> void:
		_press(&"jump")
		_press(&"dash"))
	await _look("A hit", func() -> void: _me.landed_hit.emit(_them, _hit(10.0, _me)))
	await _look("A hard hit", func() -> void: _me.landed_hit.emit(_them, _hit(60.0, _me)))
	await _look("A kill", func() -> void: _them.take(_hit(DEADLY, _me)))
	_face_each_other()
	await _look("A hit on you", func() -> void: _me.take(_hit(10.0, _them)))
	await _look("Hardly any health", func() -> void: _me.health = 5.0)
	_me.health = _me.rules.health
	await _look("The board", func() -> void: _press(&"scores"))
	await _look("Somebody is given away", func() -> void: _them.is_revealed = true)
	await _look("You are given away", func() -> void: _me.is_revealed = true)


## And then the killcam.
func _die() -> void:
	await _look("Your death", func() -> void: _me.take(_hit(DEADLY, _them)))
	await _look("How they got you", func() -> void: pass, _me.down_left - 1.0)
	_check(_game.get_node("Killcam").is_on(), "The killcam is on")


func _use(which: int) -> void:
	_me.equip([which])
	await _look(_me.abilities[which].title, func() -> void: _press(&"ability_1"), 0.6)
	if _me.abilities[which] is Cloak:
		await _hide_with_everything()


## You see how your trail sends it back while you turn around.
func _meet_a_rocket() -> void:
	var rocket: DodgeRocket = _game.dodgeball.rocket
	var from := _me.middle() + _me.look() * 9.0
	rocket.place(from, from)
	rocket.velocity = _me.look() * -30.0
	rocket.target = _me
	rocket.shooter = _them
	rocket._age = 0.0
	_press(&"ability_1")


## You and the opponent both. For you it is over after a while.
func _hide_with_everything() -> void:
	_face_each_other()
	_them.show_as_clear_as(0.3)
	for which in _me.arsenal.size():
		_take(which)
		await _wait(0.1)
	await _look("With every weapon", func() -> void: pass, 0.1)
	_check(_me.is_hidden(), "You are still hidden")


## What there is to choose, what you hear of others, and the pictures of all of them.
func _see_cards() -> void:
	await _look("Three cards", func() -> void: _me.take(_hit(DEADLY, _them)))
	await _look("One of them is yours", func() -> void: _me.pick(_me.offer[0]))
	await _look("Somebody else has one", func() -> void: _them.picked.emit(0))
	_me.appear_at(_me.spawn)
	var others := range(_me.deck.size()).filter(func(number: int) -> bool: return not _me.deck[number] is LearnedAbility)
	for number in _me.deck.size():
		# Nobody has more abilities than these.
		if number not in others and number % Loadout.ABILITIES == 0:
			await _look("%s and %s" % [_me.deck[number].title, _me.deck[number + 1].title], func() -> void:
				_me.cards = PackedInt32Array(others + [number, number + 1])
				_press(&"scores"))


## The rim breaks off, and you fall twice: by yourself, and because somebody has hit you.
func _see_rounds() -> void:
	var rim: BreakingRim = _game.sumo.rim()
	# By now they may have thrown you off.
	_game.restart()
	await _wait(Sumo.HELD)
	await _look("A swing", func() -> void: _press(&"fire"), 0.6)
	await _look("A rim that shakes", func() -> void: rim._go_to(BreakingRim.RINGS[0][2] - 1.0))
	await _look("One that breaks off", func() -> void: rim._go_to(BreakingRim.RINGS[0][2] + 0.3))
	for is_pushed: bool in [false, true]:
		# After a shorter round there is no killcam.
		await _wait(BEFORE)
		await _look("A fall", func() -> void:
			if is_pushed:
				_me.take(_hit(10.0, _them))
			_me.held_left = 0.0
			_me.state.position = rim.global_position + Vector3(12.0, -4.0, 0.0))
		await _look("What you see after that", func() -> void: pass, 1.6)
		_check(_me.down and _game.get_node("Killcam").is_on() == is_pushed, "You are out, and see who did it")
		await _look("The next round", func() -> void: pass, _game.sumo.break_left + 0.2)
		_check(not _me.down, "You are back")


func _look(title: String, what: Callable, seconds := SOON) -> void:
	what.call()
	await _wait(seconds)
	_pictures.append(await _picture())
	_check_nothing_was_new(title)


func _press(key: StringName) -> void:
	Input.action_press(key)
	create_timer(0.1).timeout.connect(Input.action_release.bind(key))


func _hit(amount: float, shooter: Fighter) -> Hit:
	var hit := Hit.new()
	hit.amount = amount
	hit.shooter = shooter
	hit.gun = shooter.gun()
	hit.from = shooter.eyes()
	return hit


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## What you see, not a view of its own.
func _picture() -> Image:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.resize(SIZE.x, SIZE.y)
	return picture
