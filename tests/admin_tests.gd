extends "res://tests/test_case.gd"
## The admin's key, the console that only opens with it, and how the admin changes a
## match that somebody else hosts.

const OnlineMatchTests := preload("res://tests/online_match_tests.gd")
## Stands for the game's folder, and for the place where the key is kept.
const FOLDER := "user://admin_test/"
const KEPT := "user://admin_test.key"
## The number of every connection in the online tests.
const SESSION := 7
const RAIL_GUN := 3

var _settings: Variant
var _console: Variant
var _line: LineEdit
## The match, and the friend's side of it.
var _match: OnlineMatchTests

## Two pairs of keys that only exist while these tests run. The first one counts here.
var _private := ""
var _public := ""
var _strange_private := ""
var _strange_public := ""
## The last wish that went to the host, word for word.
var _last_wish: Array


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	var pairs := [Crypto.new().generate_rsa(2048), Crypto.new().generate_rsa(2048)]
	_private = pairs[0].save_to_string()
	_public = pairs[0].save_to_string(true)
	_strange_private = pairs[1].save_to_string()
	_strange_public = pairs[1].save_to_string(true)

	var real: Admin = _settings.admin
	stage.tree_exiting.connect(func() -> void: _settings.admin = real)
	_settings.admin = _somebody_with(_private)
	_match = OnlineMatchTests.new()
	_match.tree = tree
	_match.stage.free()
	_match.stage = stage
	await _match.prepare()
	_back_to_normal()
	_console = _match._game.get_node("Console")
	_line = _console.get_node("%Line")


# --- The key --------------------------------------------------------------


func test_only_the_key_that_fits_makes_you_the_admin() -> void:
	_check(not _somebody_with("").is_here(), "nobody is without a key")
	for case: Array in [[_strange_private, "another key"], [_public, "the public half"], ["hello", "no key at all"]]:
		_check(not _somebody_with(case[0]).is_here(), "%s does nothing" % case[1])
		_check(_left() == ["admin.key"], "and %s stays where it is" % case[1])
	_check(_somebody_with(_private).is_here(), "the right one does")
	_put({"admin.key": _private})
	var real := Admin.new()
	real.look_for_key(FOLDER, KEPT)
	_check(not real.is_here() and _left() == ["admin.key"], "but only a test game takes the key of a test")


func test_the_key_moves_out_of_the_games_folder() -> void:
	_put({"admin.key": _private, "Admin (1).key": _private, "admin_old.key": _strange_private, "readme.txt": _private})
	var admin := _look()
	_check(admin.is_here() and admin.left_behind == "", "the key is found and put away")
	_check(_left() == ["admin_old.key", "readme.txt"], "together with its copy (%s)" % [_left()])
	_check(FileAccess.get_file_as_string(KEPT) == _private, "nothing is missing where it is kept")
	_check(_look().is_here(), "and it still works after a restart")


## Downloads end up somewhere else, and with other names.
func test_a_key_that_comes_later_is_found_too() -> void:
	const DOWNLOADS := "user://admin_test_downloads"
	DirAccess.make_dir_recursive_absolute(DOWNLOADS)
	var admin := _somebody_with("")
	admin.look_again([DOWNLOADS, "user://no_such_folder", ""])
	_check(not admin.is_here(), "there is none yet")
	var files := {"admin.key": _strange_private, "3f2a-admin.key.txt": _private, "admin key notes.txt": "hello",
			"big admin.key": _private + "x".repeat(50000)}
	for file: String in files:
		FileAccess.open(DOWNLOADS.path_join(file), FileAccess.WRITE).store_string(files[file])
	admin.look_again([])
	_check(not admin.is_here(), "and nobody looks there by accident")
	admin.look_again([DOWNLOADS])
	_check(admin.is_here() and _look().is_here(), "it is found, also after a restart")
	_check(DirAccess.get_files_at(DOWNLOADS).size() == files.size(), "all of your downloads are still there")
	for file: String in files:
		DirAccess.remove_absolute(DOWNLOADS.path_join(file))
	DirAccess.remove_absolute(DOWNLOADS)

	admin = _somebody_with("")
	_put({"admin.key": _private})
	admin.look_again([])
	_check(admin.is_here() and _left().is_empty(), "next to the game, too, and that one moves away")


