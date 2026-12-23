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


func test_camera_shows_speed_and_impacts_then_settles() -> void:
	var camera := tree.root.get_camera_3d()
	await _put(Vector3(-15, 0.05, -14))
	var calm := camera.fov

	await _put(Vector3(-15, 20, -14), Vector3(16, 0, 0))
	await _wait(0.4)
	_check(camera.fov > calm + 8.0, "wider at speed: %.1f, then %.1f" % [calm, camera.fov])

	var knocked := await _fall()
	_between(knocked.dip, 0.15, 0.5, "metres the view dips after a hard fall")
	_between(knocked.turn, 1.5, 12.0, "degrees it is knocked aside")
	await _wait(1.5)
	_near(camera.rotation.length(), 0.0, 0.001, "tilt left over")
	_near(camera.global_position.y, 1.62, 0.01, "eye height")
	_near(camera.fov, calm, 0.1, "field of view")


func test_camera_motion_off_keeps_the_view_steady() -> void:
	var before: float = _settings.options.camera_motion
	_settings.options.camera_motion = 0.0
	var knocked := await _fall()
	_near(knocked.dip, 0.0, 0.01, "metres the view dips")
	_near(knocked.turn, 0.0, 0.001, "degrees it is knocked aside")
	_settings.options.camera_motion = before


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


## Drops the player from 8 metres. Returns how far that moves the camera.
func _fall() -> Dictionary:
	var camera := tree.root.get_camera_3d()
	await _put(Vector3(-15, 8, -14))
	while not _player.state.on_ground():
		await tree.physics_frame
	var knocked := {dip = 0.0, turn = 0.0}
	for i in 60:
		await tree.process_frame
		knocked.dip = maxf(knocked.dip, 1.62 - camera.global_position.y)
		knocked.turn = maxf(knocked.turn, rad_to_deg(camera.rotation.length()))
	return knocked


## Sets the player down somewhere, looking straight along -z.
func _put(at: Vector3, velocity := Vector3.ZERO) -> void:
	_player._mover.place(_player.state, at)
	_player.position = at
	_player.yaw = 0.0
	_player.pitch = 0.0
	_player.state.velocity = velocity
	_player.reset_physics_interpolation()
	_player.spawned.emit()
	await _wait(0.1)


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
