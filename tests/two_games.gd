extends SceneTree
## Lets two real games fight each other over the real network of this PC, and compares
## what they saw. The other tests only use a pretend network. From the project folder:
##   godot --headless -s tests/two_games.gd
## It takes over a minute, because both have to run at the speed they have for people.

const Tests := preload("res://tests/run_tests.gd")
const RESULT := "user://two_games.txt"
const FIGHT := 60 * 120
## Long enough for the last grenade to go off, and for whoever it hits to be back.
const CALM := 7 * 120
## Between them they carry everything.
const HOST_GUNS: PackedStringArray = ["Rifle", "Rocket launcher", "Grenade launcher"]
const GUEST_GUNS: PackedStringArray = ["Shotgun", "Rail gun", "Plasma gun"]
const KEYS := ["gun_1", "gun_2", "gun_3", "knife"]
## The guest is the admin. Both get a pair of keys that only exists for this test, and in
## the middle of the fight the guest opens the console and types this.
const KEY_FILE := "user://two_games.key"
const ORDERS := {1200: "rail damage 45", 1800: "run speed 10.5", 2400: "reset rail", 3000: "rocket damage 60"}
const WANTED := {"rocket launcher": {"damage": 60.0}, "movement": {"run_speed": 10.5}}

var _game: Variant
var _player: Variant
var _online: Variant
var _mistakes := Tests.Mistakes.new()
var _random := RandomNumberGenerator.new()
var _aside := 0
var _aim_error := Vector3.ZERO


## The first game hosts and starts the second one, which gets the code to join with.
func _initialize() -> void:
	OS.add_logger(_mistakes)
	var code := "".join(OS.get_cmdline_user_args())
	var is_host := code == ""
	await process_frame
	var settings: Variant = root.get_node("Settings")
	Tests.use_other_settings(settings, "user://two_games.cfg")
	settings.admin = _admin(is_host)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	_game = current_scene
	_player = _game.get_node("Player")
	_online = root.get_node("Online")
	settings.rules.kills_to_win = 50
	settings.change(settings.loadout, &"guns", HOST_GUNS if is_host else GUEST_GUNS)

	if is_host:
		DirAccess.remove_absolute(RESULT)
		_online.host()
		await _until(func() -> bool: return _online.code_text() != "")
		OS.create_process(OS.get_executable_path(), ["--headless", "--path",
				ProjectSettings.globalize_path("res://"), "-s", "tests/two_games.gd", "--", _online.code_text()])
	else:
		_online.join_by(code)
	if not await _until(_online.is_playing):
		print("They did not find each other")
		quit(1)
		return

	_game.get_node("Menu")._set_open(false)
	var silence := 0.0
	for tick in FIGHT + CALM:
		if tick < FIGHT:
			_fight(tick)
			if not is_host and ORDERS.has(tick):
				_order(ORDERS[tick])
		elif tick == FIGHT:
			_let_go()
		await physics_frame
		if not _online.is_playing():
			print("They lost touch after %.1f s" % (tick / 120.0))
			quit(1)
			return
		silence = maxf(silence, _online.link.silence)
	var seen := {
		you = _player.position,
		friend = _game.opponent.position,
		your_kills = _game.your_kills,
		their_kills = _game.their_kills,
		board = [_game.yours.counts(), _game.theirs.counts()],
		accuracy = [_game.yours.accuracy(), _game.theirs.accuracy()],
		your_health = _player.health,
		their_health = _game.opponent.health,
		rules = settings.shared_changes(),
		ping = _online.link.ping,
		silence = silence,
		mistakes = _mistakes.take(),
	}

	if is_host:
		await _until(func() -> bool: return FileAccess.file_exists(RESULT))
		var problems := _compare(seen, str_to_var(FileAccess.get_file_as_string(RESULT)))
		for problem in problems:
			print("  ", problem)
		quit(0 if problems.is_empty() else 1)
	else:
		# Under another name at first, so that the host never finds half of it.
		var file := FileAccess.open(RESULT + ".new", FileAccess.WRITE)
		file.store_string(var_to_str(seen))
		file.close()
		DirAccess.rename_absolute(RESULT + ".new", RESULT)
		await create_timer(3.0).timeout
		quit()


## The host makes the keys, but only has the public one.
func _admin(is_host: bool) -> Admin:
	if is_host:
		var pair := Crypto.new().generate_rsa(2048)
		pair.save(KEY_FILE)
		pair.save(KEY_FILE + ".public", true)
	var admin := Admin.new(FileAccess.get_file_as_string(KEY_FILE + ".public"))
	if not is_host:
		admin.look_for_key("res://", KEY_FILE)
	return admin


