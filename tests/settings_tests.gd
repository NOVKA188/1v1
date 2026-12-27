extends "res://tests/test_case.gd"
## The values behind the menu, and whether changes survive a restart.

const SettingsStore := preload("res://scripts/settings/settings.gd")
const FILE := "user://settings_test.cfg"

## Whether the next start is on the admin's PC.
var _is_admin := false


class Somebody extends Admin:
	var has_key := false

	func is_here() -> bool:
		return has_key

	func look_again(_others: PackedStringArray) -> void:
		has_key = true


## An earlier run may have left its values behind.
func prepare() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func test_every_value_is_explained_and_starts_on_its_slider() -> void:
	for target: Resource in [GameOptions.new(), MatchRules.new(), MoveTuning.new()]:
		var texts: Dictionary = target.get_script().get_script_constant_map()
		var help: Dictionary = texts.HELP.merged(texts.get("KEYS_HELP", {})).merged(texts.get("GRAPHICS_HELP", {}))
		_check(help.size() == _check_values(target, help), "one explanation per value")


func test_every_value_of_a_gun_is_explained_and_starts_on_its_slider() -> void:
	var settings := _start()
	var used := {}
	for gun in settings.guns:
		_check(_check_values(gun, Gun.HELP) >= 8, "%s has values" % gun.title)
		_check(gun.title != "" and gun.role != "", "%s has a role" % gun.title)
		_check(gun.model != null and gun.sound != null, "%s can be seen and heard" % gun.title)
		for value in settings.exported(gun):
			used[value.name] = true
	_check(used.size() == Gun.HELP.size(), "no explanation is left over")


## Returns how many values there were.
func _check_values(target: Resource, help: Dictionary) -> int:
	var values := _start().exported(target)
	for value in values:
		_check(help.has(value.name), "%s is explained" % value.name)
		if value.type == TYPE_BOOL or value.hint == PROPERTY_HINT_ENUM:
			continue
		var parts: PackedStringArray = value.hint_string.split(",")
		var first: float = target.get(value.name)
		_between(first, parts[0].to_float(), parts[1].to_float(), value.name)
		_near(snappedf(first, parts[2].to_float()), first, 0.00001, "%s on its step" % value.name)
	return values.size()


func test_movement_values_are_sorted_into_pages() -> void:
	var pages := {}
	for value in _start().exported(MoveTuning.new()):
		pages[value.group] = true
	_check(pages.keys() == ["Run", "Jump", "Air", "Slide", "Dash", "Wall", "Edge", "Pads"], "pages are %s" % [pages.keys()])


func test_changes_survive_a_restart() -> void:
	_is_admin = true
	var before := _start()
	before.change(before.tuning, &"run_speed", 11.0)
	before.change(before.tuning, &"wall_kicks", 5)
	before.change(before.options, &"vsync", true)
	before.change(before.guns[2], &"flight_speed", 50.0)
	before.free()

	var after := _start()
	_check(after.changes(after.tuning) == {run_speed = 11.0, wall_kicks = 5}, "movement values are back")
	_check(after.changes(after.options) == {vsync = true}, "options are back")
	_check(after.changes(after.guns[2]) == {flight_speed = 50.0}, "gun values are back")
	_check(after.changes(after.guns[4]).is_empty(), "other guns are as they were")
	after.reset(after.tuning)
	after.free()

	_check(_start().changes(MoveTuning.new()).is_empty(), "a reset is remembered too")
	_is_admin = false


func test_one_click_sets_the_whole_quality() -> void:
	var options := GameOptions.new()
	_check(options.quality() == GameOptions.Quality.HIGH, "it starts with everything on")
	for quality: GameOptions.Quality in GameOptions.QUALITIES:
		options.use(quality)
		_check(options.quality() == quality, "%s sets it all" % GameOptions.Quality.find_key(quality))
	options.shadows = GameOptions.Shadows.OFF
	_check(options.quality() == -1, "a mix of your own is none of them")


