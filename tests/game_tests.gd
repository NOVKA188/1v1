extends "res://tests/test_case.gd"
## Starts the whole game and presses real keys, so a broken scene, key or signal
## shows up here.

const RAIL := 3
const KARAMBIT := 7
const REVOLVER := 10
## Everything but the blades.
const GUNS: Array[int] = [0, 1, 2, RAIL, 4, 5, 6, REVOLVER]

var _game: Node
# These two are left untyped. Their scripts use the Settings autoload, which
# does not exist yet while this file is being compiled.
var _player: Variant
var _settings: Variant
var _seen: Array[Event] = []
## What was in hand at the very start, with the shotgun on key 1.
var _first_in_hand := ""


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	_settings.rules.opponent = MatchRules.Opponent.NONE
	_settings.rules.map = MatchRules.Map.PLAYGROUND
	_settings.loadout.guns = PackedStringArray(["Shotgun", "Rifle", "Rail gun"])
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	_player.happened.connect(func(event: Event, _amount: float) -> void: _seen.append(event))
	_first_in_hand = _player.gun().title
	_settings.reset(_settings.loadout)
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


func test_e_and_a_side_button_grab_a_wall() -> void:
	for button: int in [KEY_E, MOUSE_BUTTON_XBUTTON2]:
		_player.state.position = Vector3(0, 3, 19.8)
		_player.state.velocity = Vector3(0, 0, 6)
		_player.state.mode = Mode.AIR
		_seen.clear()
		_press(button)
		await _wait(0.25)
		_check(Event.LATCH in _seen, "button %s grabs the wall" % button)
		_release(button)
		await _wait(1.0)


func test_shift_and_the_other_side_button_dash_where_the_keys_point() -> void:
	for button: int in [KEY_SHIFT, MOUSE_BUTTON_XBUTTON1]:
		await _put(Vector3(-2, 0.05, -14))
		_player.yaw = 0.0
		_press(KEY_D)
		await _tap(button)
		_release(KEY_D)
		_check(_seen == [Event.DASH], "button %s dashes" % button)
		await _wait(0.15)
		_between(_player.state.position.x + 2.0, 5.0, 6.5, "metres to the right")
		_near(_player.state.position.z, -14.0, 0.1, "and not ahead")
	_check(_player.state.stamina < 1.0, "which takes stamina")
	await _wait(0.5)


func test_the_slide_key_twice_in_the_air_dashes_straight_down() -> void:
	for button: int in [KEY_CTRL, KEY_C]:
		await _put(Vector3(0, 0.05, -20))
		await _tap(button)
		await _tap(button)
		_check(not Event.DIVE in _seen, "not on the ground")
		await _tap(KEY_SPACE)
		await _wait(0.1)
		await _tap(button)
		await _wait(0.1)
		_check(not Event.DIVE in _seen, "once is not enough")
		await _tap(button)
		_check(Event.DIVE in _seen, "button %s twice" % button)
		await _wait(0.1)
		_check(_player.state.on_ground(), "and you are down")
	await _wait(0.5)


func test_you_run_faster_with_the_karambit() -> void:
	await _put(Vector3(-15, 0.05, -14))
	var run := func(seconds: float) -> float:
		_press(KEY_W)
		for i in roundi(seconds * 20.0):
			_player.state.position = Vector3(-15, 0.05, -14)
			await _wait(0.05)
		_release(KEY_W)
		return _player.state.flat_speed()
	await _tap(KEY_1)
	_near(await run.call(1.5), 9.0, 0.1, "m/s with a gun")
	await _tap(KEY_4)
	_near(_player.state.pace, 1.0, 0.001, "not faster while it is still coming out")
	_near(await run.call(1.5), 10.35, 0.1, "m/s with the karambit")
	await _tap(KEY_1)
	_near(await run.call(1.5), 9.0, 0.2, "m/s with the gun again")
	await _wait(0.5)


func test_t_starts_again() -> void:
	_player.state.position = Vector3(0, 0.05, 14)
	await _tap(KEY_T)
	await _wait(0.1)
	_near(_player.state.position.distance_to(_player.spawn.global_position), 0.0, 0.05, "distance to spawn")


func test_left_mouse_fires_and_keys_swap_guns() -> void:
	await _put(Vector3(-15, 0.05, -14))
	await _wait(0.3)
	var shots: Array[Gun] = []
	var keep := func(gun: Gun) -> void: shots.append(gun)
	_player.fired.connect(keep)
	for i in 4:
		await _tap(KEY_1 + i)
		_check(_player.guns.current == [0, 2, 3, KARAMBIT][i], "key %d takes out %s" % [i + 1, _player.gun().title])
		await _wait(0.25)
		await _tap(MOUSE_BUTTON_LEFT)
		_check(shots.size() == i + 1 and shots[-1] == _player.gun(), "and it fires")
	_player.fired.disconnect(keep)

	await _tap(MOUSE_BUTTON_WHEEL_DOWN)
	_check(_player.guns.current == 0, "the wheel goes on from the karambit to the first gun")
	await _tap(MOUSE_BUTTON_WHEEL_UP)
	_check(_player.guns.current == KARAMBIT, "and back")
	await _tap(KEY_3)
	await _tap(KEY_Q)
	_check(_player.guns.current == KARAMBIT, "Q takes out what you had before")
	await _tap(KEY_1)
	await _tap(KEY_F)
	_check(_player.guns.current == KARAMBIT, "F is another key for the karambit")
	await _wait(1.0)


func test_you_begin_with_the_gun_of_the_first_key() -> void:
	_check(_first_in_hand == "Shotgun", "not with the %s" % _first_in_hand)


