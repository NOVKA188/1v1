extends "res://tests/test_case.gd"
## The values behind the menu, and whether changes survive a restart.

const SettingsStore := preload("res://scripts/settings/settings.gd")
const FILE := "user://settings_test.cfg"


## An earlier run may have left its values behind.
func prepare() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func test_every_value_is_explained_and_starts_on_its_slider() -> void:
	for target: Resource in [GameOptions.new(), MoveTuning.new()]:
		var help: Dictionary = target.get_script().get_script_constant_map().HELP
		var values := _start().exported(target)
		_check(values.size() > 5, "found the values")
		_check(help.size() == values.size(), "one explanation per value")
		for value in values:
			_check(help.has(value.name), "%s is explained" % value.name)
			if value.type == TYPE_BOOL:
				continue
			var parts: PackedStringArray = value.hint_string.split(",")
			var first: float = target.get(value.name)
			_between(first, parts[0].to_float(), parts[1].to_float(), value.name)
			_near(snappedf(first, parts[2].to_float()), first, 0.00001, "%s on its step" % value.name)


func test_movement_values_are_sorted_into_pages() -> void:
	var pages := {}
	for value in _start().exported(MoveTuning.new()):
		pages[value.group] = true
	_check(pages.keys() == ["Run", "Jump", "Air", "Slide", "Wall", "Edge"], "pages are %s" % [pages.keys()])


func test_changes_survive_a_restart() -> void:
	var before := _start()
	before.change(before.tuning, &"run_speed", 11.0)
	before.change(before.tuning, &"wall_kicks", 5)
	before.change(before.options, &"show_controls", false)
	before.free()

	var after := _start()
	_check(after.changes(after.tuning) == {run_speed = 11.0, wall_kicks = 5}, "movement values are back")
	_check(after.changes(after.options).has("show_controls"), "options are back")
	after.reset(after.tuning)
	after.free()

	_check(_start().changes(MoveTuning.new()).is_empty(), "a reset is remembered too")


func test_a_damaged_file_changes_nothing() -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("[movement]\nrun_speed=\"fast\"\ngone=3.0\nedge_boost=7.5\n")
	file.close()
	var settings := _start()
	_check(settings.changes(settings.tuning) == {edge_boost = 7.5}, "only the sound value is used")


func _start() -> SettingsStore:
	var settings := SettingsStore.new()
	settings.path = FILE
	stage.add_child(settings)
	return settings