func test_the_key_is_never_lost() -> void:
	_put({"admin.key": _private})
	var admin := _look("user://no_such_folder/admin.key")
	_check(admin.is_here() and _left() == ["admin.key"], "it stays if it cannot be put away")
	_check(admin.left_behind.ends_with("admin.key"), "and the admin gets to know")

	_check(_look(FOLDER + "admin.key").is_here() and _left() == ["admin.key"], "the game may be where it is kept")
	DirAccess.open("user://").create_link(ProjectSettings.globalize_path(FOLDER), "admin_link")
	_look("user://admin_link/admin.key")
	DirAccess.remove_absolute("user://admin_link")
	_check(FileAccess.get_file_as_string(FOLDER + "admin.key") == _private, "even if that is hard to see")

	FileAccess.open(KEPT, FileAccess.WRITE).store_string("damaged")
	_check(_look().is_here() and _look().is_here(), "a new copy replaces a damaged one")


# --- Typing ---------------------------------------------------------------


func test_words_find_values() -> void:
	for case: Array in [
			["", _all(), "Words find"],
			["rail damage", 1, "Rail gun damage is 60. It can be 1 to 150."],
			["Sniper scope", 2, "2 values"],
			["run speed", 4, "Run speed is 9.0 m/s."],
			["health", 4, "Health is 100."],
			["dive speed", 1, "Dive speed is 20 m/s."],
			["blade speed", 1, "Blade speed is 1.15 ×."],
			["movement", _settings.exported(_settings.tuning).size(), "values"],
			["cards", 15, "values"],
			["vampire", 1, "Vampire share is 25%."],
			["thick health", 1, "Thick skin more health is 30%."],
			["changed", 0, "Nothing is changed."],
			["rese", 0, "Words find"],
			["banana", 0, "No value fits"]]:
		var read: Variant = _read(case[0])
		_check(read.found.size() == case[1] and case[2] in read.answer, "\"%s\" finds %d: %s" % [case[0], read.found.size(), read.answer])
		_check(read.orders.is_empty() and read.is_wrong == (case[0] == "banana"), "\"%s\" changes nothing" % case[0])


func test_words_and_a_value_change_something() -> void:
	for case: Array in [
			["rail damage 80", "Rail gun damage", 80.0, "from 60 to 80"],
			["set rail_damage = 80", "Rail gun damage", 80.0, "from 60 to 80"],
			["^rail damage 80", "Rail gun damage", 80.0, "from 60 to 80"],
			["karambit damage 999", "Karambit damage", 150.0, "the highest it goes"],
			["sword damage 60", "Katana damage", 60.0, "from 45 to 60"],
			["knife damage 35", "Butterfly knife damage", 35.0, "from 25 to 35"],
			["kills -3", "Kills to win", 1.0, "the lowest it goes"],
			["run speed 12,34 m/s", "Run speed", 12.3, "to 12.3 m/s"],
			["packs off", "Health packs", false, "from On to Off"],
			["heal packs off", "Health packs", false, "from On to Off"],
			["turn heal packs off", "Health packs", false, "from On to Off"],
			["turn off health packs", "Health packs", false, "from On to Off"],
			["map play", "Map", MatchRules.Map.PLAYGROUND, "to Playground"],
			["opponent dummy", "Opponent", MatchRules.Opponent.DUMMY, "to Dummy"],
			["opponent hard", "Opponent", MatchRules.Opponent.HARD, "to Hard"]]:
		var read: Variant = _read(case[0])
		_check(read.orders.size() == 1 and case[3] in read.answer, "\"%s\": %s" % [case[0], read.answer])
		for entry: Variant in read.orders:
			_check(entry.title == case[1] and read.orders[entry] == case[2], "%s to %s" % [entry.title, read.orders[entry]])
	for case: Array in [
			["damage 80", "Add a word"], ["blast damage 80", "Which one"], ["melee reach 3", "Which one"],
			["rail damage 60", "already"],
			["rail damage lots", "can be 1 to 150"], ["map moon", "can be Figure Eight, Playground, Octagon, Temple Town, Yin Yang, Coaster Park, Launch Site or Sky Pillar"],
			["reset rail", "Nothing is changed"], ["reset banana", "No value fits"]]:
		var read: Variant = _read(case[0])
		_check(read.orders.is_empty() and case[1] in read.answer, "\"%s\": %s" % [case[0], read.answer])