func test_you_carry_the_three_guns_you_choose() -> void:
	var list: Node = _game.get_node("Hud").find_children("*", "GridContainer", true, false).filter(
			func(node: Node) -> bool: return node.get_script() != null and node.get_script().resource_path.ends_with("gun_list.gd"))[0]
	for i in GUNS:
		await _take_out(i)
		_check(_player.guns.current == i, "%s is on key 1" % _settings.guns[i].title)
		_check(_player.carried.size() == 4 and _player.carried[-1] == KARAMBIT, "with two others and the karambit")
		_check(list.get_child(1).text == _settings.guns[i].title, "the list shows it (%s)" % list.get_child(1).text)
	_check(list.get_child_count() == 12, "and nothing you do not carry")
	var others: Array = _player.carried.slice(1)
	for i in 4:
		await _tap(MOUSE_BUTTON_WHEEL_DOWN)
		_check(_player.guns.current == (others + [GUNS[-1]])[i], "the wheel only goes through what you carry")
	_settings.reset(_settings.loadout)
	await _wait(0.5)


func test_holding_r_does_not_load_after_every_shot() -> void:
	await _take_out(0)
	_player._handler.refill(_player.guns)
	await _wait(0.5)
	_press(KEY_R)
	await _wait(0.1)
	_press(MOUSE_BUTTON_LEFT)
	await _wait(1.5)
	_release(MOUSE_BUTTON_LEFT)
	_release(KEY_R)
	var rifle: Gun = _settings.guns[0]
	_between(_player.guns.loaded[0], rifle.shots - 16, rifle.shots - 13, "shots left after 1.5 s of fire")
	await _wait(0.5)
	await _tap(KEY_R)
	_check(_player.guns.is_loading and _shown("GunName").text == "Loading", "a new press does")
	await _wait(rifle.reload_time * 0.5)
	_near(_shown("ShotsBar").value / _shown("ShotsBar").max_value, 0.5, 0.1, "of the bar is full halfway through")
	await _wait(rifle.reload_time * 0.5 + 0.1)
	_check(_player.guns.loaded[0] == rifle.shots and _shown("GunName").text == rifle.title, "and then it is full again")


func test_the_number_of_shots_glows_while_they_are_free() -> void:
	await _take_out(0)
	_player._handler.refill(_player.guns)
	await _wait(0.3)
	_check(_shown("GunName").text == _settings.guns[0].title, "standing, the gun's name is there")
	_player.state.slide_time = 1.0
	_player.state.mode = Mode.SLIDE
	_check(_player.fires_for_free(), "shots are free in a slide")
	_player.state.mode = Mode.GROUND


func test_right_mouse_strikes_hard_with_the_karambit() -> void:
	await _put(Vector3(-15, 0.05, -14))
	var strikes: Array[bool] = []
	var twirls := [0]
	var keep := func(_gun: Gun) -> void: strikes.append(_player.guns.is_heavy)
	var count := func() -> void: twirls[0] += 1
	_player.fired.connect(keep)
	_player.twirled.connect(count)
	await _tap(KEY_4)
	await _wait(0.4)
	await _tap(MOUSE_BUTTON_RIGHT)
	_check(strikes.is_empty(), "it winds up")
	_check(_player.get_node("View").closer == 1.0, "without a zoom")
	await _wait(0.2)
	_check(strikes == [true], "and strikes")
	await _wait(1.0)
	await _tap(MOUSE_BUTTON_LEFT)
	_check(strikes == [true, false], "the left button slashes")
	await _wait(0.5)
	await _tap(KEY_R)
	_check(twirls[0] == 0, "R does nothing with it")
	await _tap(KEY_F)
	_check(twirls[0] == 1 and _player.gun() is Blade, "F spins it")
	await _wait((_player.gun() as Blade).trick_time)
	await _tap(KEY_Y)
	_check(twirls[0] == 2, "and so does Y")
	_player.fired.disconnect(keep)
	_player.twirled.disconnect(count)
	await _wait(1.0)


func test_y_shows_off_the_gun_in_your_hand() -> void:
	await _put(Vector3(-15, 0.05, -14))
	var view: Node3D = _player.get_node("View").get_node("Camera/Gun")
	for key: Key in [KEY_1, KEY_2, KEY_3]:
		await _tap(key)
		await _wait(0.5)
		var gun: Gun = _player.gun()
		var rest: Vector3 = view._arm.position
		await _tap(KEY_F)
		await _tap(key)
		await _wait(0.5)
		_check(_player.guns.showing(gun) < 0.0, "%s: F takes out the blade, whatever you hold" % gun.title)
		await _tap(KEY_Y)
		await _wait(0.5)
		_check(_player.guns.showing(gun) > 0.0, "Y shows it off")
		_check(view._arm.position.distance_to(rest) > 0.05, "and you see your hand do it")
		await _wait(gun.trick_time)
		_check(_player.guns.showing(gun) < 0.0 and view._arm.position.distance_to(rest) < 0.02, "until it is back in its place")


