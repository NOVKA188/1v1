extends SceneTree
## Runs all tests. From the project folder:
##   godot --headless --fixed-fps 120 -s tests/run_tests.gd
## Without the fixed frame rate everything takes as long as it would in the game.
## Add "-- jump" to run only the tests with "jump" in their name, or
## "-- gun_tests" for one whole file.

const SUITES: Array[GDScript] = [
	preload("res://tests/movement_tests.gd"),
	preload("res://tests/dive_tests.gd"),
	preload("res://tests/blink_tests.gd"),
	preload("res://tests/haste_tests.gd"),
	preload("res://tests/gate_tests.gd"),
	preload("res://tests/rail_tests.gd"),
	preload("res://tests/playground_tests.gd"),
	preload("res://tests/figure_eight_tests.gd"),
	preload("res://tests/octagon_tests.gd"),
	preload("res://tests/yin_yang_tests.gd"),
	preload("res://tests/launch_site_tests.gd"),
	preload("res://tests/sky_pillar_tests.gd"),
	preload("res://tests/coaster_park_tests.gd"),
	preload("res://tests/temple_town_tests.gd"),
	preload("res://tests/gun_tests.gd"),
	preload("res://tests/blade_tests.gd"),
	preload("res://tests/bat_tests.gd"),
	preload("res://tests/dodgeball_tests.gd"),
	preload("res://tests/batter_tests.gd"),
	preload("res://tests/slipstream_tests.gd"),
	preload("res://tests/chase_tests.gd"),
	preload("res://tests/sumo_tests.gd"),
	preload("res://tests/wrestler_tests.gd"),
	preload("res://tests/descent_plan_tests.gd"),
	preload("res://tests/errand_plan_tests.gd"),
	preload("res://tests/escape_plan_tests.gd"),
	preload("res://tests/collapse_tests.gd"),
	preload("res://tests/purpose_tests.gd"),
	preload("res://tests/behind_tests.gd"),
	preload("res://tests/watcher_tests.gd"),
	preload("res://tests/dressing_tests.gd"),
	preload("res://tests/descent_ways_tests.gd"),
	preload("res://tests/descent_supply_tests.gd"),
	preload("res://tests/descent_tests.gd"),
	preload("res://tests/errand_tests.gd"),
	preload("res://tests/heavy_door_tests.gd"),
	preload("res://tests/descent_monster_tests.gd"),
	preload("res://tests/descent_online_tests.gd"),
	preload("res://tests/descent_screen_tests.gd"),
	preload("res://tests/dread_tests.gd"),
	preload("res://tests/scare_tests.gd"),
	preload("res://tests/stalker_tests.gd"),
	preload("res://tests/director_tests.gd"),
	preload("res://tests/beneath_tests.gd"),
	preload("res://tests/pose_tests.gd"),
	preload("res://tests/reload_tests.gd"),
	preload("res://tests/trick_tests.gd"),
	preload("res://tests/ability_tests.gd"),
	preload("res://tests/card_tests.gd"),
	preload("res://tests/revolver_tests.gd"),
	preload("res://tests/revolver_look_tests.gd"),
	preload("res://tests/health_tests.gd"),
	preload("res://tests/runner_tests.gd"),
	preload("res://tests/bot_tests.gd"),
	preload("res://tests/reaction_tests.gd"),
	preload("res://tests/gloat_tests.gd"),
	preload("res://tests/kill_tests.gd"),
	preload("res://tests/body_tests.gd"),
	preload("res://tests/match_tests.gd"),
	preload("res://tests/deal_tests.gd"),
	preload("res://tests/quiet_tests.gd"),
	preload("res://tests/deadly_tests.gd"),
	preload("res://tests/online_tests.gd"),
	preload("res://tests/online_match_tests.gd"),
	preload("res://tests/online_menu_tests.gd"),
	preload("res://tests/admin_tests.gd"),
	preload("res://tests/settings_tests.gd"),
	preload("res://tests/paint_tests.gd"),
	preload("res://tests/replay_tests.gd"),
	preload("res://tests/news_tests.gd"),
	preload("res://tests/game_tests.gd"),
]


## A mistake in a script only stops the function it is in. So tests would not notice.
class Mistakes extends Logger:
	var _found: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			_lock.lock()
			_found.append("%s:%d: %s" % [file, line, rationale if rationale else code])
			_lock.unlock()

	func take() -> Array[String]:
		_lock.lock()
		var taken := _found
		_found = []
		_lock.unlock()
		return taken


## Your own settings neither change what a test does nor get changed by it.
static func use_other_settings(settings: Variant, file: String) -> void:
	settings.path = file
	settings.news_read = ProjectSettings.get_setting("application/config/version")
	Archive.folder = ""
	for target: Resource in settings._sections().values():
		settings.reset(target)
	settings.paintwork.paintings.clear()


func _initialize() -> void:
	var mistakes := Mistakes.new()
	OS.add_logger(mistakes)
	var only := "".join(OS.get_cmdline_user_args())
	var ran := 0
	var checks := 0
	var failures: Array[String] = []

	# Nodes only count as part of the tree once the first frame has begun.
	await process_frame
	if not SUITES.all(func(script: GDScript) -> bool: return script.can_instantiate()):
		quit(1)
		return
	for script in SUITES:
		var suite: Variant = script.new()
		suite.tree = self
		var names := _tests_in(suite, only)
		if names.is_empty():
			continue
		# None of them finds what the one before has changed.
		use_other_settings(root.get_node("Settings"), "user://tests.cfg")
		root.add_child(suite.stage)
		await suite.prepare()
		for test_name in names:
			var before: int = suite.failures.size()
			suite.current = test_name.trim_prefix("test_")
			await suite.call(test_name)
			for mistake in mistakes.take():
				suite.failures.append("%s: %s" % [suite.current, mistake])
			var passed: bool = suite.failures.size() == before
			print("%s %s" % ["ok  " if passed else "FAIL", suite.current])
		suite.stage.free()
		ran += names.size()
		checks += suite.checks
		failures.append_array(suite.failures)

	# Sounds keep playing for a moment after their players are gone.
	await create_timer(0.2).timeout
	print("\n%d checks in %d tests, %d failed" % [checks, ran, failures.size()])
	for failure in failures:
		print("  ", failure)
	quit(0 if failures.is_empty() else 1)


func _tests_in(suite: Object, only: String) -> Array[String]:
	var names: Array[String] = []
	var whole_file: bool = only in ["", suite.get_script().resource_path.get_file().get_basename()]
	for method in suite.get_method_list():
		if method.name.begins_with("test_") and (whole_file or only in method.name):
			names.append(method.name)
	return names