func test_every_value_can_be_typed() -> void:
	var row: GDScript = load("res://scripts/ui/option_row.gd")
	for entry: Variant in _console._values:
		var others: Array = row.limits_of(entry.property)
		if entry.property.type == TYPE_BOOL:
			others = [false, true]
		elif entry.property.hint == PROPERTY_HINT_ENUM:
			others = _settings.choice_numbers(entry.property)
		var wanted: Variant = others[0] if entry.value() != others[0] else others[1]
		var line := "%s %s" % [entry.title, entry.written(wanted)]
		var read: Variant = _read(line)
		_check(read.orders.size() == 1 and read.orders.get(entry) == wanted, "\"%s\": %s" % [line, read.answer])


# --- The console ----------------------------------------------------------


func test_two_keys_open_it() -> void:
	for key: Key in [KEY_F1, KEY_QUOTELEFT]:
		await _tap(key, "`" if key == KEY_QUOTELEFT else "")
		_check(_console.visible and _line.has_focus() and _line.text == "", "%s opens it, ready to type" % OS.get_keycode_string(key))
		_check(tree.paused and _match._player.hands_off, "and the game waits")
		await _tap(key)
		_check(not _console.visible and not tree.paused and not _match._player.hands_off, "the same key closes it")
		_check(tree.root.gui_get_focus_owner() == null, "and your keys are for the game again")
	var menu: Variant = _match._game.get_node("Menu")
	await _tap(KEY_F1)
	await _tap(KEY_ESCAPE)
	_check(not _console.visible and not menu.visible and not tree.paused, "Esc closes it, too, and does not open the menu")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_F1)
	_check(_console.visible and not menu.visible and tree.paused, "it takes the menu's place")
	menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not menu.visible, "and stays when you go to another window")
	await _tap(KEY_F1)
	menu._set_open(true)
	menu._watch(_match._game.recorder.recording)
	await _tap(KEY_F1)
	_check(not _console.visible and menu.is_watching(), "but nobody needs it during a replay")
	menu._set_open(false)


func test_f1_opens_it_as_soon_as_the_key_is_there() -> void:
	var admin: Admin = _settings.admin
	_settings.admin = _somebody_with("")
	var late: Variant = load("res://scenes/ui/console.tscn").instantiate()
	for part: String in ["hud", "menu", "player"]:
		late.set(part, _console.get(part))
	_console.set_process_input(false)
	stage.add_child(late)
	await _tap(KEY_F1)
	_check(not late.visible and late.get_node("%Note").visible, "without it, you hear what is missing")
	_put({"admin.key": _private})
	await _tap(KEY_QUOTELEFT, "`")
	_check(not late.visible, "only F1 looks for it")
	await _tap(KEY_F1)
	_check(late.visible and not late.get_node("%Note").visible and tree.paused, "with it, the console opens")
	_check(late._values.size() == _all() and late.get_node("%Line").has_focus(), "with everything in it")
	await _tap(KEY_F1)
	_check(not late.visible and not tree.paused, "and closes as always")
	late.free()
	_console.set_process_input(true)
	_settings.admin = admin