func test_shots_go_where_the_crosshair_points() -> void:
	var landed: Array[Trace] = []
	var keep := func(_gun: Gun, where: Trace) -> void: landed.append(where)
	_player.shot_landed.connect(keep)
	await _take_out(RAIL)
	for way in 4:
		var behind := way % 2 == 1
		_settings.options.third_person = behind
		_press(MOUSE_BUTTON_RIGHT, way > 1)
		await _put(Vector3(-15, 0.05, -14))
		_player.yaw = 0.6
		_player.pitch = -0.1
		_player._handler.refill(_player.guns)
		# Until another shot is ready.
		await _wait(1.9)
		var camera := tree.root.get_camera_3d()
		var from := camera.global_position
		var sight := Trace.line(_player, from, from - camera.global_basis.z * 100.0, _player)
		landed.clear()
		await _tap(MOUSE_BUTTON_LEFT)
		_check(landed.size() == 1, "one shot")
		_near(landed[0].point.distance_to(sight.point), 0.0, 0.1,
				"metres from the crosshair, third person: %s, zoomed in: %s" % [behind, way > 1])
	_release(MOUSE_BUTTON_RIGHT)
	_settings.options.third_person = false
	_player.shot_landed.disconnect(keep)
	await _wait(1.0)


func test_right_mouse_zooms_in_with_every_gun() -> void:
	var camera := tree.root.get_camera_3d()
	await _put(Vector3(-15, 0.05, -14))
	await _wait(0.5)
	var wide := camera.fov
	for i in GUNS:
		await _take_out(i)
		await _wait(0.4)
		_press(MOUSE_BUTTON_RIGHT)
		await _wait(0.4)
		var zoom: float = _settings.guns[i].zoom
		_check(zoom > 1.1, "%s has a zoom" % _settings.guns[i].title)
		_near(_times_closer(wide, camera.fov), zoom, 0.01, "times closer with it")
		_release(MOUSE_BUTTON_RIGHT)
		await _wait(0.4)
		_near(camera.fov, wide, 0.05, "field of view after letting go")


## So that you can follow somebody just as well through a scope.
func test_the_mouse_turns_you_slower_while_you_zoom() -> void:
	await _put(Vector3(-15, 0.05, -14))
	await _take_out(RAIL)
	await _wait(0.4)
	var plain := _turned_by_mouse()
	_press(MOUSE_BUTTON_RIGHT)
	await _wait(0.4)
	_near(plain / _turned_by_mouse(), _settings.guns[3].zoom, 0.01, "times slower")
	_settings.options.zoom_sensitivity = 0.5
	_near(plain / _turned_by_mouse(), _settings.guns[3].zoom * 2.0, 0.01, "times slower with half the zoom sensitivity")
	_settings.options.zoom_sensitivity = 1.0
	_release(MOUSE_BUTTON_RIGHT)
	await _wait(0.4)
	_near(_turned_by_mouse(), plain, 0.0001, "radians again after letting go")


func test_only_the_rail_gun_has_a_scope() -> void:
	var camera := tree.root.get_camera_3d()
	var scope: Control = _game.get_node("Hud/Screen/Sight/Scope")
	for behind: bool in [false, true]:
		_settings.options.third_person = behind
		await _put(Vector3(-15, 0.05, -14))
		for i in GUNS:
			await _take_out(i)
			await _wait(0.4)
			_check(not scope.visible, "nothing in the way before")
			_press(MOUSE_BUTTON_RIGHT)
			await _wait(0.4)
			_check(scope.visible == (i == 3), "gun %d: a scope is %s" % [i + 1, scope.visible])
			if scope.visible:
				_check(not camera.get_node("Gun").visible, "the gun is out of the way")
				_near(camera.global_position.distance_to(_head()), 0.0, 0.01, "metres from your eyes")
			_release(MOUSE_BUTTON_RIGHT)
			await _wait(0.4)
	_settings.options.third_person = false
	await _wait(0.8)


func test_the_rail_gun_has_no_crosshair_without_its_scope() -> void:
	var crosshair: Control = _game.get_node("Hud/Screen/Sight/Crosshair")
	await _put(Vector3(-15, 0.05, -14))
	for i in GUNS + [KARAMBIT]:
		await _take_out(i)
		_check(crosshair.has_dot() == (i != 3), "gun %d: a dot to aim with is %s" % [i + 1, crosshair.has_dot()])


func test_you_cannot_zoom_while_your_hands_are_busy() -> void:
	var view: Variant = _player.get_node("View")
	await _put(Vector3(-15, 0.05, -14))
	await _take_out(0)
	await _wait(0.4)
	_press(MOUSE_BUTTON_RIGHT)
	await _wait(0.4)
	_check(view.closer > 1.5, "zoomed in")
	_player.hands_off = true
	await _wait(0.4)
	_near(view.closer, 1.0, 0.001, "times closer with the menu open")
	_player.hands_off = false
	await _wait(0.4)
	_check(view.closer > 1.5, "zoomed in again")
	_player.held_left = 0.3
	await _wait(0.2)
	_check(view.closer < 1.2, "not before the match starts (%.2f)" % view.closer)
	await _wait(0.5)
	_player.down = true
	_player.down_left = 5.0
	await _wait(0.4)
	_near(view.closer, 1.0, 0.001, "times closer while you are down")
	_player.appear_at(_player.spawn)
	_release(MOUSE_BUTTON_RIGHT)
	await _wait(0.4)


## Through a scope everything looks bigger, also how much the view is knocked about.
func test_shakes_look_no_worse_through_a_scope() -> void:
	await _put(Vector3(-15, 0.05, -14))
	await _take_out(RAIL)
	await _wait(0.5)
	var plain := _shoot(120.0)
	await _wait(1.0)
	_press(MOUSE_BUTTON_RIGHT)
	await _wait(0.5)
	_near(plain.turn / _shoot(120.0).turn, _settings.guns[3].zoom, 0.1, "times less than without")
	_release(MOUSE_BUTTON_RIGHT)
	await _wait(1.0)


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


## One picture can take very long, for example when something is drawn for the
## first time.
func test_a_stutter_never_throws_the_view_or_the_gun_aside() -> void:
	await _put(Vector3(-15, 0.05, -14))
	await _wait(0.5)
	var knocked := _shoot(4.0)
	_between(knocked.turn, 0.0, 2.0, "degrees the view is off")
	_between(knocked.gun, 0.0, 0.1, "metres the gun is off")


