extends "res://tests/test_case.gd"
## Starts the whole game and presses real keys, so a broken scene, key or signal
## shows up here.

var _game: Node
# These two are left untyped. Their scripts use the Settings autoload, which
# does not exist yet while this file is being compiled.
var _player: Variant
var _settings: Variant
var _seen: Array[Event] = []


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	_player.happened.connect(func(event: Event, _amount: float) -> void: _seen.append(event))
	await _wait(0.2)


func test_keys_run_jump_and_slide() -> void:
	_press(KEY_W)
	await _wait(0.4)
	_near(_player.state.flat_speed(), _settings.tuning.run_speed, 0.05, "speed with W held")

	await _tap(KEY_SPACE)
	_check(_seen == [Event.JUMP], "Space jumps")
	await _wait(0.8)
	for key: Key in [KEY_CTRL, KEY_C]:
		await _tap(key)
		_check(Event.SLIDE in _seen, "%s slides" % OS.get_keycode_string(key))
		await _wait(_settings.tuning.slide_cooldown + 0.1)
	_release(KEY_W)


func test_shift_and_right_mouse_grab_a_wall() -> void:
	for button: int in [KEY_SHIFT, MOUSE_BUTTON_RIGHT]:
		_player.state.position = Vector3(0, 3, 19.8)
		_player.state.velocity = Vector3(0, 0, 6)
		_player.state.mode = Mode.AIR
		_seen.clear()
		_press(button)
		await _wait(0.25)
		_check(Event.LATCH in _seen, "button %s grabs the wall" % button)
		_release(button)
		await _wait(1.0)


func test_r_starts_again() -> void:
	_player.state.position = Vector3(0, 0.05, 14)
	await _tap(KEY_R)
	await _wait(0.1)
	_near(_player.state.position.distance_to(_player.spawn.global_position), 0.0, 0.05, "distance to spawn")


func test_menu_pauses_the_game() -> void:
	for key: Key in [KEY_ESCAPE, KEY_TAB]:
		await _tap(key)
		_check(tree.paused and _game.get_node("Menu").visible, "opens and pauses")
		_check(not _game.get_node("Hud").visible, "hides the speed display")
		await _tap(key)
		_check(not tree.paused and not _game.get_node("Menu").visible, "closes again")


func test_f11_switches_fullscreen() -> void:
	var before: bool = _settings.options.fullscreen
	await _tap(KEY_F11)
	_check(_settings.options.fullscreen != before, "switches")
	await _tap(KEY_F11)
	_check(_settings.options.fullscreen == before, "switches back")


func test_menu_lists_every_value() -> void:
	var rows := _game.get_node("Menu").find_children("*", "OptionRow", true, false)
	var values: int = _settings.exported(_settings.options).size() + _settings.exported(_settings.tuning).size()
	_check(rows.size() == values, "%d rows for %d values" % [rows.size(), values])


## Takes a key, or a mouse button. Mouse button numbers are far below any key's.
func _tap(button: int) -> void:
	_seen.clear()
	_press(button)
	await _wait(0.05)
	_release(button)
	await _wait(0.02)


func _press(button: int, pressed := true) -> void:
	if button <= MOUSE_BUTTON_XBUTTON2:
		var click := InputEventMouseButton.new()
		click.button_index = button as MouseButton
		click.pressed = pressed
		Input.parse_input_event(click)
	else:
		var key := InputEventKey.new()
		key.keycode = button as Key
		key.physical_keycode = button as Key
		key.pressed = pressed
		Input.parse_input_event(key)


func _release(button: int) -> void:
	_press(button, false)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await tree.physics_frame