func test_a_typed_line_changes_the_game() -> void:
	await _tap(KEY_F1)
	await _type("rail damage 80")
	var rows: Array = _shown()
	_check(rows.size() == 1 and rows[0]._name == "damage", "only what the line is about is shown (%d rows)" % rows.size())
	_check(_settings.guns[RAIL_GUN].damage == 60.0, "nothing happens yet")
	await _tap(KEY_ENTER)
	_check(_settings.guns[RAIL_GUN].damage == 80.0, "Enter does it")
	_check("is 80 now. It was 60." in _answer(), "and it says so (%s)" % _answer())
	await _type("reset rail")
	_check(_line.text == "reset rail", "the next line replaces it (%s)" % _line.text)
	await _tap(KEY_ENTER)
	_check(_settings.guns[RAIL_GUN].damage == 60.0, "a reset can be typed, too")
	await _tap(KEY_UP)
	await _tap(KEY_UP)
	_check(_line.text == "rail damage 80", "the arrow keys bring back older lines (%s)" % _line.text)
	await _tap(KEY_DOWN)
	_check(_line.text == "reset rail", "and newer ones")
	_console._shortcuts["Changed"].grab_focus()
	await _type("rail zoom 6")
	_check(_line.text == "rail zoom 6", "letters go into the line, whatever you clicked on (%s)" % _line.text)
	await _tap(KEY_F1)


func test_the_shortcuts_show_one_group() -> void:
	await _tap(KEY_F1)
	_console._type("")
	_check(_shown().size() == _all(), "without a word, everything is there (%d rows)" % _shown().size())
	for target: Resource in [_settings.rules, _settings.tuning] + _settings.guns:
		var title: String = target.title if target is Gun else "Match" if target is MatchRules else "Movement"
		_console._shortcuts[title].button_pressed = true
		var strangers := _shown().filter(func(row: Variant) -> bool: return row._target != target)
		_check(_shown().size() == _settings.exported(target).size() and strangers.is_empty(), "%s: %d rows" % [title, _shown().size()])
	_console._shortcuts[_settings.guns[-1].title].button_pressed = false
	_check(_line.text == "" and _shown().size() == _all(), "pressing it again shows everything")
	await _tap(KEY_F1)


func test_every_reset_can_be_taken_back() -> void:
	await _tap(KEY_F1)
	var rail: Gun = _settings.guns[RAIL_GUN]
	_settings.change(rail, &"damage", 80.0)
	_settings.change(rail, &"zoom", 6.0)
	_settings.change(_settings.tuning, &"run_speed", 12.0)
	_settings.change(_settings.rules, &"health_packs", false)
	_check(_console._shortcuts["Changed"].text == "Changed (4)", "it counts what is changed")
	await _type("changed")
	_check(_shown().size() == 4, "and can show just that")
	var lines: PackedStringArray = _console._changes_as_text().split("\n")
	_check(lines.size() == 5 and "Rail gun damage = 80 (was 60)" in lines, "or write it down: %s" % [lines])

	var group: Button = _console._resets["Rail gun"]
	var all: Button = _console.get_node("%Reset")
	group.pressed.emit()
	_check(rail.damage == 60.0 and _settings.tuning.run_speed == 12.0, "a group can go back alone")
	_check(group.text == "Undo reset" and all.text == "Reset all", "and only that can be undone")
	group.pressed.emit()
	_check(rail.damage == 80.0 and rail.zoom == 6.0 and group.text == "Reset rail gun", "everything in it is back")
	all.pressed.emit()
	_check(_everything_is_normal() and all.text == "Undo reset", "or all of it goes back")
	all.pressed.emit()
	_check(rail.damage == 80.0 and _settings.tuning.run_speed == 12.0 and not _settings.rules.health_packs, "and returns")
	_check(all.text == "Reset all" and group.text == "Reset rail gun", "as if nothing had happened")
	await _type_over("reset")
	await _tap(KEY_ENTER)
	_check(_everything_is_normal() and _answer() == "4 values are back to normal.", "typing does the same (%s)" % _answer())
	group.pressed.emit()
	_check(rail.damage == 80.0 and _settings.tuning.run_speed == 9.0, "and one group can come back alone")
	_check(all.text == "Reset all" and _console._resets["Run"].text == "Undo reset", "without the others")
	group.pressed.emit()
	_check(_everything_is_normal(), "or go again")
	await _tap(KEY_F1)