func test_recoil_is_as_strong_at_any_picture_rate() -> void:
	await _put(Vector3(-15, 0.05, -14))
	await _wait(0.5)
	var smooth := _shoot(240.0)
	_between(smooth.turn, 0.5, 2.0, "degrees the view jumps")
	_between(smooth.gun, 0.02, 0.15, "metres the gun jumps")
	for rate: float in [30.0, 60.0, 144.0]:
		await _wait(1.0)
		var knocked := _shoot(rate)
		_near(knocked.turn / smooth.turn, 1.0, 0.1, "view at %.0f a second" % rate)
		_near(knocked.gun / smooth.gun, 1.0, 0.1, "gun at %.0f a second" % rate)


func test_camera_motion_off_keeps_the_view_steady() -> void:
	var before: float = _settings.options.camera_motion
	_settings.options.camera_motion = 0.0
	var knocked := await _fall()
	_near(knocked.dip, 0.0, 0.01, "metres the view dips")
	_near(knocked.turn, 0.0, 0.001, "degrees it is knocked aside")
	_settings.options.camera_motion = before


func test_v_switches_to_third_person_and_back() -> void:
	var camera := tree.root.get_camera_3d()
	var body: Variant = _player.get_node("Body")
	await _put(Vector3(-15, 0.05, -14))
	_check(body.shadow_only, "you do not see yourself in first person")

	await _tap(KEY_V)
	await _wait(0.8)
	var out: Vector3 = camera.global_position - _head()
	_between(out.z, 2.5, 3.1, "metres behind you")
	_between(out.x, 0.4, 0.7, "metres to your right")
	_check(not body.shadow_only, "you see yourself")

	await _tap(KEY_V)
	await _wait(0.8)
	_near(camera.global_position.distance_to(_head()), 0.0, 0.01, "metres from your eyes")
	_check(body.shadow_only, "only the shadow is left")


func test_third_person_camera_never_looks_through_walls() -> void:
	var camera := tree.root.get_camera_3d()
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	_settings.options.third_person = true
	await _wait(0.8)
	var rng := RandomNumberGenerator.new()
	for i in 24:
		rng.seed = i
		# The first two stand with their back to a wall and in a low gap.
		var at := Vector3(rng.randf_range(-28, 28), 7, rng.randf_range(-19, 19))
		at = [Vector3(3, 0.05, 20.55), Vector3(1.2, 0.05, 0)][i] if i < 2 else at
		await _put(at)
		_player.yaw = rng.randf_range(-PI, PI) if i > 0 else 0.0
		_player.pitch = rng.randf_range(-1.3, 1.3) if i > 1 else 0.0
		await _wait(0.1)
		var ray := PhysicsRayQueryParameters3D.create(_head(), camera.global_position, PlayerMover.WORLD_LAYER)
		_check(space.intersect_ray(ray).is_empty(), "clear view from spot %d" % i)
	_settings.options.third_person = false
	await _wait(0.8)


func test_changes_show_behind_the_open_menu() -> void:
	var camera := tree.root.get_camera_3d()
	await _put(Vector3(-15, 0.05, -14))
	await _tap(KEY_ESCAPE)
	var before := camera.fov
	_settings.change(_settings.options, &"field_of_view", 80.0)
	_check(camera.fov < before - 10.0, "field of view")
	_settings.change(_settings.options, &"third_person", true)
	_check(camera.global_position.distance_to(_head()) > 2.0, "third person")
	_settings.reset(_settings.options)
	_check(camera.global_position.distance_to(_head()) < 0.01, "and back")
	await _tap(KEY_ESCAPE)


func test_the_view_is_in_place_even_if_the_menu_opens_at_once() -> void:
	var camera := tree.root.get_camera_3d()
	_player.state.position = Vector3(12, 0.05, 9)
	_player.appear_at(_player.spawn)
	_near(camera.global_position.distance_to(_player.eyes()), 0.0, 0.03, "metres from your eyes")


func test_esc_opens_the_menu_and_pauses_the_game() -> void:
	await _tap(KEY_ESCAPE)
	_check(tree.paused and _game.get_node("Menu").visible, "opens and pauses")
	_check(not _game.get_node("Hud").visible, "hides the speed display")
	await _tap(KEY_TAB)
	_check(tree.paused, "Tab does not close it")
	await _tap(KEY_ESCAPE)
	_check(not tree.paused and not _game.get_node("Menu").visible, "closes again")


func test_tab_shows_the_board_and_not_the_menu() -> void:
	var board: Control = _game.get_node("Hud").get_node("%Board")
	_check(not board.visible, "it is out of the way")
	_press(KEY_TAB)
	await _wait(0.1)
	_check(board.visible and not _game.get_node("Menu").visible, "while you hold it")
	_check(board.get_node("%Note").text.begins_with("Nobody"), "alone, it says how to find somebody")
	_release(KEY_TAB)
	await _wait(0.1)
	_check(not board.visible, "until you let go")


## Both friends need the same one, and it shows whether an update worked.
func test_menu_tells_the_version() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	_check(version != "" and version in _game.get_node("Menu").get_node("%Version").text, "it is %s" % version)


