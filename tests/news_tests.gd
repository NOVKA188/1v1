extends "res://tests/test_case.gd"
## What the game tells you after an update.

const SettingsStore := preload("res://scripts/settings/settings.gd")
const FILE := "user://news_test.cfg"

var _settings: Variant
var _version: String = ProjectSettings.get_setting("application/config/version")
var _news: Dictionary = load("res://scripts/ui/news_page.gd").NEWS
## Those that have something to tell. All others have only changed the descent.
var _telling: Array = _news.keys().filter(func(version: String) -> bool: return _news[version].size() > 0)


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func test_no_version_goes_out_without_its_news() -> void:
	var versions: Array = _news.keys()
	_check(versions[0] == _version, "this one is %s, and the first news are those of %s" % [_version, versions[0]])
	for i in range(1, versions.size()):
		_check(versions[i].naturalnocasecmp_to(versions[i - 1]) < 0, "%s comes after %s" % [versions[i], versions[i - 1]])
	for version: String in versions:
		for line: Array in _news[version]:
			_check(line.size() == 2 and line[0] != "" and line[1] != "", "%s: %s" % [version, line])


## Whoever owns the game wants it that way. So a version that changes nothing else has an empty list.
func test_nothing_tells_what_is_new_in_the_descent() -> void:
	for version: String in _telling:
		for line: Array in _news[version]:
			var said := " ".join(line).to_lower()
			for word: String in ["descent", "elevator", "giant", "monster", "down there"]:
				_check(word not in said, "%s: %s" % [version, line])


func test_nothing_opens_after_an_update_that_has_nothing_to_tell() -> void:
	_settings.news_read = _telling[0]
	var menu := await _start_the_game()
	_check(not menu.visible and not tree.paused, "the match just begins")
	var page: Control = menu.get_node("%Pages").get_node("News")
	_check(page._list.get_child_count() == _telling.size(), "and no version stands there without a word")
	menu.get_parent().free()


func test_the_news_open_once_after_an_update() -> void:
	var before: String = _news.keys()[_news.keys().find(_telling[0]) + 1]
	_settings.news_read = before
	var menu := await _start_the_game()
	var page: Control = menu.get_node("%Pages").get_current_tab_control()
	_check(menu.visible and tree.paused and page.name == &"News", "the match waits while you read")
	_check(page.missed == [_telling[0]], "%s is new to you, but %s is not" % [_telling[0], before])
	menu.close()
	_check(not tree.paused and _settings.news_read == _version, "then you play, and have read them")
	menu.get_parent().free()

	menu = await _start_the_game()
	_check(not menu.visible and not tree.paused, "next time the match just begins")
	menu.get_parent().free()


func test_you_hear_of_every_version_you_missed() -> void:
	_settings.news_read = ""
	var menu := await _start_the_game()
	_check(menu.get_node("%Pages").get_current_tab_control().missed == _telling, "all of them, if you never read any")
	menu.close()
	menu.get_parent().free()


func test_somebody_new_has_missed_nothing() -> void:
	_check(_start_settings().news_read == _version, "without a file, this is your first time")

	var old := ConfigFile.new()
	old.set_value("options", "volume", 30.0)
	old.save(FILE)
	var settings := _start_settings()
	_check(settings.news_read == "", "a file from before there were any news")
	settings.news_read = "0.10.0"
	settings.free()
	_check(_start_settings().news_read == "0.10.0", "and it keeps what you have read")


func _start_the_game() -> CanvasLayer:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	stage.add_child(game)
	for i in 3:
		await tree.process_frame
	return game.get_node("Menu")


func _start_settings() -> SettingsStore:
	var settings := SettingsStore.new()
	settings.path = FILE
	stage.add_child(settings)
	return settings