# --- In a match that you host ---------------------------------------------


func test_your_changes_go_to_a_guest_while_you_type() -> void:
	_settings.admin = _somebody_with(_private)
	await _tap(KEY_F1)
	await _match._meet()
	_check(not _console.visible and not _match._player.hands_off and _match._game.get_node("Hud").visible,
			"the console makes room when the match begins")
	var gun: int = _match._player.guns.current
	var is_third_person: bool = _settings.options.third_person
	await _tap(KEY_F1)
	_check(not tree.paused and "for everybody" in _console.get_node("%Subtitle").text, "nobody waits for you")
	# With your hands on the keys, these would change the gun and the view and start the match again.
	await _type("3 2 v t")
	await _wait(0.1)
	_check(_told("START").size() == 1 and _match._player.guns.current == gun
			and _settings.options.third_person == is_third_person, "typing does nothing else in the game")
	await _type_over("rocket blast radius 8")
	await _tap(KEY_ENTER)
	await _wait(0.3)
	_check(_told("RULES")[-1][1]["rocket launcher"] == {"blast_radius": 8.0}, "the friend gets the new value")
	await _tap(KEY_ESCAPE)
	await _match._part()
	_check(_settings.guns[2].blast_radius == 8.0, "and you keep it")
	_back_to_normal()


func test_the_admin_can_change_your_match() -> void:
	var rail: Gun = _settings.guns[RAIL_GUN]
	_settings.change(rail, &"damage", 70.0)
	_settings.admin = _somebody_with("")
	await _match._meet()
	var admin := _somebody_with(_private)
	await _wish(1, {"rail gun": {damage = 85.0}, "movement": {run_speed = 12.0}, "match": {health_packs = false}}, admin)
	_check(rail.damage == 85.0 and _settings.tuning.run_speed == 12.0, "their wish is in use here")
	_check(not Nearby.all(HealthPack.GROUP, _match._game)[0].visible, "and shows at once")
	_check(_told("RULES")[-1][1] == _settings.shared_changes(), "and they get to know that")
	_check(_told("ANSWER") == [[_match._say.ANSWER, 1]], "with an answer (%s)" % [_told("ANSWER")])

	_settings.change(_settings.rules, &"kills_to_win", 15)
	await _wish(2, {"movement": {run_speed = 9.0}}, admin)
	_check(_settings.tuning.run_speed == 9.0 and rail.damage == 85.0, "one value can go back alone")
	var file := ConfigFile.new()
	_settings.save()
	file.load(_settings.path)
	_check(not file.has_section("movement") and file.get_value("rail gun", "damage") == 70.0, "nothing of theirs is saved")
	await _match._part()
	_check(rail.damage == 70.0 and _settings.tuning.run_speed == 9.0, "your values are back when they leave")
	_check(_settings.rules.kills_to_win == 15, "and so is what you changed yourself in the meantime")
	_back_to_normal()