## Also when you have just started the game, and no page has ever been on the screen.
func test_every_page_of_the_menu_fits_onto_the_screen() -> void:
	var window := tree.root.size
	tree.root.size = Vector2i(1600, 900)
	_game.free()
	await prepare()
	await _tap(KEY_ESCAPE)
	var menu: Node = _game.get_node("Menu")
	var panel: Control = menu.get_node("Panel")
	var pages: TabContainer = menu.get_node("%Pages")
	for page in pages.get_tab_count():
		pages.current_tab = page
		await _wait(0.05)
		_check(panel.get_viewport_rect().encloses(panel.get_global_rect()), "%s: the menu goes from %.0f to %.0f" % [
				pages.get_child(page).name, panel.global_position.y, panel.get_global_rect().end.y])
	pages.current_tab = 0
	await _tap(KEY_ESCAPE)
	tree.root.size = window


func test_f11_switches_fullscreen() -> void:
	var before: bool = _settings.options.fullscreen
	await _tap(KEY_F11)
	_check(_settings.options.fullscreen != before, "switches")
	await _tap(KEY_F11)
	_check(_settings.options.fullscreen == before, "switches back")


func test_the_menu_lists_every_value_that_everybody_can_change() -> void:
	var rows := _game.get_node("Menu").find_children("*", "OptionRow", true, false)
	var names := rows.map(func(row: Variant) -> StringName: return row._name)
	# What you carry has pages of its own. The one for abilities also has the mode.
	var rules := MatchRules.FOR_EVERYBODY
	var values: int = _settings.exported(_settings.options).size() + _settings.exported(_settings.keys).size() + rules.size() + 1
	_check(rows.size() == values, "%d rows for %d values" % [rows.size(), values])
	_check(rules.all(func(title: String) -> bool: return StringName(title) in names), "%d rules are there" % rules.size())
	_check(&"health" not in names and &"damage" not in names and &"run_speed" not in names, "the rest is up to the admin")


func test_the_quality_you_choose_is_what_the_graphics_card_gets() -> void:
	var page: Node = _game.get_node("Menu").get_node("%Pages").get_node("Graphics")
	var row: Variant = page.find_children("*", "QualityRow", true, false)[0]
	var sun: DirectionalLight3D = _game.find_child("Sun", true, false)
	var sky: WorldEnvironment = _game.find_child("Sky", true, false)
	var reach := sun.directional_shadow_max_distance
	row._buttons[GameOptions.Quality.LOW].pressed.emit()
	_check(not sun.shadow_enabled and not sky.environment.ssao_enabled, "no shadows with Low")
	_check(tree.root.msaa_3d == Viewport.MSAA_DISABLED and tree.root.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED,
			"no smooth edges")
	_check(tree.root.scaling_3d_scale < 0.8, "and fewer pixels")
	row._buttons[GameOptions.Quality.MEDIUM].pressed.emit()
	_check(sun.shadow_enabled and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL, "simple shadows with Medium")
	_check(tree.root.msaa_3d == Viewport.MSAA_DISABLED and tree.root.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA,
			"and simple edges")
	_settings.change(_settings.options, &"shadows", GameOptions.Shadows.OFF)
	_check(row._buttons.all(func(button: Button) -> bool: return not button.button_pressed), "a mix of your own is none of the three")
	row._buttons[GameOptions.Quality.HIGH].pressed.emit()
	_check(sun.shadow_enabled and sun.directional_shadow_max_distance == reach and sky.environment.ssao_enabled,
			"everything is back with High")
	_check(tree.root.msaa_3d == Viewport.MSAA_4X and tree.root.scaling_3d_scale == 1.0, "as sharp as before")
	_check(row._buttons[GameOptions.Quality.HIGH].button_pressed, "and the button shows it")


## With other edges it has to learn anew how to draw everything. Most people change them while
## the menu stops the match.
func test_the_graphics_card_gets_to_see_every_weapon_again_after_other_edges() -> void:
	var shown := func() -> Array:
		return _game.get_children().filter(func(one: Node) -> bool: return one is GunModel)
	await _wait(Effects.WARM_UP)
	await _tap(KEY_ESCAPE)
	_settings.change(_settings.options, &"field_of_view", 80.0)
	await _wait(0.1)
	_check(shown.call().is_empty(), "not after any other change")
	_settings.change(_settings.options, &"smooth_edges", GameOptions.Smoothing.OFF)
	await _wait(0.1)
	var models: Array = shown.call()
	for gun: Gun in _player.arsenal:
		var those := models.filter(func(model: GunModel) -> bool: return model.scene_file_path == gun.model.resource_path)
		_check(those.size() == 3, "%s: in use, cloaked, and cloaked in your own hands" % gun.title)
	var sees_as_far := tree.root.get_camera_3d().far
	_check(models.all(func(model: GunModel) -> bool: return model.global_position.y < -sees_as_far), "too far below the map to be seen")
	await _wait(Effects.WARM_UP)
	_check(shown.call().is_empty(), "and only for a moment")
	await _tap(KEY_ESCAPE)
	_settings.reset(_settings.options)
	await _wait(0.1 + Effects.WARM_UP)


## Also if something else changes the value: Undo, another page, or the mode that brings its map.
func test_only_the_chosen_one_of_a_few_choices_is_lit() -> void:
	var rows := _game.get_node("Menu").find_children("*", "OptionRow", true, false).filter(
			func(row: Variant) -> bool: return not row._choices.is_empty())
	_check(rows.size() >= 4, "%d rows have a few choices" % rows.size())
	for row: Variant in rows:
		var numbers: Array = _settings.choice_numbers(row._property)
		var before: Variant = row._target.get(row._name)
		for i in numbers.size():
			_settings.change(row._target, row._name, numbers[i])
			var lit := range(numbers.size()).filter(func(k: int) -> bool: return row._choices[k].button_pressed)
			_check(lit == [i], "%s: %s is lit, and nothing else (%s)" % [row._name, row._choices[i].text, lit])
		_settings.change(row._target, row._name, before)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.ABILITIES)
	for row: Variant in rows:
		_check(row._choices.filter(func(button: Button) -> bool: return button.button_pressed).size() == 1,
				"%s, after the mode has changed" % row._name)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)