## Up to version 0.16.0 there was one switch, High quality.
func test_who_had_high_quality_off_gets_medium() -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("[options]\nhigh_quality=false\n")
	file.close()
	var settings := _start()
	_check(settings.options.quality() == GameOptions.Quality.MEDIUM, "off has become Medium")
	settings.options.use(GameOptions.Quality.HIGH)
	settings.free()
	_check(_start().options.quality() == GameOptions.Quality.HIGH, "but what you choose from then on stays")


func test_nothing_is_drawn_that_the_screen_cannot_show() -> void:
	var options := GameOptions.new()
	_check(options.most_frames(59.94) == 60 and options.most_frames(144.0) == 144, "as many pictures as the screen shows")
	_check(options.most_frames(-1.0) == 120, "enough for most, if it does not tell")
	options.frame_limit = 240.0
	_check(options.most_frames(60.0) == 240, "and more, if you want that")


func test_the_menu_and_a_window_behind_others_draw_less() -> void:
	var before := Engine.max_fps
	var settings := _start()
	settings.change(settings.options, &"frame_limit", 240.0)
	var seen := [Engine.max_fps]
	settings.is_menu_open = true
	seen.append(Engine.max_fps)
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	seen.append(Engine.max_fps)
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	seen.append(Engine.max_fps)
	settings.is_menu_open = false
	seen.append(Engine.max_fps)
	_check(seen == [240, 60, 30, 60, 240], "%s frames per second in a fight, in the menu, elsewhere and back" % [seen])
	settings.change(settings.options, &"frame_limit", 50.0)
	settings.is_menu_open = true
	_check(Engine.max_fps == 50, "never more than you want")
	Engine.max_fps = before


## When the program starts, everything enters the tree at once. The match picks its map
## then, before anything is ready.
func test_your_map_is_known_when_the_match_picks_one() -> void:
	var before := _start()
	before.change(before.rules, &"map", MatchRules.Map.OCTAGON)
	before.free()

	var program := Node.new()
	var settings := _make()
	program.add_child(settings)
	var game := Node.new()
	program.add_child(game)
	var picked: Array[MatchRules.Map] = []
	game.tree_entered.connect(func() -> void: picked.append(settings.rules.map))
	stage.add_child(program)
	_check(picked == [MatchRules.Map.OCTAGON], "it is the one you chose last time")
	program.free()


func test_each_mode_brings_its_map() -> void:
	var settings := _start()
	var rules := settings.rules
	settings.change(rules, &"map", MatchRules.Map.OCTAGON)
	settings.change(rules, &"mode", MatchRules.Mode.ABILITIES)
	_check(rules.map == MatchRules.Map.YIN_YANG, "abilities have one of their own")
	settings.change(rules, &"mode", MatchRules.Mode.GUNS)
	_check(rules.map == MatchRules.Map.OCTAGON, "and with guns you are back where you were")
	settings.change(rules, &"mode", MatchRules.Mode.ABILITIES)
	settings.change(rules, &"map", MatchRules.Map.PLAYGROUND)
	settings.change(rules, &"mode", MatchRules.Mode.GUNS)
	settings.change(rules, &"mode", MatchRules.Mode.ABILITIES)
	_check(rules.map == MatchRules.Map.PLAYGROUND, "but you can choose another one")
	settings.change(rules, &"mode", MatchRules.Mode.DODGEBALL)
	_check(rules.map == MatchRules.Map.LAUNCH_SITE, "the rocket starts where rockets start")
	settings.change(rules, &"mode", MatchRules.Mode.SUMO)
	_check(rules.map == MatchRules.Map.SKY_PILLAR, "and whoever wrestles needs something to fall off")
	settings.change(rules, &"mode", MatchRules.Mode.ABILITIES)
	settings.free()

	settings = _start()
	_check(settings.rules.map == MatchRules.Map.PLAYGROUND, "which is remembered")
	settings.change(settings.rules, &"mode", MatchRules.Mode.GUNS)
	_check(settings.rules.map == MatchRules.Map.FIGURE_EIGHT, "guns start on the first map")
	settings.reset(settings.rules)
	settings.free()