func test_nobody_else_can_change_your_match() -> void:
	_settings.admin = _somebody_with("")
	var admin := _somebody_with(_private)
	var good := {"rail gun": {damage = 85.0}}
	var content := var_to_bytes(good)
	# Every one of these is a new match. After one wrong signature, nobody listens any more.
	for case: Array in [
			["no signature", func(_ticket: PackedByteArray) -> PackedByteArray: return PackedByteArray()],
			["nonsense", func(_ticket: PackedByteArray) -> PackedByteArray: return admin.new_ticket()],
			["another key", func(ticket: PackedByteArray) -> PackedByteArray:
				return _stranger().sign(ticket, SESSION, 1, content)],
			["another match", func(ticket: PackedByteArray) -> PackedByteArray:
				return admin.sign(ticket, SESSION + 1, 1, content)],
			["an old ticket", func(_ticket: PackedByteArray) -> PackedByteArray:
				return admin.sign(admin.new_ticket(), SESSION, 1, content)],
			["another number", func(ticket: PackedByteArray) -> PackedByteArray:
				return admin.sign(ticket, SESSION, 2, content)],
			["other values", func(ticket: PackedByteArray) -> PackedByteArray:
				return admin.sign(ticket, SESSION, 1, var_to_bytes({"rail gun": {damage = 84.0}}))]]:
		await _match._meet()
		var ticket: PackedByteArray = _told("TICKET")[0][1]
		_match._link.tell([_match._say.WISH, 1, content, case[1].call(ticket)])
		await _wait(0.15)
		_check(_everything_is_normal(), "signed with %s: nothing happens" % case[0])
		await _wish(2, good, admin)
		_check(_everything_is_normal() and _told("ANSWER").is_empty(), "and a second try is too late")
		await _match._part()


func test_a_recorded_wish_works_only_once() -> void:
	_settings.admin = _somebody_with("")
	var rail: Gun = _settings.guns[RAIL_GUN]
	var admin := _somebody_with(_private)
	await _match._meet()
	await _wish(1, {"rail gun": {damage = 85.0}}, admin)
	var recorded: Array = _last_wish
	_settings.change(rail, &"damage", 60.0)
	_match._link.tell(recorded)
	await _wait(0.15)
	_check(rail.damage == 60.0, "not a second time in the same match")
	await _wish(2, {"rail gun": {damage = 90.0}}, admin)
	_check(rail.damage == 90.0, "though the admin can go on")
	await _match._part()
	await _match._meet()
	_match._link.tell(recorded)
	await _wait(0.15)
	_check(rail.damage == 60.0, "and not in the next match")
	await _match._part()
	_back_to_normal()


func test_a_guest_cannot_say_what_only_the_host_says() -> void:
	_settings.admin = _somebody_with("")
	await _match._meet()
	var ticket: PackedByteArray = _told("TICKET")[0][1]
	var zeros := PackedByteArray()
	zeros.resize(Admin.TICKET_SIZE)
	_match._link.tell([_match._say.RULES, {"rail gun": {damage = 85.0}}])
	_match._link.tell([_match._say.TICKET, zeros])
	_match._link.tell([_match._say.ANSWER, 1])
	await _wait(0.15)
	_check(_everything_is_normal() and not _settings.is_led(), "the host's values stay")
	_check(ticket.size() == Admin.TICKET_SIZE and ticket != zeros, "the ticket is a random one")
	await _wish(1, {"rail gun": {damage = 85.0}}, _somebody_with(_private), ticket)
	_check(_settings.guns[RAIL_GUN].damage == 85.0, "and still counts")
	await _match._part()
	_back_to_normal()