func test_the_match_gets_more_pictures_than_the_menu() -> void:
	_settings.change(_settings.options, &"frame_limit", 200.0)
	_check(Engine.max_fps == 200, "as many as you want")
	await _tap(KEY_ESCAPE)
	_check(Engine.max_fps < 100, "but not of the menu")
	await _tap(KEY_ESCAPE)
	_check(Engine.max_fps == 200, "and the match has them again")
	_settings.reset(_settings.options)


func test_without_the_key_you_only_hear_what_the_console_needs() -> void:
	var note: CanvasLayer = _game.get_node("Console").get_node("%Note")
	for key: Key in [KEY_QUOTELEFT, KEY_F1]:
		await _tap(key)
		_check(not tree.paused and not _player.hands_off and _game.get_node("Hud").visible,
				"%s opens nothing" % OS.get_keycode_string(key))
		_check(note.visible == (key == KEY_F1), "and only F1 tells why")
	await _wait(7.5)
	_check(not note.visible, "for a few seconds")
	_settings.change(_settings.keys, &"switch_view", PackedStringArray(["F1"]))
	await _tap(KEY_F1)
	await _tap(KEY_F1)
	_check(not note.visible, "but not if you use that key for something else")
	_settings.reset(_settings.keys)
	var words := _game.get_node("Menu").get_node("%Pages").get_node("How to play").find_children("*", "Label", true, false)
	_check(words.all(func(label: Label) -> bool: return label.text != "Admin"), "and How to play does not talk about it")


func test_the_abilities_page_puts_an_ability_on_a_key() -> void:
	_settings.reset(_settings.loadout)
	var menu: Node = _game.get_node("Menu")
	var pages: TabContainer = menu.get_node("%Pages")
	var page: Control = pages.get_node("Abilities")
	var cards := page.find_children("*", "AbilityCard", true, false)
	_check(cards.size() == Loadout.made_for(MatchRules.Mode.ABILITIES, _settings.abilities).size() and cards.size() >= 8,
			"a card for each of the %d that you can choose" % cards.size())
	var card: Variant = cards[2]
	_check(card.ability.title == "Blink" and card.places.size() == 2 and not card.places[0].button_pressed, "Blink is not in use")
	card.places[1].pressed.emit()
	_check(_settings.loadout.abilities == PackedStringArray(["Grapple", "Blink"]) and card.places[1].button_pressed, "now it is the second one")
	card.places[0].pressed.emit()
	_check(_settings.loadout.abilities == PackedStringArray(["Blink", "Grapple"]), "one that you have already trades places")

	_settings.change(_settings.loadout, &"blade", "Katana")
	await _tap(KEY_ESCAPE)
	pages.current_tab = page.get_index()
	var reset: Button = menu.get_node("%Reset")
	_check(reset.text == "Reset abilities" and not reset.disabled, "they can be reset")
	reset.pressed.emit()
	_check(_settings.loadout.abilities == Loadout.new().abilities and _settings.loadout.blade == "Katana", "without your guns")
	pages.current_tab = pages.get_node("Guns").get_index()
	_check(reset.text == "Reset guns" and not reset.disabled, "which have their own button")
	pages.current_tab = page.get_index()
	_check(reset.text == "Undo reset", "and here it can be undone")
	reset.pressed.emit()
	_check(_settings.loadout.abilities == PackedStringArray(["Blink", "Grapple"]), "all is back")
	pages.current_tab = 0
	await _tap(KEY_ESCAPE)
	_settings.reset(_settings.loadout)


func test_a_match_with_abilities_has_its_own_signs_and_keys() -> void:
	var signs: Control = _game.get_node("Hud/Screen/Abilities")
	var list: Control = _game.get_node("Hud/Screen/Guns/List")
	await _wait(0.05)
	var seen := func(where: Control) -> int:
		return where.get_children().filter(func(child: Control) -> bool: return child.visible).size()
	_check(seen.call(signs) == 0 and seen.call(list) == 12, "nothing of it in a match with guns")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.ABILITIES)
	await _wait(0.1)
	_check(_player.equipped == [0, 1] and _player.carried.size() == 2, "you have two abilities, a gun and a blade")
	_check(seen.call(signs) == 2 and seen.call(list) == 6, "both signs are there, and two guns are gone")
	Input.action_press("ability_2")
	await _wait(0.05)
	Input.action_release("ability_2")
	_check(_player.uses.share_left(1) > 0.9 and _player.uses.share_left(0) == 0.0, "the second key uses the second one")
	Input.action_press("gun_3")
	await _wait(0.05)
	Input.action_release("gun_3")
	_check(_player.guns.current == _player.carried[0], "a key without a gun does nothing")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DODGEBALL)
	await _wait(0.1)
	var from: Vector3 = _player.position
	_check(seen.call(signs) == 1, "in dodgeball there is a sign for the dash")
	Input.action_press("ability_1")
	await _wait(0.05)
	Input.action_release("ability_1")
	_check(_player.uses.share_left(_player.equipped[0]) > 0.9 and _player.position.distance_to(from) > 1.5, "and the first key takes you away")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	_check(_player.equipped.is_empty() and _player.carried.size() == 4 and seen.call(signs) == 0, "all is as before")