func test_only_the_admins_changes_to_the_game_count() -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("[movement]\nrun_speed=12.0\n[rail gun]\ndamage=100.0\n[match]\nhealth=300.0\nkills_to_win=5\n")
	file.close()
	var settings := _start()
	_check(settings.changes(settings.tuning).is_empty() and settings.changes(settings.guns[3]).is_empty(),
			"movement and guns are normal, whatever the file says")
	_check(settings.changes(settings.rules) == {kills_to_win = 5}, "everybody can choose only a few rules")
	settings.change(settings.rules, &"kills_to_win", 7)
	settings.free()

	_is_admin = true
	settings = _start()
	_is_admin = false
	_check(settings.tuning.run_speed == 12.0 and settings.guns[3].damage == 100.0 and settings.rules.health == 300.0,
			"but they stay in the file, for a PC with the key")
	_check(settings.rules.kills_to_win == 7, "next to what changed since then")
	settings.free()


func test_they_count_as_soon_as_the_key_is_there() -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("[movement]\nrun_speed=12.0\nwall_kicks=900\n[match]\nhealth=300.0\n")
	file.close()
	var settings := _start()
	var told := [0]
	settings.changed.connect(func() -> void: told[0] += 1)
	_check(settings.find_admin() and told[0] == 1, "the key has turned up")
	_check(settings.changes(settings.tuning) == {run_speed = 12.0} and settings.rules.health == 300.0,
			"what the file says is in use, but nothing impossible")
	settings.change(settings.tuning, &"run_speed", 10.0)
	settings.save()
	var saved := ConfigFile.new()
	saved.load(FILE)
	_check(saved.get_value("movement", "run_speed") == 10.0, "and what you change now is what gets saved")
	settings.free()

	# While a friend's values are in use, yours wait together with the others.
	file = FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("[movement]\nrun_speed=12.0\n")
	file.close()
	settings = _start()
	settings.borrow({"movement": {"run_speed": 7.0}})
	settings.find_admin()
	_check(settings.tuning.run_speed == 7.0, "a friend's match goes on as it was")
	settings.give_back()
	_check(settings.tuning.run_speed == 12.0, "and yours are there after it")
	settings.free()


func test_you_carry_three_different_guns_whatever_the_file_says() -> void:
	var settings := _start()
	var first := settings.loadout.guns.duplicate()
	_check(first.size() == Loadout.SIZE and settings.loadout.numbers(settings.guns) == [0, 2, 3], "three to start with")
	_check(settings.loadout.with("Shotgun", 1) == PackedStringArray([first[0], "Shotgun", first[2]]), "one can be replaced")
	_check(settings.loadout.with(first[2], 0) == PackedStringArray([first[2], first[1], first[0]]), "or two trade places")
	settings.change(settings.loadout, &"guns", settings.loadout.with("Plasma gun", 0))
	settings.free()
	settings = _start()
	_check(settings.loadout.guns == PackedStringArray(["Plasma gun", first[1], first[2]]), "your choice survives a restart")
	_check(not settings.shared_changes().has("loadout"), "and is nobody else's business")
	settings.free()

	for bad: Array in [[], ["Rifle"], ["Rifle", "Rifle", "Rifle"], ["Banana", "Karambit", "Shotgun"], ["Rifle", "Shotgun", "Rail gun", "Plasma gun"]]:
		var file := ConfigFile.new()
		file.set_value("loadout", "guns", PackedStringArray(bad))
		file.save(FILE)
		settings = _start()
		var numbers := settings.loadout.numbers(settings.guns)
		_check(numbers.size() == 3 and numbers.max() < 6 and numbers.min() >= 0, "%s becomes %s" % [bad, settings.loadout.guns])
		_check(numbers[0] != numbers[1] and numbers[1] != numbers[2] and numbers[0] != numbers[2], "without doubles")
		if "Shotgun" in bad:
			_check(1 in numbers, "keeping what makes sense")
		settings.free()
	DirAccess.remove_absolute(FILE)