func test_even_the_admin_can_only_ask_for_what_is_possible() -> void:
	_settings.admin = _somebody_with("")
	await _match._meet()
	var admin := _somebody_with(_private)
	var volume: float = _settings.options.volume
	var wishes := [5, null, [], {}, {1: 2}, {"rail gun": 3}, {"rail gun": {damage = "lots"}}, {"rail gun": {damage = 5000.0}},
			{"rail gun": {damage = NAN}}, {"rail gun": {title = "Mine"}}, {"rail gun": {script = null}}, {"nothing": {damage = 5.0}},
			{"options": {volume = 1.0}}, {"keys": {jump = PackedStringArray()}}, {"loadout": {guns = PackedStringArray()}},
			{"match": {map = 9}}]
	for i in wishes.size():
		await _wish(i + 1, wishes[i], admin)
	_check(_everything_is_normal(), "nonsense changes nothing")
	_check(_settings.options.volume == volume and not _settings.keys.jump.is_empty(), "what is only yours cannot be reached")
	await _wish(wishes.size() + 1, {"rail gun": {damage = 5000.0, zoom = 6.0}}, admin)
	_check(_settings.guns[RAIL_GUN].zoom == 6.0 and _settings.guns[RAIL_GUN].damage == 60.0, "the rest of a wish still counts")
	await _match._part()
	_back_to_normal()


# --- In a match that somebody else hosts ----------------------------------


func test_what_you_change_goes_to_the_host() -> void:
	var host := await _join({"movement": {run_speed = 10.0}})
	var rail: Gun = _settings.guns[RAIL_GUN]
	await _tap(KEY_F1)
	_check(_console.visible and not tree.paused, "a friend does not have to wait")
	_check("Your friend hosts" in _console.get_node("%Subtitle").text, "the console says whose match it is")
	await _type("rail damage 85")
	await _tap(KEY_ENTER)
	await _wait(0.3)
	var wishes := _told("WISH")
	_check(wishes.size() == 1, "the host gets one wish (%d)" % wishes.size())
	_check(host.hear(wishes[0][1], wishes[0][2], wishes[0][3]) == {"rail gun": {"damage": 85.0}}, "that they can trust")

	_match._link.tell([_match._say.RULES, {"movement": {run_speed = 11.0}}])
	await _wait(0.1)
	_check(rail.damage == 85.0 and _settings.tuning.run_speed == 11.0, "rules from before that do not undo it")
	_match._link.tell([_match._say.RULES, {"movement": {run_speed = 11.0}, "rail gun": {damage = 85.0}}])
	_match._link.tell([_match._say.ANSWER, 1])
	await _wait(0.1)
	_check(rail.damage == 85.0 and "is 85 now" in _answer(), "it stays when they have it (%s)" % _answer())
	_match._link.tell([_match._say.RULES, {}])
	await _wait(0.1)
	_check(rail.damage == 60.0, "after that, the host can change it again")
	await _tap(KEY_F1)
	await _match._part()
	_check(_everything_is_normal(), "nothing is left when you part")


func test_your_own_values_can_be_used_there() -> void:
	_settings.change(_settings.guns[RAIL_GUN], &"damage", 75.0)
	_settings.change(_settings.tuning, &"run_speed", 12.0)
	var own: Dictionary = _settings.shared_changes()
	var host := await _join({"movement": {jump_height = 2.0}})
	var button: Button = _console.get_node("%UseMine")
	await _tap(KEY_F1)
	_check(button.visible and _settings.guns[RAIL_GUN].damage == 60.0, "a button offers them")
	button.pressed.emit()
	await _wait(0.3)
	var wish: Array = _told("WISH")[0]
	_check(_settings.shared_changes() == own, "they are in use here")
	var wanted := {"rail gun": {"damage": 75.0}, "movement": {"run_speed": 12.0, "jump_height": 1.4}}
	_check(host.hear(wish[1], wish[2], wish[3]) == wanted, "and the host hears about each difference")
	await _tap(KEY_F1)
	await _match._part()
	await _tap(KEY_F1)
	_check(_settings.shared_changes() == own and not button.visible, "they are still yours afterwards")
	await _tap(KEY_F1)
	_back_to_normal()


func test_a_guest_without_the_key_sends_nothing() -> void:
	await _join({}, "")
	_check(_settings.is_borrowed(_settings.rules), "the rows of the menu are locked")
	_settings.change(_settings.guns[RAIL_GUN], &"damage", 85.0)
	await _wait(0.3)
	_check(_told("WISH").is_empty(), "and whatever changes here stays here")
	await _match._part()
	_check(_everything_is_normal(), "until the match ends")