func test_the_guns_page_puts_a_gun_on_a_key() -> void:
	_settings.reset(_settings.loadout)
	var cards := _game.get_node("Menu").find_children("*", "GunCard", true, false)
	_check(cards.size() == _settings.guns.size(), "a card for each gun and each blade (%d)" % cards.size())
	var card: Node = cards.filter(func(each: Node) -> bool: return each.gun.title == "Plasma gun")[0]
	_check(card.places.size() == 3 and not card.places[1].button_pressed, "three places, none of them taken by the plasma gun")

	await _tap(KEY_ESCAPE)
	card.places[1].pressed.emit()
	_check(_settings.loadout.guns[1] == "Plasma gun" and card.places[1].button_pressed, "one click puts it on key 2")
	card.places[0].pressed.emit()
	_check(_settings.loadout.guns[0] == "Plasma gun" and _settings.loadout.guns[1] == "Rifle", "on key 1 it swaps places with the rifle")
	_check(card.places[0].button_pressed and not card.places[1].button_pressed, "and the card shows only the new place")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_1)
	_check(_player.gun().title == "Plasma gun", "you have it right away (%s)" % _player.gun().title)
	_settings.reset(_settings.loadout)
	await _wait(0.5)


func test_the_guns_page_says_what_a_mode_leaves_you() -> void:
	var page: Variant = _game.get_node("Menu").get_node("%Pages").get_node("Guns")
	for mode: Array in [[MatchRules.Mode.GUNS, ""], [MatchRules.Mode.ABILITIES, "only have the gun on 1"],
			[MatchRules.Mode.DODGEBALL, "dodgeball, everybody only has a bat"], [MatchRules.Mode.SUMO, "sumo, everybody only has a bat"]]:
		_settings.change(_settings.rules, &"mode", mode[0])
		var said: String = page._about.text
		_check(said.begins_with("You carry three guns"), "at first what is always so")
		_check(mode[1] in said if mode[1] else not "only" in said, "then the rest (%s)" % said)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)


func test_the_cards_explain_a_thing_only_when_you_ask_for_more() -> void:
	var pages: TabContainer = _game.get_node("Menu").get_node("%Pages")
	await _tap(KEY_ESCAPE)
	for kind: String in ["Gun", "Ability"]:
		var page: Control = pages.get_node("Guns" if kind == "Gun" else "Abilities")
		pages.current_tab = page.get_index()
		await _wait(0.05)
		var read := func(card: Node) -> Array:
			return card.find_children("*", "Label", true, false).filter(
					func(label: Label) -> bool: return label.is_visible_in_tree()).map(func(label: Label) -> String: return label.text)
		var cards := page.find_children("*", kind + "Card", true, false)
		for card: Variant in cards:
			var what: Variant = card.gun if kind == "Gun" else card.ability
			_check(read.call(card) == [what.title], "only its name: %s" % [read.call(card)])
		var height: float = cards[0].size.y
		cards[0].more.button_pressed = true
		_check(read.call(cards[0]).size() == 3 and read.call(cards[1]).size() == 1, "more about one tells nothing about the others")
		for card: Variant in cards:
			var what: Variant = card.gun if kind == "Gun" else card.ability
			card.more.button_pressed = true
			_check(what.role in read.call(card) and card.more.text == "Less", "more about the %s" % what.title)
		await _wait(0.05)
		_check(cards.all(func(card: Control) -> bool: return card.size.y == height),
				"no card gets bigger (%.0f, %s)" % [height, cards.map(func(card: Control) -> float: return card.size.y)])
		for card: Variant in cards:
			card.more.button_pressed = false
			_check(read.call(card).size() == 1 and card.more.text == "More", "and only the name again")
	pages.current_tab = 0
	await _tap(KEY_ESCAPE)


func test_a_card_has_the_numbers_of_the_mode_you_play() -> void:
	var card: Node = _game.get_node("Menu").find_children("*", "GunCard", true, false).filter(
			func(each: Node) -> bool: return each.gun.title == "Rifle")[0]
	_settings.change_all(card.gun, {pace_alone = 2.0, might_alone = 1.5})
	_check(card._numbers.text.replace("\u2060", "") == "9 damage, 13.5 to the head, 10/s, 30 shots, 2.2 s to load",
			"with three guns (%s)" % card._numbers.text)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.ABILITIES)
	_check(card._numbers.text.replace("\u2060", "") == "13.5 damage, 20.25 to the head, 20/s, 30 shots, 1.1 s to load",
			"with a single one (%s)" % card._numbers.text)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	_settings.reset(card.gun)
	await _wait(0.1)


func test_all_guns_and_blades_fit_onto_one_screen() -> void:
	var window := tree.root.size
	tree.root.size = Vector2i(1600, 900)
	var pages: TabContainer = _game.get_node("Menu").get_node("%Pages")
	var page: ScrollContainer = pages.get_node("Guns")
	await _tap(KEY_ESCAPE)
	pages.current_tab = page.get_index()
	await _wait(0.1)
	var most: float = page.get_child(0).get_combined_minimum_size().y
	_check(most <= page.size.y, "they take %.0f of %.0f pixels" % [most, page.size.y])
	pages.current_tab = 0
	await _tap(KEY_ESCAPE)
	tree.root.size = window


func test_how_to_play_explains_every_key() -> void:
	var page: Control = _game.get_node("Menu").get_node("%Pages").get_node("How to play")
	var written := str(page.get_script().get_script_constant_map())
	for action: String in KeyBinds.HELP:
		_check("{%s}" % action in written or "{all %s}" % action in written, "%s is on it" % action)
	var words := page.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check(words.size() > 40, "%d texts" % words.size())
	for text: String in words:
		_check(text != "" and "{" not in text and "no key" not in text, "says what it means: %s" % text)
	_check(words.any(func(text: String) -> bool: return "no sound for 10 seconds" in text), "and how long you may be silent")
	_check(_explained("Bat it away").text == "Left mouse", "and which key bats the rocket of a dodgeball match")