func test_every_key_is_explained_and_its_name_leads_back_to_it() -> void:
	var keys := KeyBinds.new()
	var actions := _start().exported(keys)
	_check(actions.size() == KeyBinds.HELP.size(), "one explanation per action")
	for action in actions:
		_check(KeyBinds.HELP.has(action.name), "%s is explained" % action.name)
		_check(keys.get(action.name).size() in [1, 2], "%s has a key" % action.name)
		for key: String in keys.get(action.name):
			_check(KeyBinds.name_of(KeyBinds.event_for(key)) == key, "%s leads back" % key)
	for code: Key in [KEY_Q, KEY_1, KEY_F5, KEY_UP, KEY_ALT, KEY_QUOTELEFT, KEY_KP_0, KEY_ENTER, KEY_CAPSLOCK, KEY_COMMA]:
		var press := InputEventKey.new()
		press.physical_keycode = code
		var key := KeyBinds.name_of(press)
		var back: Variant = KeyBinds.event_for(key)
		_check(back != null and back.physical_keycode == code, "%s leads back" % key)
	_check(KeyBinds.event_for("no such key") == null, "a wrong name means no key")


func test_a_key_only_does_one_thing() -> void:
	var settings := _start()
	settings.change(settings.keys, &"jump", PackedStringArray(["C", "wheel up"]))
	_check(settings.keys.jump == PackedStringArray(["C", "wheel up"]), "jump gets its new keys")
	_check(settings.keys.slide == PackedStringArray(["Ctrl"]), "slide gives one up")
	_check(InputMap.event_is_action(KeyBinds.event_for("C"), &"jump"), "the game listens to it")
	_check(not InputMap.event_is_action(KeyBinds.event_for("C"), &"slide"), "and no longer for a slide")
	settings.free()

	settings = _start()
	_check(settings.keys.jump == PackedStringArray(["C", "wheel up"]), "new keys survive a restart")
	_check(InputMap.action_get_events(&"menu").size() == 1 and InputMap.event_is_action(KeyBinds.event_for("Escape"), &"menu"),
			"the menu opens with Esc and nothing else")
	settings.reset(settings.keys)
	_check(settings.changes(settings.keys).is_empty(), "back to the start")


func test_keys_you_chose_win_over_new_ones() -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("[keys]\njump=PackedStringArray(\"R\", \"Space\")\ndash=PackedStringArray(\"Tab\")\nmenu=PackedStringArray(\"M\")\n")
	file.close()
	var settings := _start()
	_check(settings.keys.jump == PackedStringArray(["R", "Space"]), "jump keeps its keys")
	_check(settings.keys.reload.is_empty(), "loading a gun, which came later, does without")
	_check(settings.keys.dash == PackedStringArray(["Tab"]) and settings.keys.scores.is_empty(), "and so does the board")
	_check(settings.keys.slide.size() == 2, "the rest is as it was")
	settings.free()


## Up to version 0.5 it grabbed walls, unless you changed that.
func test_the_right_mouse_button_zooms_after_an_update() -> void:
	for case: Array in [
			['latch=PackedStringArray("G", "right mouse")', ["G"], ["right mouse"]],
			['latch=PackedStringArray("right mouse")', ["E", "mouse 5"], ["right mouse"]],
			['latch=PackedStringArray("right mouse")\nslide=PackedStringArray("Shift")', ["E", "mouse 5"], ["right mouse"]],
			['latch=PackedStringArray("right mouse")\nzoom=PackedStringArray()', ["right mouse"], []],
			['jump=PackedStringArray("right mouse")', ["E", "mouse 5"], []]]:
		var file := FileAccess.open(FILE, FileAccess.WRITE)
		file.store_string("[keys]\n%s\n" % case[0])
		file.close()
		var settings := _start()
		_check(Array(settings.keys.latch) == case[1] and Array(settings.keys.zoom) == case[2],
				"%s: grab with %s, zoom with %s" % [case[0].c_escape(), settings.keys.latch, settings.keys.zoom])
		settings.free()