func test_only_a_whole_ticket_is_signed() -> void:
	var admin := _somebody_with(_private)
	for size: int in [0, 1, Admin.TICKET_SIZE - 1, Admin.TICKET_SIZE + 1, 500]:
		var ticket := PackedByteArray()
		ticket.resize(size)
		_check(admin.sign(ticket, SESSION, 1, PackedByteArray()).is_empty(), "nothing for %d bytes" % size)
	_check(admin.sign(admin.new_ticket(), SESSION, 1, PackedByteArray()).size() == 256, "the right size works")


# --- Helpers --------------------------------------------------------------


## The friend is the admin and wants something.
func _wish(number: int, wishes: Variant, admin: Admin, ticket := PackedByteArray()) -> void:
	if ticket.is_empty():
		ticket = _told("TICKET")[0][1]
	var content := var_to_bytes(wishes)
	_last_wish = [_match._say.WISH, number, content, admin.sign(ticket, SESSION, number, content)]
	_match._link.tell(_last_wish)
	await _wait(0.15)


## Joins a friend's match with this key. Returns what their game knows about you.
func _join(rules: Dictionary, key := _private) -> Wishes:
	_settings.admin = _somebody_with(key)
	await _match._meet(false, rules)
	var host := Wishes.new(_somebody_with(""), SESSION)
	_match._link.tell([_match._say.TICKET, host.give_ticket()])
	await _wait(0.1)
	return host


## What the game told the friend about something.
func _told(what: String) -> Array:
	return _match._told(_match._say[what])


## A game that finds this next to it.
func _somebody_with(key: String) -> Admin:
	_put({"admin.key": key} if key else {})
	return _look()


func _stranger() -> Admin:
	_put({"admin.key": _strange_private})
	var admin := Admin.new(_strange_public)
	admin.look_for_key(FOLDER, KEPT)
	return admin


func _look(kept := KEPT) -> Admin:
	var admin := Admin.new(_public)
	admin.look_for_key(ProjectSettings.globalize_path(FOLDER), kept)
	return admin


## Puts these files next to the game, and nothing else.
func _put(files: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER + file)
	if FileAccess.file_exists(KEPT):
		DirAccess.remove_absolute(KEPT)
	for file: String in files:
		FileAccess.open(FOLDER + file, FileAccess.WRITE).store_string(files[file])


## The files that are still next to the game.
func _left() -> Array:
	return Array(DirAccess.get_files_at(FOLDER))


func _everything_is_normal() -> bool:
	return _settings.shared_changes().values().all(func(changes: Dictionary) -> bool: return changes.is_empty())


func _back_to_normal() -> void:
	for target: Resource in [_settings.tuning, _settings.rules] + _settings.guns:
		_settings.reset(target)


## How many values there are.
func _all() -> int:
	return _console._values.size()


func _read(text: String) -> Variant:
	return load("res://scripts/ui/console_line.gd").new(text, _console._values)


## The rows you can see.
func _shown() -> Array:
	return _console._rows.values().filter(func(row: Control) -> bool: return row.visible)


func _answer() -> String:
	return _console.get_node("%Answer").text


func _tap(key: Key, letter := "") -> void:
	_press(key, true, letter)
	await _physics_ticks(3)
	_press(key, false)
	await _physics_ticks(3)


func _type(text: String) -> void:
	for letter in text:
		_press(KEY_SPACE if letter == " " else OS.find_keycode_from_string(letter.to_upper()), true, letter)
	await _physics_ticks(3)


## In place of what is there.
func _type_over(text: String) -> void:
	_line.select_all()
	await _type(text)


func _press(key: Key, pressed: bool, letter := "") -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.unicode = letter.unicode_at(0) if letter else 0
	event.pressed = pressed
	Input.parse_input_event(event)