func test_keys_can_be_changed_in_the_menu() -> void:
	var list := _explained("Jump")
	_check(list.text == "Space", "How to play starts with Space (%s)" % list.text)
	var button := _key_button(&"jump")

	await _tap(KEY_ESCAPE)
	button.pressed.emit()
	await _tap(KEY_ESCAPE)
	_check(tree.paused and _settings.keys.jump[0] == "Space", "Esc only cancels")
	button.pressed.emit()
	await _tap(KEY_TAB)
	_check(tree.paused and _settings.keys.jump[0] == "Tab", "any key can be chosen, even Tab")
	button.pressed.emit()
	await _tap(MOUSE_BUTTON_WHEEL_UP)
	_check(_settings.keys.jump[0] == "wheel up", "or the mouse wheel")
	_check(list.text == "Wheel up", "How to play follows (%s)" % list.text)
	await _tap(KEY_ESCAPE)
	_check(not tree.paused, "Esc closes the menu again")

	await _put(Vector3(-15, 0.05, -14))
	await _tap(KEY_SPACE)
	_check(_seen.is_empty(), "Space no longer jumps")
	await _wait(0.2)
	# A notch of the wheel is pressed and let go at the same moment.
	_press(MOUSE_BUTTON_WHEEL_UP)
	_release(MOUSE_BUTTON_WHEEL_UP)
	await _wait(0.05)
	_check(_seen == [Event.JUMP], "one notch of the wheel does (%s)" % [_seen])
	_settings.reset(_settings.keys)
	_check(list.text == "Space", "back to Space")


func test_you_choose_where_a_wall_jump_goes() -> void:
	var page: Control = _game.get_node("Menu").get_node("%Pages").get_node("Keys")
	var rows := page.find_children("*", "OptionRow", true, false)
	_check(rows[0]._name == &"wall_jump" and rows[0]._choices.size() == 2, "the first thing on the page with the keys")
	var elsewhere: Array = _game.get_node("Menu").find_children("*", "OptionRow", true, false).filter(
			func(row: Variant) -> bool: return row._name == &"wall_jump")
	_check(elsewhere.size() == 1, "and nowhere else")
	var text := _about("Kick off")
	_check("where you look" in text.text, "at first it goes where you look (%s)" % text.text)
	await _physics_ticks(2)
	_check(not _player._command.kick_by_keys, "in the game too")
	rows[0]._choices[1].pressed.emit()
	await _physics_ticks(2)
	_check(_player._command.kick_by_keys, "one click, and it follows the keys")
	_check("your keys" in text.text, "How to play says so (%s)" % text.text)
	_settings.reset(_settings.options)
	await _physics_ticks(2)
	_check(not _player._command.kick_by_keys, "and back")


## Where How to play names the key for something, by the first words about it.
func _explained(what: String) -> Label:
	var label := _about(what)
	return label.get_parent().get_child(label.get_index() - 1) if label else null


## What How to play says about something, by the first words of it.
func _about(what: String) -> Label:
	var page: Control = _game.get_node("Menu").get_node("%Pages").get_node("How to play")
	for label: Label in page.find_children("*", "Label", true, false):
		if label.text.begins_with(what):
			return label
	return null


## The first of an action's two places for a key.
func _key_button(action: StringName) -> Button:
	for row: Variant in _game.get_node("Menu").find_children("*", "OptionRow", true, false):
		if row._name == action:
			return row._keys[0]
	return null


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


## Fires the rail gun and draws a second and a half at this many pictures a
## second. Returns how far that moves the view and the gun.
func _shoot(rate: float) -> Dictionary:
	var camera := tree.root.get_camera_3d()
	var view: Variant = _player.get_node("View")
	var gun: Variant = camera.get_node("Gun")
	var rest: Vector3 = gun.position
	# Every shot shakes the view a little differently, but these are here to be compared.
	view._shake_time = 0.0
	_player.fired.emit(_settings.guns[3])
	var knocked := {turn = 0.0, gun = 0.0}
	for i in roundi(rate * 1.5):
		view._process(1.0 / rate)
		gun._process(1.0 / rate)
		# Without how far it leans over, which looks the same from closer by.
		knocked.turn = maxf(knocked.turn, rad_to_deg(Vector2(camera.rotation.x, camera.rotation.y).length()))
		knocked.gun = maxf(knocked.gun, gun.position.distance_to(rest))
	return knocked


func _times_closer(wide: float, narrow: float) -> float:
	return tan(deg_to_rad(wide) * 0.5) / tan(deg_to_rad(narrow) * 0.5)


## How far a hundred counts of the mouse turn the player, in radians.
func _turned_by_mouse() -> float:
	var before: float = _player.yaw
	_player.look_around(Vector2(-100, 0))
	return angle_difference(before, _player.yaw)


## Where the eyes are when nothing shakes them.
func _head() -> Vector3:
	return _player.get_node("View").global_position


## A label or a bar on the screen.
func _shown(what: String) -> Control:
	var hud: Node = _game.get_node("Hud")
	return hud.get_node("%" + what) if hud.has_node("%" + what) else hud.get_node("%Sight").get_node("%" + what)


## Puts a gun on key 1 and presses it.
func _take_out(which: int) -> void:
	_settings.change(_settings.loadout, &"guns", _settings.loadout.with(_settings.guns[which].title, 0))
	await _tap(KEY_1)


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