func _order(line: String) -> void:
	_press_key(KEY_F1)
	await physics_frame
	_game.get_node("Console")._type(line)
	_press_key(KEY_ENTER)
	await physics_frame
	_press_key(KEY_F1)


func _press_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)


func _until(happened: Callable) -> bool:
	for tick in 30 * 120:
		if happened.call():
			return true
		await physics_frame
	return false


## Runs and dashes at the friend and around, and shoots badly with one gun after the
## other. The karambit slashes and strikes in turns.
func _fight(tick: int) -> void:
	var friend: Variant = _game.opponent
	if friend == null:  # They appear with their first message.
		return
	if tick % 40 == 0:
		_aside = _random.randi_range(-1, 1)
		_aim_error = Vector3(_random.randfn(0.0, 0.35), _random.randfn(0.0, 0.3), _random.randfn(0.0, 0.35))
	for i in KEYS.size():
		_hold(KEYS[i], tick % 320 == i * 80)
	var is_close: bool = _player.gun() is Karambit
	var there: Vector3 = friend.middle() + _aim_error - _player.eyes()
	_player.yaw = lerp_angle(_player.yaw, atan2(-there.x, -there.z), 0.2)
	_player.pitch = lerpf(_player.pitch, asin(there.normalized().y), 0.2)
	_hold("move_left", _aside < 0)
	_hold("move_right", _aside > 0)
	_hold("move_forward", there.length() > (1.5 if is_close else 6.0))
	_hold("dash", tick % 170 == 0)
	_hold("zoom", is_close and tick % 640 < 320)
	_hold("reload", tick % 320 > 300)
	_hold("jump", tick % 90 < 40)
	_hold("fire", not friend.down and tick % 240 < 200 and not Input.is_action_pressed("zoom")
			and Trace.is_clear(_player, _player.eyes(), friend.middle()))


func _hold(action: String, on: bool) -> void:
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on:
		Input.action_release(action)


func _let_go() -> void:
	for action in InputMap.get_actions():
		Input.action_release(action)


func _compare(here: Dictionary, there: Variant) -> Array[String]:
	if not there is Dictionary:
		return ["The second game did not finish"]
	var problems: Array[String] = []
	problems.append_array(here.mistakes)
	problems.append_array(there.mistakes)
	print("Kills %d:%d, and %d:%d seen from the other side" % [
			here.your_kills, here.their_kills, there.their_kills, there.your_kills])
	if here.your_kills != there.their_kills or here.their_kills != there.your_kills:
		problems.append("They do not agree on the score")
	print("Kills, deaths and assists: %s and %s" % here.board)
	if here.board != [there.board[1], there.board[0]]:
		problems.append("They do not agree on the board: %s and %s" % there.board)
	print("Accuracy: %s and %s" % here.accuracy)
	if here.accuracy != [there.accuracy[1], there.accuracy[0]]:
		problems.append("They do not agree on their accuracy: %s and %s" % there.accuracy)
	if here.your_kills + here.their_kills == 0:
		problems.append("Nobody got killed")
	var off := maxf(here.friend.distance_to(there.you), there.friend.distance_to(here.you))
	print("A friend stands %.1f cm away from where you see them" % (off * 100.0))
	if off > 0.1:
		problems.append("They see each other in the wrong place")
	print("Health %.2f and %.2f, seen from the other side %.2f and %.2f" % [
			here.your_health, there.your_health, there.their_health, here.their_health])
	if absf(here.their_health - there.your_health) > 0.01 or absf(here.your_health - there.their_health) > 0.01:
		problems.append("They do not agree on their health")
	print("The guest is the admin and wanted %s" % ", ".join(ORDERS.values()))
	for rules: Dictionary in [here.rules, there.rules]:
		for section: String in rules:
			rules[section].erase("kills_to_win")
			if rules[section] != WANTED.get(section, {}):
				problems.append("The %s is not what they wanted: %s" % [section, rules[section]])
	var ping := maxf(here.ping, there.ping)
	var silence := maxf(here.silence, there.silence)
	print("Ping %.0f ms, and never silent for longer than %.0f ms" % [ping * 1000.0, silence * 1000.0])
	if silence > 1.0:
		problems.append("They were out of touch for a while")
	return problems