## In version 0.6.0, E dashed and Shift grabbed walls. The file only holds what somebody
## changed, with the keys that lost theirs by it.
func test_dashing_and_grabbing_walls_swap_keys_but_never_yours() -> void:
	for case: Array in [
			# what the file says, then the keys for a dash and for grabbing walls
			['', ["Shift", "mouse 4"], ["E", "mouse 5"]],
			['latch=PackedStringArray("G")', ["Shift", "mouse 4"], ["G"]],
			['dash=PackedStringArray("G")', ["G"], ["E", "mouse 5"]],
			['dash=PackedStringArray("Shift", "mouse 4")\nlatch=PackedStringArray("E", "mouse 5")', ["Shift", "mouse 4"], ["E", "mouse 5"]],
			['latch=PackedStringArray("E")\ndash=PackedStringArray("mouse 4")', ["mouse 4"], ["E"]],
			# Somebody else has the new key, so the old one goes on.
			['slide=PackedStringArray("Shift")\nlatch=PackedStringArray("mouse 5")', ["E", "mouse 4"], ["mouse 5"]],
			['last_gun=PackedStringArray("E")\ndash=PackedStringArray("mouse 4")', ["mouse 4"], ["Shift", "mouse 5"]],
			['jump=PackedStringArray("Space", "mouse 4")\ndash=PackedStringArray("E")', ["E"], ["Shift", "mouse 5"]]]:
		var file := FileAccess.open(FILE, FileAccess.WRITE)
		file.store_string("[keys]\n%s\n" % case[0])
		file.close()
		var settings := _start()
		_check(Array(settings.keys.dash) == case[1] and Array(settings.keys.latch) == case[2],
				"%s: dash with %s, grab with %s" % [case[0].c_escape(), settings.keys.dash, settings.keys.latch])
		var jobs := {}
		for action in settings.exported(settings.keys):
			for key: String in settings.keys.get(action.name):
				_check(not jobs.has(key), "%s has one job (%s)" % [key, action.name])
				jobs[key] = true
		settings.free()


func test_a_damaged_file_changes_nothing() -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("[movement]\nrun_speed=\"fast\"\ngone=3.0\nedge_boost=7.5\n[keys]\njump=3\n")
	file.close()
	_is_admin = true
	var settings := _start()
	_is_admin = false
	_check(settings.changes(settings.tuning) == {edge_boost = 7.5}, "only the sound value is used")
	_check(settings.changes(settings.keys).is_empty(), "the keys stay as they are")


## The engine would throw away volumes that are still being read. See Settings._process().
func test_every_picture_waits_until_the_sounds_are_mixed() -> void:
	var settings := _start()
	var is_mixed := [false]
	var is_at_it := Semaphore.new()
	var mixing := Thread.new()
	mixing.start(func() -> void:
		AudioServer.lock()
		is_at_it.post()
		OS.delay_msec(30)
		is_mixed[0] = true
		AudioServer.unlock())
	is_at_it.wait()
	settings._process(0.0)
	_check(is_mixed[0], "the picture waited")
	mixing.wait_to_finish()


func _start() -> SettingsStore:
	var settings := _make()
	stage.add_child(settings)
	return settings


func _make() -> SettingsStore:
	var settings := SettingsStore.new()
	settings.path = FILE
	settings.admin = Somebody.new()
	settings.admin.has_key = _is_admin
	return settings
