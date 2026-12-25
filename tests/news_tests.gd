extends "res://tests/test_case.gd"
## What the game tells you after an update.

const SettingsStore := preload("res://scripts/settings/settings.gd")
const FILE := "user://news_test.cfg"

var _settings: Variant
var _version: String = ProjectSettings.get_setting("application/config/version")
var _news: Dictionary = load("res://scripts/ui/news_page.gd").NEWS


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func test_every_version_tells_what_is_new() -> void:
	var versions: Array = _news.keys()
	_check(versions[0] == _version, "this one is %s, and the first news are those of %s" % [_version, versions[0]])
	for i in range(1, versions.size()):
		_check(versions[i].naturalnocasecmp_to(versions[i - 1]) < 0, "%s comes after %s" % [versions[i], versions[i - 1]])
	for version: String in versions:
		_check(_news[version].size() > 0, "%s has some" % version)
		for line: Array in _news[version]:
			_check(line.size() == 2 and line[0] != "" and line[1] != "", "%s: %s" % [version, line])


func test_the_news_open_once_after_an_update() -> void:
	var before: String = _news.keys()[1]
	_settings.news_read = before
	var menu := await _start_the_game()
	var page: Control = menu.get_node("%Pages").get_current_tab_control()
	_check(menu.visible and tree.paused and page.name == &"News", "the match waits while you read")
	_check(page.missed == [_version], "this version is new to you, but %s is not" % before)
	menu.close()
	_check(not tree.paused and _settings.news_read == _version, "then you play, and have read them")
	menu.get_parent().free()

	menu = await _start_the_game()
	_check(not menu.visible and not tree.paused, "next time the match just begins")
	menu.get_parent().free()


func test_you_hear_of_every_version_you_missed() -> void:
	_settings.news_read = ""
	var menu := await _start_the_game()
	_check(menu.get_node("%Pages").get_current_tab_control().missed == _news.keys(), "all of them, if you never read any")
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
